import Quickshell
import QtQuick
import QtQuick.Shapes

// What goes on the stats card: what the machine is and runs, CPU, memory,
// swap and disk as rings, Wi-Fi and disk traffic, temperatures, fans, SSD
// life and battery, and the processes using the most CPU and memory. The dock
// owns the card itself -- where it sits and how it comes and goes -- so this
// is only the contents, laid out to whatever width it's given.
Item {
    id: root

    implicitHeight: contentHeight + Config.statsPadding * 2

    // Line icons for the headings, as SVG path data on a 24-unit grid, stroked
    // rather than filled. Drawn here rather than looked up in the icon theme,
    // which may well not have them -- and would draw them in its own colours
    // rather than the panel's.
    readonly property var icons: ({
        // A chip: package, die, and two pins per side.
        cpu: "M7 5h10a2 2 0 0 1 2 2v10a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V7a2 2 0 0 1 2-2Z"
            + " M10 10h4v4h-4Z M9 2v3 M15 2v3 M9 19v3 M15 19v3 M2 9h3 M2 15h3 M19 9h3 M19 15h3",
        // A memory stick: board, chips, and contacts either side of the notch.
        memory: "M3 6h18a1 1 0 0 1 1 1v8a1 1 0 0 1-1 1H3a1 1 0 0 1-1-1V7a1 1 0 0 1 1-1Z"
            + " M7 9v4 M12 9v4 M17 9v4 M5 16v3 M9 16v3 M15 16v3 M19 16v3",
        // Two arrows trading places.
        swap: "M4 8h15 M15 4l4 4-4 4 M20 16H5 M9 12l-4 4 4 4",
        // A drive: sloped top, flat base, and an activity light.
        disk: "M3 14l2.6-7.8A2 2 0 0 1 7.5 5h9a2 2 0 0 1 1.9 1.2L21 14v4a2 2 0 0 1-2 2H5"
            + "a2 2 0 0 1-2-2Z M3 14h18 M7 17h2",
        // A pulse trace.
        activity: "M2 12h4l3-8 6 16 3-8h4",
        // Stacked layers.
        layers: "M12 3l9 5-9 5-9-5Z M3 12l9 5 9-5 M3 16l9 5 9-5",
        // A console window, for processes with no app icon of their own.
        process: "M4 5h16a1 1 0 0 1 1 1v12a1 1 0 0 1-1 1H4a1 1 0 0 1-1-1V6a1 1 0 0 1 1-1Z"
            + " M7 10l3 2-3 2 M12 15h4",
        // Arrows into and out of a tray.
        download: "M12 4v11 M7 10l5 5 5-5 M5 20h14",
        upload: "M12 15V4 M7 9l5-5 5 5 M5 20h14",
        // Three arcs over a dot.
        wifi: "M2 8.5a15 15 0 0 1 20 0 M5.5 12a10 10 0 0 1 13 0 M9 15.5a5 5 0 0 1 6 0 M12 19.5h.01",
        // A thermometer: stem, bulb, and the level inside.
        thermometer: "M14 14.76V4.5a2 2 0 0 0-4 0v10.26a4 4 0 1 0 4 0Z M12 8v7",
        // Four blades round a hub.
        fan: "M12 10C12 6 16 4 17 6C18 8 15 10 12 10Z M14 12C18 12 20 16 18 17C16 18 14 15 14 12Z"
            + " M12 14C12 18 8 20 7 18C6 16 9 14 12 14Z M10 12C6 12 4 8 6 7C8 6 10 9 10 12Z"
            + " M13.5 12a1.5 1.5 0 1 1-3 0a1.5 1.5 0 1 1 3 0",
        // A heart, for the drive's health.
        health: "M12 20s-8-4.6-8-10.5A4.5 4.5 0 0 1 12 7a4.5 4.5 0 0 1 8 2.5C20 15.4 12 20 12 20Z",
        // A laptop: screen and base.
        computer: "M5 5h14a1 1 0 0 1 1 1v10H4V6a1 1 0 0 1 1-1Z M2 19h20",
        // A dial with its needle.
        gauge: "M4.5 17a8 8 0 1 1 15 0 M12 16l3.5-4.5 M12 16h.01",
        // A battery and its terminal.
        battery: "M5 7h12a2 2 0 0 1 2 2v6a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V9a2 2 0 0 1 2-2Z M22 11v2",
        // A plug, for the ports column.
        plug: "M9 3v5 M15 3v5 M7 8h10v4a5 5 0 0 1-10 0Z M12 17v4",
        // A globe: open to every network.
        globe: "M12 3a9 9 0 1 0 0 18a9 9 0 1 0 0-18Z M3 12h18"
            + " M12 3c2.5 2.5 3.5 5.5 3.5 9s-1 6.5-3.5 9c-2.5-2.5-3.5-5.5-3.5-9s1-6.5 3.5-9Z",
        // A padlock: this machine only.
        lock: "M7 11V8a5 5 0 0 1 10 0v3 M5 11h14v9H5Z",
        // A shield, for VPNs.
        shield: "M12 3l8 3v6c0 4.5-3.5 7.5-8 9-4.5-1.5-8-4.5-8-9V6Z",
        // A box, for containers and virtual networks.
        box: "M12 3l8 4.5v9L12 21l-8-4.5v-9Z M4 7.5l8 4.5 8-4.5 M12 12v9",
        // Three linked nodes, for any other network.
        network: "M9 3h6v5H9Z M4 16h6v5H4Z M14 16h6v5h-6Z M12 8v4 M7 16v-2h10v2"
    })

    // The battery section's lines: what the battery is doing, the power
    // flowing while there is any, how much it holds against new, then each
    // wireless device with a battery of its own.
    readonly property var batteryRows: {
        const rows = [];
        if (SystemStats.batteryCharge >= 0) {
            rows.push({ key: "Status", value: root.batteryState() });
            if (SystemStats.batteryPower >= 0.1)
                rows.push({ key: "Power", value: SystemStats.batteryPower.toFixed(1) + " W" });
            if (SystemStats.batteryDesign > 0)
                rows.push({ key: "Health",
                            value: Math.round(SystemStats.batteryFull / SystemStats.batteryDesign * 100) + "%"
                                 + (SystemStats.batteryCycles >= 0 ? " · " + SystemStats.batteryCycles + " cycles" : "") });
        }
        for (const device of SystemStats.peripherals)
            rows.push({ key: device.kind, value: device.name + " · " + device.state });
        return rows;
    }

    // The kernel, with the newest there is beside it: "7.0.0-48 → 7.0.0-50
    // · update" in the warning colour when the package manager has one that
    // isn't installed, "· restart" when it's installed and waiting, and a
    // quiet "· latest" when this is it. With a version beside it, the
    // flavour both share, "-generic", is left off to keep to one line.
    readonly property var kernelFact: {
        const kernel = SystemStats.kernel;
        const latest = SystemStats.kernelLatest;
        const action = SystemStats.kernelAction;
        const bare = version => version.replace(/^(\d+\.\d+\.\d+-\d+)-.*$/, "$1");
        if (action !== "")
            return { key: "Kernel", value: bare(kernel), note: " → " + bare(latest) + " · " + action,
                     noteColor: Config.statsWarningColor };
        return { key: "Kernel", value: kernel, note: latest !== "" ? " · latest" : "",
                 noteColor: Config.statsTextMuted };
    }

    // What the machine runs and what it is, two to a row. Anything that
    // couldn't be found is left out rather than shown blank.
    readonly property var systemInfo: [
        { key: "OS", value: SystemStats.osName },
        root.kernelFact,
        { key: "Desktop", value: SystemStats.desktop },
        { key: "Uptime", value: root.duration(SystemStats.uptime) },
        { key: "Model", value: SystemStats.model },
        { key: "CPU", value: SystemStats.cpuModel
              + (SystemStats.cpuThreads > 0 ? " · " + SystemStats.cpuThreads + " threads" : "") },
        { key: "Profile", value: root.profileName(SystemStats.powerProfile) }
    ].filter(fact => fact.value !== "")

    // The sidebar's sensor readings, in order: CPU and SSD temperature, how
    // much of the SSD's life is left, then each fan. Readings the machine
    // can't give are simply left out.
    readonly property var sensorReadings: {
        const tiles = [];
        if (SystemStats.cpuTemp >= 0)
            tiles.push({ icon: root.icons.thermometer, label: "CPU", value: root.celsius(SystemStats.cpuTemp),
                         tint: root.heat(SystemStats.cpuTemp, 80, 95) });
        if (SystemStats.ssdTemp >= 0)
            tiles.push({ icon: root.icons.thermometer, label: "SSD", value: root.celsius(SystemStats.ssdTemp),
                         tint: root.heat(SystemStats.ssdTemp, 60, 70) });
        if (SystemStats.ssdLife >= 0)
            tiles.push({ icon: root.icons.health, label: "SSD life", value: root.percent(SystemStats.ssdLife),
                         tint: root.wear(SystemStats.ssdLife) });

        const fans = SystemStats.fans;
        for (let i = 0; i < fans.length; i++)
            tiles.push({ icon: root.icons.fan, label: fans.length > 1 ? "Fan " + (i + 1) : "Fan",
                         value: Number(fans[i]).toLocaleString(Qt.locale(), "f", 0) + " rpm",
                         tint: Config.statsIcon });
        return tiles;
    }

    // ---- formatting -------------------------------------------------------

    function ratio(used, total) { return total > 0 ? used / total : -1; }

    function percent(share) { return share < 0 ? "–" : Math.round(share * 100) + "%"; }

    // Per-process CPU is a share of the whole machine, so a busy single thread
    // on a many-core box is a few percent and needs the decimal.
    function cpuShare(share) {
        const p = share * 100;
        return (p < 10 ? p.toFixed(1) : Math.round(p)) + "%";
    }

    function bytes(n) {
        const units = ["B", "KiB", "MiB", "GiB", "TiB"];
        let i = 0;
        while (n >= 1024 && i < units.length - 1) { n /= 1024; i++; }
        return (n >= 100 || i === 0 ? Math.round(n) : n.toFixed(1)) + " " + units[i];
    }

    function rate(n) { return n < 0 ? "–" : root.bytes(n) + "/s"; }

    // "40.5 / 62.4 GiB" -- the unit only once when both sides share it, so it
    // fits under a ring.
    function usedOf(used, total) {
        if (total <= 0) return "";
        const a = root.bytes(used);
        const b = root.bytes(total);
        const unit = b.slice(b.indexOf(" "));
        return (a.endsWith(unit) ? a.slice(0, -unit.length) : a) + " / " + b;
    }

    // Rings turn amber, then red, as they approach full. The percentage in the
    // middle always says the same thing, so the colour is never the only cue.
    function severity(share) {
        return share >= Config.statsCritical ? Config.statsCriticalColor
             : share >= Config.statsWarning ? Config.statsWarningColor
             : Config.statsAccent;
    }

    function celsius(degrees) { return Math.round(degrees) + " °C"; }

    // What a group of ports is reachable from, in words.
    function reachName(group) {
        const key = group.key;
        return key === "all" ? "All interfaces"
             : key === "lo" ? "This machine only"
             : /^wl/.test(key) ? "Wi-Fi"
             : /^(en|eth)/.test(key) ? "Ethernet"
             : /^tailscale/.test(key) ? "Tailscale"
             : /^(wg|tun)/.test(key) ? "VPN"
             : key === "docker0" ? "Docker"
             : /^br-/.test(key) ? "Docker network"
             : /^veth/.test(key) ? "Container"
             : /^(virbr|vmnet)/.test(key) ? "Virtual network"
             : key;
    }

    function reachIcon(group) {
        const key = group.key;
        return key === "all" ? root.icons.globe
             : key === "lo" ? root.icons.lock
             : /^wl/.test(key) ? root.icons.wifi
             : /^(tailscale|wg|tun)/.test(key) ? root.icons.shield
             : /^(docker|br-|veth|virbr|vmnet)/.test(key) ? root.icons.box
             : root.icons.network;
    }

    // What the best-known ports are for. Kept to a short list on purpose: the
    // system's own service list names thousands of high ports, and the random
    // ones programs pick for themselves would pick up names they have nothing
    // to do with.
    readonly property var portNames: ({
        22: "SSH", 25: "SMTP", 53: "DNS", 67: "DHCP", 68: "DHCP", 80: "HTTP",
        123: "NTP", 137: "NetBIOS", 138: "NetBIOS", 139: "Samba", 443: "HTTPS",
        445: "Samba", 546: "DHCPv6", 547: "DHCPv6", 631: "printing", 902: "VMware",
        1716: "KDE Connect", 1900: "SSDP", 3306: "MySQL", 3389: "RDP",
        5173: "Vite", 5353: "mDNS", 5355: "LLMNR", 5432: "PostgreSQL", 5900: "VNC",
        6379: "Redis", 8384: "Syncthing", 9222: "remote debugging", 11434: "Ollama",
        22000: "Syncthing", 27017: "MongoDB", 41641: "Tailscale", 51820: "WireGuard"
    })

    // What a program's random UDP ports are for, where it's known, to name
    // the tag they fold into below.
    readonly property var randomPortUses: ({ kdeconnectd: "discovery" })

    // A program's ports, a protocol at a time, each port with the name of
    // what it's for where it's a known one -- a container's by its port in
    // the container: [{ proto, ports: [{ port, name, more }] }].
    //
    // A bound UDP socket counts as listening even when it's only there to
    // send from, so a program asking something of every network -- KDE
    // Connect looking for phones, a socket per interface -- can turn up with
    // a dozen of the random ports the kernel hands out. Past three, those
    // fold into one tag that says how many: "+14 discovery".
    function portItems(row) {
        const low = SystemStats.randomPorts[0];
        const high = SystemStats.randomPorts[1];
        function items(proto, ports) {
            const all = ports.map(port => ({
                port: port,
                name: root.portNames[port] ?? root.portNames[row.inside[proto + "/" + port]] ?? "",
                more: 0
            }));
            const random = all.filter(item => item.name === "" && item.port >= low && item.port <= high);
            if (proto !== "udp" || random.length < 4) return all;
            return all.filter(item => random.indexOf(item) < 0)
                .concat({ port: 0, name: root.randomPortUses[row.name] ?? "random", more: random.length });
        }
        return [{ proto: "tcp", ports: items("tcp", row.tcp) }, { proto: "udp", ports: items("udp", row.udp) }]
            .filter(group => group.ports.length > 0);
    }

    // "power-saver" -> "Power saver", and the kernel's own spellings
    // ("low-power", "balanced-performance") likewise into words.
    function profileName(profile) {
        if (profile === "low-power") return "Power saver";
        const words = profile.replace(/-/g, " ");
        return words.charAt(0).toUpperCase() + words.slice(1);
    }

    // "2 h 15 min left", "Charging · 40 min to full", and so on. The time is
    // the energy still to go over the power flowing now, so it's only shown
    // while there is some.
    function batteryState() {
        const power = SystemStats.batteryPower;
        const energy = SystemStats.batteryEnergy;
        const full = SystemStats.batteryFull;
        switch (SystemStats.batteryStatus) {
        case "Discharging":
            return power >= 0.1 ? root.hours(energy / power) + " left" : "On battery";
        case "Charging":
            return power >= 0.1 && full > energy
                ? "Charging · " + root.hours((full - energy) / power) + " to full" : "Charging";
        case "Full":
            return "Fully charged";
        default:
            // Plugged in but held -- at a charge limit, or simply topped up.
            return SystemStats.onMains ? "Plugged in, not charging" : "Not charging";
        }
    }

    function hours(h) {
        const minutes = Math.round(h * 60);
        return minutes >= 60 ? Math.floor(minutes / 60) + " h " + minutes % 60 + " min" : minutes + " min";
    }

    // The battery icon goes amber at a fifth left and red at a tenth -- but
    // only on battery; plugged in, a low charge is already being dealt with.
    function batteryTint() {
        const charge = SystemStats.batteryCharge;
        if (SystemStats.batteryStatus !== "Discharging" || charge < 0) return Config.statsIcon;
        return charge <= 0.1 ? Config.statsCriticalColor
             : charge <= 0.2 ? Config.statsWarningColor
             : Config.statsIcon;
    }

    // "7 days, 4 hours", "3 hours, 12 minutes", "12 minutes": the two largest
    // units, which is all anyone reads of an uptime.
    function duration(seconds) {
        if (seconds < 0) return "";
        const days = Math.floor(seconds / 86400);
        const hours = Math.floor(seconds % 86400 / 3600);
        const minutes = Math.floor(seconds % 3600 / 60);
        const count = (n, unit) => n + " " + unit + (n === 1 ? "" : "s");
        return days > 0 ? count(days, "day") + ", " + count(hours, "hour")
             : hours > 0 ? count(hours, "hour") + ", " + count(minutes, "minute")
             : count(minutes, "minute");
    }

    // A thermometer turns amber when its part runs warm and red as it nears
    // throttling: for a CPU around 80 and 95 °C, for an NVMe drive nearer 60
    // and 70. The reading beside it says the same, so colour isn't the only cue.
    function heat(degrees, warm, hot) {
        return degrees >= hot ? Config.statsCriticalColor
             : degrees >= warm ? Config.statsWarningColor
             : Config.statsIcon;
    }

    // The SSD's heart goes amber with a fifth of its rated life left and red
    // with a tenth -- time to think about a backup and a replacement.
    function wear(life) {
        return life <= 0.1 ? Config.statsCriticalColor
             : life <= 0.2 ? Config.statsWarningColor
             : Config.statsIcon;
    }

    // ---- layout -----------------------------------------------------------

    // Two columns: a sidebar with what the machine is and how its hardware is
    // faring, and the live readings beside it.
    readonly property real contentHeight: Math.max(side.implicitHeight, column.implicitHeight)

    Column {
        id: side

        x: Config.statsPadding
        y: Config.statsPadding
        width: Config.statsSideWidth
        spacing: 10

        // The machine itself: its name with today's date and a clock beside
        // it, then what it runs and what it is.
        Column {
            width: parent.width
            spacing: 8

            Item {
                width: parent.width
                height: Math.max(today.implicitHeight, clockFace.height)

                Column {
                    id: today

                    anchors.left: parent.left
                    anchors.right: clockFace.left
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Heading {
                        width: parent.width
                        icon: root.icons.computer
                        title: SystemStats.hostName
                    }

                    // The date and the time to the minute; the clock beside
                    // them keeps its own seconds.
                    SystemClock {
                        id: calendar
                        enabled: SystemStats.active
                        precision: SystemClock.Minutes
                    }

                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: calendar.date.toLocaleDateString(Qt.locale(), "dddd")
                        color: Config.statsTextSecondary
                        font.pixelSize: Config.statsFontSize
                    }

                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: calendar.date.toLocaleDateString(Qt.locale(), "d MMMM yyyy")
                        color: Config.statsTextMuted
                        font.pixelSize: Config.statsFontSize - 1
                    }

                    // In the locale's own short form: 22:05, or 10:05 PM.
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: calendar.date.toLocaleTimeString(Qt.locale(), Locale.ShortFormat)
                        color: Config.statsText
                        font.pixelSize: Config.statsFontSize + 4
                        font.weight: Font.DemiBold
                    }
                }

                AnalogClock {
                    id: clockFace
                    anchors.right: parent.right
                    width: 140
                    // Ticks only while some panel is on screen.
                    running: SystemStats.active
                }
            }

            Column {
                width: parent.width
                spacing: 5

                Repeater {
                    model: root.systemInfo

                    Fact {
                        required property var modelData

                        width: parent.width
                        keyWidth: factKey.advanceWidth + 12
                        key: modelData.key
                        value: modelData.value
                        note: modelData.note ?? ""
                        noteColor: modelData.noteColor ?? Config.statsTextMuted
                    }
                }
            }

            // The widest key, so every value starts at the same place.
            TextMetrics {
                id: factKey
                font.pixelSize: Config.statsFontSize - 1
                text: "Desktop"
            }
        }

        Divider {
            visible: sensorList.visible
            width: parent.width
            height: 1
        }

        // Temperatures, the SSD's health and the fans, one to a line. Left out
        // on a machine with no sensors the kernel knows about.
        Column {
            id: sensorList

            visible: root.sensorReadings.length > 0
            width: parent.width
            spacing: 8

            Heading {
                width: parent.width
                icon: root.icons.gauge
                title: "Sensors"
            }

            Column {
                width: parent.width
                spacing: 8

                Repeater {
                    model: root.sensorReadings

                    Sensor {
                        required property var modelData

                        width: parent.width
                        icon: modelData.icon
                        tint: modelData.tint
                        label: modelData.label
                        value: modelData.value
                    }
                }
            }
        }

        Divider {
            visible: batteryList.visible
            width: parent.width
            height: 1
        }

        // The battery, with the charge on the heading. Left out on a machine
        // with neither a battery nor a wireless device that reports one.
        Column {
            id: batteryList

            visible: root.batteryRows.length > 0
            width: parent.width
            spacing: 8

            Heading {
                width: parent.width
                icon: root.icons.battery
                tint: root.batteryTint()
                title: "Battery"
                note: SystemStats.batteryCharge < 0 ? "" : root.percent(SystemStats.batteryCharge)
            }

            Column {
                width: parent.width
                spacing: 5

                Repeater {
                    model: root.batteryRows

                    Fact {
                        required property var modelData

                        width: parent.width
                        keyWidth: factKey.advanceWidth + 12
                        key: modelData.key
                        value: modelData.value
                    }
                }
            }
        }
    }

    Divider {
        x: side.x + side.width + 12
        y: Config.statsPadding
        height: root.contentHeight
    }

    Column {
        id: column

        x: side.x + side.width + 25
        y: Config.statsPadding
        width: root.width - x - Config.statsPadding
            - (Config.statsPorts ? Config.statsPortsWidth + 25 : 0)
        spacing: 10

        // CPU, memory, swap and disk as rings with the percentage in the middle,
        // after System Monitor's overview. Swap drops out when there isn't any.
        Row {
            id: gauges

            readonly property int count: SystemStats.swapTotal > 0 ? 4 : 3
            // Each ring's share of the row, after the hairlines between them.
            readonly property real cell: (width - (count - 1)) / count

            width: parent.width

            Gauge {
                id: cpuGauge
                width: gauges.cell
                icon: root.icons.cpu
                label: "CPU"
                share: SystemStats.cpu
                fill: root.severity(share)
                value: SystemStats.cpu < 0 ? "–" : (SystemStats.cpu * 100).toFixed(1) + "%"
                history: SystemStats.cpuHistory
                colorFor: root.severity
            }

            Divider { height: cpuGauge.height }

            Gauge {
                width: gauges.cell
                icon: root.icons.memory
                label: "Memory"
                share: root.ratio(SystemStats.memUsed, SystemStats.memTotal)
                fill: root.severity(share)
                value: root.percent(share)
                detail: root.usedOf(SystemStats.memUsed, SystemStats.memTotal)
            }

            Divider { height: cpuGauge.height }

            Gauge {
                visible: gauges.count > 3
                width: gauges.cell
                icon: root.icons.swap
                label: "Swap"
                share: root.ratio(SystemStats.swapUsed, SystemStats.swapTotal)
                fill: root.severity(share)
                value: root.percent(share)
                detail: root.usedOf(SystemStats.swapUsed, SystemStats.swapTotal)
            }

            Divider {
                visible: gauges.count > 3
                height: cpuGauge.height
            }

            // Named after the mount's last component when it isn't the root
            // filesystem, so a long path doesn't overrun the ring.
            Gauge {
                width: gauges.cell
                icon: root.icons.disk
                label: Config.statsDisk === "/" ? "Disk"
                     : Config.statsDisk.slice(Config.statsDisk.lastIndexOf("/") + 1)
                share: root.ratio(SystemStats.diskUsed, SystemStats.diskTotal)
                fill: root.severity(share)
                value: root.percent(share)
                detail: root.usedOf(SystemStats.diskUsed, SystemStats.diskTotal)
            }
        }

        Divider {
            width: parent.width
            height: 1
        }

        // Wi-Fi: the network and its signal, then download and upload side by
        // side. Left out when there's no wireless interface to watch.
        Column {
            id: traffic

            visible: SystemStats.netInterface !== ""
            width: parent.width
            spacing: 10

            Heading {
                width: parent.width
                icon: root.icons.wifi
                title: SystemStats.wifiName || SystemStats.netInterface
                note: SystemStats.wifiSignal < 0 ? "" : "Signal " + SystemStats.wifiSignal + "%"
            }

            Row {
                readonly property real cell: (width - spacing * 2 - 1) / 2

                width: parent.width
                spacing: 12

                Rate {
                    id: downloadRate
                    width: parent.cell
                    icon: root.icons.download
                    label: "Download"
                    value: root.rate(SystemStats.netDown)
                    history: SystemStats.netDownHistory
                }

                Divider { height: downloadRate.height }

                Rate {
                    width: parent.cell
                    icon: root.icons.upload
                    label: "Upload"
                    value: root.rate(SystemStats.netUp)
                    history: SystemStats.netUpHistory
                }
            }
        }

        Divider {
            visible: traffic.visible
            width: parent.width
            height: 1
        }

        // Disk activity, laid out like the Wi-Fi row: reads and writes across
        // every drive.
        Column {
            width: parent.width
            spacing: 10

            Heading {
                width: parent.width
                icon: root.icons.disk
                title: "Disk activity"
                note: SystemStats.ssdWritten < 0 ? "" : root.bytes(SystemStats.ssdWritten) + " written in total"
            }

            Row {
                readonly property real cell: (width - spacing * 2 - 1) / 2

                width: parent.width
                spacing: 12

                Rate {
                    id: readRate
                    width: parent.cell
                    icon: root.icons.download
                    label: "Read"
                    value: root.rate(SystemStats.diskRead)
                    history: SystemStats.diskReadHistory
                }

                Divider { height: readRate.height }

                Rate {
                    width: parent.cell
                    icon: root.icons.upload
                    label: "Write"
                    value: root.rate(SystemStats.diskWrite)
                    history: SystemStats.diskWriteHistory
                }
            }
        }

        Divider {
            width: parent.width
            height: 1
        }

        Row {
            width: parent.width
            spacing: 24

            ProcessList {
                width: (parent.width - parent.spacing) / 2
                icon: root.icons.activity
                fallbackIcon: root.icons.process
                title: "Top CPU"
                entries: SystemStats.topCpu
                format: root.cpuShare
            }

            ProcessList {
                width: (parent.width - parent.spacing) / 2
                icon: root.icons.layers
                fallbackIcon: root.icons.process
                title: "Top memory"
                entries: SystemStats.topMemory
                format: root.bytes
            }
        }
    }

    Divider {
        visible: Config.statsPorts
        x: column.x + column.width + 12
        y: Config.statsPadding
        height: root.contentHeight
    }

    // Listening ports, grouped by where they can be reached from. Held to the
    // other columns' height rather than stretching the card, so on a machine
    // listening on a great deal the list is cut off at the bottom -- fading
    // out there, so it reads as going on rather than ending mid-line.
    Item {
        id: portsColumn

        visible: Config.statsPorts
        x: column.x + column.width + 25
        y: Config.statsPadding
        width: Config.statsPortsWidth
        height: root.contentHeight
        clip: true

        Rectangle {
            z: 1
            visible: portsList.implicitHeight > portsColumn.height
            anchors.bottom: parent.bottom
            width: parent.width
            height: 40
            gradient: Gradient {
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 1; color: Config.statsBackground }
            }
        }

        Column {
            id: portsList

            width: parent.width
            spacing: 8

            Heading {
                width: parent.width
                icon: root.icons.plug
                title: "Listening ports"
            }

            Repeater {
                model: SystemStats.portGroups

                Column {
                    id: portGroup

                    required property var modelData
                    required property int index

                    width: parent.width
                    spacing: 3

                    // A hairline between interfaces, with the same room below
                    // it as above.
                    Item {
                        visible: portGroup.index > 0
                        width: parent.width
                        height: 6

                        Divider {
                            width: parent.width
                            height: 1
                        }
                    }

                    Subheading {
                        width: parent.width
                        icon: root.reachIcon(portGroup.modelData)
                        title: root.reachName(portGroup.modelData)
                        note: portGroup.modelData.address || portGroup.modelData.iface
                    }

                    Repeater {
                        model: portGroup.modelData.rows

                        PortLine {
                            required property var modelData

                            width: portGroup.width
                            name: modelData.project || modelData.name || "system"
                            icon: modelData.name !== "" ? IconResolver.forProcess(modelData.name) : ""
                            fallbackIcon: root.icons.process
                            owned: modelData.owned
                            protocols: root.portItems(modelData)
                        }
                    }

                }
            }
        }
    }

    // ---- pieces -----------------------------------------------------------

    // A line icon from `icons`, sized to sit beside a label.
    component Icon: Shape {
        id: icon

        property string glyph
        property color tint: Config.statsIcon

        width: Config.statsFontSize + 2
        height: width
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: icon.tint
            strokeWidth: 1.5
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            // Scales the 24-unit grid down to the icon's size; the stroke stays
            // the width it says.
            scale: Qt.size(icon.width / 24, icon.height / 24)
            PathSvg { path: icon.glyph }
        }
    }

    // A heading, a ring filled to `share` with `value` large in the middle, and
    // a `detail` caption underneath. Inline components can't see this file's
    // ids, so the formatted text and the fill colour are handed in rather than
    // worked out here.
    component Gauge: Column {
        id: gauge

        property string icon
        property string label
        property real share: -1
        property color fill: Config.statsAccent
        property string value
        property string detail
        // Readings to chart under the ring in place of `detail`, oldest first,
        // and the colour each bar should take.
        property var history: null
        property var colorFor: share => Config.statsAccent

        // What the ring shows, easing between readings rather than jumping.
        property real shown: Math.max(0, Math.min(1, share))
        Behavior on shown {
            NumberAnimation { duration: 400; easing.type: Easing.OutCubic }
        }

        spacing: 8

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 7

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                glyph: gauge.icon
            }

            Text {
                text: gauge.label
                color: Config.statsTextMuted
                font.pixelSize: Config.statsFontSize
            }
        }

        Item {
            id: dial

            readonly property real size: Math.min(gauge.width - 12, 130)
            readonly property real thickness: 9
            readonly property real radius: (size - thickness) / 2

            anchors.horizontalCenter: parent.horizontalCenter
            width: size
            height: size

            // The whole ring as the track, in the accent faded, and the reading
            // drawn over it from twelve o'clock.
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    strokeColor: Config.statsTrack
                    strokeWidth: dial.thickness
                    fillColor: "transparent"
                    PathAngleArc {
                        centerX: dial.size / 2
                        centerY: dial.size / 2
                        radiusX: dial.radius
                        radiusY: dial.radius
                        startAngle: 0
                        sweepAngle: 360
                    }
                }

                ShapePath {
                    // An empty arc would still draw its round caps as a dot.
                    strokeColor: gauge.shown > 0.002 ? gauge.fill : "transparent"
                    strokeWidth: dial.thickness
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    PathAngleArc {
                        centerX: dial.size / 2
                        centerY: dial.size / 2
                        radiusX: dial.radius
                        radiusY: dial.radius
                        startAngle: -90
                        sweepAngle: 360 * gauge.shown
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                text: gauge.value
                color: Config.statsText
                font.pixelSize: Config.statsFontSize + 6
                font.weight: Font.DemiBold
            }
        }

        // The caption line: `detail`, or a chart of `history` when there is
        // one. Tall enough for the chart either way, so the rings stay level.
        Item {
            width: gauge.width
            height: Math.max(detailText.implicitHeight, 28)

            Text {
                id: detailText
                anchors.fill: parent
                visible: gauge.history === null
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
                text: gauge.detail
                color: Config.statsTextSecondary
                font.pixelSize: Config.statsFontSize - 1
            }

            // As wide as the ring. The scale follows the recent peak but
            // never drops below a quarter, so ordinary load has some shape
            // without a few percent being blown up into a spike.
            Bars {
                visible: gauge.history !== null
                anchors.horizontalCenter: parent.horizontalCenter
                width: dial.size
                height: parent.height
                history: gauge.history ?? []
                ceiling: Math.min(1, Math.max(0.25, ...history))
                colorFor: gauge.colorFor
            }
        }
    }

    // Recent readings as bars, one per reading and newest on the right,
    // against a scale running up to `ceiling`. Older bars are faded so the
    // latest stands out, and each takes whatever colour `colorFor` gives its
    // reading.
    component Bars: Item {
        id: bars

        property var history: []
        property real ceiling: 1
        property var colorFor: reading => Config.statsAccent

        readonly property int slots: Config.statsHistory
        readonly property real pitch: width / slots

        Repeater {
            model: bars.slots

            Rectangle {
                required property int index

                readonly property int at: bars.history.length - bars.slots + index
                readonly property real reading: at >= 0 ? bars.history[at] : -1
                readonly property bool latest: index === bars.slots - 1

                // Whole pixels with a pixel between, so the bars stay crisp
                // rather than smearing into each other. Even an idle reading
                // keeps a sliver, so the run reads as a baseline, not gaps.
                visible: reading >= 0
                x: Math.round(index * bars.pitch)
                width: Math.max(1, Math.round((index + 1) * bars.pitch) - x - 1)
                height: Math.max(1, Math.round(Math.min(1, reading / bars.ceiling) * bars.height))
                y: bars.height - height
                radius: Math.min(1.5, width / 2)

                color: bars.colorFor(reading)
                opacity: latest ? 1 : 0.55
            }
        }
    }

    // A transfer rate: heading and figure on one line, recent history under
    // them. Rates have no natural ceiling, so the chart's scale follows the
    // recent peak -- but never drops below 64 KiB/s, or the trickle of
    // background traffic on an idle connection would look like a busy one.
    component Rate: Column {
        id: rate

        property string icon
        property string label
        property string value
        property var history: []

        spacing: 8

        Item {
            width: rate.width
            height: rateValue.implicitHeight

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 7

                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    glyph: rate.icon
                }

                Text {
                    text: rate.label
                    color: Config.statsTextMuted
                    font.pixelSize: Config.statsFontSize
                }
            }

            Text {
                id: rateValue
                anchors.right: parent.right
                text: rate.value
                color: Config.statsText
                font.pixelSize: Config.statsFontSize + 1
                font.weight: Font.DemiBold
            }
        }

        Bars {
            width: rate.width
            height: 28
            history: rate.history
            ceiling: Math.max(64 * 1024, ...history)
        }
    }

    // A section's heading: icon and title on the left, an optional note on the
    // right.
    component Heading: Item {
        id: heading

        property string icon
        property color tint: Config.statsIcon
        property string title
        property string note

        implicitHeight: headingTitle.implicitHeight

        Icon {
            id: headingIcon
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            glyph: heading.icon
            tint: heading.tint
        }

        Text {
            id: headingTitle
            anchors.left: headingIcon.right
            anchors.leftMargin: 7
            anchors.right: headingNote.left
            anchors.rightMargin: 12
            elide: Text.ElideRight
            text: heading.title
            color: Config.statsTextSecondary
            font.pixelSize: Config.statsFontSize
            font.weight: Font.DemiBold
        }

        Text {
            id: headingNote
            anchors.right: parent.right
            anchors.baseline: headingTitle.baseline
            text: heading.note
            color: Config.statsTextMuted
            font.pixelSize: Config.statsFontSize
        }
    }

    // A fact about the machine: its name, then its value, which is cut short
    // with an ellipsis rather than running into the next column -- and right
    // after it an optional note in a colour of its own, which the value gives
    // way to.
    component Fact: Item {
        id: fact

        property real keyWidth
        property string key
        property string value
        property string note
        property color noteColor: Config.statsTextMuted

        implicitHeight: factValue.implicitHeight

        Text {
            width: fact.keyWidth
            text: fact.key
            color: Config.statsTextMuted
            font.pixelSize: Config.statsFontSize - 1
        }

        Text {
            id: factValue
            x: fact.keyWidth
            width: Math.min(implicitWidth, fact.width - fact.keyWidth - factNote.width)
            elide: Text.ElideRight
            text: fact.value
            color: Config.statsTextSecondary
            font.pixelSize: Config.statsFontSize - 1
        }

        Text {
            id: factNote
            x: factValue.x + factValue.width
            text: fact.note
            color: fact.noteColor
            font.pixelSize: Config.statsFontSize - 1
        }
    }

    // One sensor reading to a line: icon and label on the left, the figure on
    // the right. The icon takes `tint`, so a hot part shows on its thermometer.
    component Sensor: Item {
        id: sensor

        property string icon
        property color tint: Config.statsIcon
        property string label
        property string value

        implicitHeight: sensorValue.implicitHeight

        Icon {
            id: sensorIcon
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            glyph: sensor.icon
            tint: sensor.tint
        }

        Text {
            anchors.left: sensorIcon.right
            anchors.leftMargin: 7
            anchors.verticalCenter: parent.verticalCenter
            text: sensor.label
            color: Config.statsTextMuted
            font.pixelSize: Config.statsFontSize
        }

        Text {
            id: sensorValue
            anchors.right: parent.right
            text: sensor.value
            color: Config.statsText
            font.pixelSize: Config.statsFontSize
            font.weight: Font.DemiBold
            font.features: ({ "tnum": 1 })
        }
    }

    // A group's heading inside a section: bold like a section's own but a
    // size smaller, with an optional note on the right.
    component Subheading: Item {
        id: subheading

        property string icon
        property string title
        property string note

        implicitHeight: subheadingTitle.implicitHeight

        Icon {
            id: subheadingIcon
            width: Config.statsFontSize
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            glyph: subheading.icon
        }

        Text {
            id: subheadingTitle
            anchors.left: subheadingIcon.right
            anchors.leftMargin: 6
            anchors.right: subheadingNote.left
            anchors.rightMargin: 8
            elide: Text.ElideRight
            text: subheading.title
            color: Config.statsTextSecondary
            font.pixelSize: Config.statsFontSize - 1
            font.weight: Font.DemiBold
        }

        Text {
            id: subheadingNote
            anchors.right: parent.right
            anchors.baseline: subheadingTitle.baseline
            text: subheading.note
            color: Config.statsTextMuted
            font.pixelSize: Config.statsFontSize - 2
        }
    }

    // One program's ports: its icon and its name on the left -- or, for a dev
    // server, its project's folder -- and beside it a line per protocol, the
    // ports flowing onto more lines as far as they take, each known one
    // tagged with what it's for. Anything that isn't yours -- services,
    // containers -- is dimmer, and a socket nothing could put a name to is
    // "system". The line sits in under its group's title, as far as the
    // Subheading's icon and gap, so the groups read as headings over what
    // they hold.
    component PortLine: Item {
        id: portLine

        property string name
        property string icon
        property string fallbackIcon
        property bool owned
        property var protocols: []

        readonly property real indent: Config.statsFontSize + 6
        readonly property real nameWidth: Math.round(width * 0.425)

        implicitHeight: Math.max(portName.implicitHeight, portProtocols.implicitHeight)

        // The app the program belongs to, when one can be found.
        Item {
            id: portIcon

            x: portLine.indent
            anchors.verticalCenter: portName.verticalCenter
            width: Config.statsFontSize
            height: width

            Image {
                id: portImage
                anchors.fill: parent
                sourceSize.width: width
                sourceSize.height: height
                asynchronous: true
                fillMode: Image.PreserveAspectFit
                source: portLine.icon
            }

            // Daemons, containers and the like have no app, so they get the
            // same console glyph as in the process lists.
            Icon {
                anchors.fill: parent
                visible: portLine.icon === "" || portImage.status === Image.Error
                glyph: portLine.fallbackIcon
            }
        }

        Text {
            id: portName
            x: portIcon.x + portIcon.width + 6
            width: portLine.nameWidth - x
            elide: Text.ElideRight
            text: portLine.name
            color: portLine.owned ? Config.statsTextSecondary : Config.statsTextMuted
            font.pixelSize: Config.statsFontSize - 2
        }

        Column {
            id: portProtocols

            x: portLine.nameWidth + 6
            width: portLine.width - x
            spacing: 2

            Repeater {
                model: portLine.protocols

                Item {
                    id: protocolLine

                    required property var modelData

                    width: portProtocols.width
                    height: Math.max(protocolName.implicitHeight, portFlow.implicitHeight)

                    Text {
                        id: protocolName
                        text: protocolLine.modelData.proto
                        color: Config.statsTextMuted
                        font.pixelSize: Config.statsFontSize - 3
                    }

                    Flow {
                        id: portFlow

                        x: 25
                        width: parent.width - x
                        spacing: 3

                        Repeater {
                            model: protocolLine.modelData.ports

                            PortTag {
                                required property var modelData

                                port: modelData.port
                                name: modelData.name
                                more: modelData.more
                            }
                        }
                    }
                }
            }
        }
    }

    // A port as a tag. A well-known one is tinted with the accent and says
    // what it's for -- "1716 KDE Connect" -- so the ones that mean something
    // stand out from the plain numbers around them. Given more, it stands for
    // that many ports at once instead -- "+14 discovery" -- and stays plain.
    component PortTag: Rectangle {
        id: portTag

        property int port
        property string name
        property int more: 0

        width: portTagContent.implicitWidth + 8
        height: portTagContent.implicitHeight + 2
        radius: height / 2
        color: name !== "" && more === 0 ? Config.statsTagBackground : Config.statsPortBackground

        Row {
            id: portTagContent

            anchors.centerIn: parent
            spacing: 4

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: portTag.more > 0 ? "+" + portTag.more : portTag.port
                color: Config.statsText
                font.pixelSize: Config.statsFontSize - 3
                font.features: ({ "tnum": 1 })
            }

            Text {
                visible: portTag.name !== ""
                anchors.verticalCenter: parent.verticalCenter
                text: portTag.name
                color: portTag.more > 0 ? Config.statsTextMuted : Config.statsTagText
                font.pixelSize: Config.statsFontSize - 3
                font.weight: portTag.more > 0 ? Font.Normal : Font.DemiBold
            }
        }
    }

    // A hairline between sections; give it a height to stand it upright.
    component Divider: Rectangle {
        width: 1
        color: Config.border
    }

    // A heading and the top few apps, each with its icon and its figure
    // right-aligned.
    component ProcessList: Column {
        id: list

        property string icon
        property string fallbackIcon
        property string title
        property var entries: []
        property var format: v => String(v)

        spacing: 4

        Row {
            spacing: 7

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                glyph: list.icon
            }

            Text {
                text: list.title
                color: Config.statsTextMuted
                font.pixelSize: Config.statsFontSize
            }
        }

        // A fixed number of rows that read their entry by index, so new
        // readings update in place instead of rebuilding the rows.
        Repeater {
            model: Config.statsTopCount

            Item {
                id: row

                required property int index
                readonly property var entry: list.entries[index] ?? null

                width: list.width
                height: Math.max(nameText.implicitHeight, appIcon.height)

                // The app the process belongs to, when one can be found.
                Item {
                    id: appIcon

                    readonly property string source: row.entry
                        ? IconResolver.forProcess(row.entry.name) : ""

                    anchors.verticalCenter: parent.verticalCenter
                    width: Config.statsFontSize + 4
                    height: width
                    visible: row.entry !== null

                    Image {
                        id: appImage
                        anchors.fill: parent
                        sourceSize.width: width
                        sourceSize.height: height
                        asynchronous: true
                        fillMode: Image.PreserveAspectFit
                        source: appIcon.source
                    }

                    // System daemons, kernel threads and command-line tools
                    // have no app, so they get a neutral console glyph.
                    Icon {
                        anchors.fill: parent
                        visible: appIcon.source === "" || appImage.status === Image.Error
                        glyph: list.fallbackIcon
                    }
                }

                Text {
                    id: valueText
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.entry ? list.format(row.entry.value) : ""
                    color: Config.statsText
                    font.pixelSize: Config.statsFontSize
                    font.features: ({ "tnum": 1 })
                }

                Text {
                    id: nameText
                    anchors.left: appIcon.right
                    anchors.leftMargin: 8
                    anchors.right: valueText.left
                    anchors.rightMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.entry ? row.entry.name : ""
                    elide: Text.ElideRight
                    color: Config.statsTextSecondary
                    font.pixelSize: Config.statsFontSize
                }
            }
        }
    }
}
