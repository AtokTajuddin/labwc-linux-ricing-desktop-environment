import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Modules.Plugins

// Pomodoro timer for the DMS bar.
//
// Left click opens the panel (timer, controls, settings), right click starts/pauses.
// Timer state and settings live in plugin global variables so every bar instance
// (one per monitor) shows the same timer, and are saved with savePluginData so a
// running timer survives a DMS restart. The timer stores an absolute end time, so
// it stays correct across suspend and restarts.
PluginComponent {
    id: root

    readonly property string pid: "pomodoro"
    readonly property var defaults: ({
            "focus": 25,
            "shortBreak": 5,
            "longBreak": 15,
            "rounds": 4,
            "autoBreaks": true,
            "autoFocus": false,
            "notify": true,
            "sound": true
        })
    readonly property var phases: ["focus", "shortBreak", "longBreak"]
    readonly property var phaseLabels: ({
            "focus": "Focus",
            "shortBreak": "Short break",
            "longBreak": "Long break"
        })
    readonly property var phaseIcons: ({
            "focus": "timer",
            "shortBreak": "coffee",
            "longBreak": "self_improvement"
        })

    property var config: defaults
    property var st: freshState()
    property real now: Date.now()

    readonly property real totalMs: durationMs(st.phase)
    readonly property bool idle: !st.running && !(st.remainingMs >= 0)
    readonly property real remainingMs: st.running ? Math.max(0, st.endAt - now) : (st.remainingMs >= 0 ? st.remainingMs : totalMs)
    readonly property real progress: idle ? 0 : Math.min(1, Math.max(0, 1 - remainingMs / totalMs))
    readonly property bool onBreak: st.phase !== "focus"
    readonly property color accent: onBreak ? Theme.tertiary : Theme.primary
    readonly property int doneToday: st.doneDate === today() ? st.done : 0

    function today() {
        return Qt.formatDate(new Date(), "yyyy-MM-dd");
    }

    function freshState() {
        return {
            "phase": "focus",
            "running": false,
            "endAt": 0,
            "remainingMs": -1,
            "round": 0,
            "done": 0,
            "doneDate": today()
        };
    }

    function durationMs(phase) {
        return Math.max(1, Number(config[phase]) || defaults[phase]) * 60000;
    }

    function fmt(ms) {
        const t = Math.ceil(ms / 1000);
        const m = Math.floor(t / 60);
        const s = t % 60;
        return (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s;
    }

    // Read the shared state; the first instance seeds it from the saved settings.
    function pull() {
        let c = PluginService.getGlobalVar(pid, "config", null);
        if (!c) {
            c = Object.assign({}, defaults, PluginService.loadPluginData(pid, "config", {}) || {});
            PluginService.setGlobalVar(pid, "config", c);
        }
        let s = PluginService.getGlobalVar(pid, "state", null);
        if (!s) {
            s = Object.assign(freshState(), PluginService.loadPluginData(pid, "state", {}) || {});
            PluginService.setGlobalVar(pid, "state", s);
        }
        config = c;
        st = s;
        now = Date.now();
    }

    function setState(patch) {
        const s = Object.assign({}, st, patch);
        st = s;
        PluginService.setGlobalVar(pid, "state", s);
        PluginService.savePluginData(pid, "state", s);
    }

    function setConfig(patch) {
        const c = Object.assign({}, config, patch);
        config = c;
        PluginService.setGlobalVar(pid, "config", c);
        PluginService.savePluginData(pid, "config", c);
    }

    function start() {
        if (st.running)
            return;
        setState({
            "running": true,
            "endAt": Date.now() + remainingMs,
            "remainingMs": -1
        });
    }

    function pause() {
        if (!st.running)
            return;
        setState({
            "running": false,
            "remainingMs": Math.max(0, st.endAt - Date.now())
        });
    }

    function toggle() {
        st.running ? pause() : start();
    }

    function reset() {
        setState({
            "running": false,
            "endAt": 0,
            "remainingMs": -1
        });
    }

    function selectPhase(phase) {
        if (phase === st.phase)
            return;
        setState({
            "phase": phase,
            "running": false,
            "endAt": 0,
            "remainingMs": -1
        });
    }

    // Move to the next phase. completed = the phase ran to the end (counts toward today).
    function advance(completed) {
        const d = today();
        let done = st.doneDate === d ? st.done : 0;
        let patch;
        if (st.phase === "focus") {
            const round = st.round + 1;
            if (completed)
                done += 1;
            patch = {
                "phase": round >= config.rounds ? "longBreak" : "shortBreak",
                "round": round
            };
        } else {
            patch = {
                "phase": "focus",
                "round": st.phase === "longBreak" ? 0 : st.round
            };
        }
        const auto = patch.phase === "focus" ? config.autoFocus : config.autoBreaks;
        setState(Object.assign(patch, {
            "done": done,
            "doneDate": d,
            "running": auto,
            "endAt": auto ? Date.now() + durationMs(patch.phase) : 0,
            "remainingMs": -1
        }));
    }

    function skip() {
        advance(false);
    }

    // Called by every instance's tick; only the first one to see this end time acts.
    function complete(endAt) {
        const s = PluginService.getGlobalVar(pid, "state", null);
        if (!s || !s.running || s.endAt !== endAt)
            return;
        st = s;
        const finished = s.phase;
        advance(true);
        alert(finished);
    }

    function alert(finished) {
        const next = phaseLabels[st.phase].toLowerCase();
        const title = finished === "focus" ? "Focus session done" : "Break is over";
        let body = finished === "focus" ? "Time for a " + next + ". " + doneToday + " focus session" + (doneToday === 1 ? "" : "s") + " today." : "Back to focus.";
        if (!st.running)
            body += " Click the timer to start.";
        if (config.notify)
            Quickshell.execDetached(["notify-send", "-a", "Pomodoro", "-i", "alarm-clock", title, body]);
        if (config.sound) {
            const snd = "/usr/share/sounds/freedesktop/stereo/" + (finished === "focus" ? "complete.oga" : "bell.oga");
            Quickshell.execDetached(["sh", "-c", "pw-play \"$1\" 2>/dev/null || paplay \"$1\" 2>/dev/null", "pomodoro-sound", snd]);
        }
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.st.running
        triggeredOnStart: true
        onTriggered: {
            root.now = Date.now();
            if (root.st.running && root.st.endAt > 0 && root.now >= root.st.endAt)
                root.complete(root.st.endAt);
        }
    }

    Connections {
        target: PluginService
        function onGlobalVarChanged(pluginId, varName) {
            if (pluginId !== root.pid)
                return;
            if (varName === "ipcOwner")
                root.claimIpc();
            else
                root.pull();
        }
    }

    // One instance owns the IPC target (several bars would register it twice):
    //   dms ipc call pomodoro toggle|start|pause|reset|skip|status
    readonly property string instanceToken: Math.random().toString(36).slice(2)
    property bool ipcOwner: false

    // Ownership is a lease renewed every 5 s, so a bar torn down without running its
    // destruction handler (shell reload) cannot keep the IPC target forever.
    function claimIpc() {
        const o = PluginService.getGlobalVar(pid, "ipcOwner", null);
        const fresh = o && o.token && Date.now() - o.ts < 15000;
        if (fresh && o.token !== instanceToken) {
            ipcOwner = false;
            return;
        }
        ipcOwner = true;
        if (!o || o.token !== instanceToken || Date.now() - o.ts > 4000)
            PluginService.setGlobalVar(pid, "ipcOwner", {
                "token": instanceToken,
                "ts": Date.now()
            });
    }

    Timer {
        interval: 5000
        repeat: true
        running: true
        onTriggered: root.claimIpc()
    }

    IpcHandler {
        target: "pomodoro"
        enabled: root.ipcOwner

        function toggle(): string {
            root.toggle();
            return root.status();
        }
        function start(): string {
            root.start();
            return root.status();
        }
        function pause(): string {
            root.pause();
            return root.status();
        }
        function reset(): string {
            root.reset();
            return root.status();
        }
        function skip(): string {
            root.skip();
            return root.status();
        }
        function status(): string {
            return root.status();
        }
    }

    function status() {
        return root.phaseLabels[root.st.phase] + " " + (root.st.running ? "running" : root.idle ? "idle" : "paused") + " " + root.fmt(root.st.running ? Math.max(0, root.st.endAt - Date.now()) : root.remainingMs) + " round " + root.st.round + "/" + root.config.rounds + " done today " + root.doneToday;
    }

    Component.onCompleted: {
        pull();
        claimIpc();
    }
    Component.onDestruction: {
        if (ipcOwner)
            PluginService.setGlobalVar(pid, "ipcOwner", null);
    }

    pillRightClickAction: () => root.toggle()

    horizontalBarPill: Component {
        Row {
            spacing: Theme.spacingXS

            Item {
                width: root.iconSize
                height: root.iconSize
                anchors.verticalCenter: parent.verticalCenter

                DRingGauge {
                    anchors.fill: parent
                    visible: !root.idle
                    value: root.progress
                    strokeWidth: 2
                    ringColor: root.accent
                    animated: false
                }

                DIcon {
                    anchors.centerIn: parent
                    name: root.phaseIcons[root.st.phase]
                    size: root.idle ? root.iconSize : root.iconSize - 8
                    color: root.st.running ? root.accent : Theme.surfaceText
                    filled: root.st.running
                }
            }

            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: root.fmt(root.remainingMs)
                font.pixelSize: Theme.fontSizeMedium
                font.features: {
                    "tnum": 1
                }
                color: root.st.running ? Theme.surfaceText : Theme.surfaceVariantText
            }
        }
    }

    verticalBarPill: Component {
        Column {
            spacing: 2

            DIcon {
                anchors.horizontalCenter: parent.horizontalCenter
                name: root.phaseIcons[root.st.phase]
                size: root.iconSize
                color: root.st.running ? root.accent : Theme.surfaceText
                filled: root.st.running
            }

            StyledText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Math.ceil(root.remainingMs / 60000)
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceVariantText
            }
        }
    }

    popoutWidth: 380
    popoutHeight: 860

    popoutContent: Component {
        PopoutComponent {
            headerText: "Pomodoro"
            detailsText: root.doneToday + " focus session" + (root.doneToday === 1 ? "" : "s") + " today"

            Column {
                width: parent.width
                spacing: Theme.spacingL

                DButtonGroup {
                    anchors.horizontalCenter: parent.horizontalCenter
                    size: "small"
                    checkEnabled: false
                    model: root.phases.map(p => root.phaseLabels[p])
                    currentIndex: root.phases.indexOf(root.st.phase)
                    onSelectionChanged: (index, selected) => {
                        if (selected)
                            root.selectPhase(root.phases[index]);
                    }
                }

                Item {
                    width: 196
                    height: 196
                    anchors.horizontalCenter: parent.horizontalCenter

                    DRingGauge {
                        anchors.fill: parent
                        value: root.progress
                        strokeWidth: 10
                        trackGap: 4
                        ringColor: root.accent
                    }

                    Column {
                        anchors.centerIn: parent
                        spacing: Theme.spacingXS

                        StyledText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: root.fmt(root.remainingMs)
                            font.pixelSize: 44
                            font.weight: Font.Medium
                            font.features: {
                                "tnum": 1
                            }
                            color: Theme.surfaceText
                        }

                        StyledText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: root.phaseLabels[root.st.phase] + (root.st.running ? "" : root.idle ? "" : " · paused")
                            font.pixelSize: Theme.fontSizeMedium
                            color: root.accent
                        }

                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 6
                            topPadding: Theme.spacingXS

                            Repeater {
                                model: root.config.rounds

                                Rectangle {
                                    required property int index
                                    width: 8
                                    height: 8
                                    radius: 4
                                    color: index < root.st.round ? root.accent : Theme.withAlpha(Theme.surfaceText, 0.2)
                                }
                            }
                        }
                    }
                }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: Theme.spacingM

                    DIconButton {
                        anchors.verticalCenter: parent.verticalCenter
                        iconName: "restart_alt"
                        tooltipText: "Reset"
                        onClicked: root.reset()
                    }

                    DButton {
                        anchors.verticalCenter: parent.verticalCenter
                        minimumWidth: 128
                        iconName: root.st.running ? "pause" : "play_arrow"
                        text: root.st.running ? "Pause" : root.idle ? "Start" : "Resume"
                        onClicked: root.toggle()
                    }

                    DIconButton {
                        anchors.verticalCenter: parent.verticalCenter
                        iconName: "skip_next"
                        tooltipText: "Skip to next phase"
                        onClicked: root.skip()
                    }
                }

                StyledRect {
                    width: parent.width
                    height: settingsColumn.implicitHeight + Theme.spacingM * 2
                    radius: Theme.cornerRadius
                    color: Theme.cardSurface

                    Column {
                        id: settingsColumn
                        x: Theme.spacingM
                        y: Theme.spacingM
                        width: parent.width - Theme.spacingM * 2
                        spacing: Theme.spacingS

                        StepRow {
                            label: "Focus"
                            key: "focus"
                            unit: " min"
                            step: 5
                            min: 5
                            max: 120
                        }
                        StepRow {
                            label: "Short break"
                            key: "shortBreak"
                            unit: " min"
                            step: 1
                            min: 1
                            max: 30
                        }
                        StepRow {
                            label: "Long break"
                            key: "longBreak"
                            unit: " min"
                            step: 5
                            min: 5
                            max: 60
                        }
                        StepRow {
                            label: "Long break after"
                            key: "rounds"
                            unit: " focus"
                            step: 1
                            min: 2
                            max: 8
                        }

                        DToggle {
                            width: parent.width
                            text: "Auto-start breaks"
                            checked: root.config.autoBreaks
                            onToggled: checked => root.setConfig({
                                    "autoBreaks": checked
                                })
                        }
                        DToggle {
                            width: parent.width
                            text: "Auto-start focus"
                            checked: root.config.autoFocus
                            onToggled: checked => root.setConfig({
                                    "autoFocus": checked
                                })
                        }
                        DToggle {
                            width: parent.width
                            text: "Notification"
                            checked: root.config.notify
                            onToggled: checked => root.setConfig({
                                    "notify": checked
                                })
                        }
                        DToggle {
                            width: parent.width
                            text: "Sound"
                            checked: root.config.sound
                            onToggled: checked => root.setConfig({
                                    "sound": checked
                                })
                        }
                    }
                }
            }
        }
    }

    component StepRow: Item {
        id: stepRow
        property string label
        property string key
        property string unit
        property int step: 1
        property int min: 1
        property int max: 60
        readonly property int value: Number(root.config[key]) || root.defaults[key]

        width: parent ? parent.width : 0
        height: controls.height

        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            text: stepRow.label
            font.pixelSize: Theme.fontSizeMedium
            color: Theme.surfaceText
        }

        Row {
            id: controls
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.spacingXS

            DIconButton {
                anchors.verticalCenter: parent.verticalCenter
                iconName: "remove"
                enabled: stepRow.value > stepRow.min
                opacity: enabled ? 1 : 0.4
                onClicked: root.setConfig({
                    [stepRow.key]: Math.max(stepRow.min, stepRow.value - stepRow.step)
                })
            }

            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                width: 64
                horizontalAlignment: Text.AlignHCenter
                text: stepRow.value + stepRow.unit
                font.pixelSize: Theme.fontSizeMedium
                font.features: {
                    "tnum": 1
                }
                color: Theme.surfaceText
            }

            DIconButton {
                anchors.verticalCenter: parent.verticalCenter
                iconName: "add"
                enabled: stepRow.value < stepRow.max
                opacity: enabled ? 1 : 0.4
                onClicked: root.setConfig({
                    [stepRow.key]: Math.min(stepRow.max, stepRow.value + stepRow.step)
                })
            }
        }
    }
}
