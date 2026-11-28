import QtQuick
import Quickshell
import qs.rice
import qs.kit

// KAIROS : lance le client API natif (~/Projets/kairos). Masquable (bar.json).
BarItem {
    id: root
    property var barWin: null
    want: BarCfg.on("kairos")
    tooltip: "KAIROS — client API"
    padX: 8
    spacing: 6
    onClicked: Launch.app([Quickshell.env("HOME") + "/.local/bin/kairos"], "kairos")

    Icon {
        anchors.verticalCenter: parent.verticalCenter
        name: "api"
        size: 16
        color: root.hovered ? Theme.accent : Theme.textSub
    }
}
