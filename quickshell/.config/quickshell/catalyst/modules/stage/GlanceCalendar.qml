pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.rice
import qs.kit

// Calendrier du Glance façon widget Calendrier macOS : mois en accent, jours
// du mois seulement, aujourd'hui dans une pastille pleine.
GlanceTile {
    id: root
    readonly property date now: SysInfo.now

    readonly property var cells: {
        const y = now.getFullYear(), m = now.getMonth();
        const lead = (new Date(y, m, 1).getDay() + 6) % 7;
        const len = new Date(y, m + 1, 0).getDate();
        const rows = Math.ceil((lead + len) / 7);
        const out = [];
        for (let i = 0; i < rows * 7; i++) {
            const d = i - lead + 1;
            out.push(d >= 1 && d <= len ? d : 0);
        }
        return out;
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            Txt {
                role: "label"
                strong: true
                color: Theme.accent
                text: {
                    const s = Qt.locale().toString(root.now, "MMMM");
                    return s.charAt(0).toUpperCase() + s.slice(1);
                }
            }
            Item { Layout.fillWidth: true }
            Txt { role: "caption"; color: Theme.textFaint; text: String(root.now.getFullYear()) }
        }

        GridLayout {
            id: grid
            Layout.fillWidth: true
            Layout.fillHeight: true
            columns: 7
            rowSpacing: 0
            columnSpacing: 0

            Repeater {
                model: ["L", "M", "M", "J", "V", "S", "D"]
                Txt {
                    required property string modelData
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    horizontalAlignment: Text.AlignHCenter
                    role: "caption"
                    font.weight: Font.DemiBold
                    color: Theme.textFaint
                    text: modelData
                }
            }
            Repeater {
                model: root.cells
                Item {
                    id: day
                    required property int modelData
                    required property int index
                    readonly property bool today: modelData === root.now.getDate()
                    readonly property bool weekend: index % 7 >= 5
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 1

                    Rectangle {
                        anchors.centerIn: parent
                        width: 28
                        height: 28
                        radius: 14
                        visible: day.today
                        color: Theme.accent
                    }
                    Txt {
                        anchors.centerIn: parent
                        visible: day.modelData > 0
                        role: "label"
                        strong: day.today
                        text: day.modelData
                        color: day.today ? Theme.onAccent : (day.weekend ? Theme.textSub : Theme.text)
                    }
                }
            }
        }
    }
}
