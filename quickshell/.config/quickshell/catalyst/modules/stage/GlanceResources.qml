pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.rice
import qs.kit

// Ressources du Glance : quatre anneaux (CPU, RAM, GPU, disque) façon widget
// Batteries macOS, puis le débit réseau avec son tracé.
GlanceTile {
    id: root
    property var netHist: []

    // débit réseau rapide tant que la tuile est affichée
    property bool _fast: false
    function _watch(on) {
        if (on === _fast)
            return;
        _fast = on;
        Ifaces.fastUsers = Math.max(0, Ifaces.fastUsers + (on ? 1 : -1));
    }
    onVisibleChanged: _watch(visible)
    Component.onCompleted: _watch(visible)
    Component.onDestruction: _watch(false)

    // historique normalisé sur le pic récent (le tracé garde sa forme)
    property var _raw: []
    Connections {
        target: Ifaces
        function onRxRateChanged() {
            const a = root._raw.concat([Ifaces.rxRate + Ifaces.txRate]);
            root._raw = a.length > 40 ? a.slice(a.length - 40) : a;
            const peak = Math.max(1024, ...root._raw);
            root.netHist = root._raw.map(v => v / peak);
        }
    }

    readonly property var gauges: [
        { label: "CPU", v: SysInfo.cpu, sub: SysInfo.hasTemp ? Math.round(SysInfo.temp) + "°" : "", tone: Theme.accent, on: true },
        { label: "RAM", v: SysInfo.ram, sub: "", tone: Theme.accent2, on: true },
        { label: "GPU", v: Gpu.util, sub: Gpu.temp > 0 ? Math.round(Gpu.temp) + "°" : "", tone: Theme.signature, on: Gpu.available },
        { label: "Disque", v: SysInfo.disk, sub: "", tone: Theme.warning, on: true }
    ]

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        Txt { role: "label"; strong: true; text: "Ressources" }
        Item { Layout.fillHeight: true; Layout.maximumHeight: 4 }

        RowLayout {
            Layout.fillWidth: true
            spacing: 0
            Repeater {
                model: root.gauges.filter(g => g.on)
                ColumnLayout {
                    id: g
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: 6
                    Ring {
                        Layout.alignment: Qt.AlignHCenter
                        size: 70
                        thickness: 7
                        value: g.modelData.v
                        tone: g.modelData.tone
                        label: Math.round(g.modelData.v * 100) + "%"
                    }
                    Txt {
                        Layout.alignment: Qt.AlignHCenter
                        role: "caption"
                        text: g.modelData.label + (g.modelData.sub ? " · " + g.modelData.sub : "")
                    }
                }
            }
        }

        Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Qt.alpha(Theme.text, 0.08) }

        Item { Layout.fillHeight: true }

        RowLayout {
            Layout.fillWidth: true
            spacing: 12
            ColumnLayout {
                spacing: 2
                RowLayout {
                    spacing: 4
                    Icon { name: "south"; size: 14; color: Theme.accent }
                    Txt { role: "mono"; text: Ifaces.human(Ifaces.rxRate) }
                }
                RowLayout {
                    spacing: 4
                    Icon { name: "north"; size: 14; color: Theme.accent2 }
                    Txt { role: "mono"; text: Ifaces.human(Ifaces.txRate); color: Theme.textSub }
                }
            }
            DashSpark {
                Layout.fillWidth: true
                Layout.preferredHeight: 34
                values: root.netHist
                capacity: 40
                tone: Theme.accent
            }
        }
    }
}
