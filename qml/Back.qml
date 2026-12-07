import QtQuick
import QtQuick.Shapes
import QtQuick.Effects

// The back of each player, as you see it with the player turned over (what's on the left here is the
// player's right side). Researched per model (2026-12-05); everything is drawn (vector / code) except the
// pieces of artwork that only exist as pictures:
//   steel    - iPod 1G / Classic / nano 1G / nano 3G: mirror steel, Apple logo, "iPod", capacity, small print
//   anodised - iPod mini / nano 4G: the body colour, polished Apple logo, "iPod", capacity, small print
//   walkman  - Walkman A55 KH3: grayish black, the Sora-on-the-throne engraving (made from the KH3 key art,
//              assets/backs/kh3-engraving.png), NFC N-mark, W. mark + WALKMAN, ©Disney, small print
//   r4       - HiBy R4: armour plates (glass block with three light stripes, accent block, "04" window);
//              EVA-01 is HiBy's product render (assets/backs/hibyr4-eva.png)
//   r6       - HiBy R6 Pro II: carbon fibre top, gold HIBY plate, wavy ridged aluminium, two screws
//   alcantara - HiBy R8 II: Alcantara in the polished frame, "Designed by HiBy" embossed
//   m500     - HiBy Digital M500: teal frame, the TID Miku glass (photo, perspective-corrected), port labels
//   dx260    - iBasso DX260: hardened glass, polished plate with two Torx screws at the knob end, logo
//   dx320    - iBasso DX320: matte panel, logo
//   zunehd   - Zune HD: brushed metal, black antenna strip, four screws, zune logo
//   zune30   - Zune 30: glossy shell, zune logo; Halo 3 editions: the printed Forerunner line art, drawn
//   c4       - Colorfly C4 Pro: walnut with the lion crest (traced from the product shot) + CLASSIC COLORFLY
Item {
    id: back
    property var model
    property var finish
    signal contextRequested()
    readonly property real k: model.ppm
    readonly property var spec: model.back || ({ kind: "plain" })
    readonly property string kind: spec.kind
    readonly property color face: finish.face
    readonly property color base: finish.back || finish.face
    readonly property bool darkFace: !!finish.dark
    readonly property real bw: model.w
    readonly property real bh: model.bodyH || model.h
    function mm(v) { return v * k }
    function ux(u) { return u * bw * k }      // fractions of the back -> px
    function vy(v) { return v * bh * k }
    width: bw * k
    height: bh * k

    // corners as on the front
    readonly property real radius: mm(({ zunehd: 3.2, zune30: 4, c4pro: 5.5, a55kh3: 1.6 })[model.id] || model.r || 1)
    // the R4's strap slot goes right through: the same capsule as on the front, mirrored (the lug is top right from behind)
    readonly property real rimW: 1.1 * k
    function slotPath() {
        const l = model.lug
        if (!l) return ""
        const x = (bw - l.x - l.w) * k + rimW, y = l.y * k + rimW, w = l.w * k - 2 * rimW, h = l.h * k - 2 * rimW, r = h / 2
        return ` M ${x + r} ${y} L ${x + w - r} ${y} A ${r} ${r} 0 0 1 ${x + w - r} ${y + h}`
             + ` L ${x + r} ${y + h} A ${r} ${r} 0 0 1 ${x + r} ${y} Z`
    }
    function backPoly() {
        return model.outline.map((p, i) => (i ? "L " : "M ") + (bw - p[0]) * k + " " + p[1] * k).join(" ") + " Z"
    }
    // Brand marks (Apple logo, "iPod", Apple small print) are not in the repo: they come from
    // ~/.local/share/squelch/extras/brand.json if you have one (see README). Without it the backs are unbranded.
    readonly property string applePath: brand.applePath || ""
    readonly property bool branded: !!brand.ipodWord

    // ---------- reusable bits ----------
    component AppleLogo: Shape {        // 814 x 1000 design units, `size` mm tall
        id: al
        property real size: 20
        property color fill: "#555"
        width: back.mm(size * 0.814); height: back.mm(size)
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: al.fill; strokeColor: "transparent"
            scale: Qt.size(al.width / 814, al.height / 1000)
            PathSvg { path: back.applePath }
        }
    }
    component Screw: Rectangle {
        property color metal: "#777"
        width: back.mm(2.2); height: width; radius: width / 2
        color: Qt.darker(metal, 1.3); border.width: 1; border.color: Qt.darker(metal, 2)
        Rectangle { anchors.centerIn: parent; width: parent.width * 0.62; height: width; radius: width / 2; color: "transparent"; border.width: 1; border.color: Qt.lighter(parent.metal, 1.2) }
        Text { anchors.centerIn: parent; text: "✲"; color: Qt.darker(parent.metal, 2.4); font.pixelSize: parent.width * 0.7 }
    }
    component Small: Text {             // small print
        property real size: 1.25
        color: back.darkFace ? Qt.rgba(1, 1, 1, 0.38) : Qt.rgba(0, 0, 0, 0.42)
        font.family: "Source Sans 3"; font.pixelSize: back.mm(size)
        horizontalAlignment: Text.AlignHCenter
    }
    component Hatch: Item {              // diagonal hatching in a box
        id: hb
        property color ink: "#888"
        property real gap: 1.1
        clip: true
        Repeater {
            model: Math.ceil((hb.width + hb.height) / back.mm(hb.gap))
            Rectangle {
                required property int index
                x: index * back.mm(hb.gap) - hb.height; y: 0
                width: Math.max(1, back.mm(0.3)); height: hb.height * 1.5
                color: hb.ink
                transform: Rotation { origin.x: 0; origin.y: 0; angle: -45 }
            }
        }
    }

    // ---------- the outline mask ----------
    Item {
        id: maskShape
        anchors.fill: parent
        visible: false
        layer.enabled: true
        Rectangle { visible: !back.model.outline; anchors.fill: parent; radius: back.radius; color: "white" }
        Shape {
            visible: !!back.model.outline
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: "white"; strokeColor: "transparent"
                fillRule: ShapePath.OddEvenFill          // so the strap slot is a hole
                PathSvg { path: back.model.outline ? back.backPoly() + back.slotPath() : "" }
            }
        }
    }

    Item {
        id: content
        anchors.fill: parent
        visible: false
        layer.enabled: true         // its own texture, redrawn when anything in it changes

        Rectangle { anchors.fill: parent; color: back.base }

        // ================= iPods =================
        Item {     // mirror steel
            visible: back.kind === "steel"
            anchors.fill: parent
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "#8f9297" }
                    GradientStop { position: 0.1; color: "#eceef1" }
                    GradientStop { position: 0.24; color: "#babdc2" }
                    GradientStop { position: 0.4; color: "#f8f9fb" }
                    GradientStop { position: 0.56; color: "#a9adb3" }
                    GradientStop { position: 0.72; color: "#e2e5e9" }
                    GradientStop { position: 0.88; color: "#a1a5ab" }
                    GradientStop { position: 1.0; color: "#d9dbdf" }
                }
            }
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0.35) }
                    GradientStop { position: 0.35; color: Qt.rgba(1, 1, 1, 0) }
                    GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.12) }
                }
            }
        }
        Canvas {     // brushed grain (anodised aluminium, Zune HD, DX320, Walkman)
            visible: ["anodised", "zunehd", "dx320", "walkman"].indexOf(back.kind) >= 0
            anchors.fill: parent
            property string key: back.kind + back.base + width
            onKeyChanged: requestPaint()
            onVisibleChanged: if (visible) requestPaint()
            onPaint: {
                const c = getContext("2d"); c.reset()
                let s = 11
                const rnd = () => { s = (s * 16807) % 2147483647; return s / 2147483647 }
                const vertical = back.kind !== "zunehd"
                const n = vertical ? width : height
                for (let i = 0; i < n; i++) {
                    c.fillStyle = rnd() < 0.5 ? "rgba(255,255,255,0.045)" : "rgba(0,0,0,0.05)"
                    if (vertical) c.fillRect(i, 0, 1, height); else c.fillRect(0, i, width, 1)
                }
            }
        }
        Item {      // Apple logo, iPod, capacity, small print
            id: ipod
            visible: back.kind === "steel" || back.kind === "anodised"
            anchors.fill: parent
            readonly property bool steel: back.kind === "steel"
            // engraved on steel (a darker mirror); polished on aluminium (lighter / glossier than the colour)
            readonly property color mark: steel ? "#6d7177" : back.darkFace ? Qt.lighter(back.base, 1.9) : Qt.lighter(back.base, 1.22)
            readonly property real word: back.spec.word || 0.15 * back.bw
            AppleLogo {
                visible: back.applePath !== ""
                anchors.horizontalCenter: parent.horizontalCenter
                y: back.vy(back.spec.logoY || 0.2)
                size: back.spec.logo || 0.22 * back.bw
                fill: ipod.mark
            }
            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                y: back.vy(back.spec.textY || 0.56)
                spacing: back.mm(0.6)
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: back.mm(1)
                    Text {
                        id: ipodWord
                        text: brand.ipodWord || ""; color: ipod.mark
                        font.family: "Source Sans 3"; font.pixelSize: back.mm(ipod.word); font.letterSpacing: -back.mm(0.2)
                    }
                    Text {
                        visible: !!back.spec.sub
                        anchors.baseline: ipodWord.baseline
                        text: back.spec.sub || ""; color: ipod.mark
                        font.family: "Source Sans 3"; font.pixelSize: back.mm(ipod.word * 0.62)
                    }
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: back.spec.cap || ""; color: ipod.mark
                    font.family: "Source Sans 3"; font.pixelSize: back.mm(0.065 * back.bw)
                }
            }
            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                y: back.vy(back.spec.smallY || 0.86)
                Repeater {
                    model: back.branded ? (back.spec.small || []) : []
                    Small { required property string modelData; anchors.horizontalCenter: parent.horizontalCenter; text: modelData; color: ipod.mark; size: back.spec.smallSize || 1.15 }
                }
            }
        }

        // ================= Walkman A55 KH3 =================
        Item {
            visible: back.kind === "walkman"
            anchors.fill: parent
            Image {     // the engraving: Sora on the throne, the frames of the throne room behind
                anchors.fill: parent
                source: back.kind === "walkman" ? extras + "backs/kh3-engraving.png" : ""
                fillMode: Image.Stretch; smooth: true; mipmap: true
            }
            Rectangle {     // the N-mark (NFC)
                x: back.ux(0.49) - width / 2; y: back.vy(0.335) - height / 2
                width: back.mm(4.2); height: width; radius: back.mm(0.8)
                color: back.base; border.width: Math.max(1, back.mm(0.35)); border.color: "#c9cbce"
                Text { anchors.centerIn: parent; text: "N"; color: "#c9cbce"; font.family: "Source Sans 3"; font.bold: true; font.pixelSize: back.mm(3) }
            }
            Rectangle {     // clear metal under the logo
                x: back.ux(0.24); y: back.vy(0.69); width: back.ux(0.6); height: back.vy(0.12)
                color: back.base; radius: back.mm(1); opacity: 0.85
            }
            Shape {         // the W. mark
                x: back.ux(0.54) - back.mm(5.6); y: back.vy(0.705)
                width: back.mm(11.5); height: back.mm(5.4)
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: "#c9cbce"; fillColor: "transparent"; strokeWidth: back.mm(1.25)
                    capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
                    PathSvg { path: "M " + back.mm(0.7) + " " + back.mm(0.9) + " Q " + back.mm(1.8) + " " + back.mm(4.7) + " " + back.mm(2.9) + " " + back.mm(4.6)
                                    + " Q " + back.mm(4) + " " + back.mm(4.5) + " " + back.mm(4.5) + " " + back.mm(2.2)
                                    + " Q " + back.mm(5.1) + " " + back.mm(4.6) + " " + back.mm(6.3) + " " + back.mm(4.6)
                                    + " Q " + back.mm(7.5) + " " + back.mm(4.6) + " " + back.mm(8.4) + " " + back.mm(0.9) }
                }
                ShapePath {
                    fillColor: "#c9cbce"; strokeColor: "transparent"
                    PathAngleArc { centerX: back.mm(10.3); centerY: back.mm(4.1); radiusX: back.mm(0.95); radiusY: radiusX; startAngle: 0; sweepAngle: 360 }
                }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter; anchors.horizontalCenterOffset: back.ux(0.04)
                y: back.vy(0.765)
                text: "WALKMAN"; color: "#c9cbce"
                font.family: "Outfit"; font.weight: Font.Medium; font.pixelSize: back.mm(2.9); font.letterSpacing: back.mm(0.6)
            }
            Small { anchors.horizontalCenter: parent.horizontalCenter; y: back.vy(0.86); text: "©Disney"; color: "#a5a8ac"; size: 1.6 }
            Small { anchors.horizontalCenter: parent.horizontalCenter; y: back.vy(0.915); text: "SONY CORP.    MADE IN MALAYSIA    16 GB"; color: "#8d9094"; size: 1.05 }
            Small { anchors.horizontalCenter: parent.horizontalCenter; y: back.vy(0.94); text: "NW-A55    DIGITAL MUSIC PLAYER    1234567"; color: "#8d9094"; size: 1.05 }
        }

        // ================= Colorfly C4 Pro: walnut =================
        Canvas {
            visible: back.kind === "c4"
            anchors.fill: parent
            property color wood: back.finish.wood || "#4a2a18"
            onWoodChanged: requestPaint()
            onVisibleChanged: if (visible) requestPaint()
            onPaint: {
                const c = getContext("2d"); c.reset()
                const w = width, h = height
                const g = c.createLinearGradient(0, 0, w, 0)
                g.addColorStop(0, Qt.darker(wood, 1.25)); g.addColorStop(0.3, Qt.lighter(wood, 1.55))
                g.addColorStop(0.55, Qt.lighter(wood, 1.85)); g.addColorStop(0.8, Qt.lighter(wood, 1.45)); g.addColorStop(1, Qt.darker(wood, 1.2))
                c.fillStyle = g; c.fillRect(0, 0, w, h)
                let seed = 21
                const rnd = () => { seed = (seed * 16807) % 2147483647; return seed / 2147483647 }
                for (let i = 0; i < 160; i++) {
                    const x0 = rnd() * w, amp = 1 + rnd() * 7, f = 0.003 + rnd() * 0.012, ph = rnd() * 6
                    const dark = rnd() < 0.62
                    c.strokeStyle = dark ? Qt.rgba(0.12, 0.05, 0.02, 0.10 + rnd() * 0.25) : Qt.rgba(1, 0.78, 0.5, 0.05 + rnd() * 0.10)
                    c.lineWidth = 0.4 + rnd() * (dark ? 2.6 : 1.4)
                    c.beginPath()
                    for (let y = 0; y <= h; y += 4) {
                        const x = x0 + Math.sin(y * f + ph) * amp + Math.sin(y * 0.031 + i) * 0.6
                        y === 0 ? c.moveTo(x, y) : c.lineTo(x, y)
                    }
                    c.stroke()
                }
                for (let n = 0; n < 3; n++) {
                    const kx = w * (0.2 + 0.6 * rnd()), ky = h * (0.15 + 0.7 * rnd())
                    const rg = c.createRadialGradient(kx, ky, 0, kx, ky, w * 0.12)
                    rg.addColorStop(0, Qt.rgba(0.15, 0.06, 0.02, 0.35)); rg.addColorStop(1, Qt.rgba(0.15, 0.06, 0.02, 0))
                    c.fillStyle = rg; c.fillRect(0, 0, w, h)
                }
                const s = c.createLinearGradient(0, 0, w, h)
                s.addColorStop(0, Qt.rgba(1, 1, 1, 0.10)); s.addColorStop(0.4, Qt.rgba(1, 1, 1, 0)); s.addColorStop(1, Qt.rgba(0, 0, 0, 0.12))
                c.fillStyle = s; c.fillRect(0, 0, w, h)
            }
        }
        Item {
            visible: back.kind === "c4"
            anchors.fill: parent
            Image {     // the lion crest, printed black
                x: back.ux(0.153); y: back.vy(0.157); width: back.ux(0.751); height: back.vy(0.319)
                source: back.kind === "c4" ? extras + "backs/c4-crest.png" : ""
                smooth: true; mipmap: true
            }
            Image {
                anchors.horizontalCenter: parent.horizontalCenter
                y: back.vy(0.74); width: back.ux(0.15); height: width * 177 / 200
                source: back.kind === "c4" ? extras + "backs/c4-crown.png" : ""
                smooth: true; mipmap: true
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter; y: back.vy(0.806)
                text: "CLASSIC"; color: "#1a0f0a"
                font.family: "Noto Serif Display"; font.bold: true; font.pixelSize: back.mm(3.2); font.letterSpacing: back.mm(0.5)
            }
            Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: back.vy(0.842); width: back.ux(0.42); height: Math.max(1, back.mm(0.35)); color: "#1a0f0a" }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter; y: back.vy(0.846)
                text: "COLORFLY"; color: "#1a0f0a"
                font.family: "Noto Serif Display"; font.weight: Font.Black; font.pixelSize: back.mm(5.2); font.letterSpacing: back.mm(0.35)
            }
        }

        // ================= HiBy R4 (EVA-01 is the product render) =================
        Item {
            id: r4b
            visible: back.kind === "r4" && back.finish.ui !== "eva"
            anchors.fill: parent
            readonly property color acc: back.finish.accent || "#f2652a"
            readonly property color glass: "#121316"
            function poly(pts) { return pts.map((p, i) => (i ? "L " : "M ") + back.mm(p[0]) + " " + back.mm(p[1])).join(" ") + " Z" }
            function line(pts) { return pts.map((p, i) => (i ? "L " : "M ") + back.mm(p[0]) + " " + back.mm(p[1])).join(" ") }
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath { fillColor: r4b.glass; strokeColor: Qt.darker(back.face, 1.3); strokeWidth: 1
                    PathSvg { path: r4b.poly([[1.6, 9], [22, 9], [26.5, 13.5], [26.5, 41], [3.5, 41], [1.6, 39]]) } }
                ShapePath { fillColor: r4b.acc; strokeColor: Qt.darker(r4b.acc, 1.4); strokeWidth: 1
                    PathSvg { path: r4b.poly([[27.5, 12.5], [64.5, 12.5], [66.6, 14.6], [66.6, 46.5], [64.5, 48.5], [29.5, 48.5], [27.5, 46.5]]) } }
                ShapePath { fillColor: r4b.glass; strokeColor: Qt.darker(back.face, 1.3); strokeWidth: 1
                    PathSvg { path: r4b.poly([[1.6, 101], [25.5, 101], [38.5, 84.5], [64.5, 84.5], [66.4, 86.4], [66.4, 117], [64.4, 119], [3.6, 119], [1.6, 117]]) } }
                ShapePath { strokeColor: r4b.acc; strokeWidth: back.mm(1.1); capStyle: ShapePath.FlatCap; fillColor: "transparent"
                    PathSvg { path: r4b.line([[6, 13], [15, 27]]) + " " + r4b.line([[11, 13], [20, 27]]) + " " + r4b.line([[16, 13], [25, 27]]) } }
                ShapePath { fillColor: r4b.acc; strokeColor: "transparent"
                    PathSvg { path: r4b.poly([[3.5, 31], [10, 31], [10, 37.5], [3.5, 39]]) } }
            }
            Text {
                x: back.mm(61) - width / 2; y: back.mm(30) - height / 2
                rotation: 90
                text: "HiBy R4"
                color: Qt.darker(r4b.acc, 2.2)
                font.family: "Outfit"; font.weight: Font.Medium; font.pixelSize: back.mm(4.6); font.letterSpacing: back.mm(0.3)
            }
            Text {
                x: back.mm(36); y: back.mm(86)
                text: "04"; color: "transparent"
                style: Text.Outline; styleColor: r4b.acc
                font.family: "Bebas Neue"; font.pixelSize: back.mm(30)
            }
            Text { x: back.mm(6); y: back.mm(104); text: "R4"; color: r4b.acc; font.family: "Bebas Neue"; font.pixelSize: back.mm(11) }
            Column {
                x: back.mm(5); y: back.mm(55)
                spacing: back.mm(0.5)
                Repeater {
                    model: ["HiBy Music  ·  Digital Audio Player", "Model: R4", "Input: 5V⎓2A", "Designed by HiBy", "Made in China"]
                    Small { required property string modelData; text: modelData; size: 1.4; horizontalAlignment: Text.AlignLeft }
                }
            }
            Row {
                x: back.mm(12); y: back.mm(121.3)
                spacing: back.mm(10)
                Repeater {
                    model: ["TYPE-C", "Ω", "BAL Ω"]
                    Text { required property string modelData; text: modelData; color: back.darkFace ? "#d0d2d6" : "#3a3c40"; font.family: "Source Sans 3"; font.bold: true; font.pixelSize: back.mm(2.2) }
                }
            }
            Screw { x: back.mm(3.5); y: back.mm(121.5); metal: back.face }
            Shape {     // the strap slot's rim and its accent lining
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath { fillColor: "transparent"; strokeColor: Qt.lighter(back.face, back.darkFace ? 1.6 : 1.1); strokeWidth: back.rimW * 1.6
                    PathSvg { path: back.slotPath() } }
                ShapePath { fillColor: "transparent"; strokeColor: r4b.acc; strokeWidth: Math.max(2, back.mm(0.55))
                    PathSvg { path: back.slotPath() } }
            }
        }

        // ================= HiBy R4 x EVANGELION (drawn from HiBy's render: EVA-01 purple, green armour) =================
        Item {
            id: eva
            readonly property bool on: back.kind === "r4" && back.finish.ui === "eva"
            visible: on
            anchors.fill: parent
            readonly property color purple: back.face
            readonly property color deep: Qt.darker(back.face, 1.45)
            readonly property color green: "#5fd23c"
            readonly property color orange: "#e8742a"
            readonly property color glass: "#1b1b20"
            function poly(pts) { return pts.map((p, i) => (i ? "L " : "M ") + back.mm(p[0]) + " " + back.mm(p[1])).join(" ") + " Z" }
            readonly property var windowPts: [[3.1, 99.9], [25.3, 99.9], [34.7, 89], [63.1, 89], [65.8, 91.8], [65.8, 117.4], [64.2, 119], [3.6, 119], [2.3, 117.4], [2.3, 101]]
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                // the strap lug's slot (the lug is top right from behind), lined green
                ShapePath { fillColor: "transparent"; strokeColor: eva.green; strokeWidth: back.mm(0.8)
                    PathSvg { path: back.slotPath() } }
                // the black glass block, top left
                ShapePath { fillColor: eva.glass; strokeColor: Qt.darker(eva.purple, 1.8); strokeWidth: 1
                    PathSvg { path: eva.poly([[1.4, 9], [23.5, 9], [26, 11.5], [26, 25.7], [35.3, 33.7], [35.3, 40.5], [33.5, 42.2], [4, 42.2], [1.4, 39.6]]) } }
                // the green armour block, its bevel lighter
                ShapePath {
                    strokeColor: Qt.darker(eva.green, 1.6); strokeWidth: 1
                    fillGradient: LinearGradient {
                        x1: back.mm(26); y1: back.mm(8); x2: back.mm(68); y2: back.mm(46)
                        GradientStop { position: 0; color: Qt.lighter(eva.green, 1.12) }
                        GradientStop { position: 1; color: Qt.darker(eva.green, 1.12) }
                    }
                    PathSvg { path: eva.poly([[26.6, 7.6], [66.4, 7.6], [67.9, 9.1], [67.9, 44.6], [66.4, 46.2], [40, 46.2], [35.9, 42.1], [35.9, 33.4], [26.6, 25.4]]) }
                }
                // the green light stripes in the glass, tapering
                ShapePath { fillColor: eva.green; strokeColor: "transparent"
                    PathSvg { path: eva.poly([[3.6, 13.2], [5.4, 13.2], [33, 34.6], [31.8, 35.2]]) + " " + eva.poly([[3.6, 21.6], [5.2, 21.6], [27, 35.4], [25.8, 35.9]]) + " " + eva.poly([[14.6, 12.4], [16.2, 12.4], [21.8, 19.6], [20.8, 20.1]]) } }
                // the orange tab, two rivets
                ShapePath { fillColor: eva.orange; strokeColor: Qt.darker(eva.orange, 1.5); strokeWidth: 1
                    PathSvg { path: eva.poly([[1.9, 28], [5.2, 28], [12, 36.4], [12, 39.6], [1.9, 39.6]]) } }
                ShapePath { fillColor: "transparent"; strokeColor: Qt.darker(eva.orange, 1.6); strokeWidth: Math.max(1, back.mm(0.3))
                    PathSvg { path: "M " + back.mm(1.9) + " " + back.mm(33.5) + " L " + back.mm(6.5) + " " + back.mm(33.5) + " L " + back.mm(9.5) + " " + back.mm(39.6) } }
                // the hazard stripes column
                ShapePath { fillColor: eva.deep; strokeColor: "transparent"
                    PathSvg {
                        path: {
                            let d = ""
                            for (let i = 0; i < 14; i++) {
                                const y = 45 + i * 1.8
                                d += eva.poly([[10.6, y + 1.2], [13.4, y], [13.4, y + 0.8], [10.6, y + 2]]) + " "
                            }
                            return d
                        }
                    }
                }
                // the window: a raised purple frame round black glass
                ShapePath { fillColor: Qt.lighter(eva.purple, 1.1); strokeColor: eva.deep; strokeWidth: 1
                    PathSvg { path: eva.poly([[2.3, 98.6], [24.7, 98.6], [34.1, 87.7], [63.6, 87.7], [67, 91.2], [67, 118], [64.8, 120.3], [3, 120.3], [1.1, 118], [1.1, 100.4]]) } }
                ShapePath { fillColor: eva.glass; strokeColor: "transparent"
                    PathSvg { path: eva.poly(eva.windowPts) } }
                // the orange screw ring on the edge by the window
                ShapePath { fillColor: eva.orange; strokeColor: Qt.darker(eva.orange, 1.5); strokeWidth: 1
                    PathAngleArc { centerX: back.mm(66.9); centerY: back.mm(86.7); radiusX: back.mm(2.3); radiusY: radiusX; startAngle: 0; sweepAngle: 360 } }
            }
            // Unit-01 line art + EVA 1 inside the window (traced from the render, pre-clipped to the glass)
            Image {
                x: back.mm(1.4); y: back.mm(86.8); width: back.mm(66.6); height: back.mm(40.5)
                source: eva.on ? extras + "backs/eva-window.png" : ""
                smooth: true; mipmap: true
            }
            Screw { x: back.mm(66.9) - width / 2; y: back.mm(86.7) - height / 2; metal: "#5a5a60" }
            Image {     // NERV
                x: back.mm(3); y: back.mm(83); width: back.mm(17.1); height: back.mm(15)
                source: eva.on ? extras + "backs/eva-nerv.png" : ""
                smooth: true; mipmap: true
            }
            Text {      // HiBy R4, standing down the green block
                x: back.mm(61.8) - width / 2; y: back.mm(26) - height / 2
                rotation: 90
                text: "HiBy R4"; color: "transparent"
                style: Text.Outline; styleColor: Qt.darker(eva.green, 1.9)
                font.family: "Outfit"; font.weight: Font.Medium; font.pixelSize: back.mm(6.2); font.letterSpacing: back.mm(0.6)
            }
            Item {      // the small print, standing up the left
                x: back.mm(3.2); y: back.mm(45)
                width: back.mm(7); height: back.mm(38)
                Column {
                    x: 0; y: parent.height
                    transformOrigin: Item.TopLeft
                    rotation: -90
                    spacing: back.mm(0.25)
                    Repeater {
                        model: ["HIGH RESOLUTION MUSIC PLAYER  MODEL: HIBY R4", "GUANGZHOU HIBY TECHNOLOGY CO., LTD", "INPUT: 5V⎓3A   MADE IN CHINA", "CE  FC  ♻  ⊠"]
                        Text { required property string modelData; text: modelData; color: eva.deep; font.family: "Source Sans 3"; font.bold: true; font.pixelSize: back.mm(1.5) }
                    }
                }
            }
            Row {       // port marks under the window
                x: back.mm(19); y: back.mm(120.6)
                spacing: back.mm(15.5)
                Repeater {
                    model: ["TYPE-C", "♫", "BAL.♫"]
                    Column {
                        required property string modelData
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: parent.modelData; color: "#22163f"; font.family: "Noto Serif Display"; font.pixelSize: back.mm(2.4) }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: "▲"; color: "#22163f"; font.pixelSize: back.mm(1.6) }
                    }
                }
            }
            Screw { x: back.mm(4.2) - width / 2; y: back.mm(121.6) - height / 2; metal: eva.purple }
        }

        // ================= HiBy R6 Pro II =================
        Item {
            id: r6
            visible: back.kind === "r6"
            anchors.fill: parent
            readonly property bool black: back.finish.name === "Black"
            readonly property color metal: black ? "#2c2c31" : "#6a3be0"
            function pt(u, v) { return back.ux(u) + " " + back.vy(v) }
            Canvas {
                anchors.fill: parent
                property color m: r6.metal
                onMChanged: requestPaint()
                onVisibleChanged: if (visible) requestPaint()
                onPaint: {
                    const c = getContext("2d"); c.reset()
                    const w = width, h = height
                    c.fillStyle = r6.metal; c.fillRect(0, 0, w, h)
                    const step = back.mm(1.25)
                    for (let x = -w * 0.3; x < w * 1.2; x += step) {
                        for (const [off, col, lw] of [[0, "rgba(255,255,255,0.24)", 0.36], [0.5, "rgba(0,0,0,0.3)", 0.3]]) {
                            c.beginPath()
                            for (let y = h * 0.25; y <= h; y += 3) {
                                const t = Math.max(0, 1 - (y - h * 0.25) / (h * 0.45))
                                c.lineTo(x + step * off + t * t * w * 0.18 * Math.sin((x / w) * 3.2), y)
                            }
                            c.strokeStyle = col; c.lineWidth = Math.max(1, step * lw); c.stroke()
                        }
                    }
                    c.save()
                    c.beginPath(); c.moveTo(0, 0); c.lineTo(w, 0); c.lineTo(w, h * 0.285); c.lineTo(w * 0.4, h * 0.376); c.lineTo(0, h * 0.30); c.closePath(); c.clip()
                    c.fillStyle = "#1c1d20"; c.fillRect(0, 0, w, h)
                    const t = back.mm(1.6)
                    for (let y = 0; y < h * 0.4; y += t)
                        for (let x = 0; x < w; x += t) {
                            const odd = (Math.floor(x / t) + Math.floor(y / t)) % 4 < 2
                            const g = c.createLinearGradient(x, y, x + t, y + t)
                            g.addColorStop(0, odd ? "#3c3e43" : "#16171a"); g.addColorStop(1, odd ? "#25262a" : "#2e3034")
                            c.fillStyle = g; c.fillRect(x, y, t, t)
                        }
                    c.restore()
                }
            }
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: "#b88d52"; strokeWidth: 1
                    fillGradient: LinearGradient {
                        x1: back.ux(0.4); y1: back.vy(0.3); x2: back.ux(1); y2: back.vy(0.5)
                        GradientStop { position: 0; color: "#f0cf98" }
                        GradientStop { position: 0.5; color: "#dcb172" }
                        GradientStop { position: 1; color: "#c79a5c" }
                    }
                    PathSvg { path: "M " + r6.pt(0.4, 0.376) + " L " + r6.pt(1, 0.285) + " L " + r6.pt(1, 0.485) + " Z" }
                }
            }
            Text {
                x: back.ux(0.62); y: back.vy(0.385)
                text: "HIBY"; color: "#3a2a14"
                font.family: "Outfit"; font.weight: Font.Bold; font.pixelSize: back.mm(4.6); font.letterSpacing: back.mm(0.5)
            }
            Screw { x: back.ux(0.05) - width / 2; y: back.vy(0.983) - height / 2; metal: r6.metal }
            Screw { x: back.ux(0.95) - width / 2; y: back.vy(0.983) - height / 2; metal: r6.metal }
        }

        // ================= HiBy R8 II: Alcantara =================
        Item {
            id: r8
            visible: back.kind === "alcantara"
            anchors.fill: parent
            readonly property color suede: back.finish.name === "Noir" ? "#232326" : "#6e1f26"
            Rectangle {
                id: suede
                anchors.fill: parent; anchors.margins: back.mm(1.6)
                radius: back.mm(2)
                color: r8.suede
                border.width: 1; border.color: Qt.darker(r8.suede, 1.5)
            }
            Canvas {
                anchors.fill: suede
                property color s: r8.suede
                onSChanged: requestPaint()
                onVisibleChanged: if (visible) requestPaint()
                onPaint: {
                    const c = getContext("2d"); c.reset()
                    let n = 5
                    const rnd = () => { n = (n * 16807) % 2147483647; return n / 2147483647 }
                    for (let i = 0; i < width * height / 7; i++) {
                        c.fillStyle = rnd() < 0.5 ? "rgba(255,255,255,0.05)" : "rgba(0,0,0,0.09)"
                        c.fillRect(rnd() * width, rnd() * height, 1.4, 1.4)
                    }
                }
            }
            Text {
                anchors.horizontalCenter: suede.horizontalCenter
                y: suede.y + suede.height * 0.8
                text: "Designed by HiBy"
                color: Qt.darker(r8.suede, 1.45)
                style: Text.Raised; styleColor: Qt.lighter(r8.suede, 1.3)
                font.family: "Outfit"; font.pixelSize: back.mm(4.2)
            }
        }

        // ================= HiBy Digital M500 x Hatsune Miku =================
        // from HiBy's straight-on render: black glass nearly edge to edge over a tiled pattern of little icons;
        // TID's Miku, "01", the circle, HATSUNEMIKU, butterflies, camera ring and the 初音ミク logo traced from it
        // (assets/backs/miku-art.png, flat teal + pink); the camera, flash, tiles, port labels and mseo drawn
        Item {
            id: miku
            readonly property bool on: back.kind === "m500"
            visible: on
            anchors.fill: parent
            readonly property real gx: 1.2
            readonly property real gy: 1.2
            readonly property real gw: 66.1
            readonly property real gh: 103.5
            Rectangle {
                id: mikuGlass
                x: back.mm(miku.gx); y: back.mm(miku.gy); width: back.mm(miku.gw); height: back.mm(miku.gh)
                radius: back.mm(0.9)
                color: "#101113"
                border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.08)
                clip: true
                Grid {      // the tiles
                    x: back.mm(0.5); y: back.mm(0.6)
                    columns: 8
                    spacing: back.mm(0.85)
                    Repeater {
                        model: 104
                        Rectangle {
                            required property int index
                            width: back.mm(7.4); height: width; radius: back.mm(1.4)
                            color: Qt.rgba(1, 1, 1, 0.018)
                            Text {
                                anchors.centerIn: parent
                                text: ["music_note", "headphones", "favorite", "star", "mood", "graphic_eq", "album", "mic", "queue_music", "cake", "pets", "auto_awesome"][(parent.index * 7 + Math.floor(parent.index / 10) * 3) % 12]
                                color: Qt.rgba(1, 1, 1, 0.1)
                                font.family: "Material Symbols Rounded"; font.pixelSize: back.mm(4.6)
                                font.variableAxes: ({ "FILL": 0 })
                            }
                        }
                    }
                }
                Image {     // TID's art + the pink print
                    anchors.fill: parent
                    source: miku.on ? extras + "backs/miku-art.png" : ""
                    smooth: true; mipmap: true
                }
                Rectangle { // the camera lens inside its pink ring
                    x: back.mm(11.9) - width / 2; y: back.mm(10) - height / 2
                    width: back.mm(8.8); height: width; radius: width / 2
                    color: "#060607"
                    border.width: Math.max(1, back.mm(0.5)); border.color: "#2a2c30"
                    Rectangle { anchors.centerIn: parent; width: parent.width * 0.5; height: width; radius: width / 2; color: "#0d1622"; border.width: 1; border.color: "#3a4150" }
                    Rectangle { x: parent.width * 0.58; y: parent.height * 0.3; width: parent.width * 0.12; height: width; radius: width / 2; color: Qt.rgba(1, 1, 1, 0.55) }
                }
                Rectangle { // flash
                    x: back.mm(20.5) - width / 2; y: back.mm(9.5) - height / 2
                    width: back.mm(3.2); height: width; radius: width / 2
                    color: "#f1efe6"; border.width: 1; border.color: "#9a988f"
                }
            }
            Row {       // port labels on the teal strip
                x: back.mm(3.2); y: back.mm(110.6)
                spacing: back.mm(4.5)
                Repeater {
                    model: ["bal.🎧", "🎧", "type-c"]
                    Text { required property string modelData; text: modelData; color: "#1f4a4d"; font.family: "Outfit"; font.pixelSize: back.mm(2.7) }
                }
            }
            Text {
                x: back.mm(40); y: back.mm(109.6)
                text: "mseo"; color: "#e8467a"
                font.family: "Outfit"; font.weight: Font.Bold; font.italic: true; font.pixelSize: back.mm(5); font.letterSpacing: back.mm(0.3)
            }
        }

        // ================= iBasso DX260 =================
        Item {
            id: dxb
            visible: back.kind === "dx260"
            anchors.fill: parent
            readonly property color glass: back.finish.name.indexOf("Blue") >= 0 ? "#1d3a66"
                                         : back.finish.name.indexOf("White") >= 0 ? "#e9eaec" : "#111214"
            readonly property bool light: back.finish.name.indexOf("White") >= 0
            Rectangle {
                anchors.fill: parent; anchors.margins: back.mm(1.2); anchors.topMargin: back.mm(15)
                radius: back.mm(1.2)
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.lighter(dxb.glass, 1.15) }
                    GradientStop { position: 1; color: dxb.glass }
                }
            }
            Rectangle {
                x: back.mm(1.2); y: back.mm(1.2)
                width: parent.width - back.mm(2.4); height: back.mm(12.8)
                radius: back.mm(1)
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "#9a9ca1" }
                    GradientStop { position: 0.3; color: "#f1f2f4" }
                    GradientStop { position: 0.6; color: "#b5b7bb" }
                    GradientStop { position: 1; color: "#e5e6e8" }
                }
                Screw { x: parent.width * 0.25 - width / 2; anchors.verticalCenter: parent.verticalCenter; metal: "#8a8c90" }
                Screw { x: parent.width * 0.75 - width / 2; anchors.verticalCenter: parent.verticalCenter; metal: "#8a8c90" }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: back.vy(0.42)
                text: "iBasso"; color: dxb.light ? "#55575c" : "#c7c9cd"
                font.family: "Outfit"; font.weight: Font.Medium; font.pixelSize: back.mm(7); font.letterSpacing: back.mm(0.2)
            }
            Small { anchors.horizontalCenter: parent.horizontalCenter; y: back.vy(0.92); text: "DX260  ·  Digital Audio Player  ·  Designed by iBasso"; color: dxb.light ? "#6a6c70" : "#8c8f94"; size: 1.5 }
        }

        // ================= iBasso DX320 =================
        Item {
            visible: back.kind === "dx320"
            anchors.fill: parent
            Rectangle {
                anchors.fill: parent; anchors.margins: back.mm(2.2)
                radius: back.mm(5)
                color: Qt.rgba(0, 0, 0, 0.14)
                border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.05)
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: back.vy(0.4)
                text: "iBasso"; color: back.darkFace ? "#9fa2a7" : "#4a4c50"
                font.family: "Outfit"; font.weight: Font.Medium; font.pixelSize: back.mm(8)
            }
            Small { anchors.horizontalCenter: parent.horizontalCenter; y: back.vy(0.9); text: "DX320  ·  DIGITAL AUDIO PLAYER"; size: 1.8; font.letterSpacing: back.mm(0.3) }
        }

        // ================= Zune HD =================
        Item {
            visible: back.kind === "zunehd"
            anchors.fill: parent
            Rectangle {
                width: parent.width; height: back.mm(10)
                color: "#141416"
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.12) }
            }
            Repeater {
                model: [[4, 14], [48.7, 14], [4, 98], [48.7, 98]]
                Screw { required property var modelData; x: back.mm(modelData[0]) - width / 2; y: back.mm(modelData[1]) - height / 2; metal: back.face }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: back.vy(0.42)
                text: "zune"; color: back.darkFace ? Qt.lighter(back.base, 1.8) : Qt.darker(back.base, 1.35)
                font.family: "Outfit"; font.weight: Font.Medium; font.pixelSize: back.mm(9)
            }
            Small { anchors.horizontalCenter: parent.horizontalCenter; y: back.vy(0.84); text: "Designed by Microsoft in Redmond  ·  Assembled in China"; size: 1.3 }
            Small { anchors.horizontalCenter: parent.horizontalCenter; y: back.vy(0.865); text: "Model 1395  ·  32 GB"; size: 1.3 }
        }

        // ================= Zune 30 (+ Halo 3 print) =================
        Item {
            visible: back.kind === "zune30" && back.finish.art !== "halo"
            anchors.fill: parent
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0.0) }
                    GradientStop { position: 0.3; color: Qt.rgba(1, 1, 1, 0.14) }
                    GradientStop { position: 0.45; color: Qt.rgba(1, 1, 1, 0.02) }
                    GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.1) }
                }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: back.vy(0.36)
                text: "zune"; color: back.darkFace ? Qt.lighter(back.base, 1.9) : Qt.darker(back.base, 1.3)
                font.family: "Outfit"; font.weight: Font.Medium; font.pixelSize: back.mm(10)
            }
            Small { anchors.horizontalCenter: parent.horizontalCenter; y: back.vy(0.88); text: "Hello from Seattle."; font.italic: true; size: 2 }
            Small { anchors.horizontalCenter: parent.horizontalCenter; y: back.vy(0.92); text: "Model 1089  ·  30 GB  ·  Made in Taiwan"; size: 1.3 }
        }
        Item {
            id: halo
            visible: back.kind === "zune30" && back.finish.art === "halo"
            anchors.fill: parent
            readonly property bool military: back.finish.name.indexOf("Military") >= 0
            readonly property color ink: military ? "#c9b08a" : "#9aa1a8"
            readonly property color yellow: "#f4b73a"
            readonly property real lw: Math.max(1, back.mm(0.32))
            function pp(pts) { return pts.map((p, i) => (i ? "L " : "M ") + back.ux(p[0]) + " " + back.vy(p[1])).join(" ") }
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {     // the rails
                    strokeColor: halo.ink; strokeWidth: halo.lw; fillColor: "transparent"; joinStyle: ShapePath.MiterJoin
                    PathSvg { path: halo.pp([[0.08, 0.05], [0.08, 0.335], [0.33, 0.335]]) + " " + halo.pp([[0.67, 0.335], [0.8, 0.335], [0.93, 0.27], [0.93, 0.03]])
                                    + " " + halo.pp([[0.84, 0.37], [0.84, 0.56], [0.87, 0.585], [0.87, 0.9]]) + " " + halo.pp([[0.13, 0.36], [0.13, 0.62], [0.1, 0.65], [0.1, 0.86]]) }
                }
                ShapePath {     // the little panel top left + a slot
                    strokeColor: halo.ink; strokeWidth: halo.lw; fillColor: "transparent"
                    PathSvg { path: halo.pp([[0.14, 0.055], [0.22, 0.055], [0.22, 0.15], [0.14, 0.15], [0.14, 0.055]]) + " " + halo.pp([[0.155, 0.08], [0.205, 0.08]]) + " " + halo.pp([[0.155, 0.1], [0.205, 0.1]]) + " " + halo.pp([[0.155, 0.12], [0.205, 0.12]])
                                    + " " + halo.pp([[0.06, 0.16], [0.1, 0.16], [0.1, 0.235], [0.06, 0.235], [0.06, 0.16]]) }
                }
                ShapePath {     // the emblem: two rounded squares
                    strokeColor: halo.ink; strokeWidth: halo.lw * 1.3; fillColor: Qt.rgba(0, 0, 0, 0.18)
                    PathRectangle { x: back.ux(0.33); y: back.vy(0.25); width: back.ux(0.34); height: back.vy(0.185); radius: back.mm(3.2) }
                }
                ShapePath {
                    strokeColor: halo.ink; strokeWidth: halo.lw; fillColor: "transparent"
                    PathRectangle { x: back.ux(0.36); y: back.vy(0.267); width: back.ux(0.28); height: back.vy(0.152); radius: back.mm(2.4) }
                }
                ShapePath {     // octagon + spokes
                    strokeColor: halo.ink; strokeWidth: halo.lw; fillColor: Qt.rgba(0, 0, 0, 0.25)
                    PathSvg {
                        path: {
                            const cx = back.ux(0.5), cy = back.vy(0.342), r = back.mm(6.6)
                            let d = ""
                            for (let i = 0; i <= 8; i++) {
                                const a = Math.PI / 8 + i * Math.PI / 4
                                d += (i ? " L " : "M ") + (cx + r * Math.cos(a)) + " " + (cy + r * Math.sin(a))
                            }
                            for (let i = 0; i < 8; i++) {
                                const a = Math.PI / 8 + i * Math.PI / 4
                                d += " M " + (cx + back.mm(1.8) * Math.cos(a)) + " " + (cy + back.mm(1.8) * Math.sin(a)) + " L " + (cx + r * Math.cos(a)) + " " + (cy + r * Math.sin(a))
                            }
                            return d
                        }
                    }
                }
                ShapePath {     // yellow warning triangles
                    fillColor: halo.yellow; strokeColor: "transparent"
                    PathSvg { path: halo.pp([[0.235, 0.33], [0.26, 0.295], [0.285, 0.33]]) + " Z " + halo.pp([[0.76, 0.36], [0.81, 0.36], [0.79, 0.385]]) + " Z" }
                }
                ShapePath {     // UNSC eagle (simplified): wings, body
                    fillColor: halo.ink; strokeColor: "transparent"
                    PathSvg { path: halo.pp([[0.79, 0.80], [0.715, 0.79], [0.74, 0.815], [0.725, 0.82], [0.755, 0.84], [0.745, 0.85], [0.785, 0.86], [0.79, 0.895],
                                             [0.795, 0.86], [0.835, 0.85], [0.825, 0.84], [0.855, 0.82], [0.84, 0.815], [0.865, 0.79]]) + " Z" }
                }
                ShapePath {
                    strokeColor: halo.ink; strokeWidth: halo.lw; fillColor: "transparent"
                    PathAngleArc { centerX: back.ux(0.29); centerY: back.vy(0.92); radiusX: back.mm(1.3); radiusY: radiusX; startAngle: 0; sweepAngle: 360 }
                }
            }
            Rectangle {     // the glowing core
                x: back.ux(0.5) - width / 2; y: back.vy(0.342) - height / 2
                width: back.mm(3.4); height: width; radius: width / 2
                color: halo.yellow
                Rectangle { anchors.centerIn: parent; width: parent.width * 2.2; height: width; radius: width / 2; color: halo.yellow; opacity: 0.18 }
            }
            Hatch { x: back.ux(0.1); y: back.vy(0.22); width: back.ux(0.11); height: back.vy(0.08); ink: halo.ink }
            Hatch { x: back.ux(0.875); y: back.vy(0.6); width: back.ux(0.06); height: back.vy(0.08); ink: halo.ink }
            Text {
                x: back.ux(0.1); y: back.vy(0.35)
                text: "TL·42C"; color: halo.ink
                font.family: "Source Sans 3"; font.bold: true; font.pixelSize: back.mm(2.2)
            }
            Text {
                x: back.ux(0.89) - width / 2; y: back.vy(0.465) - height / 2
                rotation: 90
                text: "BUNGIE"; color: halo.ink
                font.family: "Source Sans 3"; font.bold: true; font.pixelSize: back.mm(2.8); font.letterSpacing: back.mm(0.4)
            }
            Small { anchors.horizontalCenter: parent.horizontalCenter; y: back.vy(0.935); text: "© 2007 Microsoft Corporation. Halo and Bungie are trademarks of Microsoft."; color: halo.ink; size: 1.0 }
            Small { anchors.horizontalCenter: parent.horizontalCenter; y: back.vy(0.952); text: "zune  ·  Model 1089  ·  30 GB  ·  Made in Taiwan"; color: halo.ink; size: 1.0 }
        }

        // ================= photo backs (R4 EVA-01: HiBy's render) =================
        Image {
            readonly property string file: back.finish.backPhoto || (back.kind === "photo" ? back.spec.photo : "")
            visible: !!file
            anchors.fill: parent
            source: file ? extras + "backs/" + file : ""
            fillMode: Image.Stretch
            smooth: true; mipmap: true
        }

        // ================= soft edges, as on the fronts =================
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.42) }
                GradientStop { position: 0.018; color: Qt.rgba(1, 1, 1, 0.20) }
                GradientStop { position: 0.055; color: Qt.rgba(1, 1, 1, 0) }
                GradientStop { position: 0.945; color: Qt.rgba(0, 0, 0, 0) }
                GradientStop { position: 0.982; color: Qt.rgba(1, 1, 1, 0.13) }
                GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.45) }
            }
        }
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.16) }
                GradientStop { position: 0.012; color: Qt.rgba(1, 1, 1, 0) }
                GradientStop { position: 0.985; color: Qt.rgba(0, 0, 0, 0) }
                GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.4) }
            }
        }
    }

    MultiEffect {
        anchors.fill: parent
        source: content
        maskEnabled: true
        maskSource: maskShape
    }
    // a thin rim: the Zune 30's double-shot colour, else a darker edge
    Rectangle {
        visible: !back.model.outline
        anchors.fill: parent
        radius: back.radius
        color: "transparent"
        border.width: back.kind === "zune30" ? Math.max(2, back.mm(0.9)) : 1
        border.color: back.kind === "zune30" && back.finish.rim ? back.finish.rim : Qt.darker(back.base, 1.6)
        opacity: back.kind === "zune30" ? 0.9 : 1
    }
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.RightButton
        onClicked: back.contextRequested()
    }
}
