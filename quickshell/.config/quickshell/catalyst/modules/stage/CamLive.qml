import QtQuick
import QtQuick.Effects
import QtMultimedia
import qs.rice

// Aperçu en direct de la caméra virtuelle (ce que voient Discord/navigateur).
// Lit le loopback v4l2 en simple lecteur : la session est recréée après
// chaque relance du filtre (Cam.restarting) pour relire la liste des
// périphériques. Ne s'ouvre jamais sur la vraie webcam.
Item {
    id: root
    property bool want: true
    property real radius: Tokens.rLg
    property int fillMode: VideoOutput.PreserveAspectCrop
    readonly property bool ready: ld.item ? ld.item.ready : false

    property bool hold: false
    Connections {
        target: Cam
        function onRestarting() {
            root.hold = true;
            holdT.restart();
        }
    }
    Timer { id: holdT; interval: 1400; onTriggered: root.hold = false }

    Loader {
        id: ld
        anchors.fill: parent
        active: root.want && root.visible && Cam.on && !root.hold
        sourceComponent: Item {
            readonly property bool ready: vo.sourceRect.width > 0
            readonly property string wanted: Cam.sink.indexOf("video0") >= 0 ? "OBS Virtual" : "Catalyst Cam"
            readonly property var dev: {
                const v = md.videoInputs;
                for (let i = 0; i < v.length; i++)
                    if (v[i].id === Cam.sink || v[i].description.indexOf(wanted) >= 0)
                        return v[i];
                return null;
            }

            MediaDevices { id: md }
            CaptureSession {
                camera: Camera {
                    cameraDevice: dev ? dev : md.defaultVideoInput
                    active: dev !== null
                }
                videoOutput: vo
            }
            VideoOutput {
                id: vo
                anchors.fill: parent
                fillMode: root.fillMode
                visible: false
            }
            Rectangle {
                id: mask
                anchors.fill: parent
                radius: root.radius
                visible: false
                layer.enabled: true
            }
            MultiEffect {
                anchors.fill: parent
                source: vo
                visible: parent.ready
                maskEnabled: true
                maskSource: mask
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1.0
            }
        }
    }
}
