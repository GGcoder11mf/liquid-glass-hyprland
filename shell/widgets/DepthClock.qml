import QtQuick
import QtQuick.Effects
import Quickshell
import qs.services
import qs.clock

// The date and the big clock on the wallpaper. Any face from clock/Face.qml is drawn as a plain shape, and
// "glass" really bends the wallpaper: the shader refracts `back` through that shape.
Item {
    id: root
    property Item back
    property Item front                               // what stands before the clock: the glass must not bend that
    property bool running: true                       // false while nobody can see it: no seconds
    property bool small: false
    property real lock: 0                             // 0 desktop … 1 lock screen: makes room for the password
    // what is shown; every one defaults to the user's setting (the settings page shows other faces)
    property string face: Prefs.clockFace
    property string _face: face
    readonly property var info: Clocks.info(_face)
    readonly property string look: Prefs.clockStyle
    readonly property bool secs: Prefs.clockShowSecs && info.secs === true
    readonly property real u: Math.min(width / 1920, height / 1080)
    readonly property color inkAuto: Wall.lightTop ? Qt.rgba(0.05, 0.07, 0.14, 0.82) : Qt.rgba(1, 1, 1, 0.94)
    readonly property color pick: ({ white: "#f7f7fa", black: "#0d1220" })[Prefs.clockColor] ?? Theme.accents[Prefs.clockColor] ?? Theme.accent
    readonly property color ink: Prefs.clockColor === "auto" ? inkAuto : pick
    readonly property Item box: box
    readonly property rect block: Qt.rect(blockX, blockY, blockW, blockH)

    SystemClock { id: clock; precision: root.secs && root.running ? SystemClock.Seconds : SystemClock.Minutes }

    // a new face fades in; nothing jumps
    onFaceChanged: if (face !== _face) swap.restart()
    SequentialAnimation {
        id: swap
        NumberAnimation { target: root; property: "_in"; to: 0; duration: 150; easing.type: Easing.InQuad }
        ScriptAction { script: root._face = root.face }
        NumberAnimation { target: root; property: "_in"; to: 1; duration: 340; easing.type: Easing.OutCubic }
    }
    property real _in: 1

    // ── placement ──
    readonly property string pos: info.full ? "auto" : Prefs.clockPos
    readonly property bool free: pos === "free"            // clockDX, clockDY = the clock's centre, as fractions of the screen
    readonly property real ax: free ? 0.5 : pos === "auto" ? (info.home ?? [0.5])[0] : pos.includes("l") ? 0 : pos.includes("r") ? 1 : 0.5
    readonly property real ay: pos === "auto" ? (info.home ?? [0, 0])[1] : pos.startsWith("t") ? 0 : pos.startsWith("b") ? 1 : 0.5
    readonly property string dateAt: !Prefs.clockShowDate ? "none" : info.date ?? "above"
    readonly property real dateH: dateAt === "above" || dateAt === "below" ? Math.round(44 * u) : 0
    readonly property real blockH: glyphFace.implicitHeight + dateH
    // very large settings shrink to what the screen can hold
    property real fit: 1
    function refit(): void {
        if (!(width > 0 && height > 0)) return;          // the screen isn't known yet; a fit of 0 could never grow again
        const w = glyphFace.implicitWidth / fit, h = glyphFace.implicitHeight / fit;
        if (!(w > 0 && h > 0)) return;
        const nf = Clocks.info(glyphFace.face), sky = pos === "auto" && Wall.layered ? nf.sky ?? 0 : 0;
        const f = Math.min(sky ? 1.2 : 1, width * 0.94 / w, (sky ? height * sky : height * 0.74) / h);
        if (f > 0 && Math.abs(f - fit) > 0.008) fit = f;
    }
    onPosChanged: Qt.callLater(refit)
    readonly property bool _lay: Wall.layered
    on_LayChanged: Qt.callLater(refit)
    Connections {
        target: glyphFace
        function onImplicitWidthChanged(): void { Qt.callLater(root.refit); }
        function onImplicitHeightChanged(): void { Qt.callLater(root.refit); }
    }
    readonly property real blockW: Math.max(glyphFace.implicitWidth, dateH > 0 ? dateText.implicitWidth : 0)
    readonly property real topY: height * 0.082
    readonly property real sideM: 64 * u
    readonly property real blockX: free ? Math.round(Prefs.clockDX * width - blockW / 2) : Math.round(sideM + (width - 2 * sideM - blockW) * ax)
    readonly property real homeY: topY + (height * 0.875 - topY - blockH) * ay
    // Automatic: every face stands behind the scenery. Slide it up or down until the hills (or the near part of the
    // picture) hide a little of it, but never so much that it can't be read.
    readonly property real tuckY: {
        if (pos !== "auto" || !Wall.layered || !(blockH > 1) || width < 1) return homeY;
        const x = box.x / width, w = box.width / width, h = blockH / height, asp = width / height, last = height * 0.90 - blockH;
        let best = homeY, score = 1e9;
        for (let y = topY; y <= Math.max(topY, last); y += height * 0.012) {
            const [c, q] = Wall.cover(x, y / height, w, h, asp);
            const s = Math.max(0, 0.07 - c) * 9 + Math.max(0, c - 0.17) * 5 + Math.max(0, q - 0.55) * 4 + Math.abs(y - homeY) / height * 0.7;
            if (s < score) { score = s; best = y; }
        }
        return best;
    }
    readonly property real wantY: free ? Prefs.clockDY * height - blockH / 2 : tuckY
    // on the lock screen a clock standing where the controls are moves up
    readonly property bool central: blockX < width / 2 + 210 * u && blockX + blockW > width / 2 - 210 * u && !info.full
    readonly property real blockAt: wantY - (central ? lock * Math.max(0, Math.min(wantY - topY, wantY + blockH - height * 0.585)) : 0)
    readonly property real blockY: lock > 0 && lock < 1 ? blockAt : Math.round(blockAt)      // in whole pixels only when it stands still

    // The scenery is always solid. Only a clock dragged almost completely behind it makes it see-through.
    property real frontT: !Wall.layered || !(blockH > 1) ? 1 : Wall.cover(box.x / width, blockY / height, box.width / width, blockH / height, width / height)[0] > 0.86 ? 0.35 : 1
    Behavior on frontT { NumberAnimation { duration: 260 } }

    Text {
        id: dateText
        visible: root.dateAt !== "none"
        x: root.dateAt === "top" ? Math.round((root.width - width) / 2) : Math.round(root.blockX + (root.blockW - width) * root.ax)
        y: root.dateAt === "top" ? root.topY : root.dateAt === "below" ? root.blockY + root.blockH - height : root.blockY
        text: Qt.formatDate(clock.date, "dddd d MMMM")
        color: root.look === "solid" ? root.ink : root.inkAuto
        font.family: "Inter Display"
        font.pixelSize: Math.round(27 * root.u)
        font.weight: Font.DemiBold
        renderType: root.small ? Text.QtRendering : Text.NativeRendering
        antialiasing: true
        opacity: root._in
    }

    Item {
        id: box
        readonly property int pad: Math.ceil(26 * Math.max(0.5, root.u) + (root._face === "neon" ? 0.2 * glyphFace.em : 0))
        readonly property real ss: Math.max(1, Math.min(3, Math.sqrt(14e6 / Math.max(1, width * height))))
        readonly property real soften: Math.max(3, Math.min(30, Math.round(glyphFace.stem * 0.6)))      // half the stroke: rounds the whole digit
        x: root.blockX + Math.round((root.blockW - glyphFace.implicitWidth) * root.ax) - pad
        y: root.blockY + (root.dateAt === "above" ? root.dateH : 0) - pad
        width: Math.ceil(glyphFace.implicitWidth) + 2 * pad
        height: Math.ceil(glyphFace.implicitHeight) + 2 * pad
        opacity: root._in
        scale: 0.97 + 0.03 * root._in

        Item {
            id: glyph
            anchors.fill: parent
            Face {
                id: glyphFace
                x: box.pad; y: box.pad
                face: root._face
                t: Clocks.parts(clock.date)
                em: Math.round(236 * root.u * Prefs.clockSize * root.fit)
                areaW: root.width; areaH: root.height
                family: Prefs.clockFont; weight: Prefs.clockWeight
                sx: Prefs.clockWide; sy: Prefs.clockStretch
                secs: root.secs
                align: root.ax
                ss: box.ss
                ink: root.look === "solid" ? root.ink : "white"
                motion: root.visible && root.running
            }
        }
        // hideSource, not visible: false: Qt doesn't repaint animations inside invisible items
        ShaderEffectSource {
            id: glyphTex
            anchors.fill: parent
            sourceItem: root.look !== "solid" ? glyph : null
            hideSource: true; visible: false; smooth: true
            textureSize: Qt.size(Math.ceil(width * box.ss), Math.ceil(height * box.ss))      // averaged down in the shader
        }
        // blurred copy = the thickness of the glass
        MultiEffect {
            id: softFx
            anchors.fill: parent
            visible: root.look !== "solid"
            source: glyphTex
            autoPaddingEnabled: false
            blurEnabled: true
            blur: 1
            blurMax: box.soften
        }
        ShaderEffectSource { id: softTex; anchors.fill: parent; sourceItem: root.look !== "solid" ? softFx : null; hideSource: true; visible: false; live: true }
        ShaderEffectSource {
            id: backTex
            sourceItem: root.visible && root.look !== "solid" ? root.back : null
            sourceRect: Qt.rect(box.x, box.y, box.width, box.height)
            visible: false
        }
        ShaderEffectSource {
            id: frontTex
            sourceItem: root.visible && root.look !== "solid" ? root.front : null
            sourceRect: Qt.rect(box.x, box.y, box.width, box.height)
            visible: false
        }
        ShaderEffect {
            id: behindFx
            anchors.fill: parent
            visible: root.look !== "solid" && root.front !== null
            property var back: backTex
            property var front: frontTex
            property vector2d res: Qt.vector2d(width, height)
            fragmentShader: Qt.resolvedUrl("../shaders/behind.frag.qsb")
        }
        ShaderEffectSource { id: behindTex; anchors.fill: parent; sourceItem: behindFx.visible ? behindFx : null; hideSource: true; visible: false; mipmap: true; smooth: true }
        ShaderEffect {
            anchors.fill: parent
            visible: root.look !== "solid"
            property var glyph: glyphTex
            property var soft: softTex
            property var back: root.front ? behindTex : backTex
            property vector2d res: Qt.vector2d(width, height)
            property real bend: 9 * Math.pow(box.soften / 22, 1.4)
            property real frost: root.look === "tinted" ? 0.9 : 0.5
            // a vector, not a color: Qt premultiplies colors on their way to a shader, which turned white into grey
            // hairlines have no body to bend light with: the thinner the strokes, the whiter the glass
            readonly property real fine: Math.max(0, Math.min(1, (26 - glyphFace.stem) / 20))
            readonly property color tintC: root.look === "tinted" ? Qt.rgba(root.pick.r, root.pick.g, root.pick.b, 0.55 + 0.35 * fine)
                : Wall.lightTop ? Qt.rgba(1, 1, 1, 0.5 + 0.4 * fine) : Qt.rgba(1, 1, 1, 0.40 + 0.45 * fine)
            property vector4d tint: Qt.vector4d(tintC.r, tintC.g, tintC.b, tintC.a)
            property real rim: 1.0
            fragmentShader: Qt.resolvedUrl("../shaders/glyphglass.frag.qsb")
        }
    }
}
