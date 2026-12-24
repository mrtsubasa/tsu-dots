pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.rice
import qs.kit

// Météo du Glance façon widget Météo macOS : fond de ciel selon le temps et
// l'heure, température en grand, 5 jours à droite, 6 prochaines heures en bas.
GlanceTile {
    id: root

    // ciel : nuit / pluie-orage / neige / couvert / dégagé (codes WMO)
    readonly property var sky: {
        const c = Weather.code;
        if (!Weather.isDay)
            return ["#0d1633", "#2a3d6b"];
        if (c >= 95 || (c >= 51 && c <= 67) || (c >= 80 && c <= 82))
            return ["#3b4a5c", "#68798c"];
        if ((c >= 71 && c <= 77) || c === 85 || c === 86)
            return ["#6d84a3", "#a9bad0"];
        if (c >= 3 || c === 45 || c === 48)
            return ["#4f6684", "#8095b0"];
        return ["#1f6fe0", "#5ca6f2"];
    }
    readonly property color ink: "#ffffff"
    readonly property color inkSub: Qt.rgba(1, 1, 1, 0.72)

    function dayName(iso) {
        const p = String(iso).split("-");
        const d = new Date(Number(p[0]), Number(p[1]) - 1, Number(p[2]));
        return Qt.locale().toString(d, "ddd").replace(".", "");
    }

    // fond de ciel : premier enfant du corps, étendu jusqu'au bord de la carte
    Rectangle {
        anchors.fill: parent
        anchors.margins: -root.pad + 1
        radius: root.radius - 1
        opacity: 0.88
        gradient: Gradient {
            GradientStop { position: 0; color: root.sky[0] }
            GradientStop { position: 1; color: root.sky[1] }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        visible: Weather.ready
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 12

            ColumnLayout {
                Layout.alignment: Qt.AlignTop
                spacing: 0
                RowLayout {
                    spacing: 4
                    Txt { role: "label"; strong: true; color: root.ink; text: Weather.city || "Météo" }
                    Icon { name: "near_me"; size: 12; color: root.ink; fill: 1 }
                }
                Text {
                    text: Weather.temp + "°"
                    color: root.ink
                    font.family: Theme.displayFont
                    font.pixelSize: 46
                    font.weight: Font.Light
                    font.letterSpacing: -1.5
                }
                Txt { role: "caption"; color: root.ink; text: Weather.desc.charAt(0).toUpperCase() + Weather.desc.slice(1) }
                Txt { role: "caption"; color: root.inkSub; text: "Max. " + Weather.high + "°  Min. " + Weather.low + "°" }
            }

            Item { Layout.fillWidth: true }

            // 5 jours
            ColumnLayout {
                Layout.alignment: Qt.AlignTop
                spacing: 1
                Repeater {
                    model: Weather.days
                    RowLayout {
                        id: dr
                        required property var modelData
                        spacing: 8
                        Txt { Layout.preferredWidth: 30; role: "caption"; color: root.ink; text: root.dayName(dr.modelData.date) }
                        Text { Layout.preferredWidth: 18; text: dr.modelData.glyph; color: root.ink; font.family: Theme.monoFont; font.pixelSize: 13 }
                        Txt { Layout.preferredWidth: 24; horizontalAlignment: Text.AlignRight; role: "caption"; color: root.inkSub; text: dr.modelData.low + "°" }
                        Txt { Layout.preferredWidth: 24; horizontalAlignment: Text.AlignRight; role: "caption"; color: root.ink; text: dr.modelData.high + "°" }
                    }
                }
            }
        }

        Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Qt.rgba(1, 1, 1, 0.22) }

        // 6 prochaines heures
        Row {
            id: hours
            Layout.fillWidth: true
            Repeater {
                model: Weather.hours
                Column {
                    id: hr
                    required property var modelData
                    required property int index
                    width: hours.width / Math.max(1, Weather.hours.length)
                    spacing: 1
                    Txt { anchors.horizontalCenter: parent.horizontalCenter; role: "caption"; color: root.inkSub; text: hr.index === 0 ? "Maint." : hr.modelData.h + " h" }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: hr.modelData.glyph; color: root.ink; font.family: Theme.monoFont; font.pixelSize: 16 }
                    Txt { anchors.horizontalCenter: parent.horizontalCenter; role: "caption"; strong: true; color: root.ink; text: hr.modelData.temp + "°" }
                }
            }
        }
    }

    ColumnLayout {
        anchors.centerIn: parent
        visible: !Weather.ready
        Spinner { Layout.alignment: Qt.AlignHCenter }
        Txt { role: "caption"; text: "Météo…"; color: root.inkSub }
    }
}
