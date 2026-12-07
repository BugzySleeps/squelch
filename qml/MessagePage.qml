import QtQuick

// A plain info screen (empty library, coming-soon sources, about)
Item {
    id: page
    property string title: ""
    property string heading: ""
    property string body: ""
    property real u: 1
    property var t

    function tick(d) {}
    function select() {}

    Rectangle { anchors.fill: parent; color: page.t.bg }
    Column {
        anchors.centerIn: parent
        width: parent.width - 30 * page.u
        spacing: 8 * page.u
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: page.heading
            font.family: page.t.font
            font.bold: page.t.bold
            font.pixelSize: 15 * page.u * page.t.size
            color: page.t.ink
        }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: page.body
            font.family: page.t.mono ? page.t.font : "Source Sans 3"
            font.pixelSize: (page.t.mono ? 11 : 13) * page.u
            lineHeight: 1.15
            color: page.t.faint
        }
    }
}
