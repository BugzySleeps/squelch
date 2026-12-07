import QtQuick

// Makes a player's display read as a real panel under glass: laid over the screen slot (no input - clicks pass
// through). The panel sits a little below the cover glass (a soft inner shadow, a thin dark rim where the active
// area meets the bezel); an LCD's blacks are lifted a touch by its backlight, which also falls off towards the
// corners; an OLED stays true black; old mono LCDs only get the recess. The cover glass shows a reflection that
// slides across as the player turns (hold R), and is nearly invisible when it faces you square on.
Item {
    id: glass
    property string panel: "lcd"          // lcd | oled | mono
    property real spin: 0                 // degrees, from the 3D view
    property real tilt: 0
    property real radius: 0
    readonly property real sinS: Math.sin(spin * Math.PI / 180)
    readonly property real sinT: Math.sin(tilt * Math.PI / 180)
    readonly property real turned: Math.min(1, Math.abs(sinS) + Math.abs(sinT))

    // LCD backlight: blacks a little lifted, a gentle falloff to the corners
    Rectangle {
        visible: glass.panel === "lcd"
        anchors.fill: parent
        radius: glass.radius
        color: Qt.rgba(0.55, 0.62, 0.75, 0.035)
    }
    Rectangle {
        visible: glass.panel === "lcd"
        anchors.fill: parent
        radius: glass.radius
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.10) }
            GradientStop { position: 0.12; color: Qt.rgba(0, 0, 0, 0) }
            GradientStop { position: 0.88; color: Qt.rgba(0, 0, 0, 0) }
            GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.12) }
        }
    }
    Rectangle {
        visible: glass.panel === "lcd"
        anchors.fill: parent
        radius: glass.radius
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.08) }
            GradientStop { position: 0.1; color: Qt.rgba(0, 0, 0, 0) }
            GradientStop { position: 0.9; color: Qt.rgba(0, 0, 0, 0) }
            GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.08) }
        }
    }

    // the recess: the panel a little below the glass
    Rectangle {
        anchors.fill: parent
        radius: glass.radius
        color: "transparent"
        border.width: Math.max(1, Math.min(glass.width, glass.height) * 0.006)
        border.color: Qt.rgba(0, 0, 0, 0.55)
    }
    Repeater {      // soft inner shadow, heavier at the top (the bezel's lip above it)
        model: 4
        Rectangle {
            required property int index
            anchors.fill: parent
            anchors.margins: (index + 1) * Math.max(1, glass.width * 0.004)
            radius: Math.max(0, glass.radius - anchors.margins)
            color: "transparent"
            border.width: Math.max(1, glass.width * 0.004)
            border.color: Qt.rgba(0, 0, 0, 0.09 - index * 0.02)
        }
    }
    Rectangle {
        width: parent.width; height: Math.max(2, parent.height * 0.018)
        radius: glass.radius
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.rgba(0, 0, 0, 0.22) }
            GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0) }
        }
    }

    // the cover glass: a broad soft reflection that slides as the player turns
    Item {
        anchors.fill: parent
        clip: true
        opacity: 0.025 + 0.2 * glass.turned
        Rectangle {
            width: glass.width * 0.55; height: glass.height * 2.2
            x: glass.width * (0.15 - 0.9 * glass.sinS) - width / 2
            y: glass.height * (-0.6 + 0.5 * glass.sinT)
            rotation: 28
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0) }
                GradientStop { position: 0.45; color: Qt.rgba(1, 1, 1, 0.9) }
                GradientStop { position: 0.6; color: Qt.rgba(1, 1, 1, 0.55) }
                GradientStop { position: 1; color: Qt.rgba(1, 1, 1, 0) }
            }
        }
        Rectangle {     // a thin bright streak beside it
            width: glass.width * 0.06; height: glass.height * 2.2
            x: glass.width * (0.62 - 0.9 * glass.sinS) - width / 2
            y: glass.height * (-0.6 + 0.5 * glass.sinT)
            rotation: 28
            color: Qt.rgba(1, 1, 1, 0.5)
        }
    }
}
