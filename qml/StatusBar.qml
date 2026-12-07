import QtQuick

// The LCD's title strip: play state left, title centre, battery right.
Rectangle {
    id: bar
    property real u: 1
    property var t
    property string title: ""
    height: 22 * u
    gradient: Gradient {
        GradientStop { position: 0; color: bar.t.bar[0] }
        GradientStop { position: 0.5; color: bar.t.bar[1] }
        GradientStop { position: 0.51; color: bar.t.bar[2] }
        GradientStop { position: 1; color: bar.t.bar[3] }
    }
    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: Math.max(1, bar.u * 0.8); color: bar.t.barLine }

    Glyph {
        visible: player.hasTrack
        kind: player.playing ? "play" : "pause"
        color: bar.t.mono ? bar.t.ink : player.playing ? bar.t.play : bar.t.pause
        size: 12 * bar.u
        height: 10 * bar.u
        x: 7 * bar.u
        anchors.verticalCenter: parent.verticalCenter
    }

    Text {
        anchors.centerIn: parent
        width: parent.width - 70 * bar.u
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        text: bar.title
        font.family: bar.t.font
        font.bold: bar.t.bold
        font.pixelSize: 13 * bar.u * bar.t.size
        color: bar.t.barText
    }

    // battery: the laptop's real one
    Item {
        id: batt
        visible: battery.present
        width: 24 * bar.u; height: 11 * bar.u
        anchors.right: parent.right
        anchors.rightMargin: 7 * bar.u
        anchors.verticalCenter: parent.verticalCenter
        readonly property bool mono: bar.t.battery === "mono"
        Rectangle {
            id: body
            width: parent.width - 2.5 * bar.u; height: parent.height
            radius: batt.mono ? 0 : 2 * bar.u
            border.width: Math.max(1, bar.u * 0.9)
            border.color: bar.t.battBorder
            color: bar.t.battBody
            // mono: four cells; colour: one glossy bar
            Row {
                visible: batt.mono
                x: 2 * bar.u; y: 2 * bar.u
                spacing: 1.2 * bar.u
                Repeater {
                    model: 4
                    Rectangle {
                        required property int index
                        width: (body.width - 4 * bar.u - 3 * 1.2 * bar.u) / 4
                        height: body.height - 4 * bar.u
                        color: bar.t.ink
                        visible: battery.level > index * 25
                    }
                }
            }
            Rectangle {
                visible: !batt.mono
                x: 1.8 * bar.u; y: 1.8 * bar.u
                height: parent.height - 3.6 * bar.u
                width: (parent.width - 3.6 * bar.u) * battery.level / 100
                radius: 1 * bar.u
                gradient: Gradient {
                    GradientStop { position: 0; color: battery.level <= 15 ? "#ff8a80" : "#b9f07a" }
                    GradientStop { position: 1; color: battery.level <= 15 ? "#d9322a" : "#4caf1e" }
                }
            }
        }
        Rectangle {
            anchors.left: body.right
            anchors.verticalCenter: parent.verticalCenter
            width: 2.5 * bar.u; height: parent.height * 0.45
            color: bar.t.battNub
        }
        Text {
            visible: battery.charging && !batt.mono
            anchors.centerIn: body
            text: "⚡"
            color: bar.t.charge
            font.pixelSize: 9 * bar.u
        }
    }
}
