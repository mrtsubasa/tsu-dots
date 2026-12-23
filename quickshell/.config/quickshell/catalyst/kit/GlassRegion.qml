import QtQuick
import Quickshell
import qs.rice

// Zone de flou compositeur (ext-background-effect, niri) épousant une surface.
// À poser dans BackgroundEffect.blurRegion d'une PanelWindow. Inactif tant que
// le pack d'identité n'active pas le verre (chrome.glassBlur) ou que la surface
// est cachée. Jamais vide : une région vide fait flouter TOUTE la surface par
// niri → repli sur 1 px invisible.
Region {
    property Item target: null
    readonly property bool live: Tokens.glassBlur && !!target && target.visible && target.opacity > 0.05

    item: live ? target : null
    x: 0
    y: 0
    width: live ? target.width : 1
    height: live ? target.height : 1
}
