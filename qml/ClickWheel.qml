import QtQuick

// kind "click":   touch ring with the four labels on it + centre button (classic, mini, nano)
// kind "ring":    the original's wheel, buttons on a ring around it
Item {
    id: wheel
    property string kind: "click"
    property bool dark: false
    property color face: "#e3e5e8"
    property color wheelColor: "#f6f6f6"
    property color labelColor: "#b3b6bb"
    property color centerColor: "#e3e5e8"

    readonly property real r: width / 2
    readonly property real innerR: kind === "ring" ? r * 0.74 : r          // where scrolling happens
    readonly property real centerR: r * 0.37
    readonly property real labelR: kind === "ring" ? r * 0.87 : r * 0.78  // label distance from centre
    readonly property real stepDeg: 15
    readonly property real fontPx: width * 0.066

    signal tick(int d)
    signal zone(string which)

    // outer band (ring kind) / the whole ring
    Rectangle {
        anchors.fill: parent
        radius: width / 2
        border.width: 1
        border.color: wheel.dark ? "#0c0c0d" : Qt.darker(wheel.wheelColor, 1.25)
        gradient: Gradient {
            GradientStop { position: 0; color: wheel.kind === "ring" ? Qt.darker(wheel.face, 1.03)
                                              : Qt.lighter(wheel.wheelColor, wheel.dark ? 1.25 : 1.02) }
            GradientStop { position: 1; color: wheel.kind === "ring" ? Qt.darker(wheel.face, 1.1)
                                              : Qt.darker(wheel.wheelColor, wheel.dark ? 1.15 : 1.03) }
        }
    }
    // the original's spinning wheel inside the button ring
    Rectangle {
        visible: wheel.kind === "ring"
        width: wheel.innerR * 2; height: width; radius: width / 2
        anchors.centerIn: parent
        border.width: 1
        border.color: Qt.darker(wheel.wheelColor, 1.3)
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.lighter(wheel.wheelColor, 1.03) }
            GradientStop { position: 1; color: Qt.darker(wheel.wheelColor, 1.06) }
        }
    }

    // pressed glow under the finger
    Rectangle {
        width: wheel.r * 0.55; height: width; radius: width / 2
        color: wheel.dark ? "white" : "black"
        opacity: ring.pressed && ring.live ? 0.05 : 0
        x: ring.px - width / 2; y: ring.py - height / 2
        Behavior on opacity { NumberAnimation { duration: 120 } }
    }

    // labels
    Text {
        text: "MENU"
        color: wheel.labelColor
        font.family: "Nimbus Sans"
        font.bold: true
        font.pixelSize: wheel.fontPx
        font.letterSpacing: 1
        anchors.horizontalCenter: parent.horizontalCenter
        y: wheel.r - wheel.labelR - height / 2
    }
    Glyph { kind: "prev"; color: wheel.labelColor; size: wheel.width * 0.088; x: wheel.r - wheel.labelR - width / 2; anchors.verticalCenter: parent.verticalCenter }
    Glyph { kind: "next"; color: wheel.labelColor; size: wheel.width * 0.088; x: wheel.r + wheel.labelR - width / 2; anchors.verticalCenter: parent.verticalCenter }
    Glyph {
        kind: "playpause"; color: wheel.labelColor; size: wheel.width * 0.088
        anchors.horizontalCenter: parent.horizontalCenter
        y: wheel.r + wheel.labelR - height / 2
    }

    MouseArea {
        id: ring
        anchors.fill: parent
        property real px: 0
        property real py: 0
        property real lastAngle: 0
        property real acc: 0
        property real travelled: 0
        property bool live: false
        property bool onButtons: false     // ring kind: pressed on the button band

        function angleAt(x, y) { return Math.atan2(y - wheel.r, x - wheel.r) * 180 / Math.PI }
        function dist(x, y) { return Math.hypot(x - wheel.r, y - wheel.r) }

        onPressed: m => {
            const d = dist(m.x, m.y)
            if (d > wheel.r || d < wheel.centerR) { m.accepted = false; return }
            live = true
            onButtons = wheel.kind === "ring" && d > wheel.innerR
            px = m.x; py = m.y
            lastAngle = angleAt(m.x, m.y)
            acc = 0; travelled = 0
        }
        onPositionChanged: m => {
            if (!live) return
            px = m.x; py = m.y
            if (onButtons) return
            const a = angleAt(m.x, m.y)
            let delta = a - lastAngle
            if (delta > 180) delta -= 360
            if (delta < -180) delta += 360
            lastAngle = a
            acc += delta
            travelled += Math.abs(delta)
            while (Math.abs(acc) >= wheel.stepDeg) {
                const dir = acc > 0 ? 1 : -1      // clockwise = down
                wheel.tick(dir)
                acc -= dir * wheel.stepDeg
            }
        }
        onReleased: m => {
            if (!live) return
            live = false
            if (travelled > 8) return            // it was a scroll, not a press
            if (wheel.kind === "ring" && !onButtons) return   // the original's wheel only spins
            const a = angleAt(m.x, m.y)          // 0 = right, 90 = bottom
            if (a > -135 && a <= -45) wheel.zone("top")
            else if (a > -45 && a <= 45) wheel.zone("right")
            else if (a > 45 && a <= 135) wheel.zone("bottom")
            else wheel.zone("left")
        }
    }

    // centre button
    Rectangle {
        width: wheel.centerR * 2; height: width; radius: width / 2
        anchors.centerIn: parent
        border.width: 1
        border.color: wheel.dark ? "#0a0a0b" : Qt.darker(wheel.centerColor, 1.3)
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.darker(wheel.centerColor, centerArea.pressed ? 1.12 : (wheel.dark ? 0.8 : 0.98)) }
            GradientStop { position: 1; color: Qt.darker(wheel.centerColor, centerArea.pressed ? 1.2 : 1.1) }
        }
        MouseArea {
            id: centerArea
            anchors.fill: parent
            onClicked: wheel.zone("center")
        }
    }
}
