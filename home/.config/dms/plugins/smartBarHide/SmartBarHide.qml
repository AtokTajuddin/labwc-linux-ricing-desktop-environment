import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.WindowManager
import qs.Common

// Approximates KDE Plasma's "Dodge Windows" panel mode on labwc:
// the bar hides while ANY non-minimized maximized/fullscreen window sits on the
// current workspace (not only the focused one), and shows when there is none.
//
// labwc's foreign-toplevel protocol reports neither window geometry nor the
// workspace a window lives on, so workspace membership is tracked here:
// a window belongs to the workspace that was active when it appeared or was
// last focused. Windows that existed before this plugin started are only
// counted once they have been focused.
Item {
    id: root
    property string pluginId
    property var pluginService

    // toplevel -> workspace key
    property var membership: new Map()
    property bool shouldHide: false

    readonly property var activeWorkspace: (WindowManager.windowsets || []).find(ws => ws.active) ?? null
    // labwc's ext-workspace windowsets have an empty id; the name is the stable key.
    readonly property string currentWs: activeWorkspace ? String(activeWorkspace.id || activeWorkspace.name || "") : ""

    function assign(toplevel) {
        if (toplevel && currentWs !== "")
            membership.set(toplevel, currentWs);
    }

    function recompute() {
        const list = ToplevelManager.toplevels?.values || [];
        let hide = false;
        for (let i = 0; i < list.length; i++) {
            const t = list[i];
            if (!t || t.minimized || !(t.maximized || t.fullscreen))
                continue;
            if (membership.get(t) === currentWs) {
                hide = true;
                break;
            }
        }
        // The focused window is on the current workspace by definition.
        const a = ToplevelManager.activeToplevel;
        if (!hide && a && !a.minimized && (a.maximized || a.fullscreen))
            hide = true;
        shouldHide = hide;
    }

    function apply(hide) {
        const bars = SettingsData.barConfigs || [];
        for (const b of bars) {
            if (!b || b.dot === true)
                continue;
            if ((b.autoHide ?? false) !== hide)
                SettingsData.updateBarConfig(b.id, { "autoHide": hide });
        }
    }

    // Hide immediately; delay showing briefly so focus hand-offs don't flicker.
    onShouldHideChanged: {
        if (shouldHide) {
            showDebounce.stop();
            apply(true);
        } else {
            showDebounce.restart();
        }
    }

    Timer {
        id: showDebounce
        interval: 120
        onTriggered: root.apply(root.shouldHide)
    }

    Connections {
        target: ToplevelManager
        function onActiveToplevelChanged() {
            root.assign(ToplevelManager.activeToplevel);
            root.recompute();
        }
    }

    onCurrentWsChanged: recompute()

    // Watch every window's state and catch new windows as they appear.
    Instantiator {
        model: ToplevelManager.toplevels
        delegate: Connections {
            required property var modelData
            target: modelData
            function onMaximizedChanged() { root.recompute(); }
            function onFullscreenChanged() { root.recompute(); }
            function onMinimizedChanged() { root.recompute(); }
            function onActivatedChanged() {
                if (modelData.activated)
                    root.assign(modelData);
                root.recompute();
            }
        }
        onObjectAdded: (index, object) => {
            if (root.ready)
                root.assign(object.modelData);
            root.recompute();
        }
        onObjectRemoved: (index, object) => {
            root.membership.delete(object.modelData);
            root.recompute();
        }
    }

    // Windows present at startup are not auto-assigned (their workspace is unknown).
    property bool ready: false
    Component.onCompleted: {
        assign(ToplevelManager.activeToplevel);
        ready = true;
        recompute();
        apply(shouldHide);
    }
}
