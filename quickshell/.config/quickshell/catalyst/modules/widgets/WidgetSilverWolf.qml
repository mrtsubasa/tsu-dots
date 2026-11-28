pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.rice
import qs.kit

// Silver Wolf (HSR) — le « pet » du bureau.
// Sprites : assets/silverwolf/sprite (base | lv999) × (chibi | portrait | icon)
// + expressions (relaxed, grumpy, confused, gentle, shy, surprised).
// Elle respire, cligne, réagit au survol, parle par bulles et suit la charge
// système. Réglages via props : variant, expression, mode, scale, bubble, autoTalk.
Item {
    id: root
    property string wid: ""

    // lecture défensive : pendant la construction, `wid` peut être vide
    readonly property var entry: WidgetStore.get(wid)
    readonly property var props: (entry && entry.props) ? entry.props : ({})

    // ---------------- réglages persistés ----------------
    readonly property string variant: props.variant === "lv999" ? "lv999" : "base"
    readonly property string mode: (props.mode === "portrait" || props.mode === "icon") ? props.mode : "chibi"
    readonly property bool showBubble: props.bubble !== false
    readonly property bool autoTalk: props.autoTalk !== false
    readonly property real scaleFactor: Number(props.scale) > 0 ? Number(props.scale) : 1

    // expression : forcée, ou « auto » = humeur d'après la charge CPU
    readonly property string expression: {
        const e = String(props.expression || "auto");
        if (e !== "auto")
            return e;
        const load = Number(SysInfo.cpu) || 0;
        if (load >= 0.85)
            return "grumpy";
        if (load >= 0.6)
            return "confused";
        return "relaxed";
    }

    // ---------------- assets ----------------
    readonly property string assetDir: Qt.resolvedUrl("../../assets/silverwolf/sprite/").toString().replace("file://", "")
    readonly property string spritePath: {
        if (mode === "portrait")
            return assetDir + variant + "_portrait.png";
        if (mode === "icon")
            return assetDir + variant + "_icon.png";
        return assetDir + "expr/" + variant + "/" + expression + ".png";
    }

    // ---------------- état vivant ----------------
    property bool _blink: false
    property bool _hovered: false
    property bool _poked: false
    property string _said: ""
    property int _lastMood: -1

    readonly property var lines: ({
        idle: [
            "… t'as fini de bosser ou je reste plantée là ?",
            "hé. hé. regarde-moi. voilà.",
            "ce bureau est nul, on joue ?",
            "je code mieux que toi, et je le prouve pas.",
            "bug ou feature ? oui."
        ],
        hover: [
            "hmm ? tu veux quoi ?",
            "touche pas, je suis un boss.",
            "encore un clic et je te nerf.",
            "mmh… continue, c'est agréable."
        ],
        poke: [
            "AIE. bon ok, t'as gagné.",
            "sérieux ? encore ?",
            "je vais te DDOS, fais gaffe.",
            "level 999, et toi ?",
            "gg. maintenant laisse-moi."
        ],
        busy: [
            "ça chauffe là… respire.",
            "ton CPU pleure. je l'entends.",
            "c'est qui qui compile tout ça ?",
            "je peux rien faire, t'es à 100 %."
        ],
        calm: [
            "calme plat. parfait pour un exploit.",
            "j'aime quand ça ronronne.",
            "rien à signaler. suspect."
        ]
    })

    function _pick(arr) {
        return arr[Math.floor(Math.random() * arr.length)];
    }

    function say(kind) {
        const l = lines[kind] || lines.idle;
        _said = _pick(l);
        bubble.opacity = 1;
        bubbleTimer.restart();
    }

    function poke() {
        _poked = true;
        pokeReset.restart();
        say("poke");
        popAnim.restart();
    }

    function _mood() {
        const load = Number(SysInfo.cpu) || 0;
        return load >= 0.85 ? 2 : (load >= 0.6 ? 1 : 0);
    }

    // ---------------- minuteries ----------------
    Timer {
        id: moodWatch
        interval: 15000
        running: root.autoTalk && root.visible
        repeat: true
        onTriggered: {
            const m = root._mood();
            if (root._lastMood !== -1 && m !== root._lastMood) {
                if (m === 2)
                    root.say("busy");
                else if (m === 0)
                    root.say("calm");
            }
            root._lastMood = m;
        }
    }

    Timer {
        id: idleTalk
        interval: 45000
        running: root.autoTalk && root.visible && !root._hovered
        repeat: true
        onTriggered: if (Math.random() < 0.5) root.say("idle")
    }

    Timer {
        id: blinkTimer
        interval: 3200 + Math.random() * 2600
        running: root.visible
        repeat: true
        onTriggered: {
            root._blink = true;
            blinkOff.restart();
            interval = 3200 + Math.random() * 2600;
        }
    }
    Timer { id: blinkOff; interval: 130; onTriggered: root._blink = false }
    Timer { id: pokeReset; interval: 1400; onTriggered: root._poked = false }
    Timer {
        id: bubbleTimer
        interval: 5200
        onTriggered: bubble.opacity = 0
    }

    // ---------------- rendu ----------------
    readonly property real side: Math.max(48, Math.min(width, height) * scaleFactor)

    Item {
        id: stage
        anchors.fill: parent

        Item {
            id: petHolder
            anchors.centerIn: parent
            width: Math.min(root.side, stage.height)
            height: width
            scale: popScale.s

            SequentialAnimation {
                id: popAnim
                NumberAnimation { target: popScale; property: "s"; to: 1.14; duration: 110 }
                NumberAnimation { target: popScale; property: "s"; to: 1.0; duration: 260; easing.type: Easing.OutBack }
            }
            QtObject { id: popScale; property real s: 1 }

            // halo
            Rectangle {
                anchors.centerIn: parent
                width: parent.width * 1.05
                height: width
                radius: width / 2
                color: Qt.alpha(Theme.accent, root._hovered ? 0.16 : 0.08)
                scale: root._hovered ? 1.06 : 1
                Behavior on scale { NumberAnimation { duration: Motion.dur(Motion.slow); easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: Motion.dur(Motion.fast) } }
            }

            Image {
                id: pet
                anchors.fill: parent
                fillMode: Image.PreserveAspectFit
                smooth: true
                mipmap: true
                source: "file://" + root.spritePath
                scale: breath.scale
            }

            SequentialAnimation {
                id: breath
                property real scale: 1
                running: root.visible
                loops: Animation.Infinite
                NumberAnimation { target: breath; property: "scale"; to: 1.02; duration: 1600; easing.type: Easing.InOutSine }
                NumberAnimation { target: breath; property: "scale"; to: 1.0; duration: 1600; easing.type: Easing.InOutSine }
            }

            // clignement : bandeau translucide sur les yeux
            Rectangle {
                visible: root._blink
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height * 0.34
                width: parent.width * 0.46
                height: parent.height * 0.055
                radius: height / 2
                color: Qt.alpha("#0b0a12", 0.55)
            }
        }

        // bulle de dialogue
        Rectangle {
            id: bubble
            visible: root.showBubble && root._said.length > 0
            opacity: 0
            anchors.horizontalCenter: petHolder.horizontalCenter
            anchors.bottom: petHolder.top
            anchors.bottomMargin: 2
            width: Math.min(stage.width, Math.max(120, txtBubble.implicitWidth + 20))
            height: txtBubble.implicitHeight + 14
            radius: Tokens.rMd
            color: Qt.alpha(Theme.s2, 0.94)
            border.width: 1
            border.color: Qt.alpha(Theme.accent, 0.55)
            Behavior on opacity { NumberAnimation { duration: Motion.dur(Motion.fast) } }

            Txt {
                id: txtBubble
                anchors.centerIn: parent
                width: parent.width - 18
                role: "caption"
                wrapMode: Text.WordWrap
                horizontalAlignment: Text.AlignHCenter
                text: root._said
            }
        }

        HoverHandler {
            onHoveredChanged: {
                root._hovered = hovered;
                if (hovered && !root._poked)
                    root.say("hover");
            }
        }

        StateLayer {
            anchors.fill: parent
            radius: Tokens.rMd
            hoverAlpha: 0
            pressAlpha: 0
            onClicked: root.poke()
        }
    }
}
