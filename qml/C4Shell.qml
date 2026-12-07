import QtQuick
import QtQuick.Shapes

// Colorfly Pocket HiFi C4 Pro (2011) front, measured off the maker's straight-on product shots,
// body 70 x 125 mm:
//   black walnut shell; a brushed brass plate on the front held by four screws (+ two hex nuts at the
//   line under the screen)
//   raised brass frame round the screen (2.4", 320 x 240, landscape)
//   a recessed black well shaped like two interlocking L's: the upper key (M, up, left), the lower key
//   (right, down, return), and a square red-lit key where they meet
//   bottom-left: a small brass bezel with two keys, the music note (EQ) and SRC (upsampling)
//   right: the ALPS volume slider in a tall brass frame
// No Colorfly logo on the front (the real one has none there either; it's engraved on the back).
Item {
    id: shell
    property var model
    property var finish
    property real volume: 0.5             // where the slider sits (the playing app's volume)
    readonly property real k: model.ppm
    property alias screenSlot: slot
    width: model.w * k
    height: model.h * k

    signal key(string which)              // "menu" "up" "down" "left" "right" "ok" "back" "eq" "src"
    signal volumeSet(real v)              // the slider was dragged
    signal tick(int d)                    // mouse wheel over the keys
    signal dragRequested()
    signal contextRequested()

    function mm(v) { return v * k }
    readonly property color plate: finish.face
    readonly property color bezel: finish.bezel
    readonly property color wood: finish.wood
    readonly property real patina: finish.patina
    readonly property color groove: Qt.darker(plate, 3.2)
    readonly property color keyFace: "#3b3936"
    readonly property color keyInk: "#d8d4cc"
    property string held: ""              // the key being pressed, for the press look

    // ---------- the walnut shell ----------
    Rectangle {
        id: woodBody
        anchors.fill: parent
        radius: mm(5.5)
        color: shell.wood
        border.width: 1; border.color: Qt.darker(shell.wood, 1.6)
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onPressed: m => m.button === Qt.RightButton ? shell.contextRequested() : shell.dragRequested()
        }
    }
    Canvas {        // grain: long wavy streaks running top to bottom
        anchors.fill: parent
        anchors.margins: 1
        property color base: shell.wood
        onBaseChanged: requestPaint()
        onWidthChanged: requestPaint()
        onPaint: {
            const c = getContext("2d")
            c.reset()
            const w = width, h = height, r = shell.mm(5.5)
            c.beginPath(); c.roundedRect(0, 0, w, h, r, r); c.clip()
            let seed = 7
            const rnd = () => { seed = (seed * 16807) % 2147483647; return seed / 2147483647 }
            for (let i = 0; i < 70; i++) {
                const x0 = rnd() * w, amp = 2 + rnd() * 6, f = 0.004 + rnd() * 0.01, ph = rnd() * 6
                c.strokeStyle = rnd() < 0.6 ? Qt.rgba(0, 0, 0, 0.10 + rnd() * 0.18) : Qt.rgba(1, 0.85, 0.6, 0.05 + rnd() * 0.07)
                c.lineWidth = 0.6 + rnd() * 1.8
                c.beginPath()
                for (let y = 0; y <= h; y += 6) {
                    const x = x0 + Math.sin(y * f + ph) * amp
                    y === 0 ? c.moveTo(x, y) : c.lineTo(x, y)
                }
                c.stroke()
            }
            // a soft sheen down the middle, darker at the rounded edges
            const g = c.createLinearGradient(0, 0, w, 0)
            g.addColorStop(0, Qt.rgba(0, 0, 0, 0.35)); g.addColorStop(0.12, Qt.rgba(0, 0, 0, 0))
            g.addColorStop(0.88, Qt.rgba(0, 0, 0, 0)); g.addColorStop(1, Qt.rgba(0, 0, 0, 0.35))
            c.fillStyle = g; c.fillRect(0, 0, w, h)
        }
    }

    // ---------- the brass plate ----------
    Rectangle {     // a dark seam where metal meets wood
        x: mm(3.0); y: mm(5.7); width: mm(64); height: mm(116.4)
        radius: mm(2.3)
        color: Qt.darker(shell.wood, 2.2)
    }
    Canvas {
        id: plateCanvas
        x: mm(3.3); y: mm(6.0); width: mm(63.4); height: mm(115.8)
        property color base: shell.plate
        property real wear: shell.patina
        onBaseChanged: requestPaint()
        onWearChanged: requestPaint()
        onWidthChanged: requestPaint()
        onPaint: {
            const c = getContext("2d")
            c.reset()
            const w = width, h = height, r = shell.mm(2)
            c.beginPath(); c.roundedRect(0, 0, w, h, r, r); c.clip()
            c.fillStyle = base; c.fillRect(0, 0, w, h)
            // brushing runs top to bottom
            let seed = 11
            const rnd = () => { seed = (seed * 16807) % 2147483647; return seed / 2147483647 }
            for (let i = 0; i < w * 5; i++) {      // fine hairlines, mostly short
                const x = rnd() * w
                c.fillStyle = rnd() < 0.5 ? Qt.rgba(1, 1, 0.92, 0.03 + rnd() * 0.06) : Qt.rgba(0.1, 0.07, 0.02, 0.03 + rnd() * 0.07)
                const len = h * (0.05 + rnd() * rnd() * 0.6)
                c.fillRect(x, rnd() * (h - len), 0.5 + rnd() * 0.5, len)
            }
            // light from the top-left
            const g = c.createLinearGradient(0, 0, w * 0.7, h)
            g.addColorStop(0, Qt.rgba(1, 1, 0.9, 0.16)); g.addColorStop(0.5, Qt.rgba(1, 1, 1, 0))
            g.addColorStop(1, Qt.rgba(0, 0, 0, 0.18))
            c.fillStyle = g; c.fillRect(0, 0, w, h)
            // antique wear: dark clouds round the edges and in patches, as on the aged brass
            if (wear > 0) {
                const blot = (x, y, rad, a) => {
                    const rg = c.createRadialGradient(x, y, 0, x, y, rad)
                    rg.addColorStop(0, Qt.rgba(0.12, 0.08, 0.03, a * wear)); rg.addColorStop(1, Qt.rgba(0.12, 0.08, 0.03, 0))
                    c.fillStyle = rg; c.fillRect(x - rad, y - rad, rad * 2, rad * 2)
                }
                const m = shell.mm(1)
                for (let i = 0; i < 10; i++) blot(rnd() * w, h * 0.42 + rnd() * h * 0.58, m * (6 + rnd() * 10), 0.18 + rnd() * 0.2)
                blot(w * 0.62, h * 0.6, m * 11, 0.4)          // the dark patch right of the keys
                blot(w * 0.9, h * 0.75, m * 9, 0.35)
                const e = c.createLinearGradient(0, 0, w, 0)
                e.addColorStop(0, Qt.rgba(0.1, 0.07, 0.02, 0.35 * wear)); e.addColorStop(0.08, Qt.rgba(0, 0, 0, 0))
                e.addColorStop(0.92, Qt.rgba(0, 0, 0, 0)); e.addColorStop(1, Qt.rgba(0.1, 0.07, 0.02, 0.35 * wear))
                c.fillStyle = e; c.fillRect(0, 0, w, h)
            }
        }
    }
    // the rail round the plate's edge
    Rectangle {
        x: mm(4.3); y: mm(7.0); width: mm(61.4); height: mm(113.8)
        radius: mm(1.4)
        color: "transparent"
        border.width: Math.max(1, mm(0.28)); border.color: Qt.rgba(0, 0, 0, 0.45)
    }
    Rectangle {
        x: mm(4.3) + 1; y: mm(7.0) + 1; width: mm(61.4); height: mm(113.8)
        radius: mm(1.4)
        color: "transparent"
        border.width: 1; border.color: Qt.rgba(1, 1, 0.9, 0.25)
    }

    // grooves that cut the lower plate into panels (a dark cut with a lit edge under it)
    component Groove: Item {
        property real x1; property real y1; property real x2; property real y2
        x: shell.mm(x1); y: shell.mm(y1)
        width: Math.max(Math.max(1, shell.mm(0.35)), shell.mm(x2 - x1))
        height: Math.max(Math.max(1, shell.mm(0.35)), shell.mm(y2 - y1))
        Rectangle { anchors.fill: parent; color: Qt.rgba(0.05, 0.03, 0.01, 0.8) }
        Rectangle {
            x: parent.width > parent.height ? 0 : parent.width
            y: parent.width > parent.height ? parent.height : 0
            width: parent.width > parent.height ? parent.width : 1
            height: parent.width > parent.height ? 1 : parent.height
            color: Qt.rgba(1, 1, 0.85, 0.3)
        }
    }
    Groove { x1: 4.3; y1: 55.3; x2: 65.7; y2: 55.65 }     // under the screen frame
    Groove { x1: 45.2; y1: 55.6; x2: 45.55; y2: 120.8 }   // the slider's column
    Groove { x1: 23.6; y1: 55.6; x2: 23.95; y2: 62.6 }
    Groove { x1: 7.8; y1: 110.8; x2: 45.2; y2: 111.15 }
    Groove { x1: 20.0; y1: 111.1; x2: 20.35; y2: 120.8 }

    // ---------- raised brass parts ----------
    component Raised: Item {
        property real rx; property real ry; property real rw; property real rh; property real rr: 1
        property color metal: shell.plate
        x: shell.mm(rx); y: shell.mm(ry); width: shell.mm(rw); height: shell.mm(rh)
        Rectangle {     // its shadow / the cut round it
            anchors.fill: parent; anchors.margins: -Math.max(1, shell.mm(0.3))
            radius: shell.mm(parent.rr) + shell.mm(0.3)
            color: Qt.rgba(0.04, 0.03, 0.01, 0.75)
        }
        Rectangle {
            anchors.fill: parent
            radius: shell.mm(parent.rr)
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.lighter(metal, 1.32) }
                GradientStop { position: 0.18; color: Qt.lighter(metal, 1.08) }
                GradientStop { position: 0.8; color: Qt.darker(metal, 1.12) }
                GradientStop { position: 1; color: Qt.darker(metal, 1.5) }
            }
            border.width: 1; border.color: Qt.lighter(metal, 1.25)
        }
    }
    // the screen frame
    Raised { rx: 5.0; ry: 7.2; rw: 60; rh: 47.0; rr: 1.6; metal: shell.bezel }
    Rectangle {     // its inner step down to the glass
        x: mm(7.2); y: mm(8.7); width: mm(55.6); height: mm(44)
        radius: mm(1)
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.darker(shell.bezel, 1.6) }
            GradientStop { position: 0.5; color: Qt.darker(shell.bezel, 1.15) }
            GradientStop { position: 1; color: Qt.lighter(shell.bezel, 1.2) }
        }
    }
    Rectangle {     // the glass
        x: mm(8.2); y: mm(9.6); width: mm(53.6); height: mm(41.9)
        radius: mm(0.7)
        color: "#050505"
        border.width: 1; border.color: "#000"
    }
    Item {
        id: slot
        x: mm(shell.model.screen.x); y: mm(shell.model.screen.y)
        width: mm(shell.model.screen.w); height: mm(shell.model.screen.h)
        clip: true
    }

    // screws and nuts
    component Screw: Item {
        property real cx; property real cy
        x: shell.mm(cx) - width / 2; y: shell.mm(cy) - height / 2
        width: shell.mm(2.2); height: width
        Rectangle {
            anchors.fill: parent; radius: width / 2
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.lighter(shell.plate, 1.4) }
                GradientStop { position: 1; color: Qt.darker(shell.plate, 1.7) }
            }
            border.width: 1; border.color: Qt.darker(shell.plate, 2.4)
        }
        Rectangle { anchors.centerIn: parent; width: parent.width * 0.62; height: Math.max(1, shell.mm(0.28)); rotation: 35; color: Qt.darker(shell.plate, 2.6) }
        Rectangle { anchors.centerIn: parent; width: parent.width * 0.62; height: Math.max(1, shell.mm(0.28)); rotation: 125; color: Qt.darker(shell.plate, 2.6) }
    }
    component Nut: Shape {
        property real cx; property real cy
        readonly property real s: shell.mm(1.35)
        x: shell.mm(cx); y: shell.mm(cy)
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: Qt.darker(shell.plate, 2.4); strokeWidth: 1
            fillGradient: LinearGradient {
                x1: -s; y1: -s; x2: s; y2: s
                GradientStop { position: 0; color: Qt.lighter(shell.plate, 1.35) }
                GradientStop { position: 1; color: Qt.darker(shell.plate, 1.6) }
            }
            PathPolyline {
                path: [0, 1, 2, 3, 4, 5, 6].map(i => Qt.point(s * Math.cos(Math.PI / 3 * i), s * Math.sin(Math.PI / 3 * i)))
            }
        }
    }
    Screw { cx: 6.1; cy: 8.7 }
    Screw { cx: 63.9; cy: 8.7 }
    Screw { cx: 6.1; cy: 118.6 }
    Screw { cx: 63.9; cy: 118.6 }
    Nut { cx: 5.9; cy: 55.5 }
    Nut { cx: 64.1; cy: 55.5 }

    // ---------- the key well ----------
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {     // the recess: two interlocking L's
            strokeColor: Qt.rgba(1, 1, 0.85, 0.22); strokeWidth: 1
            fillColor: "#151413"
            joinStyle: ShapePath.MiterJoin
            PathPolyline {
                readonly property real k: shell.k
                path: [[7.8, 62.6], [30.9, 62.6], [30.9, 81.0], [43.6, 81.0], [43.6, 110.8],
                       [20.1, 110.8], [20.1, 92.4], [7.8, 92.4], [7.8, 62.6]].map(p => Qt.point(p[0] * k, p[1] * k))
            }
        }
    }

    // a key: a textured dark pad (polygon) with its glyphs; zones decide which key a press is
    component Pad: Shape {
        id: pad
        property var poly: []
        property bool down: false
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: "#0b0b0a"; strokeWidth: Math.max(1, shell.mm(0.3))
            joinStyle: ShapePath.MiterJoin
            fillGradient: LinearGradient {
                x1: 0; y1: shell.mm(62); x2: 0; y2: shell.mm(110)
                GradientStop { position: 0; color: pad.down ? "#2a2927" : "#45423e" }
                GradientStop { position: 1; color: pad.down ? "#1f1e1c" : "#33312e" }
            }
            PathPolyline { path: pad.poly.map(p => Qt.point(p[0] * shell.k, p[1] * shell.k)) }
        }
        ShapePath {     // a lit top edge
            strokeColor: Qt.rgba(1, 1, 1, pad.down ? 0.04 : 0.13); strokeWidth: 1
            fillColor: "transparent"
            PathPolyline { path: pad.poly.slice(0, 2).map(p => Qt.point(p[0] * shell.k, p[1] * shell.k + 1.5)) }
        }
    }
    readonly property var upperKey: [[10.1, 64.6], [28.7, 64.6], [28.7, 76.6], [19.6, 76.6], [19.6, 90.2], [10.1, 90.2], [10.1, 64.6]]
    readonly property var lowerKey: [[30.9, 83.2], [41.6, 83.2], [41.6, 108.8], [22.3, 108.8], [22.3, 92.4], [30.9, 92.4], [30.9, 83.2]]
    Pad { poly: shell.upperKey; down: ["menu", "up", "left"].includes(shell.held) }
    Pad { poly: shell.lowerKey; down: ["right", "down", "back"].includes(shell.held) }
    Rectangle {     // the step between the two keys
        x: mm(19.6); y: mm(76.6); width: mm(11.3); height: mm(4.4)
        color: "#26241f"
        border.width: 1; border.color: "#0b0b0a"
    }
    Rectangle {     // the red-lit key
        x: mm(21.5); y: mm(82.6); width: mm(7.2); height: mm(7.4)
        radius: mm(0.4)
        color: shell.held === "ok" ? "#151515" : "#202020"
        border.width: Math.max(1, mm(0.3)); border.color: "#0a0a0a"
        Rectangle {
            anchors.centerIn: parent
            width: shell.mm(2.3); height: width; radius: width / 2
            gradient: Gradient {
                GradientStop { position: 0; color: "#ff6a5a" }
                GradientStop { position: 1; color: "#c4141a" }
            }
            border.width: 1; border.color: "#5a0a0a"
        }
        Rectangle {     // its glow
            anchors.centerIn: parent
            width: shell.mm(4.2); height: width; radius: width / 2
            color: "transparent"
            border.width: shell.mm(0.8); border.color: Qt.rgba(1, 0.15, 0.1, 0.18)
        }
    }

    // glyphs (thin light grey lines, like the printed ones)
    component KeyGlyph: Shape {
        id: kg
        property real cx; property real cy
        property string kind
        readonly property real s: shell.mm(1.15)
        x: shell.mm(cx); y: shell.mm(cy)
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: shell.keyInk; strokeWidth: Math.max(1.2, shell.mm(0.42)); fillColor: "transparent"
            capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
            PathSvg {
                readonly property real s: kg.s
                path: ({
                    up: `M ${-s} ${s * 0.5} L 0 ${-s * 0.5} L ${s} ${s * 0.5}`,
                    down: `M ${-s} ${-s * 0.5} L 0 ${s * 0.5} L ${s} ${-s * 0.5}`,
                    left: `M ${s * 0.5} ${-s} L ${-s * 0.5} 0 L ${s * 0.5} ${s}`,
                    right: `M ${-s * 0.5} ${-s} L ${s * 0.5} 0 L ${-s * 0.5} ${s}`,
                    // return: arrow pointing left at the bottom, hooking up round the right
                    back: `M ${-s * 1.1} ${s * 0.6} L ${s * 0.4} ${s * 0.6} A ${s * 0.75} ${s * 0.75} 0 0 0 ${s * 0.4} ${-s * 0.9} L ${-s * 0.1} ${-s * 0.9}
                           M ${-s * 0.55} ${s * 0.05} L ${-s * 1.1} ${s * 0.6} L ${-s * 0.55} ${s * 1.15}`,
                })[kg.kind] || ""
            }
        }
    }
    Text {
        x: mm(12.8) - width / 2; y: mm(68.2) - height / 2
        text: "M"; color: shell.keyInk
        font.family: "DejaVu Sans"; font.pixelSize: mm(2.7)
    }
    KeyGlyph { cx: 25.5; cy: 68.2; kind: "up" }
    KeyGlyph { cx: 12.8; cy: 86.4; kind: "left" }
    KeyGlyph { cx: 38.0; cy: 87.2; kind: "right" }
    KeyGlyph { cx: 25.2; cy: 105.0; kind: "down" }
    KeyGlyph { cx: 37.6; cy: 105.2; kind: "back" }

    // press zones
    component Zone: MouseArea {
        property string name
        property real zx; property real zy; property real zw; property real zh
        x: shell.mm(zx); y: shell.mm(zy); width: shell.mm(zw); height: shell.mm(zh)
        cursorShape: Qt.PointingHandCursor
        onPressed: shell.held = name
        onReleased: shell.held = ""
        onCanceled: shell.held = ""
        onClicked: shell.key(name)
    }
    Zone { name: "menu"; zx: 10.1; zy: 64.6; zw: 9.5; zh: 12 }
    Zone { name: "up"; zx: 19.6; zy: 64.6; zw: 9.1; zh: 12 }
    Zone { name: "left"; zx: 10.1; zy: 76.6; zw: 9.5; zh: 13.6 }
    Zone { name: "ok"; zx: 21.5; zy: 82.6; zw: 7.2; zh: 7.4 }
    Zone { name: "right"; zx: 30.9; zy: 83.2; zw: 10.7; zh: 14 }
    Zone { name: "down"; zx: 22.3; zy: 97.2; zw: 9.7; zh: 11.6 }
    Zone { name: "back"; zx: 32.0; zy: 97.2; zw: 9.6; zh: 11.6 }

    // ---------- the note (EQ) and SRC keys, bottom-left ----------
    Raised { rx: 7.8; ry: 95.9; rw: 9.9; rh: 21.4; rr: 1 }
    Rectangle {
        x: mm(9.3); y: mm(98.0); width: mm(6.9); height: mm(16.8)
        radius: mm(0.8)
        color: "#121212"
        border.width: 1; border.color: "#000"
    }
    component SmallKey: Rectangle {
        id: sk
        property string name
        property string label
        property real ky
        x: shell.mm(9.9); y: shell.mm(ky); width: shell.mm(5.7); height: shell.mm(7.4)
        radius: shell.mm(0.6)
        gradient: Gradient {
            GradientStop { position: 0; color: shell.held === sk.name ? "#1d1d1d" : "#3a3a3a" }
            GradientStop { position: 1; color: shell.held === sk.name ? "#111" : "#1c1c1c" }
        }
        border.width: 1; border.color: "#050505"
        Text {
            anchors.centerIn: parent
            text: sk.label; color: shell.keyInk
            font.family: "DejaVu Sans"; font.bold: sk.name === "src"
            font.pixelSize: sk.name === "src" ? shell.mm(1.9) : shell.mm(2.8)
        }
        Column {        // grip ridges
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom; anchors.bottomMargin: shell.mm(0.5)
            visible: sk.name === "src"
            spacing: shell.mm(0.35)
            Repeater { model: 2; Rectangle { width: shell.mm(3.6); height: 1; color: "#5a5a5a" } }
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onPressed: shell.held = sk.name
            onReleased: shell.held = ""
            onCanceled: shell.held = ""
            onClicked: shell.key(sk.name)
        }
    }
    SmallKey { name: "eq"; label: "♪"; ky: 98.6 }
    SmallKey { name: "src"; label: "SRC"; ky: 106.6 }

    // ---------- the volume slider ----------
    Raised { rx: 47.5; ry: 57.8; rw: 14.0; rh: 61.4; rr: 1.2 }
    Rectangle {     // its dark well
        x: mm(49.4); y: mm(60.0); width: mm(10.2); height: mm(57.0)
        radius: mm(0.6)
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "#0b0a08" }
            GradientStop { position: 0.5; color: "#26231d" }
            GradientStop { position: 1; color: "#0b0a08" }
        }
    }
    Rectangle {     // the slot
        id: track
        x: mm(53.4); y: mm(61.8); width: mm(3.0); height: mm(53.6)
        radius: mm(0.4)
        color: "#000"
        border.width: 1; border.color: "#2b2822"
    }
    readonly property real knobH: mm(19)
    readonly property real travelTop: mm(60.6)
    readonly property real travelBottom: mm(117) - knobH
    property bool sliding: false
    property real slideV: 0
    readonly property real shownV: sliding ? slideV : Math.max(0, Math.min(1, volume))
    Item {
        id: knob
        x: mm(49.7); width: mm(9.6); height: shell.knobH
        y: shell.travelTop + (1 - shell.shownV) * (shell.travelBottom - shell.travelTop)
        Behavior on y { enabled: !shell.sliding; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        Rectangle {     // shadow
            anchors.fill: parent; anchors.topMargin: shell.mm(0.8); anchors.leftMargin: shell.mm(0.6)
            radius: shell.mm(0.8); color: Qt.rgba(0, 0, 0, 0.55)
        }
        Rectangle {
            anchors.fill: parent
            radius: shell.mm(0.8)
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "#2a2a2a" }
                GradientStop { position: 0.35; color: "#3d3d3d" }
                GradientStop { position: 1; color: "#141414" }
            }
            border.width: 1; border.color: "#050505"
        }
        Rectangle {     // the upper half sits a step back
            x: shell.mm(1.2); y: shell.mm(0.8); width: parent.width - shell.mm(2.4); height: parent.height * 0.42
            radius: shell.mm(0.4)
            color: "#1a1a1a"
            Repeater {
                model: 3
                Rectangle { required property int index; x: 0; y: parent.height * (0.25 + index * 0.25); width: parent.width; height: 1; color: "#2e2e2e" }
            }
        }
        Column {        // three grip ridges on the lower half
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * 0.52
            spacing: shell.mm(1.1)
            Repeater {
                model: 3
                Rectangle {
                    width: shell.mm(6.6); height: shell.mm(1.6); radius: shell.mm(0.5)
                    gradient: Gradient {
                        GradientStop { position: 0; color: "#6a6a6a" }
                        GradientStop { position: 1; color: "#1e1e1e" }
                    }
                    border.width: 1; border.color: "#0a0a0a"
                }
            }
        }
    }
    MouseArea {     // drag the knob (or click the slot to jump it there)
        x: mm(48.5); y: mm(59); width: mm(12); height: mm(60)
        cursorShape: Qt.SizeVerCursor
        preventStealing: true
        function vAt(my) {
            const top = mapToItem(shell, 0, my).y - shell.knobH / 2
            return Math.max(0, Math.min(1, 1 - (top - shell.travelTop) / (shell.travelBottom - shell.travelTop)))
        }
        onPressed: m => { shell.slideV = vAt(m.y); shell.sliding = true; shell.volumeSet(shell.slideV) }
        onPositionChanged: m => { if (!pressed) return; shell.slideV = vAt(m.y); shell.volumeSet(shell.slideV) }
        onReleased: settle.restart()
        onCanceled: settle.restart()
        // keep showing where you let go until the app reports the new volume
        Timer { id: settle; interval: 900; onTriggered: shell.sliding = false }
    }
}
