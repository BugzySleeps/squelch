import QtQuick
import QtQuick.Shapes

// Zune HD front, measured off the user's front-view photo (body 52.7 x 102.1 mm):
//   a thin metal edge round black glass that covers the top 87 mm, the glass ending in a trapezoid
//   tab (the Home button) that dips into the brushed metal plate below; a small power key on the
//   top edge (right) and the media key on the left side. No logos.
Item {
    id: shell
    property var model
    property var finish
    readonly property real k: model.ppm
    readonly property real pad: (model.pad || 0) * k
    readonly property real topRoom: (model.h - model.bodyH) * k     // room for the power key on the top edge
    property alias screenSlot: slot

    width: model.w * k + 2 * pad
    height: model.h * k

    signal homeKey()
    signal mediaKey()
    signal powerKey()
    signal dragRequested()
    signal contextRequested()

    function mm(v) { return v * k }
    readonly property color metal: finish.face
    readonly property bool dark: finish.dark

    // ---------- keys (behind the body) ----------
    Rectangle {     // power, top edge right
        x: shell.pad + mm(36); y: 1
        width: mm(8); height: shell.topRoom + mm(1)
        radius: mm(0.6)
        color: powerArea.pressed ? Qt.darker(shell.metal, 1.3) : Qt.darker(shell.metal, 1.08)
        border.width: 1; border.color: Qt.darker(shell.metal, 1.6)
        MouseArea { id: powerArea; anchors.fill: parent; anchors.margins: -3; cursorShape: Qt.PointingHandCursor; onClicked: shell.powerKey() }
    }
    Rectangle {     // media key, left side
        x: 1; y: shell.topRoom + mm(15)
        width: shell.pad + mm(1); height: mm(9)
        radius: mm(0.6)
        color: mediaArea.pressed ? Qt.darker(shell.metal, 1.3) : Qt.darker(shell.metal, 1.08)
        border.width: 1; border.color: Qt.darker(shell.metal, 1.6)
        MouseArea { id: mediaArea; anchors.fill: parent; anchors.margins: -3; cursorShape: Qt.PointingHandCursor; onClicked: shell.mediaKey() }
    }

    // ---------- body ----------
    Item {
        id: body
        x: shell.pad; y: shell.topRoom
        width: mm(shell.model.w); height: mm(shell.model.bodyH)

        // metal: the edge and the lower plate (brushed, horizontal grain)
        Rectangle {
            anchors.fill: parent
            radius: mm(3.2)
            border.width: 1
            border.color: Qt.darker(shell.metal, 1.7)
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Qt.darker(shell.metal, 1.25) }
                GradientStop { position: 0.06; color: Qt.lighter(shell.metal, shell.dark ? 1.5 : 1.1) }
                GradientStop { position: 0.5; color: shell.metal }
                GradientStop { position: 0.94; color: Qt.lighter(shell.metal, shell.dark ? 1.4 : 1.06) }
                GradientStop { position: 1; color: Qt.darker(shell.metal, 1.3) }
            }
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onPressed: m => m.button === Qt.RightButton ? shell.contextRequested() : shell.dragRequested()
            }
        }
        // brushed grain on the plate
        Item {
            x: mm(1); y: mm(87.2)
            width: parent.width - mm(2); height: mm(13.9)
            clip: true
            opacity: shell.dark ? 0.07 : 0.09
            Repeater {
                model: 80
                Rectangle {
                    required property int index
                    y: index * shell.mm(0.18)
                    width: parent.width; height: 1
                    color: index % 3 ? "white" : "black"
                    opacity: (index * 37 % 11) / 11
                }
            }
        }
        // shadow the glass casts on the plate
        Rectangle {
            x: mm(1); y: mm(87.2)
            width: parent.width - mm(2); height: mm(1.2)
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.rgba(0, 0, 0, 0.35) }
                GradientStop { position: 1; color: "transparent" }
            }
        }

        // the glass, with the Home tab
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: "#050505"
                strokeWidth: 1
                fillColor: "#000000"
                PathSvg {
                    readonly property real k: shell.k
                    path: `M ${3.2*k} ${1*k} L ${49.5*k} ${1*k} Q ${51.7*k} ${1*k} ${51.7*k} ${3.2*k}
                           L ${51.7*k} ${87.2*k} L ${36.4*k} ${87.2*k}
                           L ${35.2*k} ${90.6*k} Q ${34.9*k} ${91.2*k} ${34.2*k} ${91.2*k}
                           L ${18*k} ${91.2*k} Q ${17.3*k} ${91.2*k} ${17*k} ${90.6*k}
                           L ${15.3*k} ${87.2*k} L ${1*k} ${87.2*k} L ${1*k} ${3.2*k} Q ${1*k} ${1*k} ${3.2*k} ${1*k} Z`
                }
            }
        }
        // the display
        Item {
            id: slot
            x: mm(shell.model.screen.x); y: mm(shell.model.screen.y)
            width: mm(shell.model.screen.w); height: mm(shell.model.screen.h)
            clip: true
        }
        // the Home key: the tab at the bottom of the glass
        MouseArea {
            x: mm(15.3); y: mm(84.5)
            width: mm(21.1); height: mm(6.7)
            cursorShape: Qt.PointingHandCursor
            onClicked: shell.homeKey()
            Rectangle { anchors.fill: parent; radius: shell.mm(1); color: "white"; opacity: parent.pressed ? 0.1 : 0 }
        }
    }
}
