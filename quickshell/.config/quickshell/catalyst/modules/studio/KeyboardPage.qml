pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.rice
import qs.kit

// Clavier : disposition, langue, variante, options XKB et répétition.
// Les changements sont écrits dans la config du compositeur puis appliqués
// à chaud (niri : rechargement de config ; Hyprland : hyprctl).
ColumnLayout {
    id: root
    spacing: 16

    Component.onCompleted: {
        if (!Keyboard.loaded)
            Keyboard.refresh();
    }

    readonly property var curLayout: Keyboard.layouts.find(l => l.id === Keyboard.layout) || { id: Keyboard.layout, label: Keyboard.layout }

    SectionHeader { Layout.fillWidth: true; text: "Disposition du clavier" }

    Group {
        Layout.fillWidth: true

        SettingRow {
            Layout.fillWidth: true
            icon: "keyboard"
            title: "Langue / disposition"
            subtitle: "Agencement des touches · " + Keyboard.compName
            Button {
                id: layBtn
                variant: "secondary"
                icon: "expand_more"
                text: root.curLayout.label
                onClicked: layMenu.openAt(layBtn)
            }
            Menu {
                id: layMenu
                side: "bottom"
                items: Keyboard.layouts.map(l => ({
                    label: l.label + "  (" + l.id + ")",
                    icon: Keyboard.layout === l.id ? "check" : "keyboard",
                    action: () => Keyboard.setLayout(l.id)
                }))
            }
        }

        SettingRow {
            Layout.fillWidth: true
            icon: "tune"
            title: "Variante"
            subtitle: Keyboard.variant.length ? Keyboard.variant : "standard (vide)"
            Field {
                width: 200
                placeholder: Keyboard.variant.length ? Keyboard.variant : "ex. altgr-intl, bepo…"
                onAccepted: t => { Keyboard.setVariant(t); text = ""; }
            }
        }

        SettingRow {
            Layout.fillWidth: true
            icon: "swap_horiz"
            title: "Options XKB"
            subtitle: Keyboard.options.length ? Keyboard.options : "Aucune option"
            Field {
                width: 240
                placeholder: "grp:alt_shift_toggle,compose:caps…"
                onAccepted: t => { Keyboard.setOption(t); text = ""; }
            }
        }
    }

    SectionHeader { Layout.fillWidth: true; text: "Options courantes" }

    Group {
        Layout.fillWidth: true

        Repeater {
            model: Keyboard.optionChips

            SettingRow {
                required property var modelData
                Layout.fillWidth: true
                icon: "keyboard_command_key"
                title: modelData.label
                subtitle: modelData.id
                Toggle {
                    checked: Keyboard.hasOption(modelData.id)
                    onToggled: v => Keyboard.toggleOption(modelData.id, v)
                }
            }
        }
    }

    SectionHeader { Layout.fillWidth: true; text: "Répétition des touches" }

    Group {
        Layout.fillWidth: true

        SettingRow {
            Layout.fillWidth: true
            icon: "timer"
            title: "Délai avant répétition"
            subtitle: "Temps d'appui avant que la touche se répète"
            Slider {
                width: 200
                implicitHeight: 30
                icon: "timer"
                value: (Keyboard.repeatDelay - 100) / 700
                valueText: Keyboard.repeatDelay + " ms"
                step: 25 / 700
                wheelAdjusts: false
                onMoved: v => Keyboard.setRepeatDelay(Math.round(100 + v * 700))
            }
        }

        SettingRow {
            Layout.fillWidth: true
            icon: "speed"
            title: "Vitesse de répétition"
            subtitle: "Nombre de répétitions par seconde"
            Slider {
                width: 200
                implicitHeight: 30
                icon: "speed"
                value: (Keyboard.repeatRate - 10) / 110
                valueText: Keyboard.repeatRate + " /s"
                step: 1 / 110
                wheelAdjusts: false
                onMoved: v => Keyboard.setRepeatRate(Math.round(10 + v * 110))
            }
        }
    }

    Txt {
        Layout.fillWidth: true
        Layout.topMargin: 4
        role: "caption"
        wrapMode: Text.WordWrap
        text: "Les réglages sont enregistrés dans " + (Keyboard.hyprland ? "~/.config/hypr/local/input.conf" : "~/.config/niri/keyboard.kdl") + " et appliqués immédiatement."
    }
}
