import QtQuick
import Quickshell
import qs.Common

// Windows often report an app id that differs from the pinned desktop id
// (Obsidian: md.obsidian.Obsidian vs obsidian, Spotify: Spotify vs spotify,
// VS Code: code vs com.microsoft.VSCode). The dock groups by exact id, so the
// running window shows up as a second icon. This daemon derives exact
// substitutions for every pinned app from its desktop entry and keeps them in
// SettingsData.appIdSubstitutions, tagged with source "dockPinMatch" so
// user-made rules are never touched.
Item {
    id: root
    property string pluginId
    property var pluginService

    readonly property string tag: "dockPinMatch"
    // Launchers/interpreters whose name says nothing about the app.
    readonly property var genericExecs: ["sh", "bash", "zsh", "fish", "env", "flatpak", "snap", "gtk-launch",
        "python", "python3", "java", "electron", "node", "wine", "steam", "xdg-open", "exec", "sudo", "pkexec"]

    function pinnedIds() {
        const all = SessionData.dockPins || {};
        const ids = new Set();
        for (const key in all)
            for (const id of (all[key] || []))
                if (id)
                    ids.add(String(id));
        return [...ids];
    }

    function candidatesFor(id) {
        const out = new Set();
        const entry = DesktopEntries.byId(id) || DesktopEntries.heuristicLookup(id);
        const add = s => { if (s && s !== id) out.add(s); };
        // Case variants of the pin itself (Spotify -> spotify)
        add(id.charAt(0).toUpperCase() + id.slice(1));
        add(id.toLowerCase());
        if (entry) {
            const wm = entry.startupClass || "";
            add(wm);
            add(wm.toLowerCase());
            const cmd = (entry.command && entry.command.length) ? String(entry.command[0]) : "";
            const exe = cmd.split("/").pop();
            if (exe && genericExecs.indexOf(exe) < 0) {
                add(exe);
                add(exe.charAt(0).toUpperCase() + exe.slice(1));
            }
        }
        return [...out];
    }

    function sync() {
        const pins = pinnedIds();
        const pinSet = new Set(pins);
        const current = SettingsData.appIdSubstitutions || [];
        const manual = current.filter(s => s && s.source !== tag);
        const taken = new Set(manual.filter(s => s.type === "exact").map(s => s.pattern));

        const generated = [];
        for (const id of pins) {
            for (const c of candidatesFor(id)) {
                // Never remap another pinned app or a rule the user owns.
                if (pinSet.has(c) || taken.has(c))
                    continue;
                taken.add(c);
                generated.push({ "pattern": c, "replacement": id, "type": "exact", "source": tag });
            }
        }

        const next = manual.concat(generated);
        if (JSON.stringify(next) === JSON.stringify(current))
            return;
        SettingsData.appIdSubstitutions = next;
        SettingsData.saveSettings();
        console.info("[dockPinMatch] substitutions:", generated.length, "generated for", pins.length, "pins");
    }

    Timer {
        id: debounce
        interval: 400
        onTriggered: root.sync()
    }

    Connections {
        target: SessionData
        function onDockPinsChanged() { debounce.restart(); }
    }

    Connections {
        target: DesktopEntries
        function onApplicationsChanged() { debounce.restart(); }
        ignoreUnknownSignals: true
    }

    Component.onCompleted: debounce.restart()
}
