import QtQuick

// Lyrics for the playing song (from the `lyrics` service). Synced lyrics follow the music with the
// current line held a third of the way down; plain lyrics just scroll. On touch screens a line can
// be clicked to jump there.
Item {
    id: lv
    property real u: 1
    property string font: "Source Sans 3"
    property color textColor: "black"      // the line being sung
    property color dimColor: "#8a8f96"     // the rest
    property real size: 14
    property bool clickable: false

    readonly property var lines: lyrics.lines
    readonly property bool synced: lyrics.synced
    // the last line whose time has come (a hair early, so it lights as it's sung)
    readonly property int current: {
        if (!synced || lines.length === 0) return -1
        const now = player.position + 0.3
        let lo = 0, hi = lines.length - 1, at = -1
        while (lo <= hi) {
            const mid = (lo + hi) >> 1
            if (lines[mid].t <= now) { at = mid; lo = mid + 1 } else hi = mid - 1
        }
        return at
    }

    // plain lyrics: the wheel / keys scroll them
    function scroll(d) { list.contentY = Math.max(0, Math.min(list.contentHeight - list.height, list.contentY + d * 24 * u)) }

    clip: true

    Text {
        anchors.centerIn: parent
        width: parent.width - 20 * lv.u
        visible: lyrics.state !== "ready"
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        text: lyrics.state === "loading" ? "Loading lyrics…" : player.hasTrack ? "No lyrics for this song" : ""
        color: lv.dimColor
        font.family: lv.font
        font.pixelSize: lv.size * 0.9 * lv.u
    }

    ListView {
        id: list
        anchors.fill: parent
        visible: lyrics.state === "ready"
        model: lv.lines
        interactive: lv.clickable || !lv.synced
        boundsBehavior: Flickable.StopAtBounds
        currentIndex: lv.current
        // an invisible highlight the view keeps in range, so the sung line stays in place
        highlight: Item {}
        highlightFollowsCurrentItem: lv.synced
        // keep the sung line a third of the way down
        preferredHighlightBegin: height * 0.3
        preferredHighlightEnd: height * 0.4
        highlightRangeMode: lv.synced ? ListView.ApplyRange : ListView.NoHighlightRange
        highlightMoveDuration: 350
        header: Item { width: 1; height: lv.synced ? list.height * 0.3 : 8 * lv.u }
        footer: Item { width: 1; height: lv.synced ? list.height * 0.6 : 8 * lv.u }

        delegate: Text {
            id: line
            required property var modelData
            required property int index
            readonly property bool now: index === lv.current
            width: ListView.view.width
            leftPadding: 10 * lv.u
            rightPadding: 10 * lv.u
            topPadding: 3 * lv.u
            bottomPadding: 3 * lv.u
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: modelData.text
            color: !lv.synced || now ? lv.textColor : lv.dimColor
            opacity: !lv.synced || now ? 1 : (index < lv.current ? 0.55 : 0.8)
            font.family: lv.font
            font.bold: now
            font.pixelSize: lv.size * lv.u
            Behavior on opacity { NumberAnimation { duration: 200 } }
            MouseArea {
                anchors.fill: parent
                enabled: lv.clickable && lv.synced
                cursorShape: Qt.PointingHandCursor
                onClicked: player.seekTo(line.modelData.t)
            }
        }
    }
}
