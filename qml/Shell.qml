import QtQuick

// The device body, drawn from a Models.js entry at its real proportions.
Item {
    id: shell
    property var model
    property var finish            // a colour entry of the model
    readonly property real k: model.ppm
    readonly property bool dark: finish.dark
    property alias screenSlot: slot

    width: model.w * k
    height: model.h * k

    signal tick(int d)
    signal zone(string which)      // top | right | bottom | left | center
    signal dragRequested()
    signal contextRequested()

    readonly property real radius: model.r * k
    readonly property bool metalEdge: !!model.glossy || model.id === "classic"

    // edge: polished steel behind glossy/classic fronts, the same anodising elsewhere
    Rectangle {
        anchors.fill: parent
        radius: shell.radius
        gradient: Gradient {
            GradientStop { position: 0; color: shell.metalEdge ? "#f4f5f7" : Qt.lighter(shell.finish.face, 1.12) }
            GradientStop { position: 0.5; color: shell.metalEdge ? "#a9adb3" : Qt.darker(shell.finish.face, 1.18) }
            GradientStop { position: 1; color: shell.metalEdge ? "#e1e3e6" : Qt.darker(shell.finish.face, 1.05) }
        }
    }

    // front
    Rectangle {
        id: face
        anchors.fill: parent
        anchors.margins: Math.max(1.5, shell.k * 0.3)
        radius: shell.radius - anchors.margins
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.lighter(shell.finish.face, shell.dark ? 1.25 : 1.05) }
            GradientStop { position: 0.45; color: shell.finish.face }
            GradientStop { position: 1; color: Qt.darker(shell.finish.face, shell.dark ? 1.35 : 1.1) }
        }

        // sheen: strong on glossy plastic, soft on aluminium
        Rectangle {
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 1 }
            height: parent.height * (shell.model.glossy ? 0.38 : 0.5)
            radius: parent.radius
            opacity: shell.model.glossy ? (shell.dark ? 0.22 : 0.7) : (shell.dark ? 0.08 : 0.3)
            gradient: Gradient {
                GradientStop { position: 0; color: "white" }
                GradientStop { position: 1; color: "transparent" }
            }
        }

        // the 4th-gen nano's curved sides
        Rectangle {
            visible: !!shell.model.curved
            anchors.fill: parent
            radius: parent.radius
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Qt.rgba(0, 0, 0, shell.dark ? 0.35 : 0.16) }
                GradientStop { position: 0.18; color: "transparent" }
                GradientStop { position: 0.45; color: Qt.rgba(1, 1, 1, shell.dark ? 0.04 : 0.14) }
                GradientStop { position: 0.82; color: "transparent" }
                GradientStop { position: 1; color: Qt.rgba(0, 0, 0, shell.dark ? 0.35 : 0.16) }
            }
        }

        // the mini's white end caps
        Repeater {
            model: shell.model.caps ? 2 : 0
            Item {
                required property int index
                width: face.width
                height: shell.model.caps * shell.k
                y: index === 0 ? 0 : face.height - height
                clip: true
                Rectangle {
                    width: parent.width
                    height: face.height
                    y: index === 0 ? 0 : parent.height - height
                    radius: face.radius
                    gradient: Gradient {
                        GradientStop { position: 0; color: "#fbfbfa" }
                        GradientStop { position: 1; color: "#e4e5e3" }
                    }
                }
                Rectangle {
                    width: parent.width
                    height: 1
                    y: index === 0 ? parent.height - 1 : 0
                    color: "#bfc1c3"
                }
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
    }

    // screen window: black glass with the LCD inside
    Rectangle {
        x: shell.model.screen.x * shell.k
        y: shell.model.screen.y * shell.k
        width: shell.model.screen.w * shell.k
        height: shell.model.screen.h * shell.k
        radius: 0.6 * shell.k
        color: "#050505"
        border.color: shell.dark ? "#000" : Qt.darker(shell.finish.face, 1.45)
        border.width: 1

        Item {
            id: slot
            readonly property real bezel: shell.model.screen.bezel * shell.k
            x: bezel; y: bezel
            width: parent.width - 2 * bezel
            height: parent.height - 2 * bezel
            clip: true
        }
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            opacity: 0.07
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "white" }
                GradientStop { position: 0.55; color: "transparent" }
            }
        }
    }

    ClickWheel {
        readonly property var w: shell.model.wheel
        kind: w.kind
        x: (w.cx - w.d / 2) * shell.k
        y: (w.cy - w.d / 2) * shell.k
        width: w.d * shell.k
        height: width
        dark: shell.dark
        face: shell.finish.face
        wheelColor: shell.finish.wheel || "#f6f6f6"
        labelColor: shell.finish.label || "#b3b6bb"
        centerColor: shell.finish.center || shell.finish.face
        onTick: d => shell.tick(d)
        onZone: which => shell.zone(which)
    }
}
