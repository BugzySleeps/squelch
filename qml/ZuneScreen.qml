import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Shapes
import QtCore
import "Library.js" as Library

// The Zune HD's software ("twist" UI), from reviews of the real thing, laid out in u = width / 272
// (its 272 x 480 OLED). White text on black throughout.
//
//   home        Two states. MENU: the big lowercase words (music, playlists, ...) with tiny caps
//               under them, a play circle beside "music" (= play all music), and Quickplay shrunk
//               to the left, behind the words. QUICKPLAY: tap that left strip (or swipe right) and
//               it zooms in to fill the screen - playing / pins / history / new, as tiles - while
//               the words shrink away to the right; tap them, swipe left or press Home to go back.
//   music       "music" flies to the top, huge and cropped (tap it = back), and you're in artists;
//               a pivot (artists albums songs playlists) to swipe through, boxed letters in the list
//               that open a full alphabet to jump with, a play circle beside each artist.
//   now playing The cover as the background (the real one used a photo of the artist), the artist
//               in bold, the album, the album art, the song; shuffle / repeat / rating underneath.
//               Tap empty space for the controls panel (EXIT top-left, back/forward - hold to seek -
//               and volume); swipe sideways to change track; left alone it turns into big text
//               scrolling across the picture.
Item {
    id: zs
    property var prefs
    property var models: []
    property var currentModel
    signal modelPicked(string id)
    signal colorPicked(string name)

    readonly property real u: width / 272
    readonly property string face: "Noto Sans"
    readonly property color dim: "#8a8a8a"
    readonly property bool invertKeys: false
    clip: true

    // ---------- what Main calls ----------
    function tick(d) { if (stack.currentItem && stack.currentItem.scroll) stack.currentItem.scroll(d) }
    function select() {}
    function back() {
        if (stack.depth > 1) stack.pop()
        else if (stack.currentItem && stack.currentItem.quick) stack.currentItem.quick = false
    }
    // Home: from anywhere back to the start; on the start it flips between the menu and Quickplay
    function home() {
        if (stack.depth > 1) stack.pop(null)
        else if (stack.currentItem) stack.currentItem.quick = !stack.currentItem.quick
    }
    function push(comp, props) { stack.push(comp, props || {}) }
    function showVolume() { if (stack.currentItem && stack.currentItem.showControls) stack.currentItem.showControls() }
    // the side (media) key: the playback controls, from anywhere
    function media() {
        if (!(stack.currentItem && stack.currentItem.isNowPlaying)) push(nowPlaying, { controlsOn: true })
        else stack.currentItem.showControls()
    }
    function openPage(name) {
        if (name === "nowplaying") push(nowPlaying)
        else if (name === "settings") push(settingsPage)
        else if (name === "players") push(playersPage)
        else if (name === "music") push(musicPage)
        else if (name === "models") { push(settingsPage); push(modelsPage) }
        else if (name === "spotify") push(spotifyPage)
        else if (name === "songs") push(musicPage, { pivot: 2 })
        else if (name === "playlists") push(musicPage, { pivot: 3 })
        else if (name === "quickplay") stack.currentItem.quick = true
    }

    property int libRev: 0
    Connections {
        target: spotify
        function onLibraryChanged() { zs.libRev++ }
        function onTracksReady(key) { zs.libRev++ }
        function onChanged() { zs.libRev++ }
        function onNotice(text) { zs.push(messagePage, { title: "spotify", body: text }) }
    }
    readonly property var nav: ({
        open: (kind, arg, title) => zs.push(listPage, { kind: kind, arg: arg, title: (title || "").toLowerCase() }),
        message: (t, h, b) => zs.push(messagePage, { title: (h || t || "").toLowerCase(), body: b }),
        nowPlaying: () => zs.push(nowPlaying),
        spotifySettings: () => zs.push(spotifyPage),
    })
    function fmt(t) {
        t = Math.max(0, Math.floor(t || 0))
        const m = Math.floor(t / 60), s = t % 60
        return m + ":" + (s < 10 ? "0" : "") + s
    }
    // play everything: your liked songs, shuffled
    function playAll() {
        const songs = spotify.signedIn ? spotify.songs() : []
        if (songs.length === 0) { push(messagePage, { title: "music", body: "Sign in to Spotify to play your music." }); return }
        if (!player.shuffle) player.toggleShuffle()
        spotify.playLiked(songs[Math.floor(Math.random() * songs.length)].uri)
        push(nowPlaying)
    }
    // is the playing song one of your liked songs (the rating heart)
    readonly property bool liked: {
        libRev
        const t = player.title, a = player.artist
        return !!t && spotify.signedIn && spotify.songs().some(s => s.name === t && (!a || a.indexOf(s.artist.split(",")[0]) >= 0))
    }

    // History: the last songs heard here, newest first (kept in ~/.config/squelch/squelch.conf)
    Settings { id: hist; category: "zune"; property string history: "[]" }
    property var history: { try { return JSON.parse(hist.history) } catch (e) { return [] } }
    Connections {
        target: player
        function onChanged() { histTimer.restart() }
    }
    Timer {
        id: histTimer; interval: 4000
        onTriggered: {
            if (!player.hasTrack || !player.title) return
            const h = zs.history.filter(x => !(x.title === player.title && x.artist === player.artist))
            h.unshift({ title: player.title, artist: player.artist, art: player.artUrl })
            hist.history = JSON.stringify(h.slice(0, 6))
            zs.history = h.slice(0, 6)
        }
    }

    Rectangle { anchors.fill: parent; color: "black" }

    StackView {
        id: stack
        anchors.fill: parent
        initialItem: homePage
        // pages zoom in from the front / back out to it, like the Zune's "pulled into a section"
        pushEnter: Transition {
            NumberAnimation { property: "scale"; from: 1.25; to: 1; duration: 300; easing.type: Easing.OutCubic }
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 220 }
        }
        pushExit: Transition {
            NumberAnimation { property: "scale"; from: 1; to: 0.85; duration: 260; easing.type: Easing.InCubic }
            NumberAnimation { property: "opacity"; from: 1; to: 0; duration: 220 }
        }
        popEnter: Transition {
            NumberAnimation { property: "scale"; from: 0.85; to: 1; duration: 300; easing.type: Easing.OutCubic }
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 220 }
        }
        popExit: Transition {
            NumberAnimation { property: "scale"; from: 1; to: 1.25; duration: 260; easing.type: Easing.InCubic }
            NumberAnimation { property: "opacity"; from: 1; to: 0; duration: 220 }
        }
    }

    // a small clock + battery along the top (not over Now Playing)
    Item {
        z: 5
        visible: !(stack.currentItem && stack.currentItem.isNowPlaying)
        width: parent.width; height: 14 * zs.u
        property date now: new Date()
        Timer { interval: 15000; running: true; repeat: true; onTriggered: parent.now = new Date() }
        Text {
            anchors.right: batt.left; anchors.rightMargin: 4 * zs.u
            anchors.verticalCenter: parent.verticalCenter
            text: Qt.formatTime(parent.now, "h:mm")
            color: "white"; font.family: zs.face; font.pixelSize: 9 * zs.u
        }
        Rectangle {
            id: batt
            anchors.right: parent.right; anchors.rightMargin: 6 * zs.u
            anchors.verticalCenter: parent.verticalCenter
            width: 14 * zs.u; height: 6 * zs.u
            color: "transparent"; border.width: Math.max(1, 0.8 * zs.u); border.color: "white"
            Rectangle {
                x: 1.5 * zs.u; y: 1.5 * zs.u; height: parent.height - 3 * zs.u
                width: (parent.width - 3 * zs.u) * (battery.present ? battery.level / 100 : 1)
                color: "white"
            }
        }
    }

    // ---------- building blocks ----------
    component PlayCircle: Item {
        id: pc
        property real d: 30
        signal clicked()
        width: d * zs.u; height: width
        Rectangle {
            anchors.fill: parent; radius: width / 2
            color: pcArea.pressed ? Qt.rgba(1, 1, 1, 0.25) : "transparent"
            border.width: Math.max(1, pc.d * 0.07 * zs.u); border.color: "white"
        }
        // the triangle, drawn (the font's ▶ sat off to the right); its centroid on the circle's centre
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: "transparent"
                fillColor: "white"
                readonly property real w: pc.width
                readonly property real t: w * 0.34      // triangle height (left edge)
                readonly property real l: t * 0.87      // its width
                // centroid sits 1/3 of the width from the left edge
                startX: w / 2 - l / 3; startY: w / 2 - t / 2
                PathLine { x: pc.width / 2 + 2 * (pc.width * 0.34 * 0.87) / 3; y: pc.width / 2 }
                PathLine { x: pc.width / 2 - (pc.width * 0.34 * 0.87) / 3; y: pc.width / 2 + pc.width * 0.34 / 2 }
                PathLine { x: pc.width / 2 - (pc.width * 0.34 * 0.87) / 3; y: pc.width / 2 - pc.width * 0.34 / 2 }
            }
        }
        MouseArea { id: pcArea; anchors.fill: parent; anchors.margins: -3; cursorShape: Qt.PointingHandCursor; onClicked: pc.clicked() }
    }
    // the word you came from, huge and cropped off the top left: tap = back
    component CroppedHeader: Text {
        x: -6 * zs.u; y: -22 * zs.u
        color: "white"
        font.family: zs.face; font.pixelSize: 74 * zs.u
        font.letterSpacing: -3 * zs.u
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: zs.back() }
    }
    // a library list: white lowercase text with a grey line under it, a boxed letter where the
    // first letter changes (tap it for the alphabet), optional play circle
    component ItemList: ListView {
        id: il
        property bool circles: false          // a play circle beside each item (artists)
        property bool letters: true
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        function scroll(d) { contentY = Math.max(0, Math.min(Math.max(0, contentHeight - height), contentY + d * 46 * zs.u)) }
        function letterOf(m) { const c = ((m && m.label) || "").trim().charAt(0).toLowerCase(); return /[a-z]/.test(c) ? c : "#" }
        function jump(ch) {
            for (let i = 0; i < count; i++) {
                const m = model[i]
                if (letterOf(m) >= ch || (ch === "#" && letterOf(m) === "#")) { positionViewAtIndex(i, ListView.Beginning); return }
            }
            positionViewAtEnd()
        }
        delegate: Column {
            id: row
            required property var modelData
            required property int index
            width: il.width
            readonly property bool newLetter: il.letters && il.model.length > 12
                && (index === 0 || il.letterOf(il.model[index - 1]) !== il.letterOf(modelData))
            // the boxed letter
            Item {
                visible: row.newLetter
                width: parent.width; height: visible ? 34 * zs.u : 0
                Rectangle {
                    x: 12 * zs.u; y: 6 * zs.u
                    width: 24 * zs.u; height: 24 * zs.u
                    color: "transparent"; border.width: Math.max(1, 1.4 * zs.u); border.color: "white"
                    Text { anchors.centerIn: parent; text: il.letterOf(row.modelData); color: "white"; font.family: zs.face; font.pixelSize: 15 * zs.u }
                    MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: alphabet.open(il) }
                }
            }
            Item {
                width: parent.width
                height: (row.modelData.sub || row.modelData.value ? 46 : 38) * zs.u
                PlayCircle {
                    visible: il.circles
                    x: 12 * zs.u; anchors.verticalCenter: parent.verticalCenter
                    d: 24
                    onClicked: {
                        const songs = Library.items(spotify, "artistSongs", row.modelData.label, zs.nav)
                        if (songs.length && songs[0].action) songs[0].action()
                    }
                }
                Column {
                    x: (il.circles ? 46 : 12) * zs.u
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - x - 12 * zs.u
                    Text {
                        width: parent.width; elide: Text.ElideRight
                        text: (row.modelData.label || "").toLowerCase()
                        color: row.modelData.check && row.modelData.check() ? "#ff2b9b" : "white"
                        font.family: zs.face; font.pixelSize: 20 * zs.u
                    }
                    Text {
                        visible: text !== ""
                        width: parent.width; elide: Text.ElideRight
                        text: (row.modelData.sub || (row.modelData.value ? row.modelData.value() : "") || "").toUpperCase()
                        color: zs.dim
                        font.family: zs.face; font.pixelSize: 8 * zs.u; font.letterSpacing: 0.4 * zs.u
                    }
                }
                MouseArea {
                    x: il.circles ? 42 * zs.u : 0
                    width: parent.width - x; height: parent.height
                    cursorShape: row.modelData.action ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: { if (row.modelData.action) { row.modelData.action(); zs.libRev++ } }
                }
            }
        }
    }

    // the full alphabet, from a boxed letter
    Rectangle {
        id: alphabet
        z: 8
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.94)
        visible: false
        property var list: null
        function open(l) { list = l; visible = true }
        MouseArea { anchors.fill: parent; onClicked: alphabet.visible = false }
        Grid {
            anchors.centerIn: parent
            columns: 4; spacing: 8 * zs.u
            Repeater {
                model: "#abcdefghijklmnopqrstuvwxyz".split("")
                Rectangle {
                    required property string modelData
                    width: 52 * zs.u; height: 44 * zs.u
                    color: "transparent"; border.width: Math.max(1, 1.4 * zs.u); border.color: "white"
                    Text { anchors.centerIn: parent; text: parent.modelData; color: "white"; font.family: zs.face; font.pixelSize: 24 * zs.u }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: { if (alphabet.list) alphabet.list.jump(parent.modelData); alphabet.visible = false }
                    }
                }
            }
        }
    }

    // ================= home =================
    // Quickplay's tiles, by section
    readonly property var quickSections: {
        libRev
        const out = []
        if (player.hasTrack)
            out.push({ name: player.playing ? "playing" : "paused", tiles: [{ art: player.artUrl, label: player.title, act: () => zs.push(nowPlaying) }] })
        const pins = spotify.signedIn ? spotify.playlists() : []
        if (pins.length)
            out.push({ name: "pins", tiles: pins.map(p => ({ art: p.art, label: p.name, act: () => zs.nav.open("playlist", p, p.name) })) })
        if (zs.history.length)
            out.push({ name: "history", tiles: zs.history.map(h => ({ art: h.art, label: h.title, act: () => zs.push(nowPlaying) })) })
        const fresh = spotify.signedIn ? spotify.albums().slice(0, 6) : []
        if (fresh.length)
            out.push({ name: "new", tiles: fresh.map(a => ({ art: a.art, label: a.name, act: () => zs.nav.open("album", a, a.name) })) })
        return out
    }
    Component {
        id: homePage
        Item {
            id: hp
            property bool quick: false
            function scroll(d) {
                const f = quick ? qp : menu
                f.contentY = Math.max(0, Math.min(Math.max(0, f.contentHeight - f.height), f.contentY + d * 60 * zs.u))
            }
            readonly property int dur: 380

            // swipe right = Quickplay, swipe left = menu
            DragHandler {
                target: null
                xAxis.enabled: true; yAxis.enabled: false
                property real sx: 0
                onActiveChanged: {
                    if (active) sx = centroid.position.x
                    else {
                        const dx = centroid.position.x - sx
                        if (dx > 40) hp.quick = true
                        else if (dx < -40) hp.quick = false
                    }
                }
            }

            // ---- Quickplay: full size when open, shrunk to the left and behind the words otherwise ----
            Flickable {
                id: qp
                x: hp.quick ? 0 : 6 * zs.u
                y: hp.quick ? 20 * zs.u : 100 * zs.u
                width: 200 * zs.u
                height: hp.quick ? parent.height - 20 * zs.u : (parent.height - 100 * zs.u) / 0.42
                scale: hp.quick ? 1 : 0.42
                transformOrigin: Item.TopLeft
                opacity: hp.quick ? 1 : 0.8
                z: hp.quick ? 2 : 0
                interactive: hp.quick
                clip: true
                contentHeight: qpCol.height + 30 * zs.u
                boundsBehavior: Flickable.StopAtBounds
                Behavior on x { NumberAnimation { duration: hp.dur; easing.type: Easing.OutCubic } }
                Behavior on y { NumberAnimation { duration: hp.dur; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: hp.dur; easing.type: Easing.OutCubic } }
                Behavior on opacity { NumberAnimation { duration: hp.dur } }
                Column {
                    id: qpCol
                    x: 12 * zs.u
                    width: parent.width - 12 * zs.u
                    spacing: 6 * zs.u
                    Repeater {
                        model: zs.quickSections
                        Column {
                            required property var modelData
                            width: parent.width
                            spacing: 4 * zs.u
                            Text { text: modelData.name; color: "white"; font.family: zs.face; font.pixelSize: 24 * zs.u }
                            Flow {
                                width: parent.width
                                spacing: 4 * zs.u
                                Repeater {
                                    model: parent.parent.modelData.tiles
                                    Item {
                                        required property var modelData
                                        width: 58 * zs.u; height: width
                                        Rectangle { anchors.fill: parent; color: "#1d2129" }
                                        Image {
                                            anchors.fill: parent
                                            source: parent.modelData.art || ""
                                            fillMode: Image.PreserveAspectCrop
                                            asynchronous: true
                                            sourceSize: Qt.size(120, 120)
                                        }
                                        MouseArea {
                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                            onClicked: hp.quick ? parent.modelData.act() : (hp.quick = true)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                // while shrunk: one tap anywhere on it opens it
                MouseArea { anchors.fill: parent; visible: !hp.quick; cursorShape: Qt.PointingHandCursor; onClicked: hp.quick = true }
            }

            // ---- the words: big at home, small and pushed right while Quickplay is open ----
            ListView {
                id: menu
                x: hp.quick ? 212 * zs.u : 72 * zs.u
                y: hp.quick ? 150 * zs.u : 72 * zs.u
                width: 200 * zs.u
                height: hp.quick ? 400 * zs.u : parent.height - 72 * zs.u
                scale: hp.quick ? 0.4 : 1
                transformOrigin: Item.TopLeft
                opacity: hp.quick ? 0.6 : 1
                z: 1
                Behavior on x { NumberAnimation { duration: hp.dur; easing.type: Easing.OutCubic } }
                Behavior on y { NumberAnimation { duration: hp.dur; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: hp.dur; easing.type: Easing.OutCubic } }
                Behavior on opacity { NumberAnimation { duration: hp.dur } }
                clip: false
                interactive: !hp.quick && contentHeight > height
                boundsBehavior: Flickable.StopAtBounds
                model: [
                    { label: "music", sub: "ARTISTS  ALBUMS  SONGS  PLAYLISTS", act: () => zs.push(musicPage), circle: true },
                    { label: "playlists", sub: "YOUR SPOTIFY PLAYLISTS", act: () => zs.push(musicPage, { pivot: 3 }) },
                    { label: "shuffle", sub: "ALL SONGS", act: () => zs.playAll() },
                    { label: "players", sub: "WHAT'S PLAYING WHERE", act: () => zs.push(playersPage) },
                    { label: "spotify", sub: () => spotify.signedIn ? ("SIGNED IN  " + (spotify.user || "")).toUpperCase() : "SIGN IN", act: () => zs.push(spotifyPage) },
                    { label: "settings", sub: "MODEL  COLOR  SHUFFLE  REPEAT", act: () => zs.push(settingsPage) },
                ]
                delegate: Item {
                    id: mi
                    required property var modelData
                    width: menu.width; height: 65 * zs.u
                    // the play circle beside "music": play all music
                    PlayCircle {
                        visible: !!mi.modelData.circle
                        x: -44 * zs.u; y: word.y + word.height / 2 - 17 * zs.u
                        d: 34
                        onClicked: hp.quick ? (hp.quick = false) : zs.playAll()
                    }
                    Text {
                        id: word
                        text: mi.modelData.label
                        color: "white"
                        font.family: zs.face; font.pixelSize: 42 * zs.u
                        font.letterSpacing: -1 * zs.u
                    }
                    Text {
                        x: 3 * zs.u
                        y: word.y + word.baselineOffset + 2 * zs.u
                        width: 190 * zs.u; elide: Text.ElideRight
                        visible: !hp.quick
                        text: typeof mi.modelData.sub === "function" ? mi.modelData.sub() : mi.modelData.sub
                        color: "#8f9aab"
                        font.family: zs.face; font.pixelSize: 6 * zs.u
                        font.letterSpacing: 0.3 * zs.u
                    }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: hp.quick ? (hp.quick = false) : mi.modelData.act()
                    }
                }
            }
        }
    }

    // ================= music =================
    readonly property var pivots: [
        { word: "artists", kind: "artists", circles: true },
        { word: "albums", kind: "albums" },
        { word: "songs", kind: "songs" },
        { word: "playlists", kind: "playlists" },
    ]
    Component {
        id: musicPage
        Item {
            id: mp
            property int pivot: 0
            function scroll(d) { list.scroll(d) }
            CroppedHeader { text: "music" }
            // the pivot words: a strip you can drag or scroll sideways; it snaps so the current word
            // sits at the left (white), the others grey
            ListView {
                id: pivRow
                y: 66 * zs.u
                width: parent.width; height: 42 * zs.u
                orientation: ListView.Horizontal
                spacing: 14 * zs.u
                leftMargin: 12 * zs.u; rightMargin: parent.width
                clip: false
                snapMode: ListView.SnapToItem
                highlightRangeMode: ListView.StrictlyEnforceRange
                preferredHighlightBegin: 12 * zs.u; preferredHighlightEnd: 12 * zs.u + 1
                highlightMoveDuration: 250
                boundsBehavior: Flickable.StopAtBounds
                model: zs.pivots
                currentIndex: mp.pivot
                onCurrentIndexChanged: if (currentIndex >= 0 && currentIndex !== mp.pivot) mp.pivot = currentIndex
                delegate: Text {
                    required property var modelData
                    required property int index
                    text: modelData.word
                    color: index === mp.pivot ? "white" : "#5a5a5a"
                    font.family: zs.face; font.pixelSize: 30 * zs.u
                    font.letterSpacing: -1 * zs.u
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: mp.pivot = parent.index }
                }
                // the mouse wheel over the strip moves along it too
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.NoButton
                    property real acc: 0
                    onWheel: w => {
                        acc += (w.angleDelta.x !== 0 ? -w.angleDelta.x : -w.angleDelta.y)
                        while (Math.abs(acc) >= 120) {
                            const d = acc > 0 ? 1 : -1
                            mp.pivot = Math.max(0, Math.min(zs.pivots.length - 1, mp.pivot + d))
                            acc -= d * 120
                        }
                    }
                }
            }
            ItemList {
                id: list
                y: 112 * zs.u
                width: parent.width; height: parent.height - y
                circles: !!zs.pivots[mp.pivot].circles
                model: { zs.libRev; return Library.items(spotify, zs.pivots[mp.pivot].kind, null, zs.nav) }
            }
            DragHandler {
                target: null
                xAxis.enabled: true; yAxis.enabled: false
                property real sx: 0
                onActiveChanged: {
                    if (active) sx = centroid.position.x
                    else {
                        const dx = centroid.position.x - sx
                        if (dx < -40) mp.pivot = Math.min(zs.pivots.length - 1, mp.pivot + 1)
                        else if (dx > 40) mp.pivot = Math.max(0, mp.pivot - 1)
                    }
                }
            }
        }
    }

    // ---------- a library list (playlist, album, artist ...) ----------
    Component {
        id: listPage
        Item {
            property string kind
            property var arg
            property string title
            function scroll(d) { ll.scroll(d) }
            CroppedHeader { text: parent.title }
            ItemList {
                id: ll
                y: 66 * zs.u
                width: parent.width; height: parent.height - y
                model: { zs.libRev; return Library.items(spotify, parent.kind, parent.arg, zs.nav) }
            }
        }
    }

    // ---------- plain lists ----------
    component SimplePage: Item {
        property string title
        property var items: []
        function scroll(d) { sl.scroll(d) }
        CroppedHeader { text: parent.title }
        ItemList {
            id: sl
            y: 66 * zs.u
            width: parent.width; height: parent.height - y
            letters: false
            model: parent.items
        }
    }
    Component {
        id: playersPage
        SimplePage {
            title: "players"
            items: {
                zs.libRev
                const list = player.players
                if (list.length === 0) return [{ label: "no music apps open" }]
                return list.map(p => ({ label: p.label, sub: p.title || p.status || "",
                                        check: () => player.current === p.id,
                                        action: () => { player.choose(p.id); zs.push(nowPlaying) } }))
            }
            Connections { target: player; function onPlayersListChanged() { zs.libRev++ } }
        }
    }
    Component {
        id: settingsPage
        SimplePage {
            title: "settings"
            items: [
                { label: "model", value: () => zs.currentModel.name, action: () => zs.push(modelsPage) },
                { label: "color", value: () => zs.prefs.color, action: () => zs.push(colorsPage) },
                { label: "shuffle", value: () => player.shuffle ? "on" : "off", action: () => player.toggleShuffle() },
                { label: "repeat", value: () => ({ "None": "off", "Playlist": "all", "Track": "one" })[player.loop] || "off", action: () => player.cycleLoop() },
                { label: "clicker", value: () => zs.prefs.clicker ? "on" : "off", action: () => zs.prefs.clicker = !zs.prefs.clicker },
                { label: "spotify", value: () => spotify.signedIn ? "signed in" : "not signed in", action: () => zs.push(spotifyPage) },
                { label: "clear cover cache", value: () => imageCache.size,
                  action: () => { imageCache.clear(); zs.push(messagePage, { title: "cleared", body: "Saved covers were deleted. They download again as you browse." }) } },
            ]
        }
    }
    Component {
        id: modelsPage
        SimplePage {
            title: "model"
            items: zs.models.map(m => ({ label: m.name, check: () => zs.currentModel.id === m.id, action: () => zs.modelPicked(m.id) }))
        }
    }
    Component {
        id: colorsPage
        SimplePage {
            title: "color"
            items: zs.currentModel.colors.map(c => ({ label: c.name, check: () => zs.prefs.color === c.name, action: () => zs.colorPicked(c.name) }))
        }
    }
    Component {
        id: spotifyPage
        SimplePage {
            title: "spotify"
            items: { zs.libRev; return Library.settings(spotify, zs.nav) }
        }
    }
    Component {
        id: messagePage
        Item {
            property string title
            property string body
            CroppedHeader { text: parent.title }
            Text {
                x: 12 * zs.u; y: 80 * zs.u
                width: parent.width - 24 * zs.u
                wrapMode: Text.WordWrap
                text: parent.body
                color: "#d8d8d8"
                font.family: zs.face; font.pixelSize: 14 * zs.u
            }
        }
    }

    // ================= now playing =================
    Component {
        id: nowPlaying
        Item {
            id: np
            readonly property bool isNowPlaying: true
            property bool controlsOn: false
            property bool idle: false
            property bool lyricsOn: false
            readonly property real frac: player.length > 0 ? Math.min(1, player.position / player.length) : 0
            function scroll(d) { player.changeVolume(-d * 0.04); showControls() }
            function showControls() { controlsOn = true; idle = false; ctlHide.restart(); idleTimer.restart() }
            function poke() { idle = false; idleTimer.restart() }
            Component.onCompleted: { if (controlsOn) showControls(); idleTimer.start() }
            Timer { id: ctlHide; interval: 6000; onTriggered: np.controlsOn = false }
            Timer { id: idleTimer; interval: 15000; onTriggered: if (!np.controlsOn && player.hasTrack) np.idle = true }

            // the picture: the cover, big and dim (the real one fetched a photo of the artist)
            Image {
                id: bgArt
                anchors.fill: parent
                source: player.artUrl
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                sourceSize: Qt.size(480, 480)
                opacity: np.idle ? 0.9 : 0.4
                Behavior on opacity { NumberAnimation { duration: 600 } }
            }
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.rgba(0, 0, 0, 0.5) }
                    GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.8) }
                }
                opacity: np.idle ? 0.4 : 1
            }

            // tap empty space = controls, swipe = change track, any touch wakes it
            MouseArea {
                anchors.fill: parent
                property real sx: 0
                onPressed: m => { sx = m.x; np.poke() }
                onReleased: m => {
                    const dx = m.x - sx
                    if (dx < -50) player.next()
                    else if (dx > 50) player.previous()
                    else if (np.idle) np.idle = false
                    else np.controlsOn ? (np.controlsOn = false) : np.showControls()
                }
            }

            // ---- the page ----
            Item {
                anchors.fill: parent
                opacity: np.idle ? 0 : 1
                Behavior on opacity { NumberAnimation { duration: 500 } }

                Text {    // ← back, top left
                    x: 10 * zs.u; y: 6 * zs.u
                    text: "←"; color: "white"; font.family: zs.face; font.pixelSize: 20 * zs.u
                    MouseArea { anchors.fill: parent; anchors.margins: -8; cursorShape: Qt.PointingHandCursor; onClicked: zs.back() }
                }
                Column {
                    x: 12 * zs.u; y: 38 * zs.u
                    width: parent.width - 24 * zs.u
                    spacing: 2 * zs.u
                    Text {    // the artist, bold: tap = that artist
                        width: parent.width; elide: Text.ElideRight
                        text: player.hasTrack ? (player.artist || "").toLowerCase() : "nothing playing"
                        color: "white"; font.family: zs.face; font.bold: true; font.pixelSize: 30 * zs.u
                        font.letterSpacing: -1 * zs.u
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: if (player.artist) zs.nav.open("artist", player.artist.split(",")[0].trim(), player.artist.split(",")[0].trim())
                        }
                    }
                    Text {
                        width: parent.width; elide: Text.ElideRight
                        text: (player.album || "").toLowerCase()
                        color: "#cfcfcf"; font.family: zs.face; font.pixelSize: 16 * zs.u
                    }
                }
                // the album art
                Rectangle {
                    x: 12 * zs.u; y: 104 * zs.u
                    width: 170 * zs.u; height: width
                    color: "#15181e"
                    visible: player.hasTrack
                    Image {
                        anchors.fill: parent
                        source: player.artUrl
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        sourceSize: Qt.size(400, 400)
                    }
                }
                // the song, with the time
                Column {
                    x: 12 * zs.u; y: 284 * zs.u
                    width: parent.width - 24 * zs.u
                    visible: player.hasTrack
                    spacing: 2 * zs.u
                    Text {
                        width: parent.width; elide: Text.ElideRight
                        text: (player.title || "").toLowerCase()
                        color: "white"; font.family: zs.face; font.pixelSize: 20 * zs.u
                    }
                    Text {
                        text: zs.fmt(player.position) + (player.length > 0 ? "  /  " + zs.fmt(player.length) : "")
                        color: zs.dim; font.family: zs.face; font.pixelSize: 10 * zs.u
                    }
                }
                // lyrics, under the song, when turned on
                LyricsView {
                    x: 12 * zs.u; y: 330 * zs.u
                    width: parent.width - 24 * zs.u; height: 80 * zs.u
                    visible: np.lyricsOn
                    u: zs.u; font: zs.face; size: 12
                    textColor: "white"; dimColor: Qt.rgba(1, 1, 1, 0.45)
                    clickable: true
                }
                // shuffle / repeat / rating (+ lyrics)
                Row {
                    x: 12 * zs.u; anchors.bottom: parent.bottom; anchors.bottomMargin: 18 * zs.u
                    spacing: 16 * zs.u
                    component Toggle: Text {
                        property bool on: false
                        signal clicked()
                        color: on ? "white" : "#6f6f6f"
                        font.family: zs.face; font.pixelSize: 13 * zs.u
                        MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: parent.clicked() }
                    }
                    Toggle { text: "shuffle"; on: player.shuffle; onClicked: player.toggleShuffle() }
                    Toggle {
                        text: player.loop === "Track" ? "repeat one" : "repeat"
                        on: player.loop !== "None"
                        onClicked: player.cycleLoop()
                    }
                    Toggle { text: zs.liked ? "♥" : "♡"; on: zs.liked; font.pixelSize: 15 * zs.u }
                    Toggle { text: "lyrics"; on: np.lyricsOn; onClicked: np.lyricsOn = !np.lyricsOn }
                }
            }

            // ---- the controls panel (tap, or the side key) ----
            Rectangle {
                anchors.fill: parent
                color: Qt.rgba(0, 0, 0, 0.82)
                opacity: np.controlsOn ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: 200 } }
                MouseArea { anchors.fill: parent; onClicked: np.controlsOn = false }
                Text {
                    x: 12 * zs.u; y: 10 * zs.u
                    text: "EXIT"; color: "white"; font.family: zs.face; font.pixelSize: 12 * zs.u; font.letterSpacing: 1 * zs.u
                    MouseArea { anchors.fill: parent; anchors.margins: -8; cursorShape: Qt.PointingHandCursor; onClicked: np.controlsOn = false }
                }
                // a circled key; hold the arrows to seek, the volume keys to keep changing
                component CircleKey: Item {
                    id: ck
                    property string glyph
                    property real d: 52
                    signal tapped()
                    signal held()
                    width: d * zs.u; height: width
                    Rectangle {
                        anchors.fill: parent; radius: width / 2
                        color: ckArea.pressed ? Qt.rgba(1, 1, 1, 0.25) : "transparent"
                        border.width: Math.max(1, 2 * zs.u); border.color: "white"
                    }
                    Text { anchors.centerIn: parent; text: ck.glyph; color: "white"; font.family: "DejaVu Sans"; font.pixelSize: ck.d * 0.36 * zs.u }
                    MouseArea {
                        id: ckArea
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        property bool didHold: false
                        onPressed: { didHold = false; holdTimer.start(); np.showControls() }
                        onReleased: { holdTimer.stop(); if (!didHold) ck.tapped() }
                        onCanceled: holdTimer.stop()
                        Timer {
                            id: holdTimer; interval: 450; repeat: true
                            onTriggered: { parent.didHold = true; ck.held(); np.showControls() }
                        }
                    }
                }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 170 * zs.u
                    spacing: 18 * zs.u
                    CircleKey { glyph: "⏮"; onTapped: player.previous(); onHeld: player.seekTo(Math.max(0, player.position - 5)) }
                    CircleKey { glyph: player.playing ? "⏸" : "▶"; d: 64; onTapped: player.playPause() }
                    CircleKey { glyph: "⏭"; onTapped: player.next(); onHeld: player.seekTo(Math.min(player.length, player.position + 5)) }
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter; y: 260 * zs.u
                    text: zs.fmt(player.position) + (player.length > 0 ? " / " + zs.fmt(player.length) : "")
                    color: zs.dim; font.family: zs.face; font.pixelSize: 11 * zs.u
                }
                Text {
                    x: 12 * zs.u; y: 300 * zs.u
                    text: "volume"; color: "white"; font.family: zs.face; font.pixelSize: 22 * zs.u
                }
                Row {
                    x: 12 * zs.u; y: 340 * zs.u
                    spacing: 12 * zs.u
                    CircleKey { glyph: "−"; d: 40; onTapped: player.changeVolume(-0.04); onHeld: player.changeVolume(-0.04) }
                    Item {
                        width: 136 * zs.u; height: 40 * zs.u
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width; height: Math.max(1, 3 * zs.u); color: "#444"
                            Rectangle { height: parent.height; width: parent.width * player.volume; color: "white" }
                        }
                    }
                    CircleKey { glyph: "+"; d: 40; onTapped: player.changeVolume(0.04); onHeld: player.changeVolume(0.04) }
                }
            }

            // ---- left alone: big text scrolling across the picture ----
            Column {
                anchors.verticalCenter: parent.verticalCenter
                opacity: np.idle ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: 800 } }
                spacing: -10 * zs.u
                Repeater {
                    model: [
                        { t: player.artist, size: 90, speed: 26000, o: 0.95 },
                        { t: player.album, size: 54, speed: 34000, o: 0.6 },
                        { t: player.title, size: 70, speed: 30000, o: 0.8 },
                    ]
                    Text {
                        required property var modelData
                        required property int index
                        text: (modelData.t || "").toLowerCase()
                        color: "white"; opacity: modelData.o
                        font.family: zs.face; font.bold: index === 0; font.pixelSize: modelData.size * zs.u
                        font.letterSpacing: -2 * zs.u
                        NumberAnimation on x {
                            running: np.idle
                            from: zs.width; to: -implicitWidth
                            duration: modelData.speed; loops: Animation.Infinite
                        }
                    }
                }
            }
        }
    }
}
