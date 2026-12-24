pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.rice
import qs.kit

// Éditeur de scène caméra : aperçu en direct, calques déplaçables, choix des
// sources (webcam, écrans, images) et filtre/réglages par calque. Toute
// modification est appliquée à chaud par cam_scene.py.
ColumnLayout {
    id: root
    spacing: 12

    readonly property var sel: Cam.layer(Cam.selected)

    function snap(v) {
        for (const s of [0, 0.5, 1])
            if (Math.abs(v - s) < 0.012)
                return s;
        return v;
    }

    // ---- diffusion ----
    Button {
        Layout.fillWidth: true
        variant: Cam.sceneOn ? "secondary" : "primary"
        icon: Cam.sceneOn ? "stop_circle" : "play_arrow"
        text: Cam.sceneOn ? "Arrêter la scène" : "Diffuser cette scène"
        onClicked: Cam.sceneOn ? Cam.stop() : Cam.start("scene")
    }

    // ---- aperçu + calques ----
    Rectangle {
        id: canvas
        Layout.fillWidth: true
        Layout.preferredHeight: width * 9 / 16
        radius: Tokens.rLg
        color: Qt.alpha(Theme.text, 0.05)
        border.width: 1
        border.color: Qt.alpha(Theme.text, 0.08)
        clip: true

        // flux en direct de la caméra virtuelle pendant la diffusion
        CamLive {
            anchors.fill: parent
            radius: canvas.radius
            fillMode: 2 // VideoOutput.Stretch : le canevas est déjà en 16:9
            want: Cam.sceneOn
        }

        Repeater {
            model: Cam.layerIds
            Item {
                id: box
                required property string modelData
                readonly property var l: Cam.layer(modelData)
                readonly property bool isSel: Cam.selected === modelData
                visible: l !== null && l.visible !== false
                x: l ? l.x * canvas.width : 0
                y: l ? l.y * canvas.height : 0
                width: l ? l.w * canvas.width : 0
                height: l ? l.h * canvas.height : 0
                z: Cam.layerIds.indexOf(modelData) + (isSel ? 100 : 0)

                Rectangle {
                    anchors.fill: parent
                    radius: box.l ? box.l.radius * Math.min(width, height) : 0
                    color: Cam.sceneOn ? "transparent" : Qt.alpha(Theme.accent, box.isSel ? 0.22 : 0.1)
                    border.width: box.isSel ? 2 : 1
                    border.color: box.isSel ? Theme.accent : Qt.alpha(Theme.text, Cam.sceneOn ? 0.25 : 0.4)
                }
                Rectangle {
                    visible: (!Cam.sceneOn || box.isSel) && box.width > 54 && box.height > 26
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.margins: 5
                    width: Math.min(tagTxt.implicitWidth + 30, box.width - 10)
                    height: 20
                    radius: 10
                    color: box.isSel ? Theme.accent : Qt.rgba(0, 0, 0, 0.45)
                    Row {
                        id: tagRow
                        anchors.verticalCenter: parent.verticalCenter
                        x: 7
                        spacing: 4
                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: box.l ? Cam.sourceIcon(box.l.source) : ""
                            size: 12
                            color: box.isSel ? Theme.onAccent : "white"
                        }
                        Text {
                            id: tagTxt
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.max(0, Math.min(implicitWidth, box.width - 40))
                            elide: Text.ElideRight
                            text: box.l ? Cam.sourceLabel(box.l.source).replace("Widget · ", "") : ""
                            font.family: Theme.uiFont
                            font.pixelSize: 10
                            font.weight: Font.Medium
                            color: box.isSel ? Theme.onAccent : "white"
                        }
                    }
                }
                // déplacement (avec aimantation bords/centre)
                MouseArea {
                    anchors.fill: parent
                    preventStealing: true
                    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    property real grabX: 0
                    property real grabY: 0
                    onPressed: mouse => {
                        Cam.selected = box.modelData;
                        grabX = mouse.x / canvas.width;
                        grabY = mouse.y / canvas.height;
                    }
                    onPositionChanged: mouse => {
                        if (!pressed) return;
                        const p = mapToItem(canvas, mouse.x, mouse.y);
                        let nx = p.x / canvas.width - grabX;
                        let ny = p.y / canvas.height - grabY;
                        const sx = root.snap(nx + box.l.w) - box.l.w;
                        const sy = root.snap(ny + box.l.h) - box.l.h;
                        nx = root.snap(nx) !== nx ? root.snap(nx) : sx;
                        ny = root.snap(ny) !== ny ? root.snap(ny) : sy;
                        Cam.updateLayer(box.modelData, { x: nx, y: ny });
                    }
                }
                // redimensionnement (coin bas-droit)
                Rectangle {
                    visible: box.isSel
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    width: 14
                    height: 14
                    radius: 3
                    color: Theme.accent
                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -4
                        preventStealing: true
                        cursorShape: Qt.SizeFDiagCursor
                        onPositionChanged: mouse => {
                            if (!pressed) return;
                            const p = mapToItem(canvas, mouse.x, mouse.y);
                            Cam.updateLayer(box.modelData, {
                                w: Math.max(0.08, root.snap(p.x / canvas.width) - box.l.x),
                                h: Math.max(0.08, root.snap(p.y / canvas.height) - box.l.y)
                            });
                        }
                    }
                }
            }
        }

        Txt {
            visible: !Cam.layerIds.length
            anchors.centerIn: parent
            role: "caption"
            color: Theme.textFaint
            text: "Ajoute une source ci-dessous"
        }
    }

    // ---- dispositions rapides ----
    Txt { text: "Disposition"; role: "overline"; color: Theme.textFaint }
    Segmented {
        Layout.fillWidth: true
        compact: true
        model: [
            { id: "solo", label: "Seul" },
            { id: "pip", label: "Incrustation" },
            { id: "split", label: "Côte à côte" },
            { id: "grid", label: "Grille" }
        ]
        current: ""
        onSelected: id => Cam.arrange(id)
    }

    // ---- ajouter une source ----
    Txt { text: "Ajouter une source"; role: "overline"; color: Theme.textFaint }
    GridLayout {
        Layout.fillWidth: true
        columns: 4
        columnSpacing: 8
        rowSpacing: 8
        CamTile { Layout.fillWidth: true; Layout.preferredWidth: 1; implicitHeight: 64; icon: "videocam"; label: "Webcam"; onClicked: Cam.addLayer("cam") }
        Repeater {
            model: Cam.screens
            CamTile {
                required property string modelData
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                implicitHeight: 64
                icon: "desktop_windows"
                label: modelData
                onClicked: Cam.addLayer("screen:" + modelData)
            }
        }
        CamTile { Layout.fillWidth: true; Layout.preferredWidth: 1; implicitHeight: 64; icon: "image"; label: "Image…"; onClicked: Cam.pickLayerImage("+") }
    }
    // widgets façon Apple (overlays HTML rendus en verre réel par le compositeur)
    Txt { text: "Widgets"; role: "overline"; color: Theme.textFaint }
    GridLayout {
        Layout.fillWidth: true
        columns: 4
        columnSpacing: 8
        rowSpacing: 8
        Repeater {
            model: Cam.widgets
            CamTile {
                required property var modelData
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                implicitHeight: 64
                icon: modelData.icon
                label: modelData.label
                onClicked: Cam.addWidget(modelData.id)
            }
        }
    }

    // ---- calques (le plus haut en premier) ----
    Txt { text: "Calques"; role: "overline"; color: Theme.textFaint; visible: Cam.layerIds.length > 0 }
    Rectangle {
        visible: Cam.layerIds.length > 0
        Layout.fillWidth: true
        implicitHeight: layerCol.implicitHeight + 8
        radius: Tokens.rLg
        color: Qt.alpha(Theme.text, 0.05)
        border.width: 1
        border.color: Qt.alpha(Theme.text, 0.06)
        Column {
            id: layerCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 4
            Repeater {
                model: Cam.layerIds.slice().reverse()
                Item {
                    id: row
                    required property string modelData
                    required property int index
                    readonly property var l: Cam.layer(modelData)
                    readonly property bool isSel: Cam.selected === modelData
                    readonly property bool shown: !!l && l.visible !== false
                    width: layerCol.width
                    height: 42
                    Rectangle {
                        anchors.fill: parent
                        radius: Tokens.rMd
                        color: row.isSel ? Qt.alpha(Theme.accent, 0.18) : "transparent"
                    }
                    Rectangle {
                        visible: row.index > 0 && !row.isSel
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: 46
                        height: 1
                        color: Qt.alpha(Theme.text, 0.06)
                    }
                    StateLayer {
                        anchors.fill: parent
                        radius: Tokens.rMd
                        onClicked: Cam.selected = row.modelData
                    }
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 4
                        spacing: 8
                        Rectangle {
                            implicitWidth: 28
                            implicitHeight: 28
                            radius: 14
                            color: row.isSel ? Theme.accent : Qt.alpha(Theme.text, 0.1)
                            Icon {
                                anchors.centerIn: parent
                                name: row.l ? Cam.sourceIcon(row.l.source) : ""
                                size: 15
                                color: row.isSel ? Theme.onAccent : Theme.text
                            }
                        }
                        Txt {
                            Layout.fillWidth: true
                            role: "label"
                            font.pixelSize: 12
                            elide: Text.ElideMiddle
                            opacity: row.shown ? 1 : 0.45
                            text: row.l ? Cam.sourceLabel(row.l.source) : ""
                        }
                        IconButton {
                            size: 26
                            iconSize: 15
                            icon: row.shown ? "visibility" : "visibility_off"
                            tooltip: "Afficher / masquer"
                            onClicked: Cam.updateLayer(row.modelData, { visible: !row.shown })
                        }
                        IconButton { size: 26; iconSize: 15; icon: "keyboard_arrow_up"; tooltip: "Monter"; onClicked: Cam.moveLayer(row.modelData, 1) }
                        IconButton { size: 26; iconSize: 15; icon: "keyboard_arrow_down"; tooltip: "Descendre"; onClicked: Cam.moveLayer(row.modelData, -1) }
                        IconButton { size: 26; iconSize: 15; icon: "remove_circle"; iconColor: Theme.error; tooltip: "Retirer"; onClicked: Cam.removeLayer(row.modelData) }
                    }
                }
            }
        }
    }

    // ---- calque sélectionné ----
    ColumnLayout {
        visible: root.sel !== null
        Layout.fillWidth: true
        spacing: 8

        component Chip: Rectangle {
            id: chip
            property string label: ""
            property string iconName: ""
            property bool on: false
            signal clicked()
            implicitWidth: chipRow.implicitWidth + 22
            implicitHeight: 28
            radius: 14
            color: on ? Theme.accent : Qt.alpha(Theme.text, 0.07)
            Row {
                id: chipRow
                anchors.centerIn: parent
                spacing: 5
                Icon {
                    visible: chip.iconName.length > 0
                    anchors.verticalCenter: parent.verticalCenter
                    name: chip.iconName
                    size: 14
                    color: chip.on ? Theme.onAccent : Theme.textSub
                }
                Txt {
                    anchors.verticalCenter: parent.verticalCenter
                    role: "caption"
                    color: chip.on ? Theme.onAccent : Theme.text
                    text: chip.label
                }
            }
            StateLayer {
                anchors.fill: parent
                radius: chip.radius
                onClicked: chip.clicked()
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 4
            spacing: 8
            Icon { name: root.sel ? Cam.sourceIcon(root.sel.source) : ""; size: 16; color: Theme.accent }
            Txt {
                Layout.fillWidth: true
                role: "label"
                strong: true
                elide: Text.ElideMiddle
                text: root.sel ? Cam.sourceLabel(root.sel.source) : ""
            }
        }

        // ---- widget : ses paramètres ----
        ColumnLayout {
            id: wbox
            readonly property var w: root.sel ? Cam.widgetOf(root.sel.source) : null
            readonly property var params: root.sel && Cam.isWidget(root.sel.source) ? Cam.widgetParams(root.sel.source) : ({})
            visible: !!w
            Layout.fillWidth: true
            spacing: 8
            Txt { text: wbox.w ? "Widget · " + wbox.w.label : ""; role: "overline"; color: Theme.textFaint }
            Repeater {
                model: wbox.w ? wbox.w.params : []
                RowLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: 10
                    Txt { Layout.preferredWidth: 110; role: "label"; color: Theme.textSub; text: parent.modelData.label }
                    Field {
                        Layout.fillWidth: true
                        placeholder: "Entrée pour appliquer"
                        text: wbox.params[parent.modelData.k] || ""
                        onAccepted: value => Cam.setWidgetParam(Cam.selected, parent.modelData.k, value)
                    }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                visible: !!wbox.w && wbox.w.page === "scene"
                Txt { Layout.fillWidth: true; role: "label"; text: "Fond dégradé" }
                Toggle {
                    checked: wbox.params.bg === "1"
                    onToggled: v => Cam.setWidgetParam(Cam.selected, "bg", v ? "1" : "")
                }
            }
            RowLayout {
                Layout.fillWidth: true
                Txt { Layout.fillWidth: true; role: "label"; text: "Verre réel (floute la scène dessous)" }
                Toggle {
                    checked: !!root.sel && root.sel.glass !== false
                    onToggled: v => Cam.updateLayer(Cam.selected, { glass: v })
                }
            }
            Slider {
                Layout.fillWidth: true
                icon: "opacity"
                value: root.sel && root.sel.opacity !== undefined ? root.sel.opacity : 1
                valueText: "Opacité " + Math.round(shown * 100) + "%"
                onMoved: v => Cam.updateLayer(Cam.selected, { opacity: v })
            }
        }

        // le reste ne s'applique pas aux widgets
        ColumnLayout {
        visible: !wbox.visible
        Layout.fillWidth: true
        spacing: 8

        Txt { text: "Source du calque"; role: "overline"; color: Theme.textFaint }
        Flow {
            Layout.fillWidth: true
            spacing: 6
            Chip {
                label: "Webcam"
                iconName: "videocam"
                on: !!root.sel && root.sel.source === "cam"
                onClicked: Cam.updateLayer(Cam.selected, { source: "cam" })
            }
            Repeater {
                model: Cam.screens
                Chip {
                    required property string modelData
                    label: modelData
                    iconName: "desktop_windows"
                    on: !!root.sel && root.sel.source === "screen:" + modelData
                    onClicked: Cam.updateLayer(Cam.selected, { source: "screen:" + modelData })
                }
            }
            Chip {
                label: "Image…"
                iconName: "image"
                on: !!root.sel && root.sel.source.indexOf("image:") === 0
                onClicked: Cam.pickLayerImage(Cam.selected)
            }
        }

        Txt { text: "Filtre"; role: "overline"; color: Theme.textFaint }
        Flow {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: Cam.sceneFilters
                Chip {
                    required property var modelData
                    label: modelData.label
                    on: !!root.sel && (root.sel.filter || "none") === modelData.id
                    onClicked: Cam.updateLayer(Cam.selected, { filter: modelData.id })
                }
            }
        }

        Txt { text: "Réglages"; role: "overline"; color: Theme.textFaint }
        Slider {
            Layout.fillWidth: true
            icon: "brightness_6"
            maximum: 2
            value: root.sel ? (root.sel.brightness || 0) + 1 : 1
            valueText: "Luminosité " + Math.round((shown - 1) * 100)
            onMoved: v => Cam.updateLayer(Cam.selected, { brightness: v - 1 })
        }
        Slider {
            Layout.fillWidth: true
            icon: "contrast"
            maximum: 2
            value: root.sel && root.sel.contrast !== undefined ? root.sel.contrast : 1
            valueText: "Contraste " + Math.round(shown * 100) + "%"
            onMoved: v => Cam.updateLayer(Cam.selected, { contrast: v })
        }
        Slider {
            Layout.fillWidth: true
            icon: "palette"
            maximum: 2
            value: root.sel && root.sel.saturation !== undefined ? root.sel.saturation : 1
            valueText: "Saturation " + Math.round(shown * 100) + "%"
            onMoved: v => Cam.updateLayer(Cam.selected, { saturation: v })
        }
        Slider {
            Layout.fillWidth: true
            icon: "opacity"
            value: root.sel && root.sel.opacity !== undefined ? root.sel.opacity : 1
            valueText: "Opacité " + Math.round(shown * 100) + "%"
            onMoved: v => Cam.updateLayer(Cam.selected, { opacity: v })
        }
        Slider {
            Layout.fillWidth: true
            icon: "rounded_corner"
            maximum: 0.5
            step: 0.02
            value: root.sel ? (root.sel.radius || 0) : 0
            valueText: "Arrondi " + Math.round(shown * 200) + "%"
            onMoved: v => Cam.updateLayer(Cam.selected, { radius: v })
        }

        RowLayout {
            Layout.fillWidth: true
            Txt { Layout.fillWidth: true; role: "label"; text: "Miroir" }
            Toggle {
                checked: !!root.sel && !!root.sel.mirror
                onToggled: v => Cam.updateLayer(Cam.selected, { mirror: v })
            }
        }
        RowLayout {
            Layout.fillWidth: true
            Txt { Layout.fillWidth: true; role: "label"; text: "Image entière (bandes si besoin)" }
            Toggle {
                checked: !!root.sel && root.sel.fit === "contain"
                onToggled: v => Cam.updateLayer(Cam.selected, { fit: v ? "contain" : "cover" })
            }
        }
        RowLayout {
            Layout.fillWidth: true
            visible: !!root.sel && root.sel.source === "cam"
            Txt { Layout.fillWidth: true; role: "label"; text: "Détourer (retire le fond, GPU)" }
            Toggle {
                checked: !!root.sel && !!root.sel.cutout
                onToggled: v => Cam.updateLayer(Cam.selected, { cutout: v })
            }
        }
        }
    }
}
