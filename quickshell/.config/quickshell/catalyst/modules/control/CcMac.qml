pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.rice
import qs.kit
import "../notifs"
import "../stage"

// Page principale du centre de contrôle des thèmes verre, façon Centre de
// contrôle macOS : modules de verre flottants (un flou chacun, voir
// ControlCenter.syncBlur). Mêmes actions que la version classique ;
// `go(page)` ouvre une sous-page.
ColumnLayout {
    id: root
    property bool open: false
    signal go(string page)

    readonly property real notifY: notifTile.y
    spacing: 10

    function tiles() {
        return [head, conn, night, tone, energy, game, visio, awake, screen, sound, mediaTile, notifTile];
    }

    readonly property var btConnected: {
        const a = Net.adapter;
        if (!a || !a.devices)
            return null;
        const d = a.devices.values;
        for (let i = 0; i < d.length; i++)
            if (d[i].connected)
                return d[i];
        return null;
    }

    // ---- en-tête : profil + session ----
    GlanceTile {
        id: head
        Layout.fillWidth: true
        Layout.preferredHeight: 66
        pad: 12

        RowLayout {
            anchors.fill: parent
            spacing: 10
            Item {
                Layout.preferredWidth: 40
                Layout.preferredHeight: 40
                Avatar { anchors.fill: parent }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: PanelService.show("profile")
                }
                Rectangle {
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    width: 11
                    height: 11
                    radius: 6
                    color: Net.online ? Theme.success : Theme.textFaint
                    border.width: 2
                    border.color: Theme.s1
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Txt { Layout.fillWidth: true; role: "label"; strong: true; text: Identity.userName }
                Txt { Layout.fillWidth: true; role: "caption"; color: Theme.textSub; text: Identity.hostName + " · " + SysInfo.uptime.replace("min", "") }
            }
            IconButton { icon: "palette"; size: 30; iconSize: 16; variant: "tonal"; tooltip: "Studio — personnalisation"; onClicked: PanelService.show("studio") }
            IconButton {
                icon: "lock"
                size: 30
                iconSize: 16
                variant: "tonal"
                tooltip: "Verrouiller"
                onClicked: {
                    PanelService.hide();
                    Quickshell.execDetached(["loginctl", "lock-session"]);
                }
            }
            IconButton { icon: "power_settings_new"; size: 30; iconSize: 16; variant: "tonal"; iconColor: Theme.error; tooltip: "Session"; onClicked: PanelService.show("power") }
        }
    }

    // ---- connectivité (2×2 à gauche) + nuit / true tone / énergie / jeu ----
    RowLayout {
        Layout.fillWidth: true
        spacing: 10

        GlanceTile {
            id: conn
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.preferredHeight: 206
            pad: 12

            ColumnLayout {
                anchors.fill: parent
                spacing: 4
                CcMacRow {
                    Layout.fillWidth: true
                    icon: Net.wired ? "lan" : (Net.wifiConnected ? "wifi" : (Net.wifiOn ? "wifi_find" : "wifi_off"))
                    title: Net.wired ? "Ethernet" : "Wi-Fi"
                    subtitle: Net.wired ? (Net.limited ? "Accès limité" : (Net.linkSpeed > 0 ? Net.linkSpeed + " Mb/s" : "Connecté")) : Net.label
                    active: Net.online
                    onClicked: {
                        if (Net.wired || !Net.hasWifi)
                            root.go("net");
                        else
                            Net.toggleWifi();
                    }
                    onExpand: root.go("net")
                }
                CcMacRow {
                    Layout.fillWidth: true
                    icon: Net.btOn ? (root.btConnected ? "bluetooth_connected" : "bluetooth") : "bluetooth_disabled"
                    title: "Bluetooth"
                    subtitle: !Net.adapter ? "Indisponible" : (Net.btOn ? (root.btConnected ? (root.btConnected.name || "Connecté") : "Activé") : "Désactivé")
                    active: Net.btOn
                    onClicked: Net.toggleBt()
                    onExpand: root.go("bt")
                }
                CcMacRow {
                    Layout.fillWidth: true
                    icon: Vpn.activeVpn ? "vpn_lock" : "vpn_key"
                    title: "VPN"
                    subtitle: Vpn.activeVpn ? (Vpn.activeVpn.label || "Connecté") : "Aucun"
                    active: Vpn.activeVpn !== null
                    onClicked: root.go("vpn")
                    onExpand: root.go("vpn")
                }
                CcMacRow {
                    Layout.fillWidth: true
                    icon: Notifs.dnd ? "do_not_disturb_on" : "do_not_disturb_off"
                    title: "Silence"
                    subtitle: Notifs.dnd ? "Activé" : "Désactivé"
                    active: Notifs.dnd
                    accent: Theme.signature
                    expandable: false
                    onClicked: Notifs.toggleDnd()
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.preferredHeight: 206
            spacing: 10

            CcMacPill {
                id: night
                Layout.fillWidth: true
                icon: "nightlight"
                label: "Nuit"
                state_: Night.on ? ShellCfg.nightTemp + " K" : "Désactivé"
                active: Night.on
                accent: Theme.warning
                expandable: true
                onClicked: Night.toggle()
                onExpand: root.go("display")
            }
            CcMacPill {
                id: tone
                Layout.fillWidth: true
                icon: "wb_twilight"
                label: "True Tone"
                state_: Night.trueTone ? (Night.on ? "En pause" : Night.currentK + " K") : "Désactivé"
                active: Night.trueTone
                accent: Theme.accent2
                expandable: true
                onClicked: Night.setTrueTone(!Night.trueTone)
                onExpand: root.go("display")
            }
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 10
                CcMacSquare {
                    id: energy
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 1
                    icon: Power.current.icon
                    label: "Énergie"
                    state_: Power.current.label
                    active: Power.current.key !== "balanced"
                    expandable: true
                    onClicked: Power.cycle()
                    onExpand: root.go("power")
                }
                CcMacSquare {
                    id: game
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 1
                    icon: "sports_esports"
                    label: "Jeu"
                    state_: GameMode.active ? (GameMode.manual ? "Manuel" : GameMode.game) : ""
                    active: GameMode.active
                    accent: Theme.accent2
                    onClicked: GameMode.toggle()
                }
            }
        }
    }

    // ---- visio + éveillé ----
    RowLayout {
        Layout.fillWidth: true
        spacing: 10
        CcMacPill {
            id: visio
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            icon: "video_call"
            label: "Visio"
            state_: Mic.callMode ? "Actif" : (Mic.processed ? "Micro traité" : "Micro brut")
            active: Mic.callMode
            accent: Theme.success
            expandable: true
            onClicked: Mic.setCallMode(!Mic.callMode)
            onExpand: root.go("call")
        }
        CcMacPill {
            id: awake
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            icon: "coffee"
            label: "Éveillé"
            state_: Caffeine.on ? "Veille coupée" : "Désactivé"
            active: Caffeine.on
            accent: Theme.warning
            onClicked: Caffeine.toggle()
        }
    }

    // ---- écran ----
    GlanceTile {
        id: screen
        Layout.fillWidth: true
        Layout.preferredHeight: screenCol.implicitHeight + 24
        pad: 12
        ColumnLayout {
            id: screenCol
            anchors.left: parent.left
            anchors.right: parent.right
            spacing: 6
            Txt { role: "label"; strong: true; text: "Écran"; font.pixelSize: 12 }
            CcLevel {
                Layout.fillWidth: true
                icon: "brightness_6"
                value: Bright.value
                accent: Theme.warning
                onMoved: v => Bright.set(v)
            }
        }
    }

    // ---- son ----
    GlanceTile {
        id: sound
        Layout.fillWidth: true
        Layout.preferredHeight: soundCol.implicitHeight + 24
        pad: 12
        ColumnLayout {
            id: soundCol
            anchors.left: parent.left
            anchors.right: parent.right
            spacing: 6
            Txt { role: "label"; strong: true; text: "Son"; font.pixelSize: 12 }
            CcLevel {
                Layout.fillWidth: true
                icon: "volume_up"
                iconOff: "volume_off"
                muted: Audio.muted
                maximum: Audio.maxVolume
                value: Audio.volume
                disabled: !Audio.sinkReady
                expandable: true
                expandTip: "Sortie : " + Audio.sinkName
                onMoved: v => Audio.setVolume(v)
                onIconClicked: Audio.toggleMute()
                onExpand: root.go("out")
            }
            CcLevel {
                Layout.fillWidth: true
                icon: "mic"
                iconOff: "mic_off"
                muted: Audio.micMuted
                maximum: 1
                value: Math.min(1, Audio.micVolume)
                disabled: !Audio.sourceReady
                accent: Theme.accent2
                expandable: true
                expandTip: "Micro & visio : " + Audio.inputName
                onMoved: v => Audio.setMicVolume(v)
                onIconClicked: Audio.toggleMic()
                onExpand: root.go("call")
            }
        }
    }

    // ---- lecteur ----
    GlanceTile {
        id: mediaTile
        Layout.fillWidth: true
        Layout.preferredHeight: mediaCard.implicitHeight
        visible: Players.has
        pad: 0
        MediaCard {
            id: mediaCard
            anchors.fill: parent
            fillAlpha: 0
            outlined: false
            highlight: false
        }
    }

    // ---- notifications ----
    GlanceTile {
        id: notifTile
        Layout.fillWidth: true
        Layout.preferredHeight: notifCol.implicitHeight + 24
        pad: 12
        ColumnLayout {
            id: notifCol
            anchors.left: parent.left
            anchors.right: parent.right
            spacing: 8
            RowLayout {
                Layout.fillWidth: true
                Txt { Layout.fillWidth: true; role: "label"; strong: true; font.pixelSize: 12; text: "Notifications" + (Notifs.count > 0 ? "  " + Notifs.count : "") }
                Txt {
                    visible: Notifs.count > 0
                    role: "caption"
                    color: Theme.accent
                    text: "Tout effacer"
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Notifs.dismissAll()
                    }
                }
            }
            Repeater {
                model: root.open ? Notifs.items.slice(-40).reverse() : []
                NotifCard {
                    required property var modelData
                    Layout.fillWidth: true
                    notif: modelData
                    compact: true
                }
            }
            RowLayout {
                Layout.fillWidth: true
                visible: Notifs.count === 0
                spacing: 10
                CcMacDot { icon: Notifs.dnd ? "do_not_disturb_on" : "notifications"; size: 30 }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    Txt { role: "label"; text: Notifs.dnd ? "Silence activé" : "Aucune notification"; font.pixelSize: 12 }
                    Txt { role: "caption"; color: Theme.textSub; font.pixelSize: 11; text: Notifs.dnd ? "Elles arrivent ici sans s'afficher." : "Tout est calme." }
                }
            }
        }
    }
}
