# kde-quickshell-dock

A Quickshell dock that shows your Plasma favourites and lets you drag them into
whatever order you like.

![the dock](docs/dock.png)

## What it does

- Reads the **Favorites** list out of Plasma's Application Launcher (Kickoff) —
  from the KActivities database Plasma actually keeps it in, not the stale copy
  in `appletsrc` (see [Where favourites live](#where-favourites-live)).
- Resolves `preferred://browser`, `preferred://filemanager`, `preferred://mailer`
  and `preferred://terminal` the same way Plasma does, via `kdeglobals` and
  `mimeapps.list`.
- Skips favourites whose application isn't installed, instead of showing a
  broken icon.
- **Drag to reorder.** Neighbours slide aside as you drag; the order is saved and
  restored on next launch.
- **Auto-hide** that never disappears completely — the dock slides down to a
  thin sliver at the screen edge and comes back when the pointer touches it.
- Click to launch, hover for the application name.
- **Knows what's running**: running apps carry a corner badge with a dot per
  open window, clicking one raises its windows instead of starting a second
  copy, and a **+** button above the icon opens another window when you do want
  one (see [Running applications](#running-applications)).
- **System stats** on a card floating above the dock: what the machine is
  and runs, CPU, memory, swap and disk as rings, Wi-Fi and disk traffic, temperatures, fans and SSD life, and
  the top apps by CPU and by memory with their icons (see
  [Stats panel](#stats-panel)).
- Picks up favourite changes live — favourite something in Kickoff and it
  appears without a restart.
- Resolves icons through a fallback chain, so absolute-path and
  oddly-named icons still render (see [Icons](#icons)).
- Drawn as a single stroked path, so it blends into the screen edge with
  inverted corners (see [The dock outline](#the-dock-outline)).

## Requirements

- Quickshell (developed against 0.3.1)
- A compositor supporting `wlr-layer-shell` (KWin on Plasma 6 does)
- Plasma's `org.kde.taskmanager` QML module, from `plasma-workspace`, for the
  running-application features
- One extra install step to let KWin tell the dock what's running — see
  [Running applications](#running-applications). Without it everything else
  still works; the dock just behaves as a plain launcher.

## Running

```sh
qs -p ./shell.qml
```

For the running-application features, also install the permission file once:

```sh
install -Dm644 org.quickshell.dock.desktop \
  ~/.local/share/applications/org.quickshell.dock.desktop
kbuildsycoca6
```

To autostart it with your session:

```sh
mkdir -p ~/.config/autostart
cat > ~/.config/autostart/quickshell-dock.desktop <<EOF
[Desktop Entry]
Type=Application
Name=Quickshell Dock
Exec=qs -p $PWD/shell.qml
EOF
```

(`X-KDE-Wayland-Interfaces` does nothing in an autostart file — KWin only reads
it from the installed-applications index. See
[The KWin permission](#the-kwin-permission).)

## Configuration

Everything tunable lives in [Config.qml](Config.qml) — sizes, colours, hover
magnification, and:

| Property | Meaning |
| --- | --- |
| `source` | `"kickoff"` for launcher favourites, `"taskmanager"` for the task manager's pinned launchers |
| `autoHide` | Slide away when unused, leaving `peekHeight` px showing |
| `peekHeight` | How much of the dock stays visible while hidden |
| `peekOpacity` | How solid that sliver is; the dock fades to this as it slides away |
| `triggerHeight` | Invisible pointer-catching strip along the screen edge |
| `hideDelay` | How long the pointer must be away before it hides |
| `edgeCorners` | Inverted corners flaring the dock into the screen edge |
| `border` / `borderWidth` | Hairline traced around the whole outline, fillets included |
| `cornerSize` | Radius of those corners |
| `peekFilletShare` | Height split between rounded corner and flare while peeking; lower = rounder |
| `backgroundColor` / `backgroundOpacity` | Dock background tint and translucency, kept separate from hex alpha |
| `reserveSpace` | `true` makes windows avoid the dock; `false` floats it on top |
| `hoverMagnify` | macOS-style icon zoom on hover |
| `raiseRunning` | Clicking a running app raises its windows instead of launching another copy |
| `runningIndicator` | Draw the corner badge on running apps |
| `indicatorMaxDots` | Cap on the dots, so a browser with ten windows can't run the badge across the icon |
| `indicatorInsetX` / `indicatorInsetY` | Badge distance from the icon's corner, per axis; negative overhangs |
| `indicatorPadding` | Padding between the dots and the edge of their backing |
| `indicatorColor` / `indicatorActiveColor` | Dot colour, and the accent used for the focused app |
| `indicatorBackground` | The badge's backing; `"transparent"` gives bare dots |
| `newInstanceButton` | Show the **+** button above a running app's icon |
| `newInstanceSize` / `newInstanceGap` | Button diameter, and its distance from the dock plate |
| `statsPanel` | Show the stats panel above the dock |
| `statsWidth` / `statsSideWidth` | Panel width, and how much of it the sidebar takes |
| `statsPorts` / `statsPortsWidth` | Show the listening-ports column, and its width |
| `statsGap` | Space between the panel and the headroom above the dock |
| `statsFontSize` | Panel text size; the percentages are drawn one size up, the icons two |
| `statsBackgroundOpacity` | How solid the panel's card is, separately from the dock's `backgroundOpacity` |
| `statsInterval` | How often readings are taken, in ms |
| `statsHistory` | How many readings each history chart shows |
| `statsDisk` | Mount point the disk ring shows |
| `statsNetInterface` | Interface for the download/upload row; empty picks the first wireless one |
| `statsTopCount` | How many processes each list shows |
| `statsGroupProcesses` | Add up processes that share a name into one row |
| `statsWarning` / `statsCritical` | Shares past which the rings turn amber, then red |
| `cpuAlert` | Show a label and bar on the collapsed dock while the CPU is busy |
| `cpuAlertLevels` / `cpuAlertColors` | CPU shares at which the alert appears and steps up, and its colour at each |
| `cpuAlertWidth` / `cpuAlertHeight` | The bar's size at the top level |

Quickshell hot-reloads on save, so edits apply immediately.

## Auto-hide

With `autoHide` on, the dock gives up its floating gap and sits flush against
the screen edge — it has to touch the edge to be reachable by the pointer.
Hidden, only `peekHeight` px of its top remain visible.

The window itself stays full height the whole time; only the plate slides. What
moves with it is the input region (`mask`), so while the dock is hidden
everything except that thin sliver clicks straight through to the window
underneath. The dock also fades to `peekOpacity` on the way out, driven off how
far the plate has actually travelled rather than off `revealed`, so the fade
rides the slide instead of needing an animation of its own to keep in step with.
The mask doesn't fade with it, so even `peekOpacity: 0` leaves the dock exactly
as easy to summon — just invisible until you do. `triggerHeight` widens that strip a little beyond the visible
sliver, so the dock isn't fiddly to summon. It also won't slide away mid-drag.

Two details make revealing under a **stationary** pointer behave, both of which
took real debugging:

- The hover target is the fixed-position `body` container, not the plate. Qt only
  re-evaluates hover when a pointer event arrives, so a target that slid with the
  plate would move out from under a motionless pointer and report nothing
  hovered.
- That handler has to be an *ancestor* of the icons rather than a sibling,
  because the icons' `MouseArea`s consume hover events. As a sibling it saw
  nothing whenever the pointer was over an icon, and the dock revealed and then
  immediately hid again.

`revealGrace` is belt-and-braces on top: a brief window after revealing in which
a momentary "nothing hovered" is ignored rather than starting the hide timer.

## CPU alert

While the dock is tucked away, a short bar at the right-hand end of the
sliver shows when the CPU is busy, with the busiest process on its left and
the reading itself on its right: "chrome 45%", the bar, "CPU: 86%". It's
amber past 70%, orange past 80% and red past 90% (`cpuAlertLevels`,
`cpuAlertColors`), and the bar grows a step at each level, a third of its
length, then two thirds, then all of it. The busiest process carries its app's
icon when it has one, and its name stays in plain text, since it says what
rather than how bad. The labels sit on small dark pills, the same backing the
running-app dots use, so they read over whatever window shows through the
faded sliver.

Naming the busiest process takes the process scan, which otherwise only runs
while the stats panel is out. So it also runs while the alert is up, starting
with the same quick pair of scans the panel gets on coming into view. That
costs nothing while the CPU is calm, and only runs once it's already busy.

The rest of the sliver fades to `peekOpacity`, but the alert doesn't: it lives
outside the plate's container, since it's the one thing on the sliver meant to
catch the eye. It fades in as the dock leaves and out as it returns, riding the
same `slideProgress`, because the stats panel's CPU ring says the same thing
while the dock is out. It follows each CPU reading, taken every
`statsInterval`, and those carry on even with the stats panel turned off.

## Running applications

Three things hang off knowing what's open: the badge in an icon's top-left
corner (one dot per window, capped at `indicatorMaxDots`, accent-coloured while
that app has focus), click-to-raise, and the **+** button.

The badge sits **on** the icon rather than in a strip of its own, so switching
it on doesn't change the dock's size. That does mean it lands on artwork of any
colour, which is why it carries its own dark backing — pale dots vanish outright
on a white icon. `indicatorBackground: "transparent"` gives bare dots back if
your icons are uniform enough to take them.

**Clicking a running app raises it** rather than starting a second copy. When it
owns several windows each click steps to the next one, so repeated clicks cycle
the group instead of arguing over which single window counts as "the" window. A
minimized window is unminimized first — `requestActivate` on its own leaves it
minimized.

That leaves no way to *deliberately* open another window, which is what the **+**
button above the icon is for. It appears on hover over a running app and runs
the app's own "new window" desktop action when the `.desktop` file has one
(`new-window`, `NewWindow` or `new-empty-window`). Single-instance apps need
it: a second `code` just hands over to the VS Code already running, which only
focuses its existing window, while the action runs `code --new-window`. Apps
without such an action are simply started again.

**Launched apps don't inherit the dock's editor environment.** Start the dock
from a VS Code terminal or task and it inherits `ELECTRON_RUN_AS_NODE=1`, which
makes every Electron app it launches — VS Code, Discord, Slack — run as bare
Node.js and exit without a window. `CHROME_DESKTOP` leaks too and makes
Chromium-based apps claim VS Code's desktop file. So the dock launches through
`Launcher.qml`, which unsets those and VS Code's `VSCODE_*` variables, instead of
`DesktopEntry.execute()` or `requestNewInstance`, both of which pass the dock's
environment straight through.

### Why not `ToplevelManager`

Quickshell ships `ToplevelManager`, which speaks
`wlr-foreign-toplevel-management`. On a Plasma session it is permanently empty,
and not because of a permission: **KWin implements no foreign-toplevel protocol
at all** — neither the wlr one nor `ext-foreign-toplevel-list-v1`. Dumping the
Wayland registry on KWin 6.6 turns up neither.

What KWin does have is its own `org_kde_plasma_window_management`, which is what
Plasma's task manager runs on. So the dock reads Plasma's **libtaskmanager**
(`org.kde.taskmanager`) instead. That also hands us the genuinely hard part for
free: mapping a window back to the `.desktop` file it was launched from, which
is exactly the key the dock is indexed by. Doing that from raw toplevel app-ids
means reimplementing a pile of per-application special cases.

### The KWin permission

`org_kde_plasma_window_management` is a **restricted interface**. KWin resolves a
connecting client to its executable, finds that executable's `.desktop` file,
and only advertises the interface if the file lists it under
`X-KDE-Wayland-Interfaces`. Otherwise you get this in the log and an empty model:

```
org.kde.plasma.libtaskmanager: The PlasmaWindowManagement protocol hasn't
activated in time. The client possibly got denied by kwin? Check kwin output.
```

Quickshell's own `org.quickshell.desktop` carries no `Exec=` line, so KWin can't
match a process to it. Hence [org.quickshell.dock.desktop](org.quickshell.dock.desktop),
which names the binary and asks for the interface. It has to point at the
**quickshell executable**, not at `shell.qml` — KWin is identifying a process,
not a config. An autostart entry in `~/.config/autostart` won't do, either; KWin
looks the client up through the installed-applications index, which autostart
files aren't part of.

`qs` being a symlink to `quickshell` doesn't matter: the lookup resolves to the
real binary, so one file covers both.

When the grant is missing, `Tasks` simply reports that nothing is running. Every
app then looks not-running, so clicks launch, no dots are drawn and the **+**
button never appears — the dock as it was before.

### Reaching the button

The dock's input region (`mask`) normally covers only the visible part of the
plate, so everything above it clicks straight through. The **+** button lives up
there in the headroom, which means it has to add itself back into the mask while
it's shown.

Getting the pointer to it needs two more details:

- The button's item is **taller than the button it draws**, reaching down to the
  icon's top edge, so the trip up from the icon crosses no dead space.
- It still passes over the plate's padding, where neither the icon nor the button
  is hovered, so a short grace period keeps it up rather than letting it blink
  out from under the pointer on the way.

Hovering the button also counts as hovering the dock, or auto-hide would slide
the whole thing away the moment you left the icon.

## Stats panel

A card floating above the dock, centred over it, in three columns. The
sidebar on the left has what the machine is and how its hardware is faring:

- **The machine**: its name with the day, date and time (in the locale's own
  format) and an analog clock beside it, then OS, kernel, desktop, uptime,
  model, CPU and the power profile. The clocks only tick while the panel is
  on screen. The kernel says whether it's the newest there is for its
  flavour: a quiet `· latest` when it is, and otherwise, in amber, the newer
  version and what it takes -- `7.0.0-48 → 7.0.0-50 · update` when the
  package manager has one that isn't installed, `· restart` when it's
  installed and only waiting for one.
- **Sensors**: CPU and SSD temperature, how much of the SSD's rated life is
  left, and each fan's speed. A thermometer turns amber when its part runs warm
  and red near throttling (80/95 °C for a CPU, 60/70 °C for an NVMe drive); the
  SSD's heart does the same with a fifth, then a tenth, of its life left.
- **Battery**: the charge on the heading, then what it's doing ("2 h 15 min
  left", "Charging · 40 min to full", "Plugged in, not charging"), the power
  flowing while there is any, how much it holds against new with its charge
  cycles, and a line for each wireless mouse, keyboard or headset that reports
  a battery of its own. The heading's icon goes amber at a fifth left and red at
  a tenth, but only while on battery. The section is left out on a machine with
  no battery.

The live readings fill the column beside it:

- **CPU**, **memory**, **swap** and **disk** as rings in the style of System
  Monitor's overview, each with its percentage large in the middle. Under CPU
  is a small bar chart of the last `statsHistory` readings; under the other
  three, used over total. Used memory is `MemTotal` minus
  `MemAvailable`, the same sum `free` and System Monitor make, so reclaimable
  cache doesn't count as used. Disk is the `statsDisk` mount, against used plus
  available, which is the Use% `df` prints. The swap ring is left out when
  there isn't any swap.
- **Wi-Fi**: the network's name and signal, then **Download** and **Upload**
  (over `statsNetInterface`, if set), each with its current rate and the same
  kind of bar chart. The row is left out when there's no wireless interface.
- **Disk activity**: **Read** and **Write** across every drive, laid out the
  same way, with the total ever written to the SSD on the heading.
- **Top CPU** and **Top memory**: the `statsTopCount` processes using the most
  of each, with the icon of the app each belongs to.

The column on the right lists **listening ports**, grouped by where they can
be reached from: "All interfaces" first, since those are open to any network
the machine is on; then each interface a socket is bound to (Wi-Fi, Ethernet,
Tailscale and other VPNs, Docker networks), with its address on the heading;
and "This machine only" last. Within a group, set in under its title, there's a
line per program with its app's icon -- found as for the process lists below,
and like them a console glyph where there's no app: your
own first, named by process; then, dimmer, what root or another user runs,
named by the systemd service it runs under -- `tailscaled`, `cups`,
`systemd-resolved`, `containerd`. A port Docker publishes goes by its
container's name, `jamframe-db`, and is tagged for the port it stands in for
inside, so `5434` reads as `5434 PostgreSQL`. Only a socket nothing can put a
name to shows as "system". A dev server -- Node, Python, Ruby and other
runtimes -- goes by the folder it was started in rather than by its runtime,
so two Node servers read as `jamframe-app` and `certseal-website` rather than
merging into one "node".

Every port is listed as a tag, a line per protocol, flowing onto more lines as
far as it takes; IPv4 and IPv6 sockets on one port count once. Well-known
ports are tinted and say what they're for -- `53 DNS`, `631 printing`,
`1716 KDE Connect`, `9222 remote debugging` -- from a short list kept in
`StatsPanel.portNames`. It's short on purpose: the system's own
`/etc/services` names thousands of high ports, and the random ones programs
pick for themselves would turn up labelled as things they have nothing to do
with.

A UDP socket shows as listening as soon as it's bound, even when it's only
there to send from, so a program asking something of every network -- KDE
Connect looking for phones, with a socket per interface -- can turn up with a
dozen random ports from the kernel's range for them. When a program has more
than three, they fold into one tag saying how many, `+14 discovery`, named
from `StatsPanel.randomPortUses` where it's known and `random` otherwise. A
few stay listed, since they can matter: Tailscale's tunnel takes a random
port of its own. The column is held to the others' height rather than stretching
the card, so on a machine listening on a great deal the list is cut off at the
bottom, where it fades out to show there's more.

The charts' scales follow the recent peak, with a floor: 25% for CPU, so
ordinary load has some shape without a few percent turning into a spike, and
64 KiB/s for network and disk, so the trickle of background traffic on an
idle connection doesn't look like a busy one.

The rings turn amber past `statsWarning` and red past `statsCritical`. The
percentage in the middle always says the same thing, so colour is never the
only cue.

A process only has its kernel name to offer (`chrome`, `code`, `slack`), so
`IconResolver.forProcess` matches it against the installed apps from most to
least certain: the desktop entry's id, its program's file name, its
`StartupWMClass`, then the last part of a dotted, dashed or snap-style id
(`org.kde.spectacle`, `google-chrome`, `discord_discord`). It doesn't match
anywhere in the id, because Chrome's web-app shortcuts are all
`chrome-<app>-Default` and `chrome` would land on one of those. A daemon is
often its app's name and a "d", so with nothing else found `kdeconnectd` tries
`kdeconnect` and `bluetoothd` `bluetooth` -- through the surer matches and the
icon theme only, since by suffix `kded` would land on `usb-creator-kde`.
Anything with no app — system daemons, kernel threads, command-line tools — gets
a plain console glyph.

Each heading carries a small line icon. They're SVG path data in
[StatsPanel.qml](StatsPanel.qml) rather than icon-theme lookups, since a theme
may not have them (with `QT_QPA_PLATFORMTHEME=gtk3` it's the GTK theme being
asked; see [Icons](#icons)) and would draw them in its own colours rather than
the panel's (`statsIcon`).

The panel isn't a window of its own. It lives in the dock's window, which grows
tall enough to hold it, so it comes and goes with the dock. It sits above the
dock's headroom rather than straight on the dock, because that space belongs to
the tooltip, the **+** button and the magnified icons, and a card there would be
underneath all three.

It's **display only**. The card is left out of the input mask, so the pointer
passes straight through it to whatever is underneath: hovering it doesn't keep
the dock out, and clicks land on the window behind. Moving off the dock hides
both, the same as if the panel weren't there.

A floating card has no screen edge to tuck behind, so instead of sliding down
with the dock it fades out with a short drop. Both are driven off the dock's
own `slideProgress` rather than an animation of their own.

### Where the numbers come from

Almost everything is read straight from the kernel, and the rest from services
a Plasma desktop already runs, so there's nothing extra to install.

- CPU, memory, network and disk traffic come from `/proc/stat`,
  `/proc/meminfo`, `/proc/net/dev`, `/proc/net/wireless` and `/proc/diskstats`,
  every `statsInterval`. They're small files, cheap enough to keep reading while
  the dock is hidden. CPU usage and transfer rates are differences between two
  readings, so that keeps the figures current for the moment the panel comes
  out, and the charts' history unbroken.
- The Wi-Fi interface is the first one named `wl…` (`wlp0s20f3`, `wlan0`),
  which is how systemd names wireless devices. Signal is its link quality out
  of 70, the scale most drivers use. The network's name isn't something the
  kernel knows, so it comes from NetworkManager (`nmcli`), out of the scan
  results it already has rather than a fresh scan.
- Disk traffic counts whole drives only. Partitions would count everything a
  second time, and loop, zram and device-mapper devices a third.
- Temperatures and fans come from `/sys/class/hwmon`, found by driver name each
  time, since the numbering changes between boots: `coretemp` (or `k10temp` on
  AMD) for the CPU package, `nvme` for the SSD, and any driver with fans except
  the generic ACPI one, which mostly reports 0 beside the real readings.
- The power profile is power-profiles-daemon's, what Plasma's own power menu
  sets, asked over D-Bus under its current name
  (`org.freedesktop.UPower.PowerProfiles`) or its older one
  (`net.hadess.PowerProfiles`). Without it, the kernel's ACPI
  `platform_profile` stands in. It's read with the batteries, so a change
  shows within one interval while the panel is out.
- Batteries come from `/sys/class/power_supply`, which lists mains adapters,
  the system's batteries, and battery-powered devices (marked with scope
  `Device`). Some batteries report energy (µWh) and others charge (µAh) times
  voltage, so both are handled; several system batteries are added together.
  Time left is the energy still to go over the power flowing right now, so it
  moves with the load.
- SSD life and total writes come from the drive's own SMART log. `smartctl`
  would need root, but UDisks hands the same log out without it (over D-Bus,
  via `busctl`). NVMe drives only; for anything else the tile is left out.
- The machine's facts are read once at startup, since none of them change
  while it runs: the OS from `/etc/os-release`, the kernel and name from
  `/proc/sys/kernel`, the model from DMI (Lenovo keeps the model's name in
  `product_version` and a part number in `product_name`; everyone else the
  other way round), the CPU from `/proc/cpuinfo` with the vendor, trademarks
  and clock speed trimmed off, and the Plasma version from `plasmashell
  --version`. Uptime comes from `/proc/uptime` every interval.
- The newest kernel is checked each time the panel comes out, on Debian and
  Ubuntu: the installed kernels of the running one's flavour from
  `dpkg-query`, and the one each package that tracks the flavour
  (`linux-image-generic`, say) would bring in from `apt-cache depends`. That's
  only as fresh as apt's lists, which the system refreshes daily on its own;
  no root needed. Elsewhere the row shows the running kernel alone.
- Listening ports come from `ss -tulnpe`, with `ip addr` to tell which
  interface each address belongs to, and `/proc/<pid>/cwd` for the folder a
  dev server was started in. Without root, `ss` names only your own
  processes, but `-e` gives every socket's cgroup, and with it the systemd
  unit it was opened in, which is where service names come from. Where a
  socket is Docker's, `docker ps` (given 2 s) says which container publishes
  the port; without access to Docker those read as "docker". The random
  port range is `/proc/sys/net/ipv4/ip_local_port_range`.
- Disk usage, SMART and listening ports are read on reveal and then every
  30 s while the panel is out, and so is the network's name. The sensors and batteries are read
  every interval, but only while the panel is out.
- The process lists come from scanning every `/proc/<pid>/stat` and `statm`.
  That's the expensive part (several hundred files), so it **only runs while a
  panel is on screen**. Per-process CPU needs two scans to compare, so revealing
  takes one straight away and the next after one second, not a full interval.

Three choices in the process lists are deliberate:

- **CPU is a share of the whole machine**, not of one core the way `top` shows
  it. A process maxing one thread on a 20-thread machine reads 5%, not 100%.
  That puts the figures on the same scale as the CPU reading above them, so they
  add up to it.
- **Memory is resident minus shared**, which is how System Monitor counts it.
  Plain RSS (`top`'s RES) counts every shared library again in every process.
- **Processes are grouped by name** (`statsGroupProcesses`), so Chrome's or VS
  Code's dozens of helpers add up to one row instead of filling the list. That's
  also why resident-minus-shared matters: summing RSS over thirty Chrome
  processes would count the shared parts thirty times.

Names are the kernel's 15-character `comm`, so long ones get cut short
(`Isolated Web Co` and the like). That name is really the main thread's, and
Node calls its main thread `MainThread`, so every Node dev server, build and
test run would be listed under it. `SystemStats.renamed` turns names like that
back into the program's: `MainThread` shows as `node`.

## The dock outline

The whole dock is drawn as **one continuous path** — rounded top corners, sides,
and either the edge fillets or rounded bottom corners — built as SVG path data in
`Dock.silhouettePath` and rendered by a single `Shape`/`ShapePath`. Convex corners
sweep one way (SVG flag `1`), the concave fillets the other (`0`).

The **edge fillets** are inverted rounded corners — a square with a
quarter-circle bitten out — tucked against the screen edge either side of the
dock, so it looks like it grows out of the edge instead of ending in a hard
vertical line. Same trick GNOME Shell's "panel corners" use. `Rectangle.radius`
can't do it; that only rounds convex corners.

They're only drawn when the dock is genuinely flush with the edge, which is what
`autoHide` does — a floating dock has nothing to blend into, so it gets rounded
bottom corners instead. Either way the outline stays welded to the screen edge
while the dock peeks and expands, so the fillets don't slide off with the plate.

### Why one path

It started as a `Rectangle` plus two separate corner items. That works for fill,
but it can't be outlined: `Rectangle.border` applies to all four edges at once,
so the hairline ran down the plate's sides and straight across the join with the
fillets — precisely the seam the fillets exist to hide. The border had to be
switched off, which meant `Config.border` did nothing on the panel.

A single path strokes cleanly all the way round, fillets included, so
`border`/`borderWidth` work at every slide position. It also sidesteps
double-blending, which would otherwise show as a darker seam anywhere two
translucent shapes overlapped.

### Sharing the height

A continuous outline can't have the corner arc and the fillet arc overlap
vertically — the path would double back on itself. What peeks above the edge is
the plate's *top* edge, so on a thin sliver they're competing for the same few
pixels.

The **radius gets first claim** on the visible height, and the fillet takes
whatever is left, further capped by `peekFilletShare`. A very thin sliver is
therefore a pure rounded cap with no flare, and the flare grows in as the dock
expands past the radius. Prioritising the radius is deliberate: the alternative
leaves a thin sliver looking like a flat-ended box.

If you want a pronounced flare *while peeking* as well, the lever is a taller
`peekHeight` — there's simply no room for both in 8px.

All of it is driven off how much of the plate is showing, so it animates for free
along with `plate.y`.

Tune with `edgeCorners`, `cornerSize`, `peekFilletShare`, `radius`, `border` and
`borderWidth`.

## Icons

A single icon-theme lookup isn't enough in practice, so each entry gets a list
of candidates tried in order, falling through on load failure:

- `Icon=` is often an **absolute path** — DBeaver ships
  `Icon=/usr/share/dbeaver-ce/dbeaver.png` — which isn't a theme name at all and
  has to be loaded as a `file://` URL.
- Icon themes are inconsistent about naming. With `QT_QPA_PLATFORMTHEME=gtk3`,
  Qt resolves icons against the **GTK** icon theme, not Plasma's. Ant-Dark, for
  instance, ships `dbeaver.svg` but no `dbeaver-ce.svg`, and carries both
  `tilix.svg` and `com.gexperts.Tilix.svg`.

So `com.gexperts.Tilix` also tries `tilix`, `dbeaver-ce` also tries `dbeaver`,
and `code`/`vscode` also tries `visual-studio-code`, before finally falling back
to a generic executable icon.

Note that a correctly-resolved icon can still be hard to see: Tilix's own icon
is mid-grey, which reads as washed out against a dark dock. That's the
application's artwork, not a lookup failure.

## Where favourites live

This one is a trap. Kickoff has two places it can keep favourites, and the
obvious one is usually wrong.

Since Plasma 5.16 Kickoff stores favourites as **linked resources in the
KActivities statistics database**:

```
~/.local/share/kactivitymanagerd/resources/database
```

When it migrated it set `favoritesPortedToKAstats=true` in its applet config —
and left the old plain-text `favorites=` key behind, never updating it again. So
reading `appletsrc` gives you a snapshot from whenever the migration happened.
On the machine this was written against, the two disagreed completely: the stale
key still listed Discover, LibreOffice and Konsole, while the live favourites
were Tilix, DBeaver, a Chrome web app and Spotify.

So `PlasmaFavorites` reads the database whenever the applet reports the
migration, and only falls back to the `favorites=` key otherwise. The task
manager never migrated, so `source: "taskmanager"` always reads `appletsrc`.

Two practical notes:

- There's **no D-Bus method to enumerate** linked resources — the
  `ResourcesLinking` interface only offers `Is`/`Link`/`Unlink` — so the database
  really is the only source. It's read strictly read-only, via `sqlite3` or
  `python3`'s bundled engine, whichever is present. `kactivitymanagerd` holds it
  open in WAL mode, which permits concurrent readers.
- Favouriting something *does* emit D-Bus signals, so the dock subscribes to
  `ResourceLinkedToActivity`/`ResourceUnlinkedFromActivity` via `gdbus monitor`
  and re-queries, rather than polling.

`ResourceLink` has no ordering column, so favourites come back in link order
(`rowid`) — which is what Kickoff shows. Your own drag order takes over from
there anyway.

## How ordering works

Plasma owns *which* apps are favourites; this dock owns *the order*.

Dragging writes only to the dock's own state file
(`~/.local/state/quickshell/by-shell/<id>/dock-order.json`) and never touches
Plasma's config — plasmashell keeps that file in memory and would overwrite an
external edit anyway. Plasma's Favorites menu therefore keeps its own order.

On startup the two are merged: remembered positions first, then anything newly
favourited appended to the end. Un-favouriting an app drops it from the dock,
and its remembered position is discarded.

## Layout

| File | Role |
| --- | --- |
| [shell.qml](shell.qml) | Entry point; one dock per screen |
| [Dock.qml](Dock.qml) | The panel: layer-shell window, list, drag-reorder wiring, auto-hide, tooltip |
| [DockIcon.qml](DockIcon.qml) | One cell's visuals — highlight, icon, hover zoom, running dots |
| [AnalogClock.qml](AnalogClock.qml) | The wall clock at the top of the stats panel |
| [StatsPanel.qml](StatsPanel.qml) | What's on the stats card — the four rings and the process lists |
| [SystemStats.qml](SystemStats.qml) | The readings behind it, from `/proc` and `df` |
| [Tasks.qml](Tasks.qml) | What's running, via Plasma's libtaskmanager; raise and new-instance |
| [org.quickshell.dock.desktop](org.quickshell.dock.desktop) | Asks KWin for the restricted window-management interface |
| [IconResolver.qml](IconResolver.qml) | Builds the icon fallback chain, and finds the app a process belongs to |
| [PlasmaFavorites.qml](PlasmaFavorites.qml) | Picks the favourites source and resolves entries |
| [KAstatsFavorites.qml](KAstatsFavorites.qml) | Reads favourites from the KActivities database |
| [DockOrder.qml](DockOrder.qml) | Persists and merges the drag order |
| [Ini.qml](Ini.qml) | Small KConfig/INI reader |
| [Config.qml](Config.qml) | All the knobs |

## Notes

- `DesktopEntries` populates asynchronously and is empty on the frame you first
  touch it, so the favourite list is a reactive binding rather than a one-shot
  read.
- Applet ids in `appletsrc` are per-machine, so the Kickoff applet is found by
  scanning for the right `plugin=` with a non-empty list rather than a fixed id.
- `TasksModel` emits `dataChanged` for things the dock doesn't care about —
  window titles, most of all — so rebuilds are coalesced to once per event loop
  turn and skipped entirely when the result is identical. Otherwise typing in an
  editor re-evaluates every icon's bindings.
- Window-to-launcher matching is normalised on both sides (strip
  `applications:`, strip any path, drop `.desktop`, lowercase). The lowercasing
  earns its keep on Chrome web apps, which Plasma lists as
  `chrome-…-Default.desktop` but reports running as `chrome-…-default`.
