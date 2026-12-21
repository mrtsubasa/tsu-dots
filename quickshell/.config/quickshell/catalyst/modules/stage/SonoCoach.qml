pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.rice
import qs.kit

// Onglet Micro, sous Son studio (moteur v28) : sonner comme un pote, le coach, et les
// réglages fins que le coach déplace. Tout part de l'analyse (ou du réglage de départ).
ColumnLayout {
    id: coach
    required property var mic
    required property var st
    property var picked: []
    readonly property var tuning: mic.tuning || null
    readonly property string match: mic.match || ""
    spacing: 10
    visible: (st.version || 0) >= 28

    function toggle(id) {
        const i = picked.indexOf(id);
        picked = i >= 0 ? picked.filter(x => x !== id) : (id === "parfait" ? ["parfait"] : picked.filter(x => x !== "parfait").concat([id]));
    }
    function dbText(v) {
        return (v > 0 ? "+" : "") + v.toFixed(1) + " dB";
    }
    function pct(v) {
        return Math.round(v * 100) + " %";
    }

    Divider { Layout.fillWidth: true }
    Txt { role: "overline"; text: "Sonner comme un pote" }
    Txt {
        Layout.fillWidth: true
        role: "caption"
        wrapMode: Text.WordWrap
        text: "En vocal Discord, quand le pote dont tu kiffes le micro parle seul (sans musique ni stream), enregistre " + Sono.refSeconds + " s : seul le son de Discord est capté. VoxMix mesure son timbre et sa régularité, et cale ta chaîne dessus."
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        Field {
            id: refName
            Layout.fillWidth: true
            placeholder: "Son prénom"
            onAccepted: Sono.recordRef(refName.text.trim())
        }
        Button {
            height_: 36
            variant: "primary"
            icon: "fiber_manual_record"
            text: Sono.refBusy === "record" ? "Écoute… " + Math.ceil(Sono.refLeft) + " s" : Sono.refBusy === "import" ? "Mesure…" : "Enregistrer"
            disabled: Sono.refBusy.length > 0 || !refName.text.trim().length
            onClicked: Sono.recordRef(refName.text.trim())
        }
        Button {
            height_: 36
            icon: "upload_file"
            text: "WAV"
            disabled: Sono.refBusy.length > 0 || !refName.text.trim().length
            onClicked: Sono.importRef(refName.text.trim())
        }
    }
    Txt {
        visible: text.length > 0
        Layout.fillWidth: true
        role: "caption"
        color: Sono.refError.length ? Theme.error : Theme.accent
        wrapMode: Text.WordWrap
        text: Sono.refError || Sono.refResult
    }
    Flow {
        visible: Sono.voiceRefs.length > 0
        Layout.fillWidth: true
        spacing: 6
        Button {
            height_: 30
            text: "Courbe équilibrée"
            variant: coach.match === "" ? "primary" : "secondary"
            onClicked: Sono.send({ cmd: "mic.match", name: "" })
        }
        Repeater {
            model: Sono.voiceRefs
            Button {
                required property var modelData
                height_: 30
                icon: "record_voice_over"
                text: modelData.name
                variant: coach.match === modelData.name ? "primary" : "secondary"
                onClicked: Sono.send({ cmd: "mic.match", name: modelData.name })
            }
        }
    }
    RowLayout {
        visible: coach.match.length > 0
        Layout.fillWidth: true
        spacing: 10
        Txt {
            Layout.fillWidth: true
            role: "caption"
            color: Theme.textSub
            wrapMode: Text.WordWrap
            text: {
                const r = Sono.voiceRefs.find(v => v.name === coach.match);
                return r ? r.summary : "";
            }
        }
        Segmented {
            compact: true
            model: [{ id: "0.4", label: "Un peu" }, { id: "0.7", label: "Bien" }, { id: "1", label: "À fond" }]
            current: coach.tuning ? (coach.tuning.match_share <= 0.5 ? "0.4" : coach.tuning.match_share < 0.9 ? "0.7" : "1") : "0.7"
            onSelected: id => Sono.send({ cmd: "mic.match", name: coach.match, share: Number(id) })
        }
        IconButton {
            icon: "delete"
            tooltip: "Oublier la voix de " + coach.match
            onClicked: {
                Sono.send({ cmd: "voice.ref.delete", name: coach.match });
                Sono.send({ cmd: "mic.match", name: "" });
            }
        }
    }

    Divider { Layout.fillWidth: true }
    RowLayout {
        Layout.fillWidth: true
        Txt { Layout.fillWidth: true; role: "overline"; text: "Coach" }
        Txt { role: "mono"; font.pixelSize: 11; color: Sono.coachClaude ? Theme.accent : Theme.textSub; text: (Sono.coachClaude ? "Claude" : "règles simples") + (Sono.coachRounds ? " · " + Sono.coachRounds + " tour" + (Sono.coachRounds > 1 ? "s" : "") : "") }
    }
    Txt {
        Layout.fillWidth: true
        role: "caption"
        wrapMode: Text.WordWrap
        text: Sono.coachClaude
            ? "Teste ta voix, coche ce qui te gêne : Claude retouche la chaîne d'après les mesures de ta voix, ta référence et les tours d'avant."
            : "Teste ta voix, coche ce qui te gêne : chaque tour fait un petit pas. Pour que Claude décide, mets ta clé API dans ~/.config/voxmix/anthropic-key."
    }
    Flow {
        Layout.fillWidth: true
        spacing: 6
        Repeater {
            model: Sono.coachFeedback
            Button {
                required property var modelData
                height_: 30
                text: modelData.label
                variant: coach.picked.indexOf(modelData.id) >= 0 ? "primary" : "secondary"
                onClicked: coach.toggle(modelData.id)
            }
        }
    }
    Field {
        id: note
        Layout.fillWidth: true
        placeholder: "Autre chose à lui dire ? (facultatif)"
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        Button {
            height_: 40
            icon: "mic"
            text: Sono.voiceTest === "record" ? "Parle… " + Sono.voiceTestSeconds + " s" : Sono.voiceTest === "play" ? "Réécoute…" : "Tester ma voix"
            disabled: Sono.voiceTest.length > 0
            onClicked: Sono.testVoice()
        }
        Button {
            Layout.fillWidth: true
            height_: 40
            variant: "primary"
            icon: "auto_fix_high"
            text: Sono.coachBusy ? (Sono.coachClaude ? "Claude réfléchit…" : "Ajustement…") : (Sono.coachClaude ? "Ajuster avec Claude" : "Ajuster")
            disabled: Sono.coachBusy || (!coach.picked.length && !note.text.trim().length) || !coach.tuning
            onClicked: {
                Sono.coach(coach.picked, note.text.trim());
                coach.picked = [];
                note.text = "";
            }
        }
        IconButton {
            icon: "undo"
            tooltip: "Annuler le dernier tour"
            disabled: Sono.coachBusy || !Sono.coachRounds
            onClicked: Sono.coachUndo()
        }
        IconButton {
            icon: "restart_alt"
            tooltip: "Effacer toutes les retouches"
            disabled: Sono.coachBusy || !coach.tuning
            onClicked: Sono.coachReset()
        }
    }
    Txt {
        visible: !coach.tuning
        Layout.fillWidth: true
        role: "caption"
        color: Theme.warning
        wrapMode: Text.WordWrap
        text: "Lance d'abord « Analyser ma voix » (ou le réglage de départ) : le coach part de là."
    }
    Txt {
        visible: text.length > 0
        Layout.fillWidth: true
        role: "caption"
        color: Sono.coachError.length ? Theme.error : Theme.accent
        wrapMode: Text.WordWrap
        text: Sono.coachError || (Sono.coachMessage + (Sono.coachTip.length ? "\n" + Sono.coachTip : ""))
    }

    // Les réglages que le coach déplace, à la main.
    GridLayout {
        visible: !!coach.tuning
        Layout.fillWidth: true
        columns: 3
        columnSpacing: 14
        rowSpacing: 10
        SonoCtl { label: "Chaleur"; key: "mic.tune.warmth_db"; from: -6; to: 6; value: coach.tuning ? coach.tuning.warmth_db : 0; text: coach.dbText(value) }
        SonoCtl { label: "Effet carton"; key: "mic.tune.mud_db"; from: -6; to: 6; value: coach.tuning ? coach.tuning.mud_db : 0; text: coach.dbText(value) }
        SonoCtl { label: "Présence"; key: "mic.tune.presence_db"; from: -6; to: 6; value: coach.tuning ? coach.tuning.presence_db : 0; text: coach.dbText(value) }
        SonoCtl { label: "Air"; key: "mic.tune.air_db"; from: -6; to: 6; value: coach.tuning ? coach.tuning.air_db : 0; text: coach.dbText(value) }
        SonoCtl { label: "Corps"; key: "mic.tune.body"; value: coach.tuning ? coach.tuning.body : 0; text: coach.pct(value) }
        SonoCtl { label: "Clarté"; key: "mic.tune.clarity"; value: coach.tuning ? coach.tuning.clarity : 0; text: coach.pct(value) }
        SonoCtl { label: "Niveleur"; key: "mic.tune.leveler"; value: coach.tuning ? coach.tuning.leveler : 0; text: coach.pct(value) }
        SonoCtl { label: "Densité"; key: "mic.tune.density"; from: -1; to: 1; value: coach.tuning ? coach.tuning.density : 0; text: (value > 0 ? "+" : "") + Math.round(value * 100) + " %" }
        SonoCtl { label: "Débruitage"; key: "mic.tune.denoise_db"; from: -12; to: 24; value: coach.tuning ? coach.tuning.denoise_db : 0; text: coach.dbText(value) }
        SonoCtl { label: "Sifflantes"; key: "mic.tune.deess_db"; from: -4; to: 6; value: coach.tuning ? coach.tuning.deess_db : 0; text: coach.dbText(value) }
        SonoCtl { label: "Respirations"; key: "mic.tune.debreath"; value: coach.tuning ? coach.tuning.debreath : 0; text: coach.pct(value) }
        SonoCtl { label: "Volume"; key: "mic.tune.loudness_db"; from: -6; to: 6; value: coach.tuning ? coach.tuning.loudness_db : 0; text: coach.dbText(value) }
    }

    // VoxMix Jeux (moteur v29) : le même micro, refait pour le vocal à bas débit des jeux.
    Divider { Layout.fillWidth: true; visible: !!coach.st.game }
    RowLayout {
        visible: !!coach.st.game
        Layout.fillWidth: true
        Txt { Layout.fillWidth: true; role: "overline"; text: "Micro jeux" }
        Button {
            height_: 30
            icon: "sports_esports"
            text: coach.st.game && coach.st.game.on ? "Activé" : "Coupé"
            variant: coach.st.game && coach.st.game.on ? "primary" : "secondary"
            onClicked: Sono.send({ cmd: "game.route", on: !(coach.st.game && coach.st.game.on) })
        }
    }
    Txt {
        visible: !!coach.st.game
        Layout.fillWidth: true
        role: "caption"
        wrapMode: Text.WordWrap
        text: "« VoxMix Jeux » : ta voix plus forte et régulière, le fond baissé entre les mots, pour que le vocal des jeux (Roblox…) n'ait rien à rattraper. Il se règle tout seul d'après l'analyse ; un jeu qui ouvre le micro y est envoyé tout seul (onglet Applis pour changer)."
    }
    GridLayout {
        visible: !!coach.st.game
        Layout.fillWidth: true
        columns: 3
        columnSpacing: 14
        rowSpacing: 10
        SonoCtl { label: "Volume jeux"; key: "game.boost"; from: -6; to: 12; value: coach.st.game ? coach.st.game.boost : 2; text: coach.dbText(value) }
        SonoCtl { label: "Silence entre les mots"; key: "game.gate"; value: coach.st.game ? coach.st.game.gate : 0.6; text: value < 0.01 ? "off" : coach.pct(value) }
    }
}
