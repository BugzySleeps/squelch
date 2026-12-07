import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtMultimedia
import "Library.js" as Library

// The Zune 30's software (firmware 2/3 look), from a real 240 x 320 screenshot and 2006 reviews;
// u = width / 240. Driven by the pad: up/down move, centre selects, left/right twist between
// categories (or skip on Now Playing), Back goes back.
//   menus       big lowercase words down the left, the selected one white, the rest grey; the list
//               slides to keep the selection in view; battery + play state in the bottom-right
//   background  your picture behind it all, dimmed (here: the playing cover)
//   lists       the categories across the top (current white), items under them - selected white,
//               the rest grey; album rows with tiny covers; a big first letter while you scroll fast
//   now playing album art over ~70% of the screen, the song under it, a thin line with a round
//               glowing marker for the position; volume (up/down) shows the same glow top-left;
//               centre = a menu (shuffle, repeat, lyrics, players)
Item {
    id: zt
    property var prefs
    property var models: []
    property var currentModel
    property var finish
    readonly property bool v1: !!finish && finish.ui === "v1"     // Halo 3 Edition: the 1.0 software look
    // Halo 3 Edition factory content (backgrounds, soundtracks, videos, pictures) - if it's been copied in
    readonly property bool halo: !!finish && finish.art === "halo" && factory.present
    // a video is on: Main turns the whole player on its side
    readonly property bool landscape: !!(stack.currentItem && stack.currentItem.isVideo)

    // ---------- the Zune's own playback (factory soundtracks), alongside the MPRIS players ----------
    property var localQueue: []          // [{ title, url, album, artist, art }]
    property int localIndex: -1
    readonly property bool localLoaded: localIndex >= 0 && localIndex < localQueue.length
    // which one you used last: "local" (our soundtrack player) or "player" (Spotify / any app). Now Playing
    // shows it, and the play key resumes it - only one of them ever plays at a time.
    property string source: "player"
    property real localStartedAt: 0       // when our soundtrack last started
    property real playerStartedAt: 0      // when the app last went from not playing to playing
    property bool playerWasPlaying: false
    // safety net: if both are ever playing at once (an app can appear as a new player instead of just
    // changing state), whichever started last wins and the other is paused
    Timer {
        interval: 1000; running: zt.localPlaying; repeat: true
        onTriggered: {
            if (!(zt.localPlaying && player.playing)) return
            // the app is only "older" if we saw it start before our soundtrack; otherwise it's the newcomer
            const appOlder = zt.playerStartedAt > 0 && zt.playerStartedAt < zt.localStartedAt
            if (appOlder) player.playPause()
            else { local.pause(); zt.source = "player"; zt.playerStartedAt = Date.now() }
        }
    }
    readonly property bool localActive: localLoaded && source === "local"
    readonly property bool localPlaying: localLoaded && local.playbackState === MediaPlayer.PlayingState
    readonly property var localTrack: localActive ? localQueue[localIndex] : ({ title: "", artist: "", album: "", art: "", url: "" })
    MediaPlayer {
        id: local
        audioOutput: AudioOutput { id: localOut; volume: 0.7 }
        onMediaStatusChanged: if (mediaStatus === MediaPlayer.EndOfMedia) zt.localStep(1, true)
    }
    function playLocal(queue, i) {
        if (player.playing) player.playPause()          // pause whatever app was playing
        playerStartedAt = 0
        localQueue = queue; localIndex = i
        source = "local"
        localStartedAt = Date.now()
        local.source = queue[i].url
        local.play()
        push(nowPlaying)
    }
    function localStep(d, auto) {
        if (!localLoaded) return
        let i = localIndex + d
        if (d < 0 && local.position > 3000) i = localIndex          // like a real player: back = restart first
        if (i < 0) i = 0
        if (i >= localQueue.length) { local.stop(); localIndex = -1; return }
        localIndex = i
        local.source = localQueue[i].url
        local.play()
    }
    function stopLocal() { local.stop(); localIndex = -1 }
    // what Now Playing shows: our own track if one is loaded, else the MPRIS player
    readonly property bool npHas: localActive || player.hasTrack
    readonly property bool npPlaying: localActive ? local.playbackState === MediaPlayer.PlayingState : player.playing
    readonly property string npTitle: localActive ? localTrack.title : player.title
    readonly property string npArtist: localActive ? localTrack.artist : player.artist
    readonly property string npAlbum: localActive ? localTrack.album : player.album
    readonly property string npArt: localActive ? localTrack.art : player.artUrl
    readonly property real npPos: localActive ? local.position / 1000 : player.position
    readonly property real npLen: localActive ? local.duration / 1000 : player.length
    readonly property real npVol: localActive ? localOut.volume : player.volume
    function npVolume(dv) { if (localActive) localOut.volume = Math.max(0, Math.min(1, localOut.volume + dv)); else player.changeVolume(dv) }
    function npSkip(d) { if (localActive) localStep(d, false); else (d > 0 ? player.next() : player.previous()) }
    function playPause() {
        if (cur() && cur().isVideo) { cur().toggle(); return }
        // anything playing: pause all of it (never leave a second song going)
        if (localPlaying || player.playing) {
            if (localPlaying) local.pause()
            if (player.playing) player.playPause()
            return
        }
        // nothing playing: resume the one you used last
        if (source === "local" && localLoaded) { localStartedAt = Date.now(); local.play() }
        else player.playPause()
    }
    // an app starting to play takes over from our own playback, and becomes the one we follow
    Connections {
        target: player
        function onChanged() {
            if (player.playing && !zt.playerWasPlaying) {         // the app just started (or resumed)
                zt.playerStartedAt = Date.now()
                if (zt.localPlaying && zt.playerStartedAt > zt.localStartedAt) local.pause()
                zt.source = "player"
            }
            zt.playerWasPlaying = player.playing
        }
    }
    signal modelPicked(string id)
    signal colorPicked(string name)

    readonly property real u: width / 240
    readonly property string face: "Noto Sans"
    readonly property color grey: "#8d8d8d"
    readonly property bool invertKeys: false
    clip: true

    // ---------- what Main / the pad calls ----------
    function cur() { return stack.currentItem }
    function tick(d) { if (cur() && cur().tick) cur().tick(d) }
    function side(d) { if (cur() && cur().side) cur().side(d) }
    function select() { if (cur() && cur().select) cur().select() }
    function back() {
        if (cur() && cur().back && cur().back()) return       // a page can eat Back (closing its menu)
        if (stack.depth > 1) stack.pop()
    }
    function home() { stack.pop(null) }
    function push(comp, props) { stack.push(comp, props || {}) }
    function showVolume() {}
    function openPage(name) {
        if (name === "nowplaying") push(nowPlaying)
        else if (name === "settings") push(menuPage, { title: "settings", entries: settingsEntries })
        else if (name === "players") push(listPage, { kind: "players", title: "players" })
        else if (name === "music") push(menuPage, { title: "music", entries: musicEntries })
        else if (name === "songs") push(catPage, { cat: 2 })
        else if (name === "playlists") push(catPage, { cat: 3 })
    }

    property int libRev: 0
    Connections {
        target: spotify
        function onLibraryChanged() { zt.libRev++ }
        function onTracksReady(key) { zt.libRev++ }
        function onChanged() { zt.libRev++ }
        function onNotice(text) { zt.push(messagePage, { title: "spotify", body: text }) }
    }
    Connections { target: player; function onPlayersListChanged() { zt.libRev++ } }
    readonly property var nav: ({
        open: (kind, arg, title) => zt.push(listPage, { kind: kind, arg: arg, title: (title || "").toLowerCase() }),
        message: (t, h, b) => zt.push(messagePage, { title: (h || t || "").toLowerCase(), body: b }),
        nowPlaying: () => zt.push(nowPlaying),
        spotifySettings: () => zt.push(listPage, { kind: "spotify", title: "spotify" }),
    })
    function fmt(t) {
        t = Math.max(0, Math.floor(t || 0))
        const m = Math.floor(t / 60), s = t % 60
        return m + ":" + (s < 10 ? "0" : "") + s
    }

    // ---------- menus ----------
    readonly property var mainEntries: halo ? haloEntries : plainEntries
    readonly property var haloEntries: [
        { label: "music", act: () => zt.push(menuPage, { title: "music", entries: zt.musicEntries }) },
        { label: "videos", act: () => zt.push(listPage, { kind: "videos", title: "videos" }) },
        { label: "pictures", act: () => zt.push(listPage, { kind: "pictureFolders", title: "pictures" }) },
        { label: "now playing", act: () => zt.push(nowPlaying) },
        { label: "players", act: () => zt.push(listPage, { kind: "players", title: "players" }) },
        { label: "spotify", act: () => zt.push(listPage, { kind: "spotify", title: "spotify" }) },
        { label: "settings", act: () => zt.push(menuPage, { title: "settings", entries: zt.settingsEntries }) },
    ]
    readonly property var plainEntries: [
        { label: "music", act: () => zt.push(menuPage, { title: "music", entries: zt.musicEntries }) },
        { label: "playlists", act: () => zt.push(catPage, { cat: 3 }) },
        { label: "now playing", act: () => zt.push(nowPlaying) },
        { label: "shuffle all", act: () => zt.shuffleAll() },
        { label: "players", act: () => zt.push(listPage, { kind: "players", title: "players" }) },
        { label: "spotify", act: () => zt.push(listPage, { kind: "spotify", title: "spotify" }) },
        { label: "settings", act: () => zt.push(menuPage, { title: "settings", entries: zt.settingsEntries }) },
    ]
    readonly property var musicEntries: halo ? [
        // Halo 3 Edition order (user's pick): playlists, artists, songs, albums, halo soundtracks
        { label: "playlists", act: () => zt.push(catPage, { cat: 3 }) },
        { label: "artists", act: () => zt.push(catPage, { cat: 0 }) },
        { label: "songs", act: () => zt.push(catPage, { cat: 2 }) },
        { label: "albums", act: () => zt.push(catPage, { cat: 1 }) },
        { label: "halo soundtracks", act: () => zt.push(listPage, { kind: "factoryAlbums", title: "halo soundtracks" }) },
    ] : [
        { label: "artists", act: () => zt.push(catPage, { cat: 0 }) },
        { label: "albums", act: () => zt.push(catPage, { cat: 1 }) },
        { label: "songs", act: () => zt.push(catPage, { cat: 2 }) },
        { label: "playlists", act: () => zt.push(catPage, { cat: 3 }) },
    ]
    readonly property var settingsEntries: [
        { label: "model", act: () => zt.push(listPage, { kind: "models", title: "model" }) },
        { label: "color", act: () => zt.push(listPage, { kind: "colors", title: "color" }) },
        { label: "shuffle", value: () => player.shuffle ? "on" : "off", act: () => player.toggleShuffle() },
        { label: "repeat", value: () => ({ "None": "off", "Playlist": "all", "Track": "one" })[player.loop] || "off", act: () => player.cycleLoop() },
        { label: "clicker", value: () => zt.prefs.clicker ? "on" : "off", act: () => zt.prefs.clicker = !zt.prefs.clicker },
        { label: "cover cache", value: () => imageCache.size,
          act: () => { imageCache.clear(); zt.push(messagePage, { title: "cover cache", body: "Saved covers were deleted. They download again as you browse." }) } },
    ]
    function shuffleAll() {
        const songs = spotify.signedIn ? spotify.songs() : []
        if (songs.length === 0) { push(messagePage, { title: "music", body: "Sign in to Spotify to play your music." }); return }
        if (!player.shuffle) player.toggleShuffle()
        spotify.playLiked(songs[Math.floor(Math.random() * songs.length)].uri)
        push(nowPlaying)
    }
    readonly property var cats: [
        { word: "artists", kind: "artists" },
        { word: "albums", kind: "albums", thumbs: true },
        { word: "songs", kind: "songs" },
        { word: "playlists", kind: "playlists", thumbs: true },
    ]
    function itemsFor(kind, arg) {
        libRev
        if (kind === "players") {
            const list = player.players
            if (list.length === 0) return [{ label: "no music apps open" }]
            return list.map(p => ({ label: p.label, sub: p.title || "", check: () => player.current === p.id,
                                    action: () => { player.choose(p.id); zt.push(nowPlaying) } }))
        }
        if (kind === "models") return models.map(m => ({ label: m.name, check: () => currentModel.id === m.id, action: () => modelPicked(m.id) }))
        if (kind === "colors") return currentModel.colors.map(c => ({ label: c.name, check: () => prefs.color === c.name, action: () => colorPicked(c.name) }))
        if (kind === "spotify") return Library.settings(spotify, nav)
        if (kind === "factoryAlbums")
            return factory.albums().map(a => ({ label: a.name, sub: a.artist, art: a.art,
                                                action: () => zt.push(listPage, { kind: "factoryTracks", arg: a, title: a.name.toLowerCase() }) }))
        if (kind === "factoryTracks") {
            const a = arg
            const queue = a.tracks.map(t => ({ title: t.title, url: t.url, album: a.name, artist: a.artist, art: a.art }))
            return queue.map((t, i) => ({ label: t.title, check: () => zt.localActive && zt.localTrack.url === t.url,
                                          action: () => zt.playLocal(queue, i) }))
        }
        if (kind === "videos")
            return factory.videos().map(v => ({ label: v.title, action: () => zt.push(videoPage, { url: v.url, title: v.title }) }))
        if (kind === "pictureFolders")
            return factory.pictureFolders().map(f => ({ label: f.name, sub: f.pictures.length + " pictures", art: f.cover,
                                                        action: () => zt.push(gridPage, { folder: f }) }))
        return Library.items(spotify, kind, arg, nav)
    }

    // ---------- the background picture (dimmed), behind every page ----------
    Rectangle { anchors.fill: parent; color: "black" }
    // 1.0 look: a blue-toned picture behind everything (the Halo edition shipped with Halo art;
    // here it's the playing cover, tinted)
    Item {
        anchors.fill: parent
        visible: zt.v1 && !(zt.cur() && zt.cur().isNowPlaying)
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0; color: "#0b1a33" }
                GradientStop { position: 0.6; color: "#173563" }
                GradientStop { position: 1; color: "#0a1528" }
            }
        }
        Image {     // the Halo 3 Edition's factory background (userimg.bmp)
            anchors.fill: parent
            visible: zt.halo
            source: zt.halo ? factory.background : ""
            fillMode: Image.PreserveAspectCrop
            z: 2
        }
        Image {
            id: v1Art
            anchors.fill: parent
            source: zt.npArt
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize: Qt.size(320, 320)
            visible: false
        }
        MultiEffect {
            anchors.fill: parent
            source: v1Art
            visible: v1Art.status === Image.Ready
            colorization: 1.0
            colorizationColor: "#3b6fc4"
            brightness: -0.15
            opacity: 0.75
        }
    }
    Image {
        visible: !zt.v1
        anchors.fill: parent
        source: zt.npArt
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        sourceSize: Qt.size(320, 320)
        opacity: (zt.cur() && zt.cur().isNowPlaying) ? 0 : 0.22
        Behavior on opacity { NumberAnimation { duration: 300 } }
    }

    StackView {
        id: stack
        anchors.fill: parent
        initialItem: menuPage
        // the twist: pages slide in from the right, back slides them out to the right
        pushEnter: Transition {
            NumberAnimation { property: "x"; from: stack.width; to: 0; duration: 260; easing.type: Easing.OutCubic }
        }
        pushExit: Transition {
            NumberAnimation { property: "x"; from: 0; to: -stack.width * 0.4; duration: 260; easing.type: Easing.OutCubic }
            NumberAnimation { property: "opacity"; from: 1; to: 0; duration: 220 }
        }
        popEnter: Transition {
            NumberAnimation { property: "x"; from: -stack.width * 0.4; to: 0; duration: 240; easing.type: Easing.OutCubic }
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 220 }
        }
        popExit: Transition {
            NumberAnimation { property: "x"; from: 0; to: stack.width; duration: 240; easing.type: Easing.InCubic }
        }
    }

    // battery + play state, bottom-right (as in the real screenshot)
    Column {
        z: 5
        anchors.right: parent.right; anchors.rightMargin: 5 * zt.u
        anchors.bottom: parent.bottom; anchors.bottomMargin: 6 * zt.u
        spacing: 3 * zt.u
        visible: !(zt.cur() && zt.cur().isNowPlaying)
        Item {   // battery, standing up
            width: 7 * zt.u; height: 13 * zt.u
            Rectangle { x: 2 * zt.u; width: 3 * zt.u; height: 1.5 * zt.u; color: "white" }
            Rectangle {
                y: 1.5 * zt.u; width: parent.width; height: parent.height - y
                color: "transparent"; border.width: Math.max(1, 1 * zt.u); border.color: "white"
                Rectangle {
                    anchors.bottom: parent.bottom; anchors.bottomMargin: 1.5 * zt.u
                    x: 1.5 * zt.u; width: parent.width - 3 * zt.u
                    height: (parent.height - 3 * zt.u) * (battery.present ? battery.level / 100 : 1)
                    color: "white"
                }
            }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: zt.npHas
            text: zt.npPlaying ? "▶" : "‖"
            color: "white"; font.family: "DejaVu Sans"; font.pixelSize: 8 * zt.u
        }
    }

    // big first letter while you scroll fast
    Rectangle {
        id: letterBox
        z: 6
        anchors.centerIn: parent
        width: 110 * zt.u; height: width
        color: Qt.rgba(0, 0, 0, 0.75)
        border.width: Math.max(1, 1.5 * zt.u); border.color: "#666"
        opacity: 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 150 } }
        property string letter: ""
        function show(ch) { letter = ch; opacity = 1; letterHide.restart() }
        Timer { id: letterHide; interval: 600; onTriggered: letterBox.opacity = 0 }
        Text { anchors.centerIn: parent; text: letterBox.letter; color: "white"; font.family: zt.face; font.pixelSize: 80 * zt.u }
    }

    // ---------- a menu of big words ----------
    Component {
        id: menuPage
        Item {
            id: mp
            property string title: ""
            property var entries: zt.mainEntries
            property int index: 0
            function tick(d) { index = Math.max(0, Math.min(entries.length - 1, index + d)); words.positionViewAtIndex(index, ListView.Contain) }
            function select() { const e = entries[index]; if (e && e.act) { e.act(); zt.libRev++ } }
            function side(d) { if (d > 0) select() }
            Text {    // where you are, small grey caps, above the words (not on the start menu)
                visible: mp.title !== ""
                x: 9 * zt.u; y: 6 * zt.u
                text: mp.title.toUpperCase()
                color: zt.grey; font.family: zt.face; font.pixelSize: 10 * zt.u; font.letterSpacing: 1 * zt.u
            }
            // 1.0 look: a small list from a third of the way down, the selected row on a white bar
            // that fades out to the right
            ListView {
                id: v1words
                visible: zt.v1
                y: 76 * zt.u
                width: parent.width; height: parent.height - y - 30 * zt.u
                interactive: false
                currentIndex: mp.index
                model: mp.entries
                delegate: Item {
                    id: v
                    required property var modelData
                    required property int index
                    readonly property bool sel: index === mp.index
                    width: v1words.width; height: 19 * zt.u
                    Rectangle {
                        visible: v.sel
                        anchors.fill: parent
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0.95) }
                            GradientStop { position: 0.55; color: Qt.rgba(1, 1, 1, 0.75) }
                            GradientStop { position: 1; color: Qt.rgba(1, 1, 1, 0) }
                        }
                    }
                    Text {
                        id: vt
                        x: 22 * zt.u; anchors.verticalCenter: parent.verticalCenter
                        text: v.modelData.label
                        color: v.sel ? "#10151d" : "white"
                        style: v.sel ? Text.Normal : Text.Raised; styleColor: Qt.rgba(0, 0, 0, 0.6)
                        font.family: zt.face; font.pixelSize: 15 * zt.u
                    }
                    Text {
                        visible: !!v.modelData.value
                        anchors.left: vt.right; anchors.leftMargin: 6 * zt.u; anchors.baseline: vt.baseline
                        text: v.modelData.value ? v.modelData.value() : ""
                        color: v.sel ? "#33404f" : "#c9d4e6"
                        font.family: zt.face; font.pixelSize: 10 * zt.u
                    }
                    MouseArea { anchors.fill: parent; onClicked: { mp.index = v.index; mp.select() } }
                }
            }
            ListView {
                id: words
                visible: !zt.v1
                x: 8 * zt.u; y: (mp.title !== "" ? 26 : 32) * zt.u
                width: parent.width - 8 * zt.u; height: parent.height - y
                interactive: false
                highlightMoveDuration: 180
                currentIndex: mp.index
                model: mp.entries
                delegate: Item {
                    id: w
                    required property var modelData
                    required property int index
                    width: words.width; height: 43 * zt.u
                    Text {
                        id: wt
                        text: w.modelData.label
                        color: w.index === mp.index ? "white" : zt.grey
                        font.family: zt.face; font.pixelSize: 41 * zt.u
                        font.weight: Font.Light
                        font.letterSpacing: -0.8 * zt.u
                    }
                    Text {   // a setting's value, small, after the word
                        visible: !!w.modelData.value
                        anchors.left: wt.right; anchors.leftMargin: 6 * zt.u
                        anchors.baseline: wt.baseline
                        text: w.modelData.value ? w.modelData.value() : ""
                        color: w.index === mp.index ? "white" : zt.grey
                        font.family: zt.face; font.pixelSize: 12 * zt.u
                    }
                    MouseArea { anchors.fill: parent; onClicked: { mp.index = w.index; mp.select() } }
                }
            }
        }
    }

    // ---------- a list (shared by the category pivot and plain lists) ----------
    component ZList: ListView {
        id: zl
        property bool thumbs: false
        property int index: 0
        interactive: false
        clip: true
        currentIndex: index
        highlightMoveDuration: 120
        preferredHighlightBegin: height * 0.3; preferredHighlightEnd: height * 0.7
        highlightRangeMode: ListView.ApplyRange
        property real lastTick: 0
        function letterOf(m) { const c = ((m && m.label) || "").trim().charAt(0).toUpperCase(); return /[A-Z]/.test(c) ? c : "#" }
        function tick(d) {
            index = Math.max(0, Math.min(count - 1, index + d))
            const now = Date.now()
            if (now - lastTick < 140 && count > 15) letterBox.show(letterOf(model[index]))
            lastTick = now
        }
        function select() { const m = model[index]; if (m && m.action) { m.action(); zt.libRev++ } }
        delegate: Item {
            id: row
            required property var modelData
            required property int index
            readonly property bool sel: index === zl.index
            width: zl.width
            height: (zl.thumbs ? 34 : row.modelData.sub ? 34 : 26) * zt.u
            Rectangle {
                id: thumb
                visible: zl.thumbs
                x: 9 * zt.u; anchors.verticalCenter: parent.verticalCenter
                width: 28 * zt.u; height: width
                color: "#222"
                Image { anchors.fill: parent; source: row.modelData.art || ""; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize: Qt.size(64, 64) }
            }
            Column {
                x: (zl.thumbs ? 44 : 9) * zt.u
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - x - 8 * zt.u
                Text {
                    width: parent.width; elide: Text.ElideRight
                    text: (row.modelData.label || "").toLowerCase()
                    color: row.sel ? "white" : (row.modelData.check && row.modelData.check() ? "#e8e8e8" : zt.grey)
                    font.family: zt.face; font.pixelSize: (row.sel ? 19 : 17) * zt.u
                    font.bold: !!(row.modelData.check && row.modelData.check())
                }
                Text {
                    visible: !!row.modelData.sub || !!row.modelData.value
                    width: parent.width; elide: Text.ElideRight
                    text: (row.modelData.sub || (row.modelData.value ? row.modelData.value() : "") || "").toLowerCase()
                    color: row.sel ? "#cfcfcf" : "#6a6a6a"
                    font.family: zt.face; font.pixelSize: 10 * zt.u
                }
            }
            MouseArea { anchors.fill: parent; onClicked: { zl.index = row.index; zl.select() } }
        }
    }

    // ---------- music categories: artists albums songs playlists, twisted with left/right ----------
    Component {
        id: catPage
        Item {
            id: cp
            property int cat: 0
            function tick(d) { list.tick(d) }
            function select() { list.select() }
            function side(d) { cat = (cat + d + zt.cats.length) % zt.cats.length; list.index = 0 }
            Row {
                x: 9 * zt.u - (children.length > cp.cat ? children[cp.cat].x : 0)
                y: 4 * zt.u
                spacing: 12 * zt.u
                Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                Repeater {
                    model: zt.cats
                    Text {
                        required property var modelData
                        required property int index
                        text: modelData.word
                        color: index === cp.cat ? "white" : "#4f4f4f"
                        font.family: zt.face; font.pixelSize: 26 * zt.u
                        font.letterSpacing: -0.5 * zt.u
                        MouseArea { anchors.fill: parent; onClicked: { cp.cat = parent.index; list.index = 0 } }
                    }
                }
            }
            ZList {
                id: list
                y: 42 * zt.u
                width: parent.width; height: parent.height - y - 4 * zt.u
                thumbs: !!zt.cats[cp.cat].thumbs
                model: zt.itemsFor(zt.cats[cp.cat].kind, null)
            }
        }
    }

    // ---------- a plain list (a playlist, an album, players, model ...) ----------
    Component {
        id: listPage
        Item {
            id: lp
            property string kind
            property var arg: null
            property string title
            function tick(d) { list.tick(d) }
            function select() { list.select() }
            function side(d) { if (d > 0) list.select() }
            Text {
                x: 9 * zt.u; y: 2 * zt.u
                width: parent.width - 18 * zt.u; elide: Text.ElideRight
                text: lp.title
                color: "white"; font.family: zt.face; font.pixelSize: 26 * zt.u; font.letterSpacing: -0.5 * zt.u
            }
            ZList {
                id: list
                y: 42 * zt.u
                width: parent.width; height: parent.height - y - 4 * zt.u
                thumbs: lp.kind === "albums" || lp.kind === "playlists" || lp.kind === "factoryAlbums" || lp.kind === "pictureFolders"
                model: zt.itemsFor(lp.kind, lp.arg)
            }
        }
    }

    Component {
        id: messagePage
        Item {
            property string title
            property string body
            Text { x: 9 * zt.u; y: 2 * zt.u; text: parent.title; color: "white"; font.family: zt.face; font.pixelSize: 26 * zt.u }
            Text {
                x: 9 * zt.u; y: 46 * zt.u; width: parent.width - 18 * zt.u
                wrapMode: Text.WordWrap
                text: parent.body; color: "#d0d0d0"; font.family: zt.face; font.pixelSize: 13 * zt.u
            }
        }
    }


    // ---------- pictures: a grid of thumbnails, then one at a time ----------
    Component {
        id: gridPage
        Item {
            id: gp
            property var folder
            property int index: 0
            readonly property var pics: folder ? folder.pictures : []
            readonly property int cols: 4
            function tick(d) { index = Math.max(0, Math.min(pics.length - 1, index + d * cols)); grid.positionViewAtIndex(index, GridView.Contain) }
            function side(d) { index = Math.max(0, Math.min(pics.length - 1, index + d)); grid.positionViewAtIndex(index, GridView.Contain) }
            function select() { zt.push(photoPage, { pics: pics, index: index }) }
            Rectangle { anchors.fill: parent; color: "black" }
            Text {
                x: 9 * zt.u; y: 4 * zt.u; width: parent.width - 18 * zt.u; elide: Text.ElideRight
                text: gp.folder ? gp.folder.name.toLowerCase() : ""
                color: "white"; font.family: zt.face; font.pixelSize: 20 * zt.u
            }
            GridView {
                id: grid
                x: 4 * zt.u; y: 34 * zt.u
                width: parent.width - 8 * zt.u; height: parent.height - y - 4 * zt.u
                cellWidth: width / gp.cols; cellHeight: cellWidth
                interactive: false; clip: true
                model: gp.pics
                delegate: Item {
                    required property string modelData
                    required property int index
                    width: grid.cellWidth; height: grid.cellHeight
                    Image {
                        anchors.fill: parent; anchors.margins: 2 * zt.u
                        source: parent.modelData; fillMode: Image.PreserveAspectCrop
                        asynchronous: true; sourceSize: Qt.size(120, 120)
                    }
                    Rectangle {
                        anchors.fill: parent; anchors.margins: 1 * zt.u
                        visible: parent.index === gp.index
                        color: "transparent"; border.width: 2 * zt.u; border.color: "white"
                    }
                    MouseArea { anchors.fill: parent; onClicked: { gp.index = parent.index; gp.select() } }
                }
            }
        }
    }
    Component {
        id: photoPage
        Item {
            id: ph
            property var pics: []
            property int index: 0
            property bool slideshow: false
            function side(d) { index = (index + d + pics.length) % pics.length }
            function tick(d) { side(d) }
            function select() { slideshow = !slideshow }
            Rectangle { anchors.fill: parent; color: "black" }
            Image {
                id: photo
                anchors.fill: parent
                source: ph.pics.length ? ph.pics[ph.index] : ""
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                opacity: status === Image.Ready ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 400 } }   // slideshows only faded
            }
            Timer { interval: 5000; running: ph.slideshow; repeat: true; onTriggered: ph.side(1) }
            Text {
                anchors.bottom: parent.bottom; anchors.bottomMargin: 4 * zt.u; anchors.right: parent.right; anchors.rightMargin: 6 * zt.u
                text: (ph.index + 1) + " / " + ph.pics.length + (ph.slideshow ? "   ▶" : "")
                color: "white"; style: Text.Outline; styleColor: "black"
                font.family: zt.face; font.pixelSize: 9 * zt.u
            }
            MouseArea { anchors.fill: parent; onClicked: m => ph.side(m.x > width / 2 ? 1 : -1) }
        }
    }

    // ---------- videos: full screen, turned sideways like the real one ----------
    Component {
        id: videoPage
        Item {
            id: vp
            readonly property bool isVideo: true
            readonly property bool isNowPlaying: true      // hides the status icons
            property string url
            property string title
            property bool osd: true
            function toggle() { vid.playbackState === MediaPlayer.PlayingState ? vid.pause() : vid.play(); showOsd() }
            function select() { toggle() }
            function side(d) { vid.position = Math.max(0, Math.min(vid.duration, vid.position + d * 10000)); showOsd() }
            function tick(d) { vidOut.volume = Math.max(0, Math.min(1, vidOut.volume - d * 0.05)); showOsd() }
            function showOsd() { osd = true; osdHide.restart() }
            Timer { id: osdHide; interval: 2500; onTriggered: vp.osd = false }
            Component.onCompleted: {
                if (zt.localActive && local.playbackState === MediaPlayer.PlayingState) local.pause()
                if (player.playing) player.playPause()
                vid.play(); showOsd()
            }
            Component.onDestruction: vid.stop()
            Rectangle { anchors.fill: parent; color: "black" }
            MediaPlayer {
                id: vid
                source: vp.url
                audioOutput: AudioOutput { id: vidOut; volume: 0.8 }
                videoOutput: vout
            }
            // a 320 x 240 landscape stage, rotated to fit the portrait screen
            Item {
                width: parent.height; height: parent.width
                anchors.centerIn: parent
                rotation: 90
                VideoOutput { id: vout; anchors.fill: parent; fillMode: VideoOutput.PreserveAspectFit }
                Column {
                    x: 8 * zt.u; anchors.bottom: parent.bottom; anchors.bottomMargin: 8 * zt.u
                    width: parent.width - 16 * zt.u
                    opacity: vp.osd ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 200 } }
                    spacing: 3 * zt.u
                    Text {
                        text: vp.title.toLowerCase(); width: parent.width; elide: Text.ElideRight
                        color: "white"; style: Text.Outline; styleColor: "black"
                        font.family: zt.face; font.pixelSize: 14 * zt.u
                    }
                    Item {
                        width: parent.width; height: 10 * zt.u
                        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: Math.max(1, 1.5 * zt.u); color: Qt.rgba(1, 1, 1, 0.35) }
                        Glow { anchors.verticalCenter: parent.verticalCenter; x: (parent.width - width) * (vid.duration > 0 ? vid.position / vid.duration : 0) }
                    }
                    Text {
                        text: zt.fmt(vid.position / 1000) + " / " + zt.fmt(vid.duration / 1000) + (vid.playbackState === MediaPlayer.PlayingState ? "" : "   ‖")
                        color: "white"; style: Text.Outline; styleColor: "black"
                        font.family: zt.face; font.pixelSize: 9 * zt.u
                    }
                }
            }
            MouseArea { anchors.fill: parent; onClicked: vp.toggle() }
        }
    }

    // ---------- now playing ----------
    // a round glowing marker (position, volume)
    component Glow: Item {
        width: 9 * zt.u; height: width
        Rectangle { anchors.centerIn: parent; width: parent.width * 2; height: width; radius: width / 2; color: "white"; opacity: 0.18 }
        Rectangle { anchors.centerIn: parent; width: parent.width * 1.4; height: width; radius: width / 2; color: "white"; opacity: 0.3 }
        Rectangle { anchors.fill: parent; radius: width / 2; color: "white" }
    }
    Component {
        id: nowPlaying
        Item {
            id: np
            readonly property bool isNowPlaying: true
            property bool menuOn: false
            property int mIndex: 0
            property bool volOn: false
            property bool lyricsOn: false
            readonly property real frac: zt.npLen > 0 ? Math.min(1, zt.npPos / zt.npLen) : 0
            readonly property var menu: [
                { label: "shuffle", value: () => player.shuffle ? "on" : "off", act: () => player.toggleShuffle() },
                { label: "repeat", value: () => ({ "None": "off", "Playlist": "all", "Track": "one" })[player.loop] || "off", act: () => player.cycleLoop() },
                { label: "lyrics", value: () => np.lyricsOn ? "on" : "off", act: () => np.lyricsOn = !np.lyricsOn },
                { label: "players", act: () => { np.menuOn = false; zt.push(listPage, { kind: "players", title: "players" }) } },
            ]
            function tick(d) {
                if (menuOn) { mIndex = Math.max(0, Math.min(menu.length - 1, mIndex + d)); return }
                zt.npVolume(-d * 0.04); volOn = true; volHide.restart()
            }
            function side(d) { if (!menuOn) zt.npSkip(d) }
            function select() { if (menuOn) { menu[mIndex].act(); zt.libRev++ } else { menuOn = true; mIndex = 0 } }
            function back() { if (menuOn) { menuOn = false; return true } return false }
            Timer { id: volHide; interval: 1500; onTriggered: np.volOn = false }

            // album art over the top ~75% of the screen
            Rectangle {
                id: artBox
                width: parent.width; height: width
                color: "#111"
                Image {
                    anchors.fill: parent
                    source: zt.npArt
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize: Qt.size(480, 480)
                }
                Text {
                    anchors.centerIn: parent
                    visible: !zt.npHas
                    text: "nothing playing"; color: zt.grey; font.family: zt.face; font.pixelSize: 20 * zt.u
                }
                Rectangle {   // fade into the text below
                    anchors.bottom: parent.bottom; width: parent.width; height: 50 * zt.u
                    gradient: Gradient {
                        GradientStop { position: 0; color: "transparent" }
                        GradientStop { position: 1; color: "black" }
                    }
                }
                LyricsView {
                    anchors.fill: parent; anchors.margins: 10 * zt.u
                    visible: np.lyricsOn
                    u: zt.u; font: zt.face; size: 13
                    textColor: "white"; dimColor: Qt.rgba(1, 1, 1, 0.45)
                    Rectangle { anchors.fill: parent; anchors.margins: -10 * zt.u; color: Qt.rgba(0, 0, 0, 0.7); z: -1 }
                }
            }
            // volume: the glow top-left with a line
            Item {
                x: 8 * zt.u; y: 8 * zt.u
                width: 90 * zt.u; height: 14 * zt.u
                opacity: np.volOn ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 150 } }
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: Math.max(1, 1.5 * zt.u); color: Qt.rgba(1, 1, 1, 0.35) }
                Glow { anchors.verticalCenter: parent.verticalCenter; x: (parent.width - width) * zt.npVol }
            }
            // the song
            Column {
                x: 9 * zt.u; y: 236 * zt.u
                width: parent.width - 18 * zt.u
                spacing: 0
                Text {
                    width: parent.width; elide: Text.ElideRight
                    text: (zt.npTitle || "").toLowerCase()
                    color: "white"; font.family: zt.face; font.pixelSize: 18 * zt.u
                }
                Text {
                    width: parent.width; elide: Text.ElideRight
                    text: (zt.npArtist || "").toLowerCase()
                    color: "#bdbdbd"; font.family: zt.face; font.pixelSize: 12 * zt.u
                }
                Text {
                    width: parent.width; elide: Text.ElideRight
                    text: (zt.npAlbum || "").toLowerCase()
                    color: zt.grey; font.family: zt.face; font.pixelSize: 11 * zt.u
                }
            }
            // position: a thin line with the glowing marker, times under it
            Item {
                x: 9 * zt.u; y: 294 * zt.u
                width: parent.width - 18 * zt.u; height: 10 * zt.u
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: Math.max(1, 1.5 * zt.u); color: Qt.rgba(1, 1, 1, 0.3) }
                Glow { anchors.verticalCenter: parent.verticalCenter; x: (parent.width - width) * np.frac; visible: zt.npHas }
            }
            Text { x: 9 * zt.u; y: 304 * zt.u; text: zt.fmt(zt.npPos); color: zt.grey; font.family: zt.face; font.pixelSize: 9 * zt.u }
            Text {
                anchors.right: parent.right; anchors.rightMargin: 9 * zt.u; y: 304 * zt.u
                text: zt.npLen > 0 ? "-" + zt.fmt(zt.npLen - zt.npPos) : ""
                color: zt.grey; font.family: zt.face; font.pixelSize: 9 * zt.u
            }
            Text {   // play state, centred between the times
                anchors.horizontalCenter: parent.horizontalCenter; y: 303 * zt.u
                visible: zt.npHas
                text: zt.npPlaying ? "▶" : "‖"
                color: "white"; font.family: "DejaVu Sans"; font.pixelSize: 9 * zt.u
            }

            // centre = the menu
            Rectangle {
                anchors.fill: parent
                color: Qt.rgba(0, 0, 0, 0.85)
                opacity: np.menuOn ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: 150 } }
                Column {
                    x: 9 * zt.u; y: 40 * zt.u
                    Repeater {
                        model: np.menu
                        Item {
                            required property var modelData
                            required property int index
                            width: 220 * zt.u; height: 40 * zt.u
                            Text {
                                id: mt
                                text: modelData.label
                                color: index === np.mIndex ? "white" : zt.grey
                                font.family: zt.face; font.pixelSize: 32 * zt.u
                            }
                            Text {
                                visible: !!modelData.value
                                anchors.left: mt.right; anchors.leftMargin: 8 * zt.u; anchors.baseline: mt.baseline
                                text: modelData.value ? modelData.value() : ""
                                color: index === np.mIndex ? "white" : zt.grey
                                font.family: zt.face; font.pixelSize: 12 * zt.u
                            }
                            MouseArea { anchors.fill: parent; onClicked: { np.mIndex = index; np.select() } }
                        }
                    }
                }
            }
        }
    }
}
