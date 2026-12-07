import QtQuick
import QtQuick.Effects

// Cover Flow: covers on a 3D shelf, the current one facing you, the rest tilted back on
// either side, with reflections. Used for playlists and songs on every model.
// items: Library.js items with { label, sub, art, icon, action }.
Item {
    id: flow
    property var items: []
    property real u: 1
    property color bg: "black"
    property color textColor: "white"
    property color subColor: "#a0a4aa"
    property string font: "Source Sans 3"
    property bool bold: true
    property bool mono: false          // greyscale covers (Original, Mini)
    property bool clickable: false     // touch screens: drag, scroll, click
    property alias currentIndex: view.currentIndex

    readonly property bool tall: height > width * 1.1
    readonly property bool small: height < 160 * u          // Mini / Nano 1st gen screens
    readonly property real cover: Math.min(height * (tall ? 0.5 : small ? 0.5 : 0.52), width * (tall ? 0.6 : 0.46))
    readonly property var current: items.length ? items[Math.max(0, view.currentIndex)] : null

    function tick(d) {
        if (d > 0) view.incrementCurrentIndex(); else view.decrementCurrentIndex()
    }
    function select() {
        if (current && current.action) current.action()
    }

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: flow.mono ? flow.bg : Qt.lighter(flow.bg, 1.6) }
            GradientStop { position: 0.6; color: flow.bg }
        }
    }

    PathView {
        id: view
        anchors.fill: parent
        model: flow.items
        pathItemCount: 11
        interactive: flow.clickable
        preferredHighlightBegin: 0.5
        preferredHighlightEnd: 0.5
        highlightRangeMode: PathView.StrictlyEnforceRange
        highlightMoveDuration: 220
        snapMode: PathView.SnapToItem
        dragMargin: height
        clip: true

        readonly property real cx: width / 2
        readonly property real cy: height * (flow.small ? 0.4 : 0.42)
        readonly property real side: flow.cover * 0.72     // gap from the centre cover to the first tilted one

        path: Path {
            startX: -flow.cover * 0.6; startY: view.cy
            PathAttribute { name: "angle"; value: 62 }
            PathAttribute { name: "depth"; value: 0 }
            PathAttribute { name: "size"; value: 0.82 }
            PathLine { x: view.cx - view.side; y: view.cy }
            PathPercent { value: 0.44 }
            PathAttribute { name: "angle"; value: 62 }
            PathAttribute { name: "depth"; value: 50 }
            PathAttribute { name: "size"; value: 0.82 }
            PathLine { x: view.cx; y: view.cy }
            PathPercent { value: 0.5 }
            PathAttribute { name: "angle"; value: 0 }
            PathAttribute { name: "depth"; value: 100 }
            PathAttribute { name: "size"; value: 1 }
            PathLine { x: view.cx + view.side; y: view.cy }
            PathPercent { value: 0.56 }
            PathAttribute { name: "angle"; value: -62 }
            PathAttribute { name: "depth"; value: 50 }
            PathAttribute { name: "size"; value: 0.82 }
            PathLine { x: view.width + flow.cover * 0.6; y: view.cy }
            PathPercent { value: 1 }
            PathAttribute { name: "angle"; value: -62 }
            PathAttribute { name: "depth"; value: 0 }
            PathAttribute { name: "size"; value: 0.82 }
        }

        delegate: Item {
            id: card
            required property var modelData
            required property int index
            width: flow.cover
            height: flow.cover * 1.35
            z: PathView.depth
            scale: PathView.size
            transform: Rotation {
                origin.x: card.width / 2
                origin.y: flow.cover / 2
                axis { x: 0; y: 1; z: 0 }
                angle: card.PathView.angle
            }

            Item {
                id: face
                width: flow.cover
                height: flow.cover
                Image {
                    id: img
                    anchors.fill: parent
                    source: card.modelData.art || ""
                    sourceSize: Qt.size(256, 256)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    smooth: true
                    visible: status === Image.Ready && !flow.mono
                }
                MultiEffect {               // greyscale screens
                    anchors.fill: img
                    source: img
                    visible: flow.mono && img.status === Image.Ready
                    saturation: -1
                    contrast: 0.2
                }
                // no cover: a tile with the item's icon
                Rectangle {
                    anchors.fill: parent
                    visible: img.status !== Image.Ready
                    gradient: Gradient {
                        GradientStop { position: 0; color: flow.mono ? flow.bg : "#4a4d55" }
                        GradientStop { position: 1; color: flow.mono ? flow.bg : "#25272c" }
                    }
                    border.color: flow.mono ? flow.textColor : "transparent"
                    border.width: flow.mono ? Math.max(1, flow.u) : 0
                    Text {
                        anchors.centerIn: parent
                        text: card.modelData.icon || "music_note"
                        color: flow.mono ? flow.textColor : "#d8dade"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: flow.cover * 0.42
                    }
                }
            }

            // reflection (colour screens only, like the real thing)
            Item {
                visible: !flow.mono
                y: flow.cover + 1
                width: flow.cover
                height: flow.cover * 0.34
                clip: true
                Image {
                    width: flow.cover; height: flow.cover
                    source: img.source
                    sourceSize: Qt.size(256, 256)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    opacity: 0.4
                    visible: img.status === Image.Ready
                    transform: Scale { yScale: -1; origin.y: flow.cover / 2 }
                }
                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        GradientStop { position: 0; color: Qt.rgba(flow.bg.r, flow.bg.g, flow.bg.b, 0.3) }
                        GradientStop { position: 0.8; color: flow.bg }
                    }
                }
            }

            MouseArea {
                anchors.fill: face
                enabled: flow.clickable
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (card.index === view.currentIndex) flow.select()
                    else view.currentIndex = card.index
                }
            }
        }
    }

    // mouse wheel / touchpad: one cover per notch. A wheel-only layer on top, so clicks and drags
    // still reach the covers (a WheelHandler inside the PathView never got the events)
    MouseArea {
        anchors.fill: view
        z: 10
        enabled: flow.clickable
        acceptedButtons: Qt.NoButton
        property real acc: 0
        onWheel: ev => {
            acc += Math.abs(ev.angleDelta.y) >= Math.abs(ev.angleDelta.x) ? -ev.angleDelta.y : ev.angleDelta.x
            while (Math.abs(acc) >= 120) {
                flow.tick(acc > 0 ? 1 : -1)
                acc -= acc > 0 ? 120 : -120
            }
        }
    }

    // what's in front
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: view.cy + flow.cover / 2 + flow.cover * (flow.small ? 0.1 : flow.mono ? 0.14 : 0.24)
        width: parent.width - 24 * flow.u
        spacing: 1 * flow.u
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: flow.current ? flow.current.label : ""
            color: flow.textColor
            font.family: flow.font
            font.bold: flow.bold
            font.pixelSize: 14 * flow.u
        }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: flow.current && flow.current.sub ? flow.current.sub : ""
            color: flow.subColor
            font.family: flow.font
            font.pixelSize: 12 * flow.u
        }
    }

    // position, like "12 of 340"
    Text {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 5 * flow.u
        visible: flow.items.length > 1 && !flow.small
        text: (view.currentIndex + 1) + " of " + flow.items.length
        color: flow.subColor
        font.family: flow.font
        font.pixelSize: 10 * flow.u
    }
}
