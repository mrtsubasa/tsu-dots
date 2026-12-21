pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.rice
import qs.kit

// Connexion : choix du gestionnaire (SDDM/GDM/greetd/LightDM), bascule sûre
// (sans couper la session courante), thème SDDM et fond du greeter.
ColumnLayout {
    id: root
    spacing: 16

    Component.onCompleted: if (!SessionUI.loaded) SessionUI.refresh()

    readonly property var dmModel: SessionUI.dms.map(d => ({ id: d.id, label: d.label }))
    readonly property var themeItems: SessionUI.sddmThemes.map(t => ({
        label: t,
        icon: SessionUI.sddmTheme === t ? "check" : "palette",
        action: () => SessionUI.setProp("sddmTheme", t)
    }))

    SectionHeader { Layout.fillWidth: true; text: "Gestionnaire de connexion" }

    Group {
        Layout.fillWidth: true

        SettingRow {
            Layout.fillWidth: true
            icon: "login"
            title: "Gestionnaire"
            subtitle: {
                const d = SessionUI.activeDmRow;
                const a = SessionUI.dm === (SessionUI.sys.dm || "");
                return a ? (SessionUI.dm + " · actif actuellement")
                         : (SessionUI.dm + " · sera utilisé au prochain démarrage");
            }
            Segmented {
                compact: true
                model: root.dmModel
                current: SessionUI.dm
                onSelected: id => SessionUI.setProp("dm", id)
            }
        }

        SettingRow {
            Layout.fillWidth: true
            icon: "restart_alt"
            title: "Activer ce gestionnaire"
            subtitle: "La session en cours n'est pas coupée. Le changement s'applique au prochain redémarrage."
            Button {
                text: "Activer"
                icon: "check"
                variant: "primary"
                busy: SessionUI.busy
                disabled: !SessionUI.canAdmin
                onClicked: SessionUI.applyDm()
            }
        }
    }

    SectionHeader { Layout.fillWidth: true; text: "Thème de connexion" }

    Group {
        Layout.fillWidth: true

        SettingRow {
            Layout.fillWidth: true
            icon: "palette"
            title: "Thème SDDM"
            subtitle: SessionUI.sddmTheme.length
                      ? ("Dossier " + SessionUI.sddmTheme)
                      : "Aucun thème sélectionné"
            Button {
                id: themeBtn
                text: SessionUI.sddmTheme.length ? SessionUI.sddmTheme : "Choisir"
                icon: "expand_more"
                onClicked: themeMenu.openAt(themeBtn)
            }
            Menu {
                id: themeMenu
                side: "bottom"
                items: root.themeItems
            }
        }

        SettingRow {
            Layout.fillWidth: true
            icon: "image"
            title: "Fond de connexion"
            subtitle: SessionUI.loginBg.length
                      ? SessionUI.loginBg
                      : "Vide : le thème garde son fond d'origine"
            Field {
                Layout.preferredWidth: 320
                placeholder: "/chemin/vers/image.jpg"
                text: SessionUI.loginBg
                onAccepted: t => SessionUI.setProp("loginBg", t.trim())
            }
        }

        SettingRow {
            Layout.fillWidth: true
            icon: "save"
            title: "Appliquer le thème"
            subtitle: "Copie le fond dans le thème et règle /etc/sddm.conf.d."
            Button {
                text: "Appliquer"
                icon: "check"
                variant: "primary"
                busy: SessionUI.busy
                disabled: !SessionUI.canAdmin
                onClicked: SessionUI.applyLogin()
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        visible: SessionUI.dm === "gdm"
        implicitHeight: gdmNote.implicitHeight + 22
        radius: Tokens.rMd
        color: Qt.alpha(Theme.accent, 0.08)
        border.width: 1
        border.color: Qt.alpha(Theme.accent, 0.28)

        Txt {
            id: gdmNote
            anchors.fill: parent
            anchors.margins: 11
            role: "caption"
            wrapMode: Text.WordWrap
            color: Theme.textSub
            text: "GDM : seul le fond d'écran est personnalisable sans recompiler le greeter "
                + "(écrit dans /etc/dconf/db/gdm.d). Pour un thème complet, SDDM est recommandé."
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
}
