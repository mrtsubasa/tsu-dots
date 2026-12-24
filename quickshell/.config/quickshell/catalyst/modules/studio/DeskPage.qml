pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.rice
import qs.kit

// Bureau : widgets (visibilité, ajout, suppression, écran), couche,
// mode édition (déplacement, redimensionnement, magnétisme).
ColumnLayout {
    id: root
    spacing: 16

    // Silver Wolf : premier widget de ce type (réglages dédiés)
    readonly property var swItem: {
        const list = WidgetStore.items;
        for (let i = 0; i < list.length; i++)
            if (list[i].type === "silverwolf")
                return list[i];
        return null;
    }
    readonly property var swProps: swItem && swItem.props ? swItem.props : ({})

    function swSet(p) {
        if (swItem)
            WidgetStore.setProps(swItem.id, p);
    }

    Group {
        Layout.fillWidth: true

        SettingRow {
            Layout.fillWidth: true
            icon: "widgets"
            title: "Widgets du bureau"
            subtitle: ShellCfg.widgets ? WidgetStore.deskItems.length + " widget(s) configuré(s)" : "Masqués"
            Toggle {
                checked: ShellCfg.widgets
                onToggled: v => ShellCfg.set("widgets", v)
            }
        }
        SettingRow {
            Layout.fillWidth: true
            icon: "layers"
            title: "Couche"
            subtitle: ShellCfg.widgetsLayer === "top" ? "Toujours visibles, au-dessus des fenêtres" : "Sur le fond : visibles quand le bureau est vide"
            Segmented {
                compact: true
                model: [{ id: "desk", label: "Fond" }, { id: "top", label: "Au-dessus" }]
                current: ShellCfg.widgetsLayer
                onSelected: id => ShellCfg.set("widgetsLayer", id)
            }
        }
        SettingRow {
            Layout.fillWidth: true
            icon: "open_with"
            title: "Mode édition"
            subtitle: "Déplacer, redimensionner, aligner (magnétisme 16 px et bords des autres widgets). Échap pour terminer."
            Button {
                variant: "primary"
                icon: "edit"
                text: "Éditer le bureau"
                onClicked: {
                    PanelService.hide();
                    WidgetStore.setEdit(true);
                }
            }
        }
    }

    SectionHeader { Layout.fillWidth: true; text: "Ajouter" }

    Flow {
        Layout.fillWidth: true
        spacing: 8
        Repeater {
            model: WidgetStore.types
            Button {
                required property var modelData
                variant: "secondary"
                icon: modelData.icon || "add"
                text: modelData.label
                onClicked: WidgetStore.add(modelData.type, PanelService.outputName)
            }
        }
    }

    // ---- compagnon IA : le perso est retrouvé à partir de son nom ----
    SectionHeader { Layout.fillWidth: true; text: "Compagnon" }

    Group {
        Layout.fillWidth: true

        SettingRow {
            Layout.fillWidth: true
            icon: "face_retouching_natural"
            title: "Personnage"
            subtitle: "Nom du perso, et l'œuvre si le nom est ambigu (ex. Teto + NGNL)"
            Field {
                id: compName
                implicitWidth: 170
                placeholder: "Silver Wolf"
                text: Companion.name
                onAccepted: compSummon.clicked(null)
            }
            Field {
                id: compWork
                implicitWidth: 130
                placeholder: "Œuvre (option)"
                text: Companion.work
                onAccepted: compSummon.clicked(null)
            }
            Button {
                id: compSummon
                variant: "primary"
                icon: "auto_awesome"
                text: "Invoquer"
                busy: Companion.summoning
                disabled: Companion.summoning || !compName.text.trim().length
                onClicked: {
                    Companion.setCfg({ name: compName.text.trim(), work: compWork.text.trim() });
                    Companion.summon();
                    if (!WidgetStore.items.some(w => w.type === "companion"))
                        WidgetStore.add("companion", PanelService.outputName);
                }
            }
        }

        Banner {
            Layout.fillWidth: true
            visible: Companion.summoning || Companion.error.length > 0
            text: Companion.summoning ? Companion.step : Companion.error
        }

        // aperçu du perso invoqué
        RowLayout {
            Layout.fillWidth: true
            Layout.margins: 12
            visible: Companion.ready && !Companion.summoning
            spacing: 14
            Art {
                Layout.preferredWidth: 64
                Layout.preferredHeight: 84
                source: Companion.images.length ? Companion.images[Companion.imageIndex % Companion.images.length] : ""
                radius: Tokens.rMd
                fallbackIcon: "person"
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Txt { role: "title"; text: Companion.displayName; color: Companion.accent }
                Txt { role: "caption"; text: Companion.persona ? Companion.persona.work : "" }
                Txt {
                    Layout.fillWidth: true
                    role: "body"
                    wrapMode: Text.WordWrap
                    text: Companion.persona ? "« " + (Companion.persona.greeting || "") + " »" : ""
                }
            }
            ColumnLayout {
                spacing: 6
                Button {
                    icon: "chat_bubble"
                    text: "Discuter"
                    onClicked: PanelService.show("companion")
                }
                Button {
                    icon: "image"
                    variant: "quiet"
                    text: "Autre image"
                    disabled: Companion.images.length < 2
                    onClicked: Companion.nextImage()
                }
            }
        }

        SettingRow {
            Layout.fillWidth: true
            icon: "psychology"
            title: "IA"
            subtitle: Companion.provider === "claude" ? "Claude (rapide, ~3 s par réponse)" : "Ollama local (privé, plus lent)"
            Segmented {
                compact: true
                model: [{ id: "claude", label: "Claude" }, { id: "ollama", label: "Ollama" }]
                current: Companion.provider
                onSelected: id => Companion.setCfg({ provider: id, model: id === "claude" ? "haiku" : "qwen3.5:35b" })
            }
            Field {
                implicitWidth: 140
                mono: true
                text: Companion.model
                onAccepted: t => Companion.setCfg({ model: t.trim() })
            }
        }

        SettingRow {
            Layout.fillWidth: true
            icon: "record_voice_over"
            title: "Réactions spontanées"
            subtitle: "Commente ta musique, tes vocaux, tes notifs, l'heure et la charge du PC"
            Toggle {
                checked: Companion.autoTalk
                onToggled: v => Companion.setCfg({ autoTalk: v })
            }
        }
    }

    SectionHeader { Layout.fillWidth: true; text: "Silver Wolf"; visible: root.swItem !== null }

    Group {
        Layout.fillWidth: true
        visible: root.swItem !== null

        SettingRow {
            Layout.fillWidth: true
            icon: "style"
            title: "Variante"
            subtitle: "Base ou Level 999 (silhouette et expressions différentes)"
            Segmented {
                compact: true
                model: [{ id: "base", label: "Base" }, { id: "lv999", label: "LV.999" }]
                current: root.swProps.variant === "lv999" ? "lv999" : "base"
                onSelected: id => root.swSet({ variant: id })
            }
        }

        SettingRow {
            Layout.fillWidth: true
            icon: "crop_portrait"
            title: "Cadrage"
            subtitle: "Chibi (expression animée), portrait ou icône"
            Segmented {
                compact: true
                model: [
                    { id: "chibi", label: "Chibi" },
                    { id: "portrait", label: "Portrait" },
                    { id: "icon", label: "Icône" }
                ]
                current: root.swProps.mode || "chibi"
                onSelected: id => root.swSet({ mode: id })
            }
        }

        SettingRow {
            Layout.fillWidth: true
            icon: "sentiment_satisfied"
            title: "Expression"
            subtitle: "« Auto » suit la charge CPU (relaxed → confused → grumpy)"
            Segmented {
                compact: true
                model: [
                    { id: "auto", label: "Auto" },
                    { id: "relaxed", label: "Relax" },
                    { id: "gentle", label: "Gentle" },
                    { id: "shy", label: "Shy" },
                    { id: "confused", label: "Confus" },
                    { id: "grumpy", label: "Grumpy" },
                    { id: "surprised", label: "Surprise" }
                ]
                current: root.swProps.expression || "auto"
                onSelected: id => root.swSet({ expression: id })
            }
        }

        SettingRow {
            Layout.fillWidth: true
            icon: "zoom_in"
            title: "Taille du sprite"
            subtitle: "Échelle dans la carte (la carte reste redimensionnable)"
            Slider {
                width: 200
                implicitHeight: 30
                icon: "zoom_in"
                maximum: 1
                value: {
                    const v = Number(root.swProps.scale);
                    return v > 0 ? Math.max(0, Math.min(1, (v - 0.5) / 1.0)) : 0.5;
                }
                step: 0.05
                valueText: Math.round((Number(root.swProps.scale) > 0 ? Number(root.swProps.scale) : 1) * 100) + " %"
                onMoved: v => root.swSet({ scale: Math.round((0.5 + v * 1.0) * 20) / 20 })
            }
        }

        SettingRow {
            Layout.fillWidth: true
            icon: "chat_bubble"
            title: "Bulle de dialogue"
            subtitle: "Affiche ses répliques au survol, au clic et selon la charge"
            Toggle {
                checked: root.swProps.bubble !== false
                onToggled: root.swSet({ bubble: root.swProps.bubble === false })
            }
        }

        SettingRow {
            Layout.fillWidth: true
            icon: "record_voice_over"
            title: "Bavardage automatique"
            subtitle: "Répliques spontanées quand la charge système change"
            Toggle {
                checked: root.swProps.autoTalk !== false
                onToggled: root.swSet({ autoTalk: root.swProps.autoTalk === false })
            }
        }
    }

    SectionHeader { Layout.fillWidth: true; text: "Widgets"; visible: WidgetStore.deskItems.length > 0 }

    Group {
        Layout.fillWidth: true
        visible: WidgetStore.deskItems.length > 0
        Repeater {
            model: WidgetStore.deskItems
            SettingRow {
                id: w
                required property var modelData
                Layout.fillWidth: true
                icon: WidgetStore.defOf(modelData.type).icon || "widgets"
                title: WidgetStore.labelOf(modelData.type)
                subtitle: (modelData.screen || "écran principal") + " · " + Math.round(modelData.w) + "×" + Math.round(modelData.h) + " · " + (modelData.props && modelData.props.style ? modelData.props.style : "verre")
                Segmented {
                    compact: true
                    model: [{ id: "glass", label: "Verre" }, { id: "solid", label: "Plein" }, { id: "bare", label: "Nu" }]
                    current: w.modelData.props && w.modelData.props.style ? w.modelData.props.style : "glass"
                    onSelected: id => WidgetStore.setProps(w.modelData.id, { style: id })
                }
                IconButton {
                    icon: "content_copy"
                    size: 30
                    iconSize: 17
                    tooltip: "Dupliquer"
                    onClicked: WidgetStore.duplicate(w.modelData.id)
                }
                Toggle {
                    checked: w.modelData.visible
                    onToggled: WidgetStore.toggleVisible(w.modelData.id)
                }
                IconButton {
                    icon: "delete"
                    variant: "danger"
                    size: 30
                    iconSize: 17
                    tooltip: "Supprimer"
                    onClicked: WidgetStore.remove(w.modelData.id)
                }
            }
        }
    }
}
