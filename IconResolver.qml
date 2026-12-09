pragma Singleton

import Quickshell

// Turns a desktop entry's Icon= value into a list of image sources to try in
// order.
//
// A single lookup isn't enough in practice. Icon= may be an absolute path
// (dbeaver-ce ships Icon=/usr/share/dbeaver-ce/dbeaver.png), and third-party
// icon themes are inconsistent about naming: Ant-Dark has dbeaver.svg but no
// dbeaver-ce.svg, and ships both tilix.svg and com.gexperts.Tilix.svg. Asking
// only for the exact name silently lands on the generic executable icon, which
// looks like the icon simply failed to load.
Singleton {
    id: root

    function candidates(entry) {
        if (!entry) return [];

        const out = [];
        const push = url => { if (url && out.indexOf(url) < 0) out.push(url); };

        const icon = String(entry.icon ?? "");

        // An absolute path bypasses the icon theme entirely.
        if (icon.startsWith("/")) push("file://" + icon);
        else push(root.themed(icon));

        for (const name of root.variants(icon, entry)) push(root.themed(name));

        for (const generic of ["application-x-executable", "application-default-icon", "exec", "unknown"]) {
            push(root.themed(generic));
        }

        // A theme with none of the generics above would otherwise leave nothing
        // to draw, so fall back to asking for the raw name regardless.
        if (out.length === 0 && icon !== "") {
            push(icon.startsWith("/") ? "file://" + icon : "image://icon/" + icon);
        }

        return out;
    }

    // Empty string when the active theme has no such icon, so callers can skip
    // it rather than rendering a blank.
    function themed(name) {
        if (!name || name.startsWith("/")) return "";
        return Quickshell.iconPath(name, true);
    }

    function variants(icon, entry) {
        const out = [];
        const add = name => { if (name && out.indexOf(name) < 0) out.push(name); };

        const bases = [];
        if (icon.startsWith("/")) {
            // /usr/share/dbeaver-ce/dbeaver.png -> dbeaver
            const file = icon.slice(icon.lastIndexOf("/") + 1);
            const dot = file.lastIndexOf(".");
            bases.push(dot > 0 ? file.slice(0, dot) : file);
        } else if (icon !== "") {
            bases.push(icon);
        }
        if (entry.id) bases.push(String(entry.id));

        for (const base of bases) {
            add(base);
            add(base.toLowerCase());

            // com.gexperts.Tilix -> tilix
            if (base.indexOf(".") >= 0) add(base.slice(base.lastIndexOf(".") + 1).toLowerCase());

            // dbeaver-ce -> dbeaver
            const trimmed = base.replace(/-(ce|ee|community|enterprise|desktop|stable|bin|gtk|qt)$/i, "");
            if (trimmed !== base) { add(trimmed); add(trimmed.toLowerCase()); }
        }

        if (entry.name) add(String(entry.name).toLowerCase().replace(/\s+/g, "-"));

        return out;
    }

    // ---- processes --------------------------------------------------------

    // Desktop entries indexed by the names a running process might go by, so
    // the stats panel can put an app's icon beside it. A process only has its
    // kernel name to offer (chrome, code, slack), so matches are tried from
    // most to least certain:
    //
    //   exact    the entry's id            code      -> code.desktop
    //   exec     its program's file name   slack     -> Exec=/snap/bin/slack
    //   wmClass  its StartupWMClass
    //   suffix   the last part of a dotted, dashed or snap-style id:
    //            spectacle -> org.kde.spectacle, chrome -> google-chrome,
    //            discord -> discord_discord
    //
    // Matching anywhere in the id would be too loose: Chrome's web-app
    // shortcuts are all chrome-<app>-Default, so "chrome" would land on one of
    // those rather than on Chrome. Rebuilt whenever the application list
    // changes, with a fresh cache of answers alongside.
    readonly property var processIndex: {
        const index = { exact: {}, exec: {}, wmClass: {}, suffix: {}, cache: {} };
        const add = (map, key, entry) => { if (key && !(key in map)) map[key] = entry; };

        // Hidden entries go last, so a visible app wins any name they share.
        const entries = Array.from(DesktopEntries.applications.values)
            .sort((a, b) => (a.noDisplay ? 1 : 0) - (b.noDisplay ? 1 : 0));

        for (const entry of entries) {
            const id = String(entry.id ?? "").toLowerCase();
            add(index.exact, id, entry);

            const cut = Math.max(id.lastIndexOf("."), id.lastIndexOf("-"), id.lastIndexOf("_"));
            if (cut >= 0) add(index.suffix, id.slice(cut + 1), entry);

            const program = root.program(entry);
            if (root.launchers.indexOf(program) < 0) add(index.exec, program, entry);

            add(index.wmClass, String(entry.startupClass ?? "").toLowerCase(), entry);
        }

        return index;
    }

    // Programs that start other programs. Every Flatpak app's command begins
    // with "flatpak", so it says nothing about which app a process is.
    readonly property var launchers: [
        "env", "sh", "bash", "flatpak", "snap", "gtk-launch", "python", "python3", "java", "node"
    ]

    function program(entry) {
        const command = Array.isArray(entry.command) && entry.command.length > 0
            ? String(entry.command[0])
            : String(entry.execString ?? "").trim().split(/\s+/)[0];
        return command.slice(command.lastIndexOf("/") + 1).toLowerCase();
    }

    // An image source for the app a process belongs to, or "" when nothing
    // matches -- system daemons, kernel threads, command-line tools.
    function forProcess(name) {
        const index = root.processIndex;
        const key = String(name ?? "").toLowerCase();
        if (key in index.cache) return index.cache[key];

        const entry = index.exact[key] ?? index.exec[key]
            ?? index.wmClass[key] ?? index.suffix[key] ?? null;

        // With no entry the theme may still carry an icon by that name, as
        // it does for some command-line tools.
        let url = entry ? (root.candidates(entry)[0] ?? "") : root.themed(key);

        // A daemon is often its app's name and a "d" -- kdeconnectd,
        // bluetoothd -- so try the app's. Only the surer matches, though: by
        // suffix, kded would land on usb-creator-kde.
        if (url === "" && key.length > 2 && key.endsWith("d")) {
            const app = key.slice(0, -1);
            const daemon = index.exact[app] ?? index.exec[app] ?? index.wmClass[app] ?? null;
            url = daemon ? (root.candidates(daemon)[0] ?? "") : root.themed(app);
        }

        index.cache[key] = url;
        return url;
    }
}
