import QtQuick
import Quickshell
import qs.rice
import qs.kit

// Horloge centrale : heure (Space Grotesk, chiffres tabulaires) + date
// courte. Clic = dashboard (profil, calendrier, ressources, média, météo) ;
// clic droit = copie date/heure ISO.
BarItem {
    id: root

    property var barWin: null
    padX: 12
    spacing: 8
    active: PanelService.active === "glance" && PanelService.outputName === (barWin ? barWin.outputName : "")

    onClicked: mouse => {
        if (mouse.button === Qt.RightButton)
            Quickshell.execDetached(["sh", "-c", "date '+%Y-%m-%d %H:%M:%S' | tr -d '\\n' | wl-copy"]);
        else
            PanelService.openAt("glance", root.barWin, root);
    }

    // thèmes verre : date puis heure dans la même police, façon macOS
    Text {
        visible: Tokens.glassBlur
        anchors.verticalCenter: parent.verticalCenter
        text: Qt.locale().toString(SysInfo.now, "ddd d MMM").replace(/(\S+)\s(\d+)\s(\S+)/, "$1. $2 $3") .replace(/\.\./g, ".") + "  " + SysInfo.clock
        color: Theme.text
        font.family: Theme.uiFont
        font.pixelSize: 13
        font.weight: Font.DemiBold
        font.features: ({ "tnum": 1 })
    }

    Text {
        visible: !Tokens.glassBlur
        anchors.verticalCenter: parent.verticalCenter
        text: SysInfo.clock
        color: Theme.text
        font.family: Theme.displayFont
        font.pixelSize: 15
        font.weight: Font.Medium
        font.features: ({ "tnum": 1 })
    }

    Rectangle {
        visible: !Tokens.glassBlur
        anchors.verticalCenter: parent.verticalCenter
        width: 3
        height: 3
        radius: 1.5
        color: Theme.accent
        opacity: 0.8
    }

    Text {
        visible: !Tokens.glassBlur
        anchors.verticalCenter: parent.verticalCenter
        text: {
            const s = Qt.locale().toString(SysInfo.now, "ddd d MMM");
            return s.replace(/\./g, "");
        }
        color: Theme.textSub
        font.family: Theme.uiFont
        font.pixelSize: 12
        font.weight: Font.Medium
    }
}
