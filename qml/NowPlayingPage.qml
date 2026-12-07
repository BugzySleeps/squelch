import QtQuick

// Now Playing in the current generation's layout:
//   art "none"    (Original, Mini): title / artist / album centred
//   art "small"   (Nano 1st gen):   small cover left, text right
//   art "reflect" (6th gen):        cover with reflection left, text right
//   portrait      (Nano 4th gen):   cover on top, text under it
// Wheel = volume. Centre button = scrubber (wheel seeks 5 s a tick). Both fall back after a moment.
Item {
    id: page
    property real u: 1
    property var t
    property bool portrait: false
    property string mode: "normal"          // normal | volume | scrub
    property real scrubPos: 0
    readonly property bool invertKeys: mode !== "scrub"   // Up = louder; in the scrubber Down = forward, like the wheel
    readonly property bool showArt: t.art !== "none"

    // centre button cycles: normal → scrubber → lyrics → normal (like the later iPods)
    property bool showLyrics: false
    readonly property string title: showLyrics ? "Lyrics" : "Now Playing"

    function tick(d) {
        if (!player.hasTrack) return
        if (showLyrics && !lyrics.synced && mode !== "scrub") {   // plain lyrics: the wheel scrolls them
            lyricView.scroll(d)
            return
        }
        if (mode === "scrub") {
            const len = player.length > 0 ? player.length : 1e9
            scrubPos = Math.max(0, Math.min(len - 1, scrubPos + d * 5))
            seekLater.restart()
        } else {
            mode = "volume"
            player.changeVolume(d * 0.04)
        }
        idle.restart()
    }
    function select() {
        if (!player.hasTrack) return
        if (mode === "scrub") { mode = "normal"; showLyrics = true; return }
        if (showLyrics) { showLyrics = false; return }
        scrubPos = player.position
        mode = "scrub"
        idle.restart()
    }

    function fmt(t) {
        t = Math.max(0, Math.floor(t))
        const m = Math.floor(t / 60), s = t % 60
        if (m >= 60) return Math.floor(m / 60) + ":" + String(m % 60).padStart(2, "0") + ":" + String(s).padStart(2, "0")
        return m + ":" + String(s).padStart(2, "0")
    }

    Timer { id: idle; interval: 3000; onTriggered: page.mode = "normal" }
    Timer { id: seekLater; interval: 250; onTriggered: player.seekTo(page.scrubPos) }

    Rectangle { anchors.fill: parent; color: page.t.bg }

    // ---------- nothing playing ----------
    Column {
        visible: !player.hasTrack
        anchors.centerIn: parent
        width: parent.width - 30 * page.u
        spacing: 8 * page.u
        Text {
            width: parent.width; horizontalAlignment: Text.AlignHCenter
            text: "Nothing Playing"
            font.family: page.t.font; font.bold: page.t.bold; font.pixelSize: 15 * page.u * page.t.size
            color: page.t.ink
        }
        Text {
            width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
            text: "Play something in any music app (Spotify, a browser tab, anything) and it shows up here."
            font.family: page.t.mono ? page.t.font : "Source Sans 3"
            font.pixelSize: (page.t.mono ? 11 : 13) * page.u
            color: page.t.faint
        }
    }

    // ---------- playing ----------
    Item {
        id: body
        anchors.fill: parent
        visible: player.hasTrack

        readonly property real artSize: page.portrait
            ? Math.min(parent.width - 50 * page.u, parent.height * 0.48)
            : page.t.art === "small" ? Math.min(84 * page.u, parent.height - 80 * page.u)
            : Math.min(112 * page.u, parent.height - 90 * page.u)

        LyricsView {
            id: lyricView
            visible: page.showLyrics
            x: 6 * page.u
            y: 4 * page.u
            width: parent.width - 12 * page.u
            height: bottom.y - y - 4 * page.u
            u: page.u
            font: page.t.font
            size: page.t.mono ? 12 : 13
            textColor: page.t.lyricsText
            dimColor: page.t.lyricsDim
        }

        Item {
            id: cover
            visible: page.showArt && !page.showLyrics
            x: page.portrait ? (parent.width - width) / 2 : 12 * page.u
            y: page.portrait ? 12 * page.u : page.t.art === "small" ? 18 * page.u : 14 * page.u
            width: page.showArt ? parent.artSize : 0
            height: width

            // 5th-gen covers sat in a thin frame
            Rectangle {
                visible: page.t.art === "small"
                anchors.fill: parent
                anchors.margins: -1
                color: page.t.artFrame
            }
            Image {
                id: art
                anchors.fill: parent
                source: page.showArt ? player.artUrl : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                smooth: true
                mipmap: true
                visible: status === Image.Ready
            }
            NoArt { anchors.fill: parent; u: page.u; t: page.t; visible: art.status !== Image.Ready }

            // reflection: flipped copy fading into the white
            Item {
                visible: page.t.reflection && !page.portrait
                y: parent.height + 1 * page.u
                width: parent.width
                height: parent.height * 0.32
                clip: true
                Image {
                    width: cover.width; height: cover.height
                    source: art.source
                    fillMode: Image.PreserveAspectCrop
                    visible: art.visible
                    opacity: 0.35
                    transform: Scale { yScale: -1; origin.y: cover.height / 2 }
                }
                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        // fade the reflection into the screen's own background (white, or black in dark)
                        GradientStop { position: 0; color: Qt.rgba(Qt.color(page.t.reflectFade).r, Qt.color(page.t.reflectFade).g, Qt.color(page.t.reflectFade).b, 0.35) }
                        GradientStop { position: 0.85; color: page.t.reflectFade }
                    }
                }
            }
        }

        Column {
            id: info
            visible: !page.showLyrics
            // beside the cover / under it (portrait) / centred (no cover)
            readonly property bool beside: page.showArt && !page.portrait
            x: beside ? cover.x + cover.width + 12 * page.u : 12 * page.u
            width: parent.width - x - (beside ? 10 : 12) * page.u
            y: beside ? cover.y + (cover.height - height) / 2
               : page.portrait && page.showArt ? cover.y + cover.height + 10 * page.u
               : Math.max(6 * page.u, (bottom.y - height) / 2)
            spacing: (page.t.mono ? 5 : 3) * page.u
            readonly property int align: beside ? Text.AlignLeft : Text.AlignHCenter

            Text {
                width: parent.width; elide: Text.ElideRight; maximumLineCount: 2; wrapMode: Text.WordWrap
                horizontalAlignment: info.align
                text: player.title
                font.family: page.t.font; font.bold: page.t.bold
                font.pixelSize: 14.5 * page.u * page.t.size
                color: page.t.ink
            }
            Text {
                width: parent.width; elide: Text.ElideRight
                horizontalAlignment: info.align
                text: player.artist
                font.family: page.t.font; font.bold: page.t.bold
                font.pixelSize: (page.t.mono ? 13 : 12.5) * page.u * page.t.size
                color: page.t.sub
            }
            Text {
                width: parent.width; elide: Text.ElideRight
                horizontalAlignment: info.align
                text: player.album
                font.family: page.t.font
                font.pixelSize: (page.t.mono ? 13 : 12.5) * page.u * page.t.size
                color: page.t.mono ? page.t.ink : page.t.faint
            }
            Text {
                visible: !page.portrait && page.height > 150 * page.u   // no room on the small screens
                topPadding: 4 * page.u
                width: parent.width; elide: Text.ElideRight
                horizontalAlignment: info.align
                text: "via " + player.currentLabel
                font.family: page.t.font
                font.pixelSize: 10.5 * page.u * page.t.size
                color: page.t.via
            }
        }

        // ---------- bottom: progress / volume / scrubber ----------
        Item {
            id: bottom
            x: 12 * page.u
            width: parent.width - 24 * page.u
            height: 36 * page.u
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 10 * page.u

            readonly property real shownPos: page.mode === "scrub" ? page.scrubPos : player.position
            readonly property real frac: player.length > 0 ? Math.min(1, shownPos / player.length) : 0

            component Fill: Rectangle {
                gradient: Gradient {
                    GradientStop { position: 0; color: page.t.fill[0] }
                    GradientStop { position: 0.5; color: page.t.fill[1] }
                    GradientStop { position: 0.51; color: page.t.fill[2] }
                    GradientStop { position: 1; color: page.t.fill[3] }
                }
            }
            component Track: Rectangle {
                height: (page.t.ui === "1g" ? 7 : 9) * page.u
                border.width: Math.max(1, 0.8 * page.u)
                border.color: page.t.trackBorder
                gradient: Gradient {
                    GradientStop { position: 0; color: page.t.track[0] }
                    GradientStop { position: 1; color: page.t.track[1] }
                }
            }
            component Time: Text {
                font.family: page.t.font
                font.bold: page.t.bold
                font.pixelSize: 11 * page.u * page.t.size
                color: page.t.time
            }

            // progress (normal + scrub)
            Item {
                anchors.fill: parent
                visible: page.mode !== "volume"
                Track {
                    width: parent.width
                    Fill {
                        visible: page.mode === "normal"
                        x: parent.border.width * 1.5; y: parent.border.width * 1.5
                        height: parent.height - 3 * parent.border.width
                        width: (parent.width - 3 * parent.border.width) * bottom.frac
                    }
                    // scrubber diamond
                    Rectangle {
                        visible: page.mode === "scrub"
                        width: 9 * page.u; height: width
                        rotation: 45
                        x: (parent.width - width) * bottom.frac
                        anchors.verticalCenter: parent.verticalCenter
                        color: page.t.knob
                        border.color: page.t.scrubBorder
                        border.width: Math.max(1, 0.8 * page.u)
                    }
                }
                Time { anchors.left: parent.left; anchors.bottom: parent.bottom; text: page.fmt(bottom.shownPos) }
                Time {
                    anchors.right: parent.right; anchors.bottom: parent.bottom
                    visible: player.length > 0
                    text: "-" + page.fmt(player.length - bottom.shownPos)
                }
            }

            // volume
            Item {
                anchors.fill: parent
                visible: page.mode === "volume"
                Glyph {
                    id: quiet
                    kind: "speaker"; size: 12 * page.u; color: page.t.glyph
                    anchors.verticalCenter: vol.verticalCenter
                }
                Track {
                    id: vol
                    x: quiet.width + 8 * page.u
                    width: parent.width - x * 2 - 6 * page.u
                    Fill {
                        x: parent.border.width * 1.5; y: parent.border.width * 1.5
                        height: parent.height - 3 * parent.border.width
                        width: (parent.width - 3 * parent.border.width) * player.volume
                    }
                }
                Glyph {
                    kind: "speakerLoud"; size: 16 * page.u; color: page.t.glyph
                    anchors.right: parent.right
                    anchors.verticalCenter: vol.verticalCenter
                }
            }
        }
    }
}
