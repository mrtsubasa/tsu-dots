pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root

    property bool locked: false

    onLockedChanged: if (locked) {
        PanelService.hide();
    }

    Process {
        id: probe
        running: false
        // pidof seul (sans shell) : code 0 = un verrou tourne
        command: ["pidof", "-q", "hyprlock", "swaylock", "waylock"]
        onExited: code => {
            const want = code === 0;
            if (root.locked !== want)
                root.locked = want;
        }
    }

    Timer {
        interval: 3000
        repeat: true
        running: true
        onTriggered: if (!probe.running)
            probe.running = true;
    }

    Component.onCompleted: probe.running = true
}
