import QtQuick
import QtQuick.Shapes

// A list menu in the current generation's style.
// items: [{ label, chevron, value: fn->string, check: fn->bool, action: fn }]
Item {
    id: page
    property string title: ""
    property real u: 1
    property var t
    property var items: []
    property bool split: false          // 6th gen main menu: cover on the right half
    property alias index: list.currentIndex

    readonly property real rowH: 27 * u
    readonly property bool scrolls: items.length * rowH > height + 1

    function tick(d) {
        list.currentIndex = Math.max(0, Math.min(items.length - 1, list.currentIndex + d))
    }
    function select() {
        const it = items[list.currentIndex]
        if (it && it.action) it.action()
    }

    Rectangle { anchors.fill: parent; color: page.t.bg }

    ListView {
        id: list
        width: page.split ? parent.width * 0.5 : parent.width - (page.scrolls ? 7 * page.u : 0)
        height: parent.height
        model: page.items
        interactive: false
        clip: true
        currentIndex: 0
        highlightFollowsCurrentItem: false
        onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
        onCountChanged: if (currentIndex >= count) currentIndex = Math.max(0, count - 1)

        delegate: Item {
            id: row
            required property var modelData
            required property int index
            readonly property bool sel: ListView.isCurrentItem
            readonly property color fg: sel ? page.t.hlText : page.t.ink
            width: list.width
            height: page.rowH

            Rectangle {
                anchors.fill: parent
                visible: row.sel
                gradient: Gradient {
                    GradientStop { position: 0; color: page.t.hl[0] }
                    GradientStop { position: 0.5; color: page.t.hl[1] }
                    GradientStop { position: 0.51; color: page.t.hl[2] }
                    GradientStop { position: 1; color: page.t.hl[3] }
                }
                Rectangle {
                    visible: page.t.hlLine !== ""
                    width: parent.width; height: Math.max(1, page.u * 0.7)
                    color: page.t.hlLine || "transparent"
                }
            }

            Text {
                x: 7 * page.u
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - x - (valueText.text ? valueText.implicitWidth + 12 * page.u : 0) - 16 * page.u
                elide: Text.ElideRight
                text: row.modelData.label
                font.family: page.t.font
                font.bold: page.t.bold
                font.pixelSize: 14 * page.u * page.t.size
                color: row.fg
            }

            Text {
                id: valueText
                anchors.right: parent.right
                anchors.rightMargin: (row.modelData.chevron ? 18 : 8) * page.u
                anchors.verticalCenter: parent.verticalCenter
                text: row.modelData.value ? row.modelData.value() : ""
                font.family: page.t.font
                font.pixelSize: 13 * page.u * page.t.size
                color: row.sel ? page.t.hlText : page.t.faint
            }

            Text {
                visible: row.modelData.check ? row.modelData.check() : false
                anchors.right: parent.right
                anchors.rightMargin: 8 * page.u
                anchors.verticalCenter: parent.verticalCenter
                text: "✓"
                font.pixelSize: 14 * page.u
                font.bold: true
                color: row.sel ? page.t.hlText : page.t.check
            }

            // chevron: the font's own ">" on the old screens, a drawn one on colour screens
            Text {
                visible: !!row.modelData.chevron && page.t.chevron === "text"
                anchors.right: parent.right
                anchors.rightMargin: 6 * page.u
                anchors.verticalCenter: parent.verticalCenter
                text: ">"
                font.family: page.t.font
                font.pixelSize: 14 * page.u * page.t.size
                color: row.fg
            }
            Shape {
                visible: !!row.modelData.chevron && page.t.chevron === "shape"
                width: 6 * page.u; height: 10 * page.u
                anchors.right: parent.right
                anchors.rightMargin: 7 * page.u
                anchors.verticalCenter: parent.verticalCenter
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: row.sel ? page.t.hlText : page.t.chevronColor
                    strokeWidth: 1.8 * page.u
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin
                    startX: 0.8 * page.u; startY: 0.8 * page.u
                    PathLine { x: 5.2 * page.u; y: 5 * page.u }
                    PathLine { x: 0.8 * page.u; y: 9.2 * page.u }
                }
            }
        }
    }

    // scrollbar
    Rectangle {
        visible: page.scrolls && !page.split
        anchors.right: parent.right
        width: 7 * page.u
        height: parent.height
        color: page.t.scrollTrack
        border.color: page.t.scrollBorder
        border.width: Math.max(1, page.u * 0.6)
        Rectangle {
            x: 1.5 * page.u
            width: parent.width - 3 * page.u
            radius: page.t.mono ? 0 : width / 2
            readonly property real frac: page.height / (page.items.length * page.rowH)
            height: Math.max(12 * page.u, parent.height * frac)
            y: (parent.height - height) * (list.contentY / Math.max(1, list.contentHeight - list.height))
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: page.t.scrollThumb[0] }
                GradientStop { position: 1; color: page.t.scrollThumb[1] }
            }
        }
    }

    // right half of the 6th-gen main menu: what's playing, big
    Item {
        visible: page.split
        x: parent.width * 0.5
        width: parent.width * 0.5
        height: parent.height
        clip: true
        Rectangle { anchors.fill: parent; color: page.t.sideBg }
        Rectangle {
            anchors.left: parent.left
            width: Math.max(1, page.u)
            height: parent.height
            color: page.t.sideLine
            z: 2
        }
        Image {
            id: art
            anchors.fill: parent
            source: page.split ? player.artUrl : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            smooth: true
            visible: status === Image.Ready
        }
        NoArt { anchors.fill: parent; u: page.u; t: page.t; visible: art.status !== Image.Ready }
    }
}
