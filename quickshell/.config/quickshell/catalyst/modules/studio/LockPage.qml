pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.rice
import qs.kit

// Verrouillage : apparence du locker (hyprlock/swaylock) et inactivité du
// compositeur (swayidle piloté par session-helper.py, indépendant du DE).
ColumnLayout {
    id: root
    spacing: 16

    Component.onCompleted: if (!SessionUI.loaded) SessionUI.refresh()

    readonly property var lockerModel: SessionUI.lockers.filter(l => l.installed).map(l => ({ id: l.id, label: l.id }))

    SectionHeader { Layout.fillWidth: true; text: "Écran de verrouillage" }

    Group {
        Layout.fillWidth: true

        SettingRow {
            Layout.fillWidth: true
            visible: SessionUI.locker === "hyprlock"
            icon: "dashboard"
            title: "Style"
            subtitle: ({ macos: "Heure centrée en haut, avatar et champ pilule en bas",
                         catalyst: "Interface à gauche, l'artwork visible à droite",
                         minimal: "L'heure et le champ, rien d'autre" })[SessionUI.lockStyle] || ""
            Segmented {
                compact: true
                model: [{ id: "macos", label: "macOS" }, { id: "catalyst", label: "Catalyst" }, { id: "minimal", label: "Minimal" }]
                current: SessionUI.lockStyle
                onSelected: id => {
                    SessionUI.setProp("lockStyle", id);
                    SessionUI.applyLock();
                }
            }
        }

        SettingRow {
            Layout.fillWidth: true
            icon: "lock"
            title: "Verrouilleur"
            subtitle: SessionUI.locker + " · " + root.compLocker()
            Segmented {
                compact: true
                model: root.lockerModel
                current: SessionUI.locker
                onSelected: id => SessionUI.setProp("locker", id)
            }
        }

        SettingRow {
            Layout.fillWidth: true
            icon: "image"
            title: "Fond"
            subtitle: SessionUI.lockBg.length ? SessionUI.lockBg : "Vide : fond du thème / papier peint"
            Field {
                Layout.preferredWidth: 320
                placeholder: "/chemin/vers/image.jpg"
                text: SessionUI.lockBg
                onAccepted: t => SessionUI.setProp("lockBg", t.trim())
            }
        }

        SettingRow {
            Layout.fillWidth: true
            icon: "blur_on"
            title: "Flou — passes"
            subtitle: "Qualité du flou (0 = net, 4 = très flou)"
            Slider {
                wheelAdjusts: false
                width: 240
                maximum: 4
                step: 1
                value: SessionUI.lockBlurPasses
                valueText: Math.round(value) + " passes"
                onMoved: v => SessionUI.setProp("lockBlurPasses", Math.round(v))
            }
        }

        SettingRow {
            Layout.fillWidth: true
            icon: "grain"
            title: "Flou — taille"
            subtitle: "Rayon du flou en pixels"
            Slider {
                wheelAdjusts: false
                width: 240
                maximum: 12
                step: 1
                value: SessionUI.lockBlurSize
                valueText: Math.round(value) + " px"
                onMoved: v => SessionUI.setProp("lockBlurSize", Math.round(v))
            }
        }

        SettingRow {
            Layout.fillWidth: true
            icon: "brightness_6"
            title: "Luminosité"
            subtitle: "Assombrit l'image de fond"
            Slider {
                wheelAdjusts: false
                width: 240
                maximum: 1
                step: 0.01
                value: SessionUI.lockBrightness
                valueText: Math.round(value * 100) + "%"
                onMoved: v => SessionUI.setProp("lockBrightness", Number(v))
            }
        }

        SettingRow {
            Layout.fillWidth: true
            icon: "contrast"
            title: "Contraste"
            subtitle: "Contraste de l'image de fond"
            Slider {
                wheelAdjusts: false
                width: 240
                maximum: 1
                step: 0.01
                value: SessionUI.lockContrast
                valueText: Math.round(value * 100) + "%"
                onMoved: v => SessionUI.setProp("lockContrast", Number(v))
            }
        }

        SettingRow {
            Layout.fillWidth: true
            icon: "font_download"
            title: "Police de l'horloge"
            subtitle: "Famille utilisée pour l'heure (hyprlock)"
            Field {
                Layout.preferredWidth: 260
                placeholder: "Space Grotesk"
                text: SessionUI.lockFont
                onAccepted: t => SessionUI.setProp("lockFont", t.trim())
            }
        }

        SettingRow {
            Layout.fillWidth: true
            icon: "tune"
            title: "Appliquer"
            subtitle: "Patche hyprlock.conf (sauvegarde .bak-sessionui) ou écrit la config swaylock."
            RowLayout {
                spacing: 8
                Button {
                    text: "Tester"
                    icon: "visibility"
                    onClicked: SessionUI.testLock()
                }
                Button {
                    text: "Appliquer"
                    icon: "check"
                    variant: "primary"
                    busy: SessionUI.busy
                    onClicked: SessionUI.applyLock()
                }
            }
        }
    }

    SectionHeader {
        Layout.fillWidth: true
        text: "Inactivité"
        actionText: SessionUI.idleRunning.length ? ("actif : " + SessionUI.idleRunning) : "inactif"
    }

    Group {
        Layout.fillWidth: true

        SettingRow {
            Layout.fillWidth: true
            icon: "bedtime"
            title: "Activer l'inactivité"
            subtitle: SessionUI.idleSummary
            Toggle {
                checked: SessionUI.idleEnabled
                onToggled: v => SessionUI.setProp("idleEnabled", v)
            }
        }

        SettingRow {
            Layout.fillWidth: true
            icon: "brightness_low"
            title: "Baisser la luminosité"
            subtitle: "Tamise l'écran avant extinction"
            RowLayout {
                spacing: 12
                Toggle {
                    checked: SessionUI.idleDimEnabled
                    disabled: !SessionUI.idleEnabled
                    onToggled: v => SessionUI.setProp("idleDimEnabled", v)
                }
                Slider {
                    wheelAdjusts: false
                    Layout.preferredWidth: 220
                    maximum: 3600
                    step: 30
                    disabled: !SessionUI.idleEnabled || !SessionUI.idleDimEnabled
                    value: SessionUI.idleDim
                    valueText: SessionUI.fmtDur(value)
                    onMoved: v => SessionUI.setProp("idleDim", Math.round(v))
                }
            }
        }

        SettingRow {
            Layout.fillWidth: true
            icon: "lock_clock"
            title: "Verrouiller"
            subtitle: "Verrouille la session"
            Slider {
                wheelAdjusts: false
                width: 220
                maximum: 3600
                step: 30
                disabled: !SessionUI.idleEnabled
                value: SessionUI.idleLock
                valueText: SessionUI.fmtDur(value)
                onMoved: v => SessionUI.setProp("idleLock", Math.round(v))
            }
        }

        SettingRow {
            Layout.fillWidth: true
            icon: "monitor"
            title: "Éteindre l'écran"
            subtitle: "Coupe l'affichage (DPMS)"
            RowLayout {
                spacing: 12
                Toggle {
                    checked: SessionUI.idleDpmsEnabled
                    disabled: !SessionUI.idleEnabled
                    onToggled: v => SessionUI.setProp("idleDpmsEnabled", v)
                }
                Slider {
                    wheelAdjusts: false
                    Layout.preferredWidth: 220
                    maximum: 3600
                    step: 30
                    disabled: !SessionUI.idleEnabled || !SessionUI.idleDpmsEnabled
                    value: SessionUI.idleDpms
                    valueText: SessionUI.fmtDur(value)
                    onMoved: v => SessionUI.setProp("idleDpms", Math.round(v))
                }
            }
        }

        SettingRow {
            Layout.fillWidth: true
            icon: "power_settings_new"
            title: "Mettre en veille"
            subtitle: "Suspend la machine"
            RowLayout {
                spacing: 12
                Toggle {
                    checked: SessionUI.idleSuspendEnabled
                    disabled: !SessionUI.idleEnabled
                    onToggled: v => SessionUI.setProp("idleSuspendEnabled", v)
                }
                Slider {
                    wheelAdjusts: false
                    Layout.preferredWidth: 220
                    maximum: 3600
                    step: 30
                    disabled: !SessionUI.idleEnabled || !SessionUI.idleSuspendEnabled
                    value: SessionUI.idleSuspend
                    valueText: SessionUI.fmtDur(value)
                    onMoved: v => SessionUI.setProp("idleSuspend", Math.round(v))
                }
            }
        }

        SettingRow {
            Layout.fillWidth: true
            icon: "settings_backup_restore"
            title: "Appliquer au compositeur"
            subtitle: "swayidle remplace hypridle ; écrit son lancement dans config.kdl niri (sauvegarde incluse)."
            Button {
                text: "Appliquer"
                icon: "check"
                variant: "primary"
                busy: SessionUI.busy
                onClicked: SessionUI.applyIdle()
            }
        }
    }

    Txt {
        Layout.fillWidth: true
        visible: SessionUI.message.length > 0
        role: "caption"
        wrapMode: Text.WordWrap
        color: SessionUI.message.indexOf("✓") === 0 ? Theme.success : Theme.error
        text: SessionUI.message
    }

    function compLocker() {
        return "locker du compositeur " + SessionUI.compName;
    }
}
