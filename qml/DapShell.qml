import QtQuick
import QtQuick.Shapes

// A touchscreen player's front (HiBy, iBasso): metal frame (rounded, or a polygon outline like the R4),
// black glass, the display, top-bezel details (R4: strap lug + light strip; iBasso: status LED),
// and the side buttons / volume knob sticking out of the frame. Buttons click; the knob turns
// with the mouse wheel or a vertical drag.
Item {
    id: shell
    property var model
    property var finish
    readonly property real k: model.ppm
    readonly property real pad: (model.pad || 0) * k
    readonly property bool dark: finish.dark
    property alias screenSlot: slot

    width: model.w * k + 2 * pad
    height: model.h * k

    signal act(string what)          // volup | voldown | play | prev | next | power
    property bool hold: false        // Walkman HOLD switch: the keys do nothing while it's on
    signal knob(int d)               // +1 = louder
    signal dragRequested()
    signal contextRequested()

    readonly property real fw: model.w * k              // frame size
    readonly property real fh: model.h * k
    readonly property bool shaped: !!model.outline
    // the R4's strap slot, cut through the body (the lug rect inset by its metal rim)
    readonly property real rimW: 1.1 * k
    function slotPath() {
        const l = model.lug
        if (!l) return ""
        const x = l.x * k + rimW, y = l.y * k + rimW, w = l.w * k - 2 * rimW, h = l.h * k - 2 * rimW, r = h / 2
        return ` M ${x + r} ${y} L ${x + w - r} ${y} A ${r} ${r} 0 0 1 ${x + w - r} ${y + h}`
             + ` L ${x + r} ${y + h} A ${r} ${r} 0 0 1 ${x + r} ${y} Z`
    }
    function poly(pts) {          // mm points -> SVG path in pixels
        return pts.map((p, i) => (i ? "L " : "M ") + p[0] * k + " " + p[1] * k).join(" ") + " Z"
    }

    // ---------- side controls (drawn first: they stick out from behind the frame) ----------
    Repeater {
        model: shell.model.controls
        Item {
            id: ctl
            required property var modelData
            readonly property bool isKnob: modelData.kind === "knob"
            readonly property bool round: modelData.kind === "round"
            // not buttons: a status LED on the side (R6 Pro II's blue one) and the microSD slot
            readonly property bool isLed: modelData.kind === "led"
            readonly property bool isSlot: modelData.kind === "slot"
            readonly property bool deco: isLed || isSlot
            // M500: cassette-deck keys, flat blocks standing out of the side with their name printed on
            // them (drawn as HiBy's render shows them: the printed face turned towards you)
            readonly property bool isKey: modelData.kind === "key"
            readonly property bool isHold: modelData.kind === "hold"
            readonly property bool accented: (!!modelData.power || modelData.tone === "accent") && !!(shell.finish.power || shell.finish.accent)
            readonly property real out: (modelData.out || (deco ? 0.45 : isKnob ? 2.2 : round ? 1.3 : isKey ? 3.6 : 1.1)) * shell.k   // how far it sticks out
            readonly property color metal: accented ? (shell.finish.power || shell.finish.accent)
                                         : isKnob ? shell.finish.knob : (shell.finish.keys || shell.finish.face)
            x: modelData.side === "left" ? shell.pad - out : shell.pad + shell.fw - 3
            y: modelData.y * shell.k
            width: out + 3
            height: modelData.len * shell.k

            Rectangle {     // LED: a lit dot with a soft glow, brighter while playing
                visible: ctl.isLed
                anchors.fill: parent
                radius: width / 2
                color: player.playing ? "#4d9bff" : "#2f5fa8"
                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width + 6; height: parent.height + 6; radius: width / 2
                    color: "#4d9bff"; opacity: player.playing ? 0.35 : 0.12
                }
            }
            Rectangle {     // microSD slot: a dark sliver in the frame edge
                visible: ctl.isSlot
                anchors.fill: parent
                radius: width / 2
                color: "#0d0d10"
                border.width: 1; border.color: Qt.darker(shell.finish.face, 1.8)
            }
            // knob: a short knurled cylinder seen side-on; buttons: rounded nubs (a rocker's two halves
            // meet flat: join "top" / "bottom")
            Rectangle {
                visible: ctl.isKey
                anchors.fill: parent
                anchors.topMargin: 0.25 * shell.k; anchors.bottomMargin: 0.25 * shell.k     // the gaps between keys
                radius: 0.35 * shell.k
                color: mouse.pressed ? Qt.darker(ctl.metal, 1.12) : ctl.metal
                border.width: 1; border.color: Qt.darker(ctl.metal, 1.35)
                Rectangle {     // shading: the key's rounded top catches the light, its root sits in shadow
                    anchors.fill: parent; anchors.margins: 1
                    radius: parent.radius
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: Qt.rgba(0, 0, 0, 0.22) }
                        GradientStop { position: 0.25; color: Qt.rgba(0, 0, 0, 0) }
                        GradientStop { position: 0.8; color: Qt.rgba(1, 1, 1, 0.12) }
                        GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.12) }
                    }
                }
                Text {
                    anchors.centerIn: parent
                    anchors.horizontalCenterOffset: 0.4 * shell.k
                    rotation: 90
                    text: ctl.modelData.label || ""
                    color: "#2b2b2e"
                    opacity: 0.85
                    font.family: "Source Sans 3"; font.pixelSize: 2.6 * shell.k
                }
            }
            // Walkman HOLD: a slider in a slot; its knob sits at the top end when locked (orange showing)
            Rectangle {
                visible: ctl.isHold
                anchors.fill: parent
                radius: width / 2
                color: Qt.darker(shell.finish.face, 1.6)
                Rectangle {
                    width: parent.width; height: parent.height * 0.55
                    y: shell.hold ? 0 : parent.height - height
                    radius: width / 2
                    color: Qt.lighter(shell.finish.face, 1.25)
                }
                Rectangle {     // the lock mark the knob uncovers
                    visible: shell.hold
                    width: parent.width * 0.6; height: width; radius: width / 2
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: parent.height * 0.72
                    color: "#ff8a1f"
                }
            }
            Rectangle {
                visible: !ctl.deco && !ctl.isKey && !ctl.isHold
                anchors.fill: parent
                radius: ctl.isKnob ? 2 : ctl.round ? width * 0.6 : width / 2
                border.width: 1
                border.color: Qt.darker(ctl.metal, 1.6)
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.darker(ctl.metal, mouse.pressed ? 1.45 : 1.25) }
                    GradientStop { position: 0.35; color: Qt.lighter(ctl.metal, 1.2) }
                    GradientStop { position: 0.5; color: Qt.lighter(ctl.metal, mouse.pressed ? 1.0 : 1.3) }
                    GradientStop { position: 1; color: Qt.darker(ctl.metal, 1.35) }
                }
                // polished end cap (DX320): the bright face at the knob's outer end
                Rectangle {
                    visible: ctl.isKnob && !!ctl.modelData.cap
                    width: parent.width * 0.38
                    height: parent.height - 2
                    y: 1
                    x: ctl.modelData.side === "left" ? 1 : parent.width - width - 1
                    radius: 2
                    gradient: Gradient {
                        GradientStop { position: 0; color: "#f4f5f7" }
                        GradientStop { position: 0.5; color: "#9a9ea5" }
                        GradientStop { position: 1; color: "#e6e8eb" }
                    }
                    z: 2
                }
                // knurling: fine ridges across the grip
                Column {
                    visible: ctl.isKnob
                    anchors.fill: parent
                    anchors.topMargin: 2
                    spacing: Math.max(1.5, shell.k * 0.35)
                    clip: true
                    Repeater {
                        model: ctl.isKnob ? Math.floor(ctl.height / Math.max(2.5, shell.k * 0.6)) : 0
                        Rectangle {
                            width: ctl.width; height: 1
                            color: Qt.rgba(0, 0, 0, 0.35)
                        }
                    }
                }
            }

            MouseArea {
                id: mouse
                anchors.fill: parent
                anchors.margins: -3
                cursorShape: Qt.PointingHandCursor
                property real lastY: 0
                property real acc: 0
                onPressed: m => { lastY = m.y; acc = 0 }
                onPositionChanged: m => {
                    if (!ctl.isKnob) return
                    acc += lastY - m.y
                    lastY = m.y
                    while (Math.abs(acc) >= 6) {
                        shell.knob(acc > 0 ? 1 : -1)
                        acc -= acc > 0 ? 6 : -6
                    }
                }
                enabled: !ctl.deco
                onClicked: {
                    if (ctl.isHold) shell.hold = !shell.hold
                    else if (!ctl.isKnob && !shell.hold) shell.act(ctl.modelData.act)
                }
                onWheel: w => { if (ctl.isKnob) shell.knob(w.angleDelta.y > 0 ? 1 : -1) }
            }
        }
    }

    // ---------- frame ----------
    Item {
        id: frame
        x: shell.pad
        width: shell.fw
        height: shell.fh

        // rounded frame (most players)
        Rectangle {
            visible: !shell.shaped
            anchors.fill: parent
            radius: shell.model.r * shell.k
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Qt.darker(shell.finish.face, 1.3) }
                GradientStop { position: 0.03; color: Qt.lighter(shell.finish.face, shell.dark ? 1.6 : 1.15) }
                GradientStop { position: 0.08; color: shell.model.polished ? Qt.darker(shell.finish.face, 1.12) : shell.finish.face }
                GradientStop { position: 0.5; color: shell.finish.face }
                GradientStop { position: 0.92; color: shell.model.polished ? Qt.darker(shell.finish.face, 1.12) : shell.finish.face }
                GradientStop { position: 0.97; color: Qt.lighter(shell.finish.face, shell.dark ? 1.6 : 1.15) }
                GradientStop { position: 1; color: Qt.darker(shell.finish.face, 1.3) }
            }
        }

        // shaped frame (R4): a polygon outline
        Shape {
            visible: shell.shaped
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: Qt.darker(shell.finish.face, 1.5)
                strokeWidth: 1
                fillColor: shell.finish.face      // flat: no shiny bands down the sides
                fillRule: ShapePath.OddEvenFill      // so the strap slot is a hole
                PathSvg { path: shell.shaped ? shell.poly(shell.model.outline) + shell.slotPath() : "" }
            }
        }

        // front glass
        Rectangle {
            id: glass
            visible: !shell.model.glassShape
            readonly property var gr: shell.model.glassRect || null      // a glass panel not evenly inset (Walkman)
            readonly property real inset: (shell.model.glassInset || 0.8) * shell.k
            x: gr ? gr.x * shell.k : inset
            y: gr ? gr.y * shell.k : inset
            width: gr ? gr.w * shell.k : parent.width - 2 * inset
            height: gr ? gr.h * shell.k : parent.height - 2 * inset
            radius: gr ? gr.r * shell.k : Math.max(1, shell.model.r * shell.k - inset)
            color: shell.finish.glass
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.07)
        }
        Shape {
            id: glassShape
            visible: !!shell.model.glassShape
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: Qt.rgba(1, 1, 1, 0.09)
                strokeWidth: 1
                fillColor: shell.finish.glass
                PathSvg { path: shell.model.glassShape ? shell.poly(shell.model.glassShape) : "" }
            }
        }
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onPressed: m => {
                if (m.button === Qt.RightButton) shell.contextRequested()
                else shell.dragRequested()
            }
        }

        // R4: the strap slot in the lug: cut right through (you see what's behind the player),
        // a raised metal rim round it and a thin accent-coloured lining just inside
        Item {
            id: lug
            visible: !!shell.model.lug
            readonly property var p: shell.model.lug || { x: 0, y: 0, w: 0, h: 0 }
            readonly property color ins: shell.finish.accent || "#c9cbcf"
            x: p.x * shell.k; y: p.y * shell.k
            width: p.w * shell.k; height: p.h * shell.k
            Rectangle {     // rim: a bevelled ring, no fill (the middle is the hole)
                anchors.fill: parent
                radius: height / 2
                color: "transparent"
                border.width: shell.rimW
                border.color: Qt.lighter(shell.finish.face, shell.dark ? 1.6 : 1.1)
            }
            Rectangle {     // its outer edge
                anchors.fill: parent
                radius: height / 2
                color: "transparent"
                border.width: 1
                border.color: Qt.darker(shell.finish.face, 1.6)
            }
            Rectangle {     // the green (accent) lining, just inside the hole
                anchors.fill: parent
                anchors.margins: shell.rimW
                radius: height / 2
                color: "transparent"
                border.width: Math.max(2, 0.55 * shell.k)
                border.color: lug.ins
            }
        }

        // R4: light strip
        Rectangle {
            id: lightStrip
            visible: !!shell.model.light
            readonly property var l: shell.model.light || { x: 0, y: 0, w: 0, h: 0, color: "black" }
            x: l.x * shell.k; y: l.y * shell.k
            width: l.w * shell.k; height: Math.max(2, l.h * shell.k)
            radius: height / 2
            readonly property color c: shell.finish.light || l.color
            color: c
            opacity: player.playing ? 1 : 0.45
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Qt.rgba(lightStrip.c.r, lightStrip.c.g, lightStrip.c.b, 0.55) }
                GradientStop { position: 0.4; color: Qt.lighter(lightStrip.c, 1.45) }
                GradientStop { position: 0.6; color: Qt.lighter(lightStrip.c, 1.45) }
                GradientStop { position: 1; color: Qt.rgba(lightStrip.c.r, lightStrip.c.g, lightStrip.c.b, 0.55) }
            }
            Rectangle {   // glow
                anchors.centerIn: parent
                width: parent.width + 6; height: parent.height + 6
                radius: height / 2
                color: parent.color
                opacity: 0.25
            }
        }

        // DX320: glowing strip along the top edge
        Rectangle {
            visible: !!shell.model.ledStrip
            readonly property var l: shell.model.ledStrip || { x: 0, y: 0, w: 0, color: "black" }
            x: l.x * shell.k; y: l.y * shell.k
            width: l.w * shell.k; height: Math.max(2, 0.5 * shell.k)
            radius: height / 2
            color: l.color
            opacity: player.playing ? 0.95 : 0.35
            Rectangle {
                anchors.centerIn: parent
                width: parent.width + 6; height: parent.height + 5
                radius: height / 2
                color: parent.color
                opacity: 0.25
            }
        }

        // status light above the screen
        Rectangle {
            visible: !!shell.model.led
            width: 1.2 * shell.k; height: width; radius: width / 2
            anchors.horizontalCenter: parent.horizontalCenter
            y: (shell.model.screen.y / 2) * shell.k - height / 2 + 0.4 * shell.k
            color: player.playing ? "#3fd66b" : "#2a2c2f"
        }

        // the display
        Item {
            id: slot
            x: shell.model.screen.x * shell.k
            y: shell.model.screen.y * shell.k
            width: shell.model.screen.w * shell.k
            height: shell.model.screen.h * shell.k
            clip: true
        }
        // faint glare across the glass
        Rectangle {
            visible: !shell.model.glassShape
            anchors.fill: glass
            radius: glass.radius
            opacity: 0.05
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "white" }
                GradientStop { position: 0.45; color: "transparent" }
            }
        }
    }
}
