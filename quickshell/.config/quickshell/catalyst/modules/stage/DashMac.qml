pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.rice
import qs.kit

// Glance des thèmes verre : widgets macOS flottants (chacun son flou), sans
// cadre commun. En-tête horloge, calendrier, ressources, lecteur, météo, puis
// les widgets ajoutés par l'utilisateur (« Modifier les widgets »).
// Les autres thèmes gardent DashPanel.
FocusScope {
    id: root
    property real maxHeight: 900
    property bool editing: false

    implicitWidth: 760
    implicitHeight: Math.min(maxHeight, col.implicitHeight + 24)

    readonly property date now: SysInfo.now

    // télémétrie rapide tant que c'est affiché (comme DashPanel)
    property bool _fast: false
    function _watch(on) {
        if (on === _fast)
            return;
        _fast = on;
        SysInfo.fastUsers = Math.max(0, SysInfo.fastUsers + (on ? 1 : -1));
        Gpu.users = Math.max(0, Gpu.users + (on ? 1 : -1));
    }
    onVisibleChanged: {
        _watch(visible);
        if (!visible)
            editing = false;
        else
            followOpen();
    }
    Component.onCompleted: {
        _watch(visible);
        followOpen();
    }
    Component.onDestruction: _watch(false)

    Keys.onEscapePressed: event => {
        if (editing) {
            editing = false;
            event.accepted = true;
        } else {
            event.accepted = false;
        }
    }

    function greet() {
        const h = now.getHours();
        if (h < 6) return "Bonne nuit";
        if (h < 12) return "Bonjour";
        if (h < 18) return "Bon après-midi";
        return "Bonsoir";
    }
    function isoWeek(d) {
        const t = new Date(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()));
        const day = (t.getUTCDay() + 6) % 7;
        t.setUTCDate(t.getUTCDate() - day + 3);
        const first = new Date(Date.UTC(t.getUTCFullYear(), 0, 4));
        return 1 + Math.round(((t - first) / 86400000 - 3 + ((first.getUTCDay() + 6) % 7)) / 7);
    }
    readonly property real dayFrac: (now.getHours() * 3600 + now.getMinutes() * 60 + now.getSeconds()) / 86400

    // régions de flou (une par tuile), lues par Stage. Quickshell ne suit pas
    // les sous-régions : on recalcule leurs rectangles et on republie un
    // nouveau tableau au défilement, pendant l'ouverture et à chaque relayout.
    property var blurRegions: [fallbackBlur]
    property Region fallbackBlur: Region { x: 0; y: 0; width: 1; height: 1 }
    property Region editBlur: Region { x: 0; y: 0; width: 1; height: 1; radius: 16 }

    function tiles() {
        const out = [head, cal, res, media, weather, gallery];
        for (let i = 0; i < slots.count; i++) {
            const s = slots.itemAt(i);
            if (s)
                out.push(s);
        }
        return out;
    }
    function syncBlur() {
        const list = tiles();
        const out = [fallbackBlur];
        for (let i = 0; i < list.length; i++) {
            list[i].syncBlur();
            out.push(list[i].blur);
        }
        const p = editBtn.mapToItem(null, 0, 0);
        const v = flick.mapToItem(null, 0, flick.height);
        const vis = Tokens.glassBlur && p.y + editBtn.height <= v.y;
        editBlur.x = vis ? Math.round(p.x) : 0;
        editBlur.y = vis ? Math.round(p.y) : 0;
        editBlur.width = vis ? editBtn.width : 1;
        editBlur.height = vis ? editBtn.height : 1;
        out.push(editBlur);
        blurRegions = out;
    }
    // regroupe les demandes d'une même frame
    Timer { id: blurLater; interval: 0; onTriggered: root.syncBlur() }
    function queueBlur() { blurLater.restart(); }
    // suit l'animation d'ouverture (glissement + ressort), puis s'arrête
    Timer {
        id: follow
        property int n: 0
        interval: 32
        repeat: true
        onTriggered: {
            root.syncBlur();
            if (++n > 22)
                stop();
        }
    }
    function followOpen() {
        flick.contentY = 0;
        follow.n = 0;
        follow.restart();
    }
    Connections {
        target: WidgetStore
        function onItemsChanged() { root.queueBlur(); }
    }
    onWidthChanged: queueBlur()
    onHeightChanged: queueBlur()
    onEditingChanged: queueBlur()

    // types proposés à l'ajout : tout sauf ce que le Glance montre déjà
    readonly property var addable: WidgetStore.types.filter(t => ["calendar", "weather", "media", "rings"].indexOf(t.type) < 0)

    Flickable {
        id: flick
        anchors.fill: parent
        contentWidth: width
        contentHeight: col.implicitHeight + 24
        interactive: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        onContentYChanged: root.syncBlur()

        ColumnLayout {
            id: col
            x: 12
            y: 12
            width: flick.width - 24
            spacing: 12
            onImplicitHeightChanged: root.queueBlur()

            // ---- en-tête ----
            GlanceTile {
                id: head
                clipTo: flick
                Layout.fillWidth: true
                Layout.preferredHeight: 112
                pad: 18

                RowLayout {
                    anchors.fill: parent
                    spacing: 16

                    Item {
                        Layout.preferredWidth: 68
                        Layout.preferredHeight: 68
                        Ring {
                            anchors.centerIn: parent
                            size: 68
                            value: root.dayFrac
                            thickness: 3
                            tone: Theme.accent
                            alert: false
                        }
                        Avatar {
                            anchors.centerIn: parent
                            width: 56
                            height: 56
                        }
                    }

                    ColumnLayout {
                        spacing: 0
                        Txt { role: "caption"; color: Theme.textSub; text: root.greet() + ", " + Identity.userName }
                        Text {
                            text: Qt.formatTime(root.now, "HH:mm")
                            color: Theme.text
                            font.family: Theme.displayFont
                            font.pixelSize: 46
                            font.weight: Font.Light
                            font.letterSpacing: -1.5
                            font.features: ({ "tnum": 1 })
                        }
                        Txt {
                            role: "caption"
                            color: Theme.textSub
                            text: {
                                const s = Qt.locale().toString(root.now, "dddd d MMMM");
                                return s.charAt(0).toUpperCase() + s.slice(1) + " · semaine " + root.isoWeek(root.now);
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    ColumnLayout {
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 4
                        Txt { Layout.alignment: Qt.AlignRight; role: "label"; strong: true; text: Identity.hostName }
                        Txt { Layout.alignment: Qt.AlignRight; role: "caption"; color: Theme.textSub; text: "Allumé depuis " + (Identity.uptimeText || SysInfo.uptime) }
                        Txt { Layout.alignment: Qt.AlignRight; role: "caption"; color: Theme.textFaint; text: Identity.wmText + (Identity.osText ? " · " + Identity.osText : "") }
                    }
                }
            }

            // ---- calendrier + ressources ----
            RowLayout {
                Layout.fillWidth: true
                spacing: 12
                GlanceCalendar {
                    id: cal
                clipTo: flick
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 236
                }
                GlanceResources {
                    id: res
                clipTo: flick
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 236
                }
            }

            // ---- lecteur + météo ----
            RowLayout {
                Layout.fillWidth: true
                spacing: 12
                GlanceMedia {
                    id: media
                clipTo: flick
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 214
                }
                GlanceWeather {
                    id: weather
                clipTo: flick
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 214
                }
            }

            // ---- widgets de l'utilisateur ----
            Flow {
                id: flow
                Layout.fillWidth: true
                Layout.topMargin: root.editing ? 6 : 0
                visible: WidgetStore.glanceItems.length > 0
                spacing: 12
                Repeater {
                    id: slots
                    model: WidgetStore.glanceItems.map(i => i.id)
                    onCountChanged: root.queueBlur()
                    GlanceSlot {
                        required property string modelData
                        wid: modelData
                        clipTo: flick
                        editing: root.editing
                        rowWidth: flow.width
                    }
                }
            }

            // ---- galerie d'ajout (mode édition) ----
            GlanceTile {
                id: gallery
                clipTo: flick
                Layout.fillWidth: true
                Layout.preferredHeight: galleryCol.implicitHeight + 32
                visible: root.editing
                pad: 16

                ColumnLayout {
                    id: galleryCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    spacing: 10
                    Txt { role: "label"; strong: true; text: "Ajouter un widget" }
                    Flow {
                        Layout.fillWidth: true
                        spacing: 8
                        Repeater {
                            model: root.addable
                            Rectangle {
                                id: chip
                                required property var modelData
                                width: chipRow.implicitWidth + 24
                                height: 34
                                radius: 17
                                color: chipHover.hovered ? Tokens.groupFillHi : Tokens.groupFill
                                border.width: 1
                                border.color: Theme.border
                                RowLayout {
                                    id: chipRow
                                    anchors.centerIn: parent
                                    spacing: 6
                                    Icon { name: chip.modelData.icon; size: 16; color: Theme.accent }
                                    Txt { role: "label"; text: chip.modelData.label }
                                    Icon { name: "add"; size: 14; color: Theme.textSub }
                                }
                                HoverHandler { id: chipHover; cursorShape: Qt.PointingHandCursor }
                                TapHandler { onTapped: WidgetStore.addGlance(chip.modelData.type) }
                            }
                        }
                    }
                }
            }

            // ---- pied : modifier / terminé ----
            Rectangle {
                id: editBtn
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: editLbl.implicitWidth + 32
                implicitHeight: 32
                radius: 16
                color: root.editing ? Theme.accent : (editHover.hovered ? Tokens.groupFillHi : Tokens.groupFill)
                border.width: root.editing ? 0 : 1
                border.color: Theme.border
                Txt {
                    id: editLbl
                    anchors.centerIn: parent
                    role: "label"
                    strong: root.editing
                    color: root.editing ? Theme.onAccent : Theme.text
                    text: root.editing ? "Terminé" : "Modifier les widgets"
                }
                HoverHandler { id: editHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: root.editing = !root.editing }
            }
        }
    }
}
