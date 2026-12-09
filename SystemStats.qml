pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// Readings for the stats panel: facts about the machine; CPU, memory, swap,
// network and disk traffic straight from /proc; temperatures and fans from
// hwmon; batteries from power_supply; disk usage from df; SSD health from
// UDisks; the Wi-Fi network's name from NetworkManager; and the processes using
// the most CPU and memory from a scan of /proc/<pid>.
//
// The /proc readings are a handful of small files, cheap enough to read all the
// time. CPU usage and transfer rates are differences between readings, so
// keeping them going while the dock is hidden means the figures are current the
// moment it comes out, and the history behind them has no gaps. The process
// scan is the expensive one -- a few hundred files every interval -- so it, and
// everything that has to start a program, only runs while a panel is actually
// on screen.
Singleton {
    id: root

    // ---- readings ---------------------------------------------------------

    // 0..1 across all cores; -1 until two readings exist to compare.
    property real cpu: -1
    // Recent CPU readings, oldest first, at most statsHistory of them.
    property var cpuHistory: []

    // All in bytes. Used memory is what isn't available, the same sum `free`
    // and System Monitor make, so reclaimable cache doesn't count as used.
    property real memTotal: 0
    property real memUsed: 0
    property real swapTotal: 0
    property real swapUsed: 0

    // Total is used + available rather than the filesystem size, which also
    // counts blocks reserved for root. That makes used / total the Use% df
    // prints.
    property real diskTotal: 0
    property real diskUsed: 0

    // [{ name, value }], most first. CPU values are a share of the whole
    // machine (0..1, so they sit on the same scale as `cpu`); memory is bytes.
    property var topCpu: []
    property var topMemory: []

    // How many panels are on screen. Each dock bumps this while its panel is
    // showing, so the process scan runs only while somebody can see it.
    property int viewers: 0
    readonly property bool active: viewers > 0

    // The collapsed dock's CPU alert is up, and names the busiest process --
    // so the process scan runs then too, panel or no panel.
    readonly property bool alerting: Config.cpuAlert && cpu >= Config.cpuAlertLevels[0]

    // ---- sampling ---------------------------------------------------------

    Timer {
        running: Config.statsPanel || Config.cpuAlert
        repeat: true
        triggeredOnStart: true
        interval: Config.statsInterval
        onTriggered: {
            stat.reload();
            meminfo.reload();
            uptimeFile.reload();
            netdev.reload();
            wireless.reload();
            diskstats.reload();
            if (root.active || root.alerting) root.scan();
            if (root.active) {
                if (!sensors.running) sensors.running = true;
                if (!power.running) power.running = true;
            }
        }
    }

    // The alert should name a culprit as soon as it appears, so it takes the
    // same quick pair of scans as the panel coming into view.
    onAlertingChanged: {
        if (!alerting || active) return;
        root.scan();
        followUp.restart();
    }

    // Ranking by CPU needs two scans to compare, so on coming into view take one
    // straight away and the second sooner than a full interval.
    onActiveChanged: {
        if (!active) return;
        root.scan();
        followUp.restart();
        sensors.running = true;
        power.running = true;
        kernelCheck.running = true;
        root.refreshSlow();
    }

    Timer {
        id: followUp
        interval: 1000
        onTriggered: root.scan()
    }

    // Disk usage and the Wi-Fi network's name barely move, so they're read on
    // coming into view and then only occasionally while it stays there.
    Timer {
        running: root.active
        repeat: true
        interval: 30000
        onTriggered: root.refreshSlow()
    }

    function refreshSlow() {
        disk.running = true;
        smart.running = true;
        ports.running = true;
        if (root.netInterface !== "") wifi.running = true;
    }

    // The panel can come into view before the first network reading has found
    // the interface, so the name is fetched once it has, too.
    onNetInterfaceChanged: if (active && netInterface !== "") wifi.running = true;

    // Appends a reading to a history, keeping the most recent statsHistory.
    function remember(history, reading) {
        return history.concat([reading]).slice(-Config.statsHistory);
    }

    // ---- CPU and memory ---------------------------------------------------

    // Idle and total jiffies at the last reading.
    property var lastCpu: null

    function readCpu(text) {
        // user nice system idle iowait irq softirq steal. Guest time is already
        // folded into user, so the two guest columns after these are left out.
        const f = text.slice(0, text.indexOf("\n")).trim().split(/\s+/).slice(1, 9).map(Number);
        const total = f.reduce((a, b) => a + b, 0);
        const idle = f[3] + f[4];

        const last = root.lastCpu;
        if (last && total > last.total) {
            root.cpu = Math.max(0, Math.min(1, 1 - (idle - last.idle) / (total - last.total)));
            root.cpuHistory = root.remember(root.cpuHistory, root.cpu);
        }
        root.lastCpu = { idle: idle, total: total };
    }

    function readMemory(text) {
        function bytes(key) {
            const m = text.match(new RegExp("^" + key + ":\\s+(\\d+)", "m"));
            return m ? Number(m[1]) * 1024 : 0;
        }

        root.memTotal = bytes("MemTotal");
        root.memUsed = root.memTotal - bytes("MemAvailable");
        root.swapTotal = bytes("SwapTotal");
        root.swapUsed = root.swapTotal - bytes("SwapFree");
    }

    FileView {
        id: stat
        path: "/proc/stat"
        onLoaded: root.readCpu(this.text())
    }

    FileView {
        id: meminfo
        path: "/proc/meminfo"
        onLoaded: root.readMemory(this.text())
    }

    // ---- system -----------------------------------------------------------

    // Facts about the machine for the top of the panel. None of them change
    // while it runs, so they're read once; uptime is the exception.
    property string hostName: ""
    property string osName: ""
    property string kernel: ""
    property string model: ""
    property string cpuModel: ""
    property int cpuThreads: 0
    property string desktop: ""
    property real uptime: -1            // seconds

    // One key=value line per fact. os-release is shell syntax by design, so
    // it's sourced rather than parsed.
    readonly property string systemScript:
        '( . /etc/os-release && echo "os=$PRETTY_NAME" )\n'
        + 'read -r v < /proc/sys/kernel/osrelease && echo "kernel=$v"\n'
        + 'read -r v < /proc/sys/kernel/hostname && echo "host=$v"\n'
        + 'for f in sys_vendor product_name product_version; do\n'
        + '  read -r v < "/sys/class/dmi/id/$f" && echo "$f=$v"\n'
        + 'done\n'
        + 'echo "cpu=$(grep -m1 "^model name" /proc/cpuinfo | cut -d: -f2-)"\n'
        + 'echo "threads=$(grep -c "^processor" /proc/cpuinfo)"\n'
        + 'command -v plasmashell >/dev/null && echo "plasma=$(plasmashell --version 2>/dev/null)"\n'
        + 'true\n'

    Process {
        running: true
        command: ["sh", "-c", root.systemScript]

        stdout: StdioCollector {
            onStreamFinished: {
                const facts = ({});
                for (const line of this.text.split("\n")) {
                    const eq = line.indexOf("=");
                    if (eq > 0) facts[line.slice(0, eq)] = line.slice(eq + 1).trim();
                }

                root.hostName = facts.host ?? "";
                root.osName = facts.os ?? "";
                root.kernel = facts.kernel ?? "";
                root.cpuThreads = parseInt(facts.threads) || 0;
                root.cpuModel = root.tidyCpu(facts.cpu ?? "");
                root.model = root.pickModel(facts);

                // "plasmashell 6.6.6" -> "Plasma 6.6.6". Any other desktop goes
                // by the name it gives itself.
                const session = Quickshell.env("XDG_SESSION_TYPE") ?? "";
                const plasma = (facts.plasma ?? "").replace(/^plasmashell\s*/, "");
                const name = plasma !== "" ? "Plasma " + plasma : (Quickshell.env("XDG_CURRENT_DESKTOP") ?? "");
                root.desktop = name + (name && session ? " (" + session.charAt(0).toUpperCase() + session.slice(1) + ")" : "");
            }
        }
    }

    // The newest kernel there is for this one's flavour (generic, lowlatency,
    // amd64...), in the same form as `kernel`, and what it takes to be running
    // it: "" when this is it, "restart" when it's installed already, and
    // "update" when the package manager has it but it isn't. kernelLatest is
    // "" where that can't be told -- no dpkg and apt, or no package keeping
    // this flavour up to date.
    property string kernelLatest: ""
    property string kernelAction: ""

    // The kernels of this flavour that are installed, and the one each
    // package that tracks the flavour (linux-image-generic, say, or
    // linux-image-generic-hwe-26.04) would bring in -- as far as apt's
    // lists say, which the system refreshes daily on its own.
    readonly property string kernelScript:
        "k=$(uname -r); flavour=${k#*-*-}\n"
        + "echo \"running $k\"\n"
        + "dpkg-query -W -f='${db:Status-Abbrev} ${Package}\\n' 'linux-image-*' 2>/dev/null | awk '$1 == \"ii\" {print $2}' |\n"
        + "while read -r p; do\n"
        + "  case $p in\n"
        + "    linux-image-[0-9]*-\"$flavour\") echo \"have ${p#linux-image-}\" ;;\n"
        + "    linux-image-\"$flavour\"|linux-image-\"$flavour\"-*)\n"
        + "      apt-cache depends \"$p\" 2>/dev/null | grep -o \"linux-image-[0-9][^ >]*-$flavour\" | sed 's/^linux-image-/offer /' ;;\n"
        + "  esac\n"
        + "done\n"

    Process {
        id: kernelCheck
        command: ["sh", "-c", root.kernelScript]

        stdout: StdioCollector {
            onStreamFinished: {
                let running = "", installed = "", offered = "";
                const newer = (version, than) => than === "" || root.compareVersions(version, than) > 0;
                for (const line of this.text.split("\n")) {
                    const f = line.split(" ");
                    if (f.length < 2) continue;
                    if (f[0] === "running") running = f[1];
                    else if (f[0] === "have" && newer(f[1], installed)) installed = f[1];
                    else if (f[0] === "offer" && newer(f[1], offered)) offered = f[1];
                }
                if (running === "") return;

                let newest = running;
                if (installed !== "" && newer(installed, newest)) newest = installed;
                if (offered !== "" && newer(offered, newest)) newest = offered;
                const behind = root.compareVersions(newest, running) > 0;
                root.kernelLatest = offered !== "" || behind ? newest : "";
                root.kernelAction = !behind ? ""
                    : installed !== "" && root.compareVersions(installed, newest) >= 0 ? "restart"
                    : "update";
            }
        }
    }

    // Kernel versions, "7.0.0-48-generic", compared number by number: below
    // zero when a is older, above when it's newer.
    function compareVersions(a, b) {
        const x = a.match(/\d+/g) ?? [];
        const y = b.match(/\d+/g) ?? [];
        for (let i = 0; i < Math.max(x.length, y.length); i++) {
            const difference = (parseInt(x[i]) || 0) - (parseInt(y[i]) || 0);
            if (difference !== 0) return difference;
        }
        return 0;
    }

    // "13th Gen Intel(R) Core(TM) i7-1370P" -> "Core i7-1370P", and
    // "AMD Ryzen 7 7840U w/ Radeon 780M Graphics" -> "Ryzen 7 7840U": the
    // vendor, trademarks, generation and clock speed, which the model number
    // already implies, would otherwise crowd it out.
    function tidyCpu(name) {
        return name.replace(/\((R|TM)\)/gi, "")
            .replace(/\s+(w\/|with)\s.*$/i, "")
            .replace(/@.*$/, "")
            .replace(/\b(\d+(st|nd|rd|th) Gen|Intel|AMD|CPU|Processor|\d+-Core)\b/gi, "")
            .replace(/\s+/g, " ")
            .trim();
    }

    // Lenovo puts the model's name in product_version and a part number in
    // product_name; everyone else does it the other way round. Firmware that
    // never got filled in says so in a handful of stock ways.
    function pickModel(facts) {
        const junk = /^(|none|default string|system product name|to be filled.*|not applicable|o\.e\.m\.?)$/i;
        const lenovo = /^lenovo$/i.test(facts.sys_vendor ?? "");
        for (const value of lenovo ? [facts.product_version, facts.product_name]
                                   : [facts.product_name, facts.product_version]) {
            if (value && !junk.test(value)) return value;
        }
        return "";
    }

    FileView {
        id: uptimeFile
        path: "/proc/uptime"
        onLoaded: root.uptime = parseFloat(this.text()) || -1
    }

    // ---- network ----------------------------------------------------------

    // The interface being watched: statsNetInterface, or else the first
    // wireless one. Empty when there's none, which hides the row.
    property string netInterface: ""
    // Bytes per second each way; -1 until two readings exist to compare.
    property real netDown: -1
    property real netUp: -1
    // Recent rates, oldest first, at most statsHistory of each.
    property var netDownHistory: []
    property var netUpHistory: []

    // Byte counters and the time they were read, at the last reading.
    property var lastNet: null

    function readNet(text) {
        // Each interface line is "name: <8 receive fields> <8 transmit fields>",
        // with bytes first in each group. Wireless interfaces are the ones
        // systemd names wl-something (wlp0s20f3, wlan0), which saves asking
        // sysfs about every bridge and veth Docker leaves lying around.
        let found = null;
        for (const line of text.split("\n")) {
            const colon = line.indexOf(":");
            if (colon < 0) continue;

            const name = line.slice(0, colon).trim();
            if (Config.statsNetInterface ? name !== Config.statsNetInterface : !name.startsWith("wl"))
                continue;

            const f = line.slice(colon + 1).trim().split(/\s+/).map(Number);
            found = { name: name, rx: f[0], tx: f[8], time: Date.now() };
            break;
        }

        root.netInterface = found ? found.name : "";

        const last = root.lastNet;
        if (found && last && last.name === found.name && found.time > last.time) {
            const seconds = (found.time - last.time) / 1000;
            root.netDown = Math.max(0, (found.rx - last.rx) / seconds);
            root.netUp = Math.max(0, (found.tx - last.tx) / seconds);
            root.netDownHistory = root.remember(root.netDownHistory, root.netDown);
            root.netUpHistory = root.remember(root.netUpHistory, root.netUp);
        }
        root.lastNet = found;
    }

    FileView {
        id: netdev
        path: "/proc/net/dev"
        onLoaded: root.readNet(this.text())
    }

    // The Wi-Fi network's name, and its signal as 0..100 (-1 when unknown).
    property string wifiName: ""
    property real wifiSignal: -1

    function readWireless(text) {
        // "wlp0s20f3: 0000   70.  -21.  -256 ..." -- status, then link quality,
        // which most drivers (iwlwifi among them) report out of 70.
        for (const line of text.split("\n")) {
            const colon = line.indexOf(":");
            if (colon < 0 || line.slice(0, colon).trim() !== root.netInterface) continue;

            const quality = parseFloat(line.slice(colon + 1).trim().split(/\s+/)[1]);
            root.wifiSignal = isNaN(quality) ? -1 : Math.min(100, Math.round(quality / 70 * 100));
            return;
        }
        root.wifiSignal = -1;
    }

    FileView {
        id: wireless
        path: "/proc/net/wireless"
        printErrors: false
        onLoaded: root.readWireless(this.text())
    }

    // The kernel doesn't know network names, so ask NetworkManager -- from the
    // results it already has, rather than making it scan.
    // The command stays fixed, and the interface is picked out of the answer:
    // naming it in the command would race the very change that starts it.
    Process {
        id: wifi
        command: ["nmcli", "-t", "-f", "active,device,ssid", "dev", "wifi", "list", "--rescan", "no"]

        stdout: StdioCollector {
            onStreamFinished: {
                const prefix = "yes:" + root.netInterface + ":";
                const line = this.text.split("\n").find(l => l.startsWith(prefix));
                // Terse output escapes any colons in the name itself.
                root.wifiName = line ? line.slice(prefix.length).replace(/\\:/g, ":") : "";
            }
        }
    }

    // ---- disk activity ----------------------------------------------------

    // Bytes per second read from and written to disk; -1 until two readings
    // exist to compare.
    property real diskRead: -1
    property real diskWrite: -1
    property var diskReadHistory: []
    property var diskWriteHistory: []

    property var lastDiskIo: null

    function readDiskIo(text) {
        // Whole disks only: partitions would count everything a second time,
        // and loop, zram and device-mapper devices a third. Sectors here are
        // always 512 bytes, whatever the drive's own sector size.
        let read = 0;
        let written = 0;
        for (const line of text.split("\n")) {
            const f = line.trim().split(/\s+/);
            if (f.length < 10 || !/^(nvme\d+n\d+|sd[a-z]+|vd[a-z]+|xvd[a-z]+|mmcblk\d+)$/.test(f[2]))
                continue;
            read += Number(f[5]) * 512;
            written += Number(f[9]) * 512;
        }

        const now = Date.now();
        const last = root.lastDiskIo;
        if (last && now > last.time) {
            const seconds = (now - last.time) / 1000;
            root.diskRead = Math.max(0, (read - last.read) / seconds);
            root.diskWrite = Math.max(0, (written - last.written) / seconds);
            root.diskReadHistory = root.remember(root.diskReadHistory, root.diskRead);
            root.diskWriteHistory = root.remember(root.diskWriteHistory, root.diskWrite);
        }
        root.lastDiskIo = { read: read, written: written, time: now };
    }

    FileView {
        id: diskstats
        path: "/proc/diskstats"
        onLoaded: root.readDiskIo(this.text())
    }

    // ---- temperatures and fans --------------------------------------------

    // Degrees Celsius, -1 when there's no such sensor; and one speed in rpm
    // per fan.
    property real cpuTemp: -1
    property real ssdTemp: -1
    property var fans: []

    // hwmon devices are numbered in whatever order the drivers loaded, so
    // they're found by name each time. The CPU's first sensor is the whole
    // package on Intel (coretemp) and Tctl on AMD (k10temp); an NVMe drive's is
    // its composite. Fans come from whichever driver has them, except the
    // generic ACPI one, which mostly reports 0 alongside the real readings.
    readonly property string sensorScript:
        'for h in /sys/class/hwmon/hwmon*; do\n'
        + '  read -r n < "$h/name" || continue\n'
        + '  case "$n" in\n'
        + '    coretemp|k10temp|zenpower) read -r t < "$h/temp1_input" && echo "cpu $t" ;;\n'
        + '    nvme) read -r t < "$h/temp1_input" && echo "ssd $t" ;;\n'
        + '    acpi_fan) ;;\n'
        + '    *) for f in "$h"/fan*_input; do [ -e "$f" ] && read -r v < "$f" && echo "fan $v"; done ;;\n'
        + '  esac\n'
        + 'done 2>/dev/null\n'

    Process {
        id: sensors
        command: ["sh", "-c", root.sensorScript]

        stdout: StdioCollector {
            onStreamFinished: {
                let cpu = -1;
                let ssd = -1;
                const fans = [];
                for (const line of this.text.split("\n")) {
                    const parts = line.split(" ");
                    const n = Number(parts[1]);
                    if (parts.length !== 2 || isNaN(n)) continue;
                    if (parts[0] === "cpu" && cpu < 0) cpu = n / 1000;
                    else if (parts[0] === "ssd" && ssd < 0) ssd = n / 1000;
                    else if (parts[0] === "fan") fans.push(n);
                }
                root.cpuTemp = cpu;
                root.ssdTemp = ssd;
                root.fans = fans;
            }
        }
    }

    // ---- battery ----------------------------------------------------------

    // The machine's own battery: charge as 0..1 (-1 with no battery), what
    // the kernel says it's doing, whether it's plugged in, power flowing in
    // or out in watts, energy now, when full and when new in watt-hours, and
    // charge cycles (-1 when not reported). Several batteries -- some
    // ThinkPads have two -- are added together.
    property real batteryCharge: -1
    property string batteryStatus: ""
    property bool onMains: false
    property real batteryPower: 0
    property real batteryEnergy: 0
    property real batteryFull: 0
    property real batteryDesign: 0
    property int batteryCycles: -1

    // Wireless mice, keyboards and the like that report a battery of their
    // own: [{ kind, name, state }].
    property var peripherals: []

    // The power profile -- "power-saver", "balanced", "performance", or ""
    // when nothing manages one. Read with the batteries, since it's the same
    // kind of setting and changes about as often.
    property string powerProfile: ""

    // power_supply describes every source the kernel knows: mains adapters,
    // the system's batteries, and battery-powered devices, which mark
    // themselves with scope "Device". Several of the files are optional, so
    // each is printed only if it's there.
    readonly property string powerScript:
        'for d in /sys/class/power_supply/*; do\n'
        + '  read -r type < "$d/type" || continue\n'
        + '  scope=; read -r scope < "$d/scope"\n'
        + '  n=${d##*/}\n'
        + '  case "$type" in\n'
        + '    Mains) read -r v < "$d/online" && echo "ac $v" ;;\n'
        + '    Battery)\n'
        + '      if [ "$scope" = Device ]; then\n'
        + '        cap=; lvl=; name=\n'
        + '        read -r cap < "$d/capacity"; read -r lvl < "$d/capacity_level"; read -r name < "$d/model_name"\n'
        + '        echo "device $cap|$lvl|$name"\n'
        + '      else\n'
        + '        for f in capacity status power_now current_now voltage_now energy_now energy_full \\\n'
        + '                 energy_full_design charge_now charge_full charge_full_design cycle_count; do\n'
        + '          [ -r "$d/$f" ] && read -r v < "$d/$f" && echo "bat $n $f $v"\n'
        + '        done\n'
        + '      fi ;;\n'
        + '  esac\n'
        + 'done 2>/dev/null\n'
        // The profile as power-profiles-daemon has it -- what Plasma's own
        // menu sets -- under its current D-Bus name or its older one, else the
        // kernel's ACPI platform profile, which it drives on most laptops.
        + 'p=$(busctl --system get-property org.freedesktop.UPower.PowerProfiles \\\n'
        + '      /org/freedesktop/UPower/PowerProfiles org.freedesktop.UPower.PowerProfiles ActiveProfile 2>/dev/null \\\n'
        + '   || busctl --system get-property net.hadess.PowerProfiles \\\n'
        + '      /net/hadess/PowerProfiles net.hadess.PowerProfiles ActiveProfile 2>/dev/null)\n'
        + 'if [ -n "$p" ]; then echo "profile $p"\n'
        + 'else read -r v < /sys/firmware/acpi/platform_profile 2>/dev/null && echo "profile s \\"$v\\""; fi\n'

    Process {
        id: power
        command: ["sh", "-c", root.powerScript]

        stdout: StdioCollector {
            onStreamFinished: root.readPower(this.text)
        }
    }

    function readPower(text) {
        const batteries = ({});
        const peripherals = [];
        let mains = false;
        let profile = "";

        for (const line of text.split("\n")) {
            const parts = line.split(" ");
            if (parts[0] === "profile") {
                // busctl's form: s "balanced"
                profile = parts.slice(2).join(" ").replace(/"/g, "");
            } else if (parts[0] === "ac") {
                mains = mains || parts[1] === "1";
            } else if (parts[0] === "bat" && parts.length >= 4) {
                if (!batteries[parts[1]]) batteries[parts[1]] = ({});
                batteries[parts[1]][parts[2]] = parts.slice(3).join(" ");
            } else if (parts[0] === "device") {
                const [capacity, level, name] = parts.slice(1).join(" ").split("|");
                if (!name) continue;
                peripherals.push({
                    kind: /mouse/i.test(name) ? "Mouse" : /keyboard/i.test(name) ? "Keyboard"
                        : /head(set|phone)/i.test(name) ? "Headset" : "Device",
                    // "M720 Triathlon Multi-Device Mouse" -> "M720 Triathlon":
                    // the label already says what kind of thing it is.
                    name: name.replace(/\b(Multi-Device|Wireless|Bluetooth|Mouse|Keyboard)\b/gi, "")
                              .replace(/\s+/g, " ").trim() || name,
                    // Some only report a coarse level (Full, Low...), not a number.
                    state: capacity !== "" ? capacity + "%" : level
                });
            }
        }

        let energy = 0, full = 0, design = 0, watts = 0, cycles = -1, status = "", first = null;
        for (const name of Object.keys(batteries).sort()) {
            const b = batteries[name];
            first = first ?? b;
            const volts = Number(b.voltage_now ?? 0) / 1e6;

            // Watt-hours from energy_* (µWh) where the battery reports them, or
            // charge_* (µAh) times the voltage where it reports charge instead.
            const wh = key => b["energy_" + key] !== undefined
                ? Number(b["energy_" + key]) / 1e6
                : Number(b["charge_" + key] ?? 0) / 1e6 * volts;

            energy += wh("now");
            full += wh("full");
            design += wh("full_design");
            watts += b.power_now !== undefined ? Number(b.power_now) / 1e6
                                               : Number(b.current_now ?? 0) / 1e6 * volts;
            if (b.cycle_count !== undefined) cycles = Math.max(cycles, Number(b.cycle_count));
            status = status || (b.status ?? "");
        }

        root.onMains = mains;
        root.batteryCharge = !first ? -1
            : full > 0 ? Math.min(1, energy / full)
            : Number(first.capacity ?? -100) / 100;
        root.batteryStatus = status;
        root.batteryPower = Math.abs(watts);
        root.batteryEnergy = energy;
        root.batteryFull = full;
        root.batteryDesign = design;
        root.batteryCycles = cycles;
        root.peripherals = peripherals;
        root.powerProfile = profile;
    }

    // ---- SSD health -------------------------------------------------------

    // How much of the drive's rated endurance is left (0..1, -1 when
    // unknown), and everything ever written to it, in bytes. Both come from
    // the drive's own SMART log, which UDisks hands out without root --
    // smartctl would need it. NVMe drives only; others leave these at -1.
    property real ssdLife: -1
    property real ssdWritten: -1

    readonly property string smartScript:
        'for d in $(busctl --system --list tree org.freedesktop.UDisks2 2>/dev/null | grep /drives/); do\n'
        + '  busctl --system --json=short call org.freedesktop.UDisks2 "$d" \\\n'
        + '    org.freedesktop.UDisks2.NVMe.Controller SmartGetAttributes "a{sv}" 0 2>/dev/null && exit\n'
        + 'done\n'

    Process {
        id: smart
        command: ["sh", "-c", root.smartScript]

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const attributes = JSON.parse(this.text).data[0];
                    // The drive's own estimate of endurance used. It can run
                    // past 100, which just means past rated, not broken.
                    root.ssdLife = Math.max(0, 100 - attributes.percent_used.data) / 100;
                    root.ssdWritten = attributes.total_data_written.data;
                } catch (e) {
                    root.ssdLife = -1;
                    root.ssdWritten = -1;
                }
            }
        }
    }

    // ---- listening ports --------------------------------------------------

    // Every port something is listening on, grouped by where it can be
    // reached from: [{ key, iface, address, rows }], where key is "all" for
    // every interface at once, "lo" for this machine only, or an interface's
    // name; and each row is { name, project, owned, tcp: [ports],
    // udp: [ports], inside } for one program. owned is whether it's one of
    // your own processes, which ss names directly; anything run by root or
    // another user goes by the systemd service it runs under, a Docker
    // container by its own name, and name is "" where neither says. project
    // is the folder a language runtime (node, python...) was started in, so
    // two dev servers stay two lines rather than one "node". inside maps a
    // container's published port, "tcp/5434", to its port in the container.
    property var portGroups: []

    // The ports the kernel hands out to a socket that asks for any port at
    // all, as [first, last].
    property var randomPorts: [32768, 60999]

    // Programs that run someone else's code, where the program's own name
    // says little and the folder it was started in says a lot.
    readonly property var runtimes: [
        "node", "deno", "bun", "python", "python3", "ruby", "php", "java", "dotnet", "beam.smp"
    ]

    // The interfaces' addresses, to tell which one a socket is bound to; the
    // listening sockets themselves, with the process where it's ours and the
    // cgroup it was opened in either way, which ss shows without root; the
    // folder each process we own was started in; the kernel's random port
    // range; and, where Docker has sockets open, which container publishes
    // which port.
    readonly property string portsScript:
        "ip -o addr show 2>/dev/null | awk '{print \"addr\", $2, $4}'\n"
        + "sockets=$(ss -H -tulnpe 2>/dev/null)\n"
        + "printf '%s\\n' \"$sockets\" | awk '{rest = \"\"; for (i = 7; i <= NF; i++) rest = rest \" \" $i; print \"sock\", $1, $5 rest}'\n"
        + "for pid in $(printf '%s\\n' \"$sockets\" | grep -o 'pid=[0-9]*' | cut -d= -f2 | sort -u); do\n"
        + "  echo \"cwd $pid $(readlink /proc/$pid/cwd 2>/dev/null)\"\n"
        + "done\n"
        // Not dash's read: it reads a byte at a time, and this file ends
        // after the first.
        + "awk '{print \"range\", $1, $2}' /proc/sys/net/ipv4/ip_local_port_range 2>/dev/null\n"
        + "case $sockets in *docker*)\n"
        + "  timeout 2 docker ps --no-trunc --format 'ctr {{.ID}} {{.Names}} {{.Ports}}' 2>/dev/null ;;\n"
        + "esac\n"

    Process {
        id: ports
        command: ["sh", "-c", root.portsScript]

        stdout: StdioCollector {
            onStreamFinished: root.readPorts(this.text)
        }
    }

    function readPorts(text) {
        const owners = ({});                      // address -> interface
        const ipv4 = ({});                        // interface -> its IPv4 address
        const folders = ({});                     // pid -> working directory
        const containers = ({});                  // container ID -> its name
        const published = ({});                   // "tcp/5434" -> { name, inside }
        const groups = ({});

        for (const line of text.split("\n")) {
            const f = line.split(" ");
            if (f[0] === "cwd" && f.length >= 3) {
                folders[f[1]] = f.slice(2).join(" ");
            } else if (f[0] === "addr" && f.length >= 3) {
                const address = f[2].split("/")[0];
                owners[address] = f[1];
                if (address.indexOf(":") < 0 && !ipv4[f[1]]) ipv4[f[1]] = address;
            } else if (f[0] === "range" && f.length >= 3) {
                const range = [parseInt(f[1]), parseInt(f[2])];
                if (!range.some(isNaN)) root.randomPorts = range;
            } else if (f[0] === "ctr" && f.length >= 3) {
                containers[f[1]] = f[2];
                // "127.0.0.1:5434->5432/tcp, [::]:8000-8001->8000-8001/tcp"
                const mapping = /:(\d+)(?:-(\d+))?->(\d+)(?:-\d+)?\/(\w+)/g;
                const ports = f.slice(3).join(" ");
                let m;
                while ((m = mapping.exec(ports)) !== null) {
                    const first = parseInt(m[1]);
                    const last = m[2] ? parseInt(m[2]) : first;
                    for (let port = first; port <= last; port++)
                        published[m[4] + "/" + port] = { name: f[2], inside: parseInt(m[3]) + port - first };
                }
            }
        }

        // Whose a socket is when ss can't name the process, from the systemd
        // unit it was opened in: tailscaled from snap.tailscale.tailscaled.service,
        // cups from cups.service, and a container -- or the docker-proxy
        // standing in for its published port -- by the container's name.
        function serviceOf(cgroup, proto, port) {
            const container = cgroup.match(/docker[-\/]([0-9a-f]{64})/);
            if (container) return containers[container[1]] ?? "container";
            const unit = cgroup.slice(cgroup.lastIndexOf("/") + 1);
            if (unit === "init.scope") return "systemd";
            if (!unit.endsWith(".service")) return "";
            if (unit === "docker.service") return published[proto + "/" + port]?.name ?? "docker";
            // Without an instance's "@..."; a snap's units are snap.<snap>.<app>.
            const name = unit.slice(0, -".service".length).split("@")[0];
            return name.startsWith("snap.") ? name.slice(name.lastIndexOf(".") + 1) : name;
        }

        // A runtime's project is the last part of its folder -- unless it was
        // started from home or the root, which says nothing about a project.
        const home = Quickshell.env("HOME") ?? "";
        function projectOf(name, pid) {
            const folder = folders[pid] ?? "";
            if (root.runtimes.indexOf(name) < 0 || folder === "" || folder === "/" || folder === home)
                return "";
            return folder.slice(folder.lastIndexOf("/") + 1);
        }

        for (const line of text.split("\n")) {
            const f = line.split(" ");
            if (f[0] !== "sock" || f.length < 3) continue;

            const proto = f[1];
            const local = f[2];
            const colon = local.lastIndexOf(":");
            const port = parseInt(local.slice(colon + 1));
            if (colon < 0 || isNaN(port)) continue;

            // "0.0.0.0", "*", "[::1]", "127.0.0.53%lo", "[fe80::...]%wlp0s20f3"
            let host = local.slice(0, colon);
            let scope = "";
            const percent = host.indexOf("%");
            if (percent >= 0) {
                scope = host.slice(percent + 1);
                host = host.slice(0, percent);
            }
            host = host.replace(/^\[|\]$/g, "");

            const key = host === "0.0.0.0" || host === "*" || host === "::" ? "all"
                : scope === "lo" || host.startsWith("127.") || host === "::1" ? "lo"
                : scope || owners[host] || host;

            const iface = key === "all" || key === "lo" ? "" : key;
            const group = groups[key] ?? (groups[key] = {
                key: key,
                iface: iface,
                // The heading shows the interface's IPv4 address where it has one.
                address: ipv4[iface] ?? "",
                rows: ({})
            });

            // ss gives the process's kernel name, so Node's "MainThread"
            // gets the same renaming as in the process lists.
            const rest = f.slice(3).join(" ");
            const owner = rest.match(/users:\(\("([^"]+)",pid=(\d+)/);
            const cgroup = rest.match(/cgroup:(\S+)/)?.[1] ?? "";
            const name = owner ? (root.renamed[owner[1]] ?? owner[1]) : serviceOf(cgroup, proto, port);
            const project = owner ? projectOf(name, owner[2]) : "";
            const rowKey = [owner !== null, name, project].join("|");
            const row = group.rows[rowKey] ?? (group.rows[rowKey] = {
                name: name, project: project, owned: owner !== null, tcp: [], udp: [], inside: ({})
            });
            const list = proto === "tcp" ? row.tcp : row.udp;
            // IPv4 and IPv6 sockets on one port are one port as far as anyone
            // reading this is concerned.
            if (list.indexOf(port) < 0) list.push(port);

            const target = owner ? undefined : published[proto + "/" + port];
            if (target && target.name === name) row.inside[proto + "/" + port] = target.inside;
        }

        // Open to the network first, then real interfaces, VPNs, containers,
        // and what only this machine can reach last.
        const rank = g => g.key === "all" ? 0
            : g.key === "lo" ? 5
            : /^(wl|en|eth)/.test(g.key) ? 1
            : /^(tailscale|wg|tun)/.test(g.key) ? 2
            : /^(docker|br-|veth|virbr|vmnet)/.test(g.key) ? 4
            : 3;

        root.portGroups = Object.values(groups)
            .map(g => {
                const rows = Object.values(g.rows);
                for (const row of rows) {
                    row.tcp.sort((a, b) => a - b);
                    row.udp.sort((a, b) => a - b);
                }
                // Your own programs by name, then services and containers,
                // then whatever nothing could put a name to.
                const order = row => row.owned ? 0 : row.name !== "" ? 1 : 2;
                const label = row => row.project || row.name;
                rows.sort((a, b) => order(a) - order(b) || label(a).localeCompare(label(b)));
                return { key: g.key, iface: g.iface, address: g.address, rows: rows };
            })
            .sort((a, b) => rank(a) - rank(b) || a.key.localeCompare(b.key));
    }

    // ---- disk usage -------------------------------------------------------

    Process {
        id: disk
        command: ["df", "-B1", "--output=used,avail", Config.statsDisk]

        stdout: StdioCollector {
            onStreamFinished: {
                const lines = this.text.trim().split("\n");
                const f = lines[lines.length - 1].trim().split(/\s+/).map(Number);
                if (f.length !== 2 || f.some(isNaN)) return;
                root.diskUsed = f[0];
                root.diskTotal = f[0] + f[1];
            }
        }
    }

    // ---- processes --------------------------------------------------------

    // statm counts in pages; this turns them into bytes.
    property int pageSize: 4096

    Process {
        running: true
        command: ["getconf", "PAGESIZE"]
        stdout: StdioCollector {
            onStreamFinished: {
                const n = parseInt(this.text);
                if (n > 0) root.pageSize = n;
            }
        }
    }

    // One pass over /proc: the aggregate CPU line first, then for every process
    // its statm (memory, in pages) followed by its stat (name and CPU ticks).
    // Shell builtins only, so a few hundred processes cost no forks. Anything
    // that exits mid-scan just fails its read and drops out.
    readonly property string scanScript:
        'read -r cpu < /proc/stat && printf "%s\\n" "$cpu"\n'
        + 'for d in /proc/[0-9]*; do\n'
        + '  read -r m < "$d/statm" && read -r s < "$d/stat" && printf "%s %s\\n" "$m" "$s"\n'
        + 'done 2>/dev/null\n'

    Process {
        id: procs
        command: ["sh", "-c", root.scanScript]

        stdout: StdioCollector {
            onStreamFinished: root.readProcesses(this.text)
        }
    }

    // A follow-up scan can land just before a regular one. Too short a gap makes
    // for jumpy percentages, so the later of the two is skipped.
    property real lastScan: 0

    function scan() {
        const now = Date.now();
        if (procs.running || now - root.lastScan < 900) return;
        root.lastScan = now;
        procs.running = true;
    }

    // CPU ticks per process at the last scan, keyed by pid and start time so a
    // recycled pid isn't mistaken for the process that had it before. Total is
    // the aggregate jiffies across all cores at the same moment.
    property var lastTicks: ({})
    property real lastTotal: 0

    // Process names that say nothing about the program, and what to call it
    // instead. The kernel's name for a process is its main thread's, and
    // Node names its main thread "MainThread" -- so every dev server, build
    // and test run would otherwise be listed under that.
    readonly property var renamed: ({ "MainThread": "node" })

    function readProcesses(text) {
        const lines = text.split("\n");

        const cpu = lines[0].trim().split(/\s+/).slice(1, 9).map(Number);
        const total = cpu.reduce((a, b) => a + b, 0);
        // Dividing by the whole machine's ticks rather than one core's keeps
        // these on the same 0..1 scale as the overall CPU reading.
        const elapsed = total - root.lastTotal;
        const compare = root.lastTotal > 0 && elapsed > 0;

        const ticks = ({});
        const groups = ({});

        for (let i = 1; i < lines.length; i++) {
            const line = lines[i];

            // The name sits in parentheses and may itself hold spaces or
            // parentheses, so it runs from the first "(" to the last ")".
            const open = line.indexOf("(");
            const close = line.lastIndexOf(")");
            if (open < 0 || close < open) continue;

            const head = line.slice(0, open).trim().split(" ");   // 7 statm fields, then pid
            const tail = line.slice(close + 2).split(" ");        // stat fields from 3 (state) on
            if (head.length < 8 || tail.length < 20) continue;

            const comm = line.slice(open + 1, close);
            const name = root.renamed[comm] ?? comm;
            const id = head[7] + ":" + tail[19];                  // pid:starttime
            const spent = Number(tail[11]) + Number(tail[12]);    // utime + stime
            ticks[id] = spent;

            // Anything not seen last time has started since, so all of its
            // time is new.
            const before = root.lastTicks[id];
            const used = before === undefined ? spent : Math.max(0, spent - before);

            // Resident minus shared: what the process holds by itself, which is
            // how System Monitor counts memory. Plain RSS counts every shared
            // library once per process, which badly inflates grouped totals.
            const memory = Math.max(0, Number(head[1]) - Number(head[2])) * root.pageSize;

            const key = Config.statsGroupProcesses ? name : id;
            const group = groups[key] ?? (groups[key] = { name: name, cpu: 0, memory: 0 });
            group.cpu += used;
            group.memory += memory;
        }

        root.lastTicks = ticks;
        root.lastTotal = total;

        const all = Object.values(groups);
        const n = Config.statsTopCount;

        root.topMemory = all.slice().sort((a, b) => b.memory - a.memory).slice(0, n)
            .map(g => ({ name: g.name, value: g.memory }));

        // The very first scan has nothing to compare against, so the CPU list
        // keeps whatever it last showed until the follow-up arrives.
        if (compare) {
            root.topCpu = all.sort((a, b) => b.cpu - a.cpu).slice(0, n)
                .map(g => ({ name: g.name, value: g.cpu / elapsed }));
        }
    }
}
