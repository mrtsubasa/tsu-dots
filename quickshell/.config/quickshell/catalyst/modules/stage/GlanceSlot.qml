pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.rice
import qs.kit

// Widget ajouté par l'utilisateur dans le Glance : n'importe quel widget du
// bureau (perso, notes, minuteur…) chargé dans une tuile. En mode édition :
// tremblement léger, retirer (⊖), déplacer (‹ ›), demi / pleine largeur.
GlanceTile {
    id: slot
    required property string wid
    property bool editing: false
    property real rowWidth: 600

    readonly property var entry: WidgetStore.get(wid)
    readonly property bool full: !!(entry.props && entry.props.span === "full")
    readonly property var registry: ({
        clock: "WidgetClock.qml", sys: "WidgetSys.qml", rings: "WidgetRings.qml",
        mediaOrbit: "WidgetMediaOrbit.qml", focus: "WidgetFocus.qml", notes: "WidgetNotes.qml",
        launch: "WidgetLaunch.qml", image: "WidgetImage.qml", cava: "WidgetCava.qml",
        net: "WidgetNet.qml", gpu: "WidgetGpu.qml", silverwolf: "WidgetSilverWolf.qml",
        companion: "WidgetCompanion.qml", calendar: "WidgetCalendar.qml",
        weather: "WidgetWeather.qml", media: "WidgetMedia.qml"
    })

    width: full ? rowWidth : (rowWidth - 12) / 2
    height: entry.h
    pad: 16

    // tremblement façon iOS en édition
    rotation: 0
    SequentialAnimation on rotation {
        running: slot.editing && !Motion.reduced
        loops: Animation.Infinite
        onRunningChanged: if (!running) slot.rotation = 0
        NumberAnimation { to: 0.5; duration: 130; easing.type: Easing.InOutSine }
        NumberAnimation { to: -0.5; duration: 260; easing.type: Easing.InOutSine }
        NumberAnimation { to: 0; duration: 130; easing.type: Easing.InOutSine }
    }

    Loader {
        anchors.fill: parent
        source: "../widgets/" + (slot.registry[slot.entry.type] || "WidgetClock.qml")
        onLoaded: if (item) item.wid = slot.wid
        // en édition le widget ne capte pas les clics
        enabled: !slot.editing
    }

    // ---- commandes d'édition ----
    Rectangle {
        visible: slot.editing
        x: -slot.pad - 8
        y: -slot.pad - 8
        z: 10
        width: 26
        height: 26
        radius: 13
        color: rmHover.containsMouse ? Theme.error : Theme.s4
        border.width: 1
        border.color: Qt.alpha(Theme.text, 0.25)
        Icon { anchors.centerIn: parent; name: "remove"; size: 18; color: Theme.text }
        MouseArea {
            id: rmHover
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: WidgetStore.remove(slot.wid)
        }
    }

    Rectangle {
        visible: slot.editing
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        width: tools.implicitWidth + 8
        height: 30
        radius: 15
        color: Qt.alpha(Theme.s3, 0.95)
        border.width: 1
        border.color: Theme.border
        RowLayout {
            id: tools
            anchors.centerIn: parent
            spacing: 0
            IconButton { size: 26; icon: "chevron_left"; tooltip: "Avant"; onClicked: WidgetStore.moveGlance(slot.wid, -1) }
            IconButton {
                size: 26
                icon: slot.full ? "close_fullscreen" : "open_in_full"
                tooltip: slot.full ? "Demi-largeur" : "Pleine largeur"
                onClicked: WidgetStore.setProps(slot.wid, { span: slot.full ? "half" : "full" })
            }
            IconButton { size: 26; icon: "chevron_right"; tooltip: "Après"; onClicked: WidgetStore.moveGlance(slot.wid, 1) }
        }
    }
}
