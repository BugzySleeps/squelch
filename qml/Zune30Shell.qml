import QtQuick
import QtQuick.Shapes

// Zune 30 (2006) front, measured off a straight-on photo (Wikimedia Commons "Zune 30 Menu.jpg"),
// body 61 x 111.8 mm:
//   matte body with a translucent "doubleshot" edge in a second colour (green on brown, blue on black)
//   gunmetal frame round the 3:4 screen, narrowing into a neck that runs into the ring round the pad
//   round pad: four directions + a centre button (up/down = scroll, left/right = twist / skip)
//   Back (left) and Play/Pause (right) beside the pad. No logos.
Item {
    id: shell
    property var model
    property var finish
    readonly property real k: model.ppm
    property alias screenSlot: slot
    property bool landscape: false        // turned sideways: the pad's directions turn with it
    width: model.w * k
    height: model.h * k

    signal tick(int d)           // pad up (-1) / down (+1), mouse wheel
    signal side(int d)           // pad left (-1) / right (+1)
    signal select()
    signal back()
    signal playPause()
    signal dragRequested()
    signal contextRequested()

    function mm(v) { return v * k }
    readonly property color body: finish.face
    readonly property color rim: finish.rim
    readonly property bool silver: finish.frame === "silver"
    readonly property color gun: silver ? "#9a9ca0" : "#303336"
    readonly property bool dark: finish.dark

    // ---------- body ----------
    Rectangle {     // the translucent edge
        anchors.fill: parent
        radius: mm(4)
        color: shell.rim
        border.width: 1; border.color: Qt.darker(shell.rim, 1.5)
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onPressed: m => m.button === Qt.RightButton ? shell.contextRequested() : shell.dragRequested()
        }
    }
    Rectangle {     // the matte front
        anchors.fill: parent
        anchors.margins: mm(0.9)
        radius: mm(3.3)
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.lighter(shell.body, shell.dark ? 1.25 : 1.04) }
            GradientStop { position: 0.5; color: shell.body }
            GradientStop { position: 1; color: Qt.darker(shell.body, 1.12) }
        }
    }

    // ---------- Halo 3 Edition: the printed decals (measured off a clean, unworn one) ----------
    //   Back: a bold crescent hugging its left side, three short lines fanning from its top to the left edge
    //   Play: an arc under it, three lines dropping from it and bending down-right to the right edge
    //   bottom: diagonal hatching the full width, "PROPERTY OF UNSC" in tiny print under its right end
    //   under the frame, left: a round badge and "Lot. A044.2°-SPH3"
    readonly property color decal: "#dcdcf2"        // a crisp pale lavender-white
    Shape {
        id: haloLines
        visible: shell.finish.art === "halo"
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {      // the crescents
            strokeColor: shell.decal; strokeWidth: Math.max(1.5, shell.mm(0.6)); fillColor: "transparent"
            capStyle: ShapePath.FlatCap
            PathSvg {
                readonly property real k: shell.k
                // centred on the keys as drawn: Back (8.1, 89.7), Play (52.9, 89.7); key r 4.3, arcs r 5.1
                path: `M ${5.32*k} ${85.42*k} A ${5.1*k} ${5.1*k} 0 0 0 ${3.77*k} ${92.40*k}
                       M ${48.40*k} ${92.09*k} A ${5.1*k} ${5.1*k} 0 0 0 ${57.40*k} ${92.09*k}`
            }
        }
        ShapePath {      // the fine lines
            strokeColor: shell.decal; strokeWidth: Math.max(1, shell.mm(0.24)); fillColor: "transparent"
            joinStyle: ShapePath.RoundJoin
            PathSvg {
                readonly property real k: shell.k
                path: `M ${1.0*k} ${85.84*k} L ${3.71*k} ${86.74*k}
                       M ${1.0*k} ${86.88*k} L ${3.34*k} ${87.38*k}
                       M ${1.0*k} ${87.96*k} L ${3.06*k} ${88.06*k}
                       M ${52.10*k} ${95.10*k} L ${52.10*k} ${101.80*k} L ${60.2*k} ${105.44*k}
                       M ${52.90*k} ${95.10*k} L ${52.90*k} ${101.20*k} L ${60.2*k} ${104.48*k}
                       M ${53.70*k} ${95.10*k} L ${53.70*k} ${100.60*k} L ${60.2*k} ${103.52*k}`
            }
        }
    }
    // diagonal hatching, the full width of the bottom
    Item {
        visible: shell.finish.art === "halo"
        x: shell.mm(2.4); y: shell.mm(107.1)
        width: shell.mm(56.4); height: shell.mm(2.2)
        clip: true
        opacity: 0.75
        Repeater {
            model: 34
            Rectangle {
                required property int index
                x: index * shell.mm(1.75); y: -shell.mm(1)
                width: Math.max(1, shell.mm(0.32)); height: shell.mm(4.2)
                rotation: -38
                color: shell.decal
            }
        }
    }
    Text {
        visible: shell.finish.art === "halo"
        anchors.right: parent.right; anchors.rightMargin: shell.mm(3.2)
        y: shell.mm(109.25)
        text: "PROPERTY OF UNSC"
        color: shell.decal; opacity: 0.85
        font.family: "DejaVu Sans Condensed"; font.bold: true; font.pixelSize: shell.mm(1.15)
    }
    // the Halo 3 logo, bottom-left (box x 2.7-16.7 mm, y 97.9 mm down): the real logo's outline, from the
    // user's image, baked in the decal colour (assets/halo3-logo.png, 477 x 217)
    Image {
        visible: shell.finish.art === "halo"
        x: shell.mm(2.7); y: shell.mm(97.9)
        width: shell.mm(14); height: width * 217 / 477
        source: extras + "halo3-logo.png"
        smooth: true; mipmap: true
        fillMode: Image.PreserveAspectFit
    }
    // the round badge and lot number, under the frame on the left
    Row {
        visible: shell.finish.art === "halo"
        x: shell.mm(3.1); y: shell.mm(76) - height / 2
        spacing: shell.mm(0.7)
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: shell.mm(2); height: width; radius: width / 2
            color: "transparent"; border.width: Math.max(1, shell.mm(0.25)); border.color: shell.decal
            Rectangle { anchors.centerIn: parent; width: parent.width * 0.45; height: width; radius: width / 2; color: shell.decal; opacity: 0.8 }
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "Lot. A044.2°-SPH3"
            color: shell.decal
            font.family: "DejaVu Sans Condensed"; font.pixelSize: shell.mm(1.15)
        }
    }

    // ---------- gunmetal frame + neck ----------
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: shell.silver ? "#8d897f" : "#1c1d1f"
            strokeWidth: 1
            fillGradient: LinearGradient {
                x1: 0; y1: shell.mm(5); x2: 0; y2: shell.mm(76)
                GradientStop { position: 0; color: shell.silver ? "#eeeef0" : "#45484c" }
                GradientStop { position: 0.08; color: shell.gun }
                GradientStop { position: 0.6; color: shell.silver ? "#cfd0d3" : shell.gun }
                GradientStop { position: 1; color: shell.silver ? "#6f7276" : "#2a2c2f" }
            }
            PathSvg {
                readonly property real k: shell.k
                // rounded frame x 4.4-56.7, y 5-72.6; the neck x 22.3-38.1 drops into the ring
                path: `M ${6.6*k} ${5*k} L ${54.5*k} ${5*k} Q ${56.7*k} ${5*k} ${56.7*k} ${7.2*k}
                       L ${56.7*k} ${70.4*k} Q ${56.7*k} ${72.6*k} ${54.5*k} ${72.6*k}
                       L ${40.4*k} ${72.6*k} Q ${38.4*k} ${72.6*k} ${38.1*k} ${74.6*k} L ${38.1*k} ${78*k}
                       L ${22.9*k} ${78*k} L ${22.9*k} ${74.6*k} Q ${22.6*k} ${72.6*k} ${20.6*k} ${72.6*k}
                       L ${6.6*k} ${72.6*k} Q ${4.4*k} ${72.6*k} ${4.4*k} ${70.4*k}
                       L ${4.4*k} ${7.2*k} Q ${4.4*k} ${5*k} ${6.6*k} ${5*k} Z`
            }
        }
    }
    Item {
        id: slot
        x: mm(shell.model.screen.x); y: mm(shell.model.screen.y)
        width: mm(shell.model.screen.w); height: mm(shell.model.screen.h)
        clip: true
    }

    // ---------- the pad ----------
    readonly property real cx: mm(30.5)
    readonly property real cy: mm(90.4)
    Rectangle {     // gunmetal ring with a bright inner edge
        x: shell.cx - width / 2; y: shell.cy - height / 2
        width: mm(30.2); height: width; radius: width / 2
        color: shell.silver ? "#5f6266" : shell.gun
        border.width: 1; border.color: shell.silver ? "#c9cbce" : "#1c1d1f"
        Rectangle {
            anchors.centerIn: parent
            width: shell.mm(24.6); height: width; radius: width / 2
            color: "transparent"
            border.width: Math.max(1, shell.mm(0.3)); border.color: shell.silver ? "#d8dadd" : "#4a4f55"
        }
    }
    Rectangle {     // the black pad
        id: pad
        x: shell.cx - width / 2; y: shell.cy - height / 2
        width: mm(23.8); height: width; radius: width / 2
        gradient: Gradient {
            GradientStop { position: 0; color: "#2a2e32" }
            GradientStop { position: 1; color: "#141618" }
        }
        // the pressed side darkens for a moment
        Rectangle {
            id: pressGlow
            anchors.fill: parent; radius: width / 2
            color: "transparent"
            property string zone: ""
            property real lx: 0      // unit direction of the press, in the pad's own (unturned) coordinates
            property real ly: 0
            opacity: 0
            Behavior on opacity { NumberAnimation { duration: 140 } }
            Rectangle {
                readonly property real r: pad.width * 0.25
                width: r * 1.4; height: width; radius: width / 2
                color: "white"; opacity: 0.12
                // lights where you pressed (pulled in toward the zone's middle)
                x: pressGlow.zone === "centre" ? pad.width / 2 - width / 2 : pad.width / 2 + pressGlow.lx * r * 1.3 - width / 2
                y: pressGlow.zone === "centre" ? pad.height / 2 - height / 2 : pad.height / 2 + pressGlow.ly * r * 1.3 - height / 2
            }
            Timer { id: glowOff; interval: 160; onTriggered: pressGlow.opacity = 0 }
        }
        Rectangle {     // centre button
            anchors.centerIn: parent
            width: shell.mm(12.4); height: width; radius: width / 2
            gradient: Gradient {
                GradientStop { position: 0; color: "#16181a" }
                GradientStop { position: 1; color: "#272b2f" }
            }
            border.width: 1; border.color: "#3a3f44"
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: m => {
                let dx = m.x - width / 2, dy = m.y - height / 2
                // turned a quarter anticlockwise, the pad reorients like the real one: what you see as "up" is up
                if (shell.landscape) { const t = dx; dx = dy; dy = -t }
                let zone
                if (Math.hypot(dx, dy) < shell.mm(6.2)) zone = "centre"
                else if (Math.abs(dx) > Math.abs(dy)) zone = dx > 0 ? "right" : "left"
                else zone = dy > 0 ? "down" : "up"
                const rx = m.x - width / 2, ry = m.y - height / 2, len = Math.max(1, Math.hypot(rx, ry))
                pressGlow.lx = rx / len; pressGlow.ly = ry / len
                pressGlow.zone = zone; pressGlow.opacity = 1; glowOff.restart()
                if (zone === "centre") shell.select()
                else if (zone === "up") shell.tick(-1)
                else if (zone === "down") shell.tick(1)
                else shell.side(zone === "right" ? 1 : -1)
            }
        }
    }

    // ---------- Back / Play-Pause ----------
    component RoundKey: Item {
        id: rk
        property string glyph
        signal clicked()
        width: shell.mm(8.6); height: width
        Rectangle {
            anchors.fill: parent; radius: width / 2
            color: rkArea.pressed ? Qt.darker(shell.body, 1.25) : shell.body
            border.width: Math.max(1, shell.mm(0.25)); border.color: Qt.darker(shell.body, 1.45)
        }
        Rectangle {     // a soft highlight on the dome
            anchors.fill: parent; anchors.margins: shell.mm(0.5); radius: width / 2
            color: "transparent"; border.width: 1; border.color: Qt.lighter(shell.body, shell.dark ? 1.6 : 1.12)
            opacity: 0.6
        }
        Text {
            anchors.centerIn: parent
            text: rk.glyph
            color: shell.dark ? "#9aa0a6" : Qt.darker(shell.body, 2.2)
            font.family: "DejaVu Sans"; font.pixelSize: shell.mm(2.2)
        }
        MouseArea { id: rkArea; anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: rk.clicked() }
    }
    RoundKey { x: mm(8.1 - 4.3); y: mm(89.7 - 4.3); glyph: "◀"; onClicked: shell.back() }
    RoundKey { x: mm(52.9 - 4.3); y: mm(89.7 - 4.3); glyph: "▶‖"; onClicked: shell.playPause() }

    // the mouse wheel anywhere = up/down on the pad
    MouseArea {
        anchors.fill: parent
        z: 100
        acceptedButtons: Qt.NoButton
        property real acc: 0
        onWheel: w => {
            acc += -w.angleDelta.y
            while (Math.abs(acc) >= 120) {
                const d = acc > 0 ? 1 : -1
                shell.tick(d)
                acc -= d * 120
            }
        }
    }
}
