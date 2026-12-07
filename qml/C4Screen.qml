import QtQuick
import QtQuick.Controls
import "Library.js" as Library

// The Colorfly C4 Pro's software on its 2.4" 320 x 240 screen (u = width / 320).
// Rebuilt from the maker's Now Playing photo and 2011-12 reviews (The Register, Headfonia, Head-Fi):
//   everything is amber-gold on black
//   status row: shuffle mark top-left; SRC, SP, EQ and the battery top-right (lit when on)
//   Now Playing: the song's title, then a VU scale (2 / 20 / 200 / 2000 above, -60 .. 0 dB under it)
//               with a red-and-gold needle; a play mark + thin progress line with a red dot, elapsed /
//               total as 00:00:00; BIT and KHZ in big seven-segment digits; the file name along the bottom
//   it powers on into the music folder (a plain folder browser), M opens the settings,
//   return goes up a level, the note key steps through the EQ presets, SRC switches upsampling
// The menus aren't in any photo, so they're drawn in the same gold-on-black language.
Item {
    id: c4
    property var prefs
    property var models: []
    property var currentModel
    property var finish
    signal modelPicked(string id)
    signal colorPicked(string name)

    readonly property real u: width / 320
    readonly property string face: "DejaVu Sans"
    readonly property color gold: "#e6c560"
    readonly property color dim: "#8b7633"
    readonly property color faint: "#3d3418"
    readonly property color red: "#e8262c"
    readonly property bool invertKeys: false
    clip: true

    // ---------- the firmware's own settings (kept in squelch.conf) ----------
    readonly property var eqs: ["Normal", "Bass", "Classical", "Rock", "Pop", "Jazz"]
    readonly property string eq: prefs.c4Eq || "Normal"
    readonly property bool src: !!prefs.c4Src
    readonly property bool microWatts: prefs.c4Meter === "Micro Watts"
    readonly property int bright: Math.max(1, Math.min(5, prefs.c4Bright || 5))
    function cycleEq() {
        const i = eqs.indexOf(eq)
        prefs.c4Eq = eqs[(i + 1) % eqs.length]
        toast("EQ  " + prefs.c4Eq)
    }
    function toggleSrc() {
        prefs.c4Src = !prefs.c4Src
        toast(prefs.c4Src ? "SRC  24 bit / 192 kHz" : "SRC  off")
    }

    // ---------- what Main / the keys call ----------
    function cur() { return stack.currentItem }
    function tick(d) { if (cur() && cur().tick) cur().tick(d) }
    function side(d) { key(d > 0 ? "right" : "left") }
    function select() { key("ok") }
    function back() { key("back") }
    function playPause() { player.playPause() }
    function home() { stack.pop(null) }
    function push(comp, props) { stack.push(comp, props || {}) }
    function showVolume() { toast("VOL  " + Math.round(player.volume * 100)) }
    function key(name) {
        const p = cur()
        if (name === "eq") { cycleEq(); return }
        if (name === "src") { toggleSrc(); return }
        if (name === "menu") {               // M: settings, or close them again
            if (p && p.isSettings) { while (stack.depth > 1 && cur().isSettings) stack.pop() }
            else push(listPage, { kind: "settings", title: "Settings", isSettings: true })
            return
        }
        if (p && p.key && p.key(name)) return
        if (name === "back" || name === "left") { if (stack.depth > 1) stack.pop() }
    }
    function openPage(name) {
        if (name === "nowplaying") push(nowPlaying)
        else if (name === "settings") key("menu")
        else if (name === "players") push(listPage, { kind: "players", title: "Players" })
        else if (name === "playlists") push(listPage, { kind: "playlists", title: "Playlists" })
        else if (name === "songs") push(listPage, { kind: "songs", title: "Songs" })
    }

    property int libRev: 0
    Connections {
        target: spotify
        function onLibraryChanged() { c4.libRev++ }
        function onTracksReady(key) { c4.libRev++ }
        function onChanged() { c4.libRev++ }
        function onNotice(text) { c4.push(messagePage, { title: "Spotify", body: text }) }
    }
    Connections { target: player; function onPlayersListChanged() { c4.libRev++ } }
    readonly property var nav: ({
        open: (kind, arg, title) => c4.push(listPage, { kind: kind, arg: arg, title: title || "" }),
        message: (t, h, b) => c4.push(messagePage, { title: h || t || "", body: b }),
        nowPlaying: () => c4.push(nowPlaying),
        spotifySettings: () => c4.push(listPage, { kind: "spotify", title: "Spotify" }),
    })
    function hms(t) {
        t = Math.max(0, Math.floor(t || 0))
        const h = Math.floor(t / 3600), m = Math.floor(t / 60) % 60, s = t % 60
        const two = n => (n < 10 ? "0" : "") + n
        return two(h) + ":" + two(m) + ":" + two(s)
    }
    readonly property string playModeName: player.loop === "Track" ? "Repeat One"
                                         : player.loop === "Playlist" ? (player.shuffle ? "Shuffle All" : "Repeat All")
                                         : player.shuffle ? "Shuffle" : "Normal"
    function cyclePlayMode() {
        // Normal -> Repeat All -> Repeat One -> Shuffle -> Normal
        const m = playModeName
        if (m === "Normal") { player.cycleLoop() }                                 // -> Playlist
        else if (m === "Repeat All") { player.cycleLoop() }                        // -> Track
        else if (m === "Repeat One") { player.cycleLoop(); if (!player.shuffle) player.toggleShuffle() } // -> None + shuffle
        else { if (player.shuffle) player.toggleShuffle(); if (player.loop !== "None") player.cycleLoop() }
    }

    function itemsFor(kind, arg) {
        libRev
        if (kind === "root") {
            const l = []
            if (player.hasTrack) l.push({ label: "Now Playing", icon: "play", action: () => c4.push(nowPlaying) })
            return l.concat([
                { label: "Playlists", icon: "folder", chevron: true, action: () => nav.open("playlists", null, "Playlists") },
                { label: "Artists", icon: "folder", chevron: true, action: () => nav.open("artists", null, "Artists") },
                { label: "Albums", icon: "folder", chevron: true, action: () => nav.open("albums", null, "Albums") },
                { label: "Songs", icon: "folder", chevron: true, action: () => nav.open("songs", null, "Songs") },
                { label: "Players", icon: "folder", chevron: true, action: () => nav.open("players", null, "Players") },
            ])
        }
        if (kind === "settings") return [
            { label: "Play Mode", value: () => c4.playModeName, action: () => c4.cyclePlayMode() },
            { label: "EQ", value: () => c4.eq, action: () => c4.cycleEq() },
            { label: "SRC", value: () => c4.src ? "24 / 192" : "Off", action: () => c4.toggleSrc() },
            { label: "Meter", value: () => c4.microWatts ? "Micro Watts" : "Decibels",
              action: () => c4.prefs.c4Meter = c4.microWatts ? "Decibels" : "Micro Watts" },
            { label: "Brightness", value: () => "▮".repeat(c4.bright) + "▯".repeat(5 - c4.bright),
              action: () => c4.prefs.c4Bright = c4.bright % 5 + 1 },
            { label: "Spotify", chevron: true, action: () => nav.open("spotify", null, "Spotify") },
            { label: "Players", chevron: true, action: () => nav.open("players", null, "Players") },
            { label: "Model", chevron: true, action: () => nav.open("models", null, "Model") },
            { label: "Colour", chevron: true, action: () => nav.open("colors", null, "Colour") },
            { label: "Key Click", value: () => c4.prefs.clicker ? "On" : "Off", action: () => c4.prefs.clicker = !c4.prefs.clicker },
            { label: "Cover Cache", value: () => imageCache.size,
              action: () => { imageCache.clear(); nav.message("Cover Cache", "Cover Cache", "Saved covers were deleted. They download again as you browse.") } },
            { label: "System Info", chevron: true, action: () => nav.message("System Info", "System Info",
                "Pocket HiFi C4 Pro look-alike, running Squelch.\nThe EQ and SRC keys change what the screen shows; "
                + "the sound itself comes from your Spotify / music app.") },
        ]
        if (kind === "players") {
            const list = player.players
            if (list.length === 0) return [{ label: "No music apps open" }]
            return list.map(p => ({ label: p.label, sub: p.title || "", check: () => player.current === p.id,
                                    action: () => { player.choose(p.id); c4.push(nowPlaying) } }))
        }
        if (kind === "models") return models.map(m => ({ label: m.name, check: () => currentModel.id === m.id, action: () => modelPicked(m.id) }))
        if (kind === "colors") return currentModel.colors.map(c => ({ label: c.name, check: () => prefs.color === c.name, action: () => colorPicked(c.name) }))
        if (kind === "spotify") return Library.settings(spotify, nav)
        return Library.items(spotify, kind, arg, nav)
    }

    // ---------- the screen ----------
    Rectangle { anchors.fill: parent; color: "black" }

    // the status row, on every page
    Item {
        id: status
        z: 5
        width: parent.width; height: 26 * c4.u
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0; color: "#1d1d1b" }
                GradientStop { position: 1; color: "#000000" }
            }
        }
        Text {      // shuffle mark
            x: 14 * c4.u; anchors.verticalCenter: parent.verticalCenter
            text: player.loop === "Track" ? "↻1" : player.loop === "Playlist" && !player.shuffle ? "↻" : "⤮"
            color: player.shuffle || player.loop !== "None" ? c4.gold : c4.faint
            font.family: c4.face; font.pixelSize: 11 * c4.u; font.bold: true
        }
        Row {
            anchors.right: parent.right; anchors.rightMargin: 12 * c4.u
            anchors.verticalCenter: parent.verticalCenter
            spacing: 9 * c4.u
            Repeater {
                model: [{ t: "SRC", on: c4.src }, { t: "SP", on: false }, { t: "EQ", on: c4.eq !== "Normal" }]
                Text {
                    required property var modelData
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData.t
                    color: modelData.on ? c4.gold : c4.dim
                    opacity: modelData.on ? 1 : 0.7
                    font.family: c4.face; font.pixelSize: 8 * c4.u
                }
            }
            Item {      // battery
                anchors.verticalCenter: parent.verticalCenter
                width: 16 * c4.u; height: 8 * c4.u
                Rectangle {
                    width: parent.width - 2 * c4.u; height: parent.height
                    radius: 1.2 * c4.u
                    color: "transparent"; border.width: Math.max(1, c4.u); border.color: c4.gold
                    Rectangle {
                        x: 1.8 * c4.u; y: 1.8 * c4.u
                        height: parent.height - 3.6 * c4.u
                        width: (parent.width - 3.6 * c4.u) * (battery.present ? battery.level / 100 : 1)
                        color: c4.gold
                    }
                }
                Rectangle { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; width: 1.6 * c4.u; height: 3.6 * c4.u; color: c4.gold }
            }
        }
    }

    StackView {
        id: stack
        anchors.fill: parent
        initialItem: listPage
        pushEnter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 140 } }
        pushExit: Transition { NumberAnimation { property: "opacity"; from: 1; to: 0; duration: 100 } }
        popEnter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 140 } }
        popExit: Transition { NumberAnimation { property: "opacity"; from: 1; to: 0; duration: 100 } }
    }

    // brightness: five steps, like the real one
    Rectangle { anchors.fill: parent; z: 20; color: "black"; opacity: (5 - c4.bright) * 0.13 }

    // a short message in a gold box (EQ, SRC, volume)
    function toast(t) { toastText.text = t; toastBox.opacity = 1; toastTimer.restart() }
    Rectangle {
        id: toastBox
        z: 10
        anchors.centerIn: parent
        width: toastText.implicitWidth + 30 * c4.u; height: 30 * c4.u
        radius: 3 * c4.u
        color: "#0c0b07"
        border.width: Math.max(1, c4.u); border.color: c4.gold
        opacity: 0
        Behavior on opacity { NumberAnimation { duration: 160 } }
        Text {
            id: toastText
            anchors.centerIn: parent
            color: c4.gold
            font.family: c4.face; font.pixelSize: 12 * c4.u; font.bold: true
        }
        Timer { id: toastTimer; interval: 1300; onTriggered: toastBox.opacity = 0 }
    }

    // ---------- a folder / menu list ----------
    Component {
        id: listPage
        Item {
            id: lp
            property string kind: "root"
            property var arg
            property string title: "Music"
            property bool isSettings: false
            readonly property var items: c4.itemsFor(kind, arg)
            property int sel: 0
            readonly property real rowH: 23 * c4.u
            function tick(d) {
                if (items.length === 0) return
                sel = Math.max(0, Math.min(items.length - 1, sel + d))
                list.positionViewAtIndex(sel, ListView.Contain)
            }
            function key(name) {
                if (name === "up") { tick(-1); return true }
                if (name === "down") { tick(1); return true }
                if (name === "ok" || name === "right") { const it = items[sel]; if (it && it.action) it.action(); return true }
                return false
            }
            onItemsChanged: if (sel >= items.length) sel = Math.max(0, items.length - 1)

            // the folder's name and where you are in it
            Item {
                y: 26 * c4.u
                width: parent.width; height: 22 * c4.u
                Text {
                    x: 14 * c4.u; anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 80 * c4.u
                    elide: Text.ElideRight
                    text: lp.title
                    color: c4.gold
                    font.family: c4.face; font.pixelSize: 12 * c4.u; font.bold: true
                }
                Text {
                    anchors.right: parent.right; anchors.rightMargin: 14 * c4.u
                    anchors.verticalCenter: parent.verticalCenter
                    visible: lp.items.length > 1
                    text: (lp.sel + 1) + "/" + lp.items.length
                    color: c4.dim
                    font.family: c4.face; font.pixelSize: 9 * c4.u; font.bold: true
                }
                Rectangle {     // a fine rule with the same fade as the Now Playing divider
                    anchors.bottom: parent.bottom
                    x: 10 * c4.u; width: parent.width - 20 * c4.u; height: Math.max(1, c4.u * 0.8)
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: "transparent" }
                        GradientStop { position: 0.5; color: c4.dim }
                        GradientStop { position: 1; color: "transparent" }
                    }
                }
            }
            ListView {
                id: list
                x: 8 * c4.u; y: 52 * c4.u
                width: parent.width - 20 * c4.u; height: parent.height - y - 6 * c4.u
                clip: true
                model: lp.items
                currentIndex: lp.sel
                highlightFollowsCurrentItem: false
                boundsBehavior: Flickable.StopAtBounds
                delegate: Item {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property bool on: index === lp.sel
                    width: list.width; height: lp.rowH
                    Rectangle {     // the selection: a dark metal bar with a gold edge
                        anchors.fill: parent
                        visible: row.on
                        radius: 2 * c4.u
                        gradient: Gradient {
                            GradientStop { position: 0; color: "#3b382f" }
                            GradientStop { position: 0.5; color: "#24221c" }
                            GradientStop { position: 1; color: "#141310" }
                        }
                        border.width: Math.max(1, c4.u * 0.7); border.color: "#6e5e2a"
                    }
                    Text {      // folder / note mark
                        id: mark
                        x: 7 * c4.u; anchors.verticalCenter: parent.verticalCenter
                        width: 12 * c4.u
                        text: row.modelData.check ? (row.modelData.check() ? "✓" : "")
                              : row.modelData.icon === "play" ? "▶"
                              : row.modelData.chevron || row.modelData.icon === "folder" ? "■"
                              : row.modelData.value ? "•" : "♪"
                        color: row.on ? c4.gold : c4.dim
                        font.family: c4.face
                        font.pixelSize: (text === "■" ? 7 : 10) * c4.u
                    }
                    Text {
                        x: 22 * c4.u; anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - x - (val.visible ? val.implicitWidth + 14 * c4.u : 10 * c4.u)
                        elide: Text.ElideRight
                        text: row.modelData.label + (row.modelData.sub ? "  ·  " + row.modelData.sub : "")
                        color: row.on ? c4.gold : Qt.darker(c4.gold, 1.45)
                        font.family: c4.face; font.pixelSize: 12 * c4.u
                    }
                    Text {
                        id: val
                        visible: !!row.modelData.value || !!row.modelData.chevron
                        anchors.right: parent.right; anchors.rightMargin: 7 * c4.u
                        anchors.verticalCenter: parent.verticalCenter
                        text: row.modelData.value ? row.modelData.value() : "›"
                        color: row.on ? c4.gold : c4.dim
                        font.family: c4.face; font.pixelSize: (row.modelData.value ? 10 : 14) * c4.u
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: { lp.sel = row.index; const it = lp.items[row.index]; if (it && it.action) it.action() }
                    }
                }
            }
            Rectangle {     // scroll bar
                visible: list.contentHeight > list.height
                anchors.right: parent.right; anchors.rightMargin: 5 * c4.u
                y: list.y + list.visibleArea.yPosition * list.height
                width: 2 * c4.u; height: Math.max(8 * c4.u, list.visibleArea.heightRatio * list.height)
                radius: c4.u
                color: c4.dim
            }
        }
    }

    // ---------- a message ----------
    Component {
        id: messagePage
        Item {
            property string title
            property string body
            Text {
                x: 14 * c4.u; y: 30 * c4.u
                text: parent.title
                color: c4.gold
                font.family: c4.face; font.pixelSize: 12 * c4.u; font.bold: true
            }
            Text {
                x: 14 * c4.u; y: 56 * c4.u
                width: parent.width - 28 * c4.u
                wrapMode: Text.WordWrap
                text: parent.body
                color: Qt.darker(c4.gold, 1.2)
                font.family: c4.face; font.pixelSize: 11 * c4.u
                lineHeight: 1.15
            }
        }
    }

    // ---------- seven-segment digits (BIT / KHZ) ----------
    component Seg7: Canvas {
        id: seg
        property string text: ""
        property color color: c4.gold
        property real digitH: 20 * c4.u
        readonly property real digitW: digitH * 0.52
        readonly property real gap: digitH * 0.16
        width: { let w = 0; for (const ch of text) w += ch === "." ? digitH * 0.22 : digitW + gap; return w }
        height: digitH
        onTextChanged: requestPaint()
        onColorChanged: requestPaint()
        onWidthChanged: requestPaint()
        onPaint: {
            const c = getContext("2d")
            c.reset()
            c.fillStyle = color
            const W = digitW, H = digitH, t = H * 0.12, sk = H * 0.1     // thickness, italic lean
            //   a
            // f   b
            //   g
            // e   c
            //   d
            const map = { "0": "abcdef", "1": "bc", "2": "abged", "3": "abgcd", "4": "fgbc", "5": "afgcd",
                          "6": "afgedc", "7": "abc", "8": "abcdefg", "9": "abcdfg", "-": "g", " ": "" }
            const lean = y => sk * (1 - y / H)
            const hseg = (x, y) => {
                c.beginPath()
                const x0 = x + t * 0.55, x1 = x + W - t * 0.55
                c.moveTo(x0 + lean(y), y); c.lineTo(x0 + t * 0.5 + lean(y - t / 2), y - t / 2)
                c.lineTo(x1 - t * 0.5 + lean(y - t / 2), y - t / 2); c.lineTo(x1 + lean(y), y)
                c.lineTo(x1 - t * 0.5 + lean(y + t / 2), y + t / 2); c.lineTo(x0 + t * 0.5 + lean(y + t / 2), y + t / 2)
                c.closePath(); c.fill()
            }
            const vseg = (x, y0, y1) => {
                c.beginPath()
                const a = y0 + t * 0.55, b = y1 - t * 0.55
                c.moveTo(x + lean(a), a); c.lineTo(x + t / 2 + lean(a + t / 2), a + t / 2)
                c.lineTo(x + t / 2 + lean(b - t / 2), b - t / 2); c.lineTo(x + lean(b), b)
                c.lineTo(x - t / 2 + lean(b - t / 2), b - t / 2); c.lineTo(x - t / 2 + lean(a + t / 2), a + t / 2)
                c.closePath(); c.fill()
            }
            let x = 0
            for (const ch of text) {
                if (ch === ".") {
                    c.fillRect(x + lean(H) - t * 0.1, H - t, t, t)
                    x += H * 0.22
                    continue
                }
                const segs = map[ch] || ""
                const top = t / 2, mid = H / 2, bot = H - t / 2, l = x + t / 2, r = x + W - t / 2
                if (segs.includes("a")) hseg(x, top)
                if (segs.includes("g")) hseg(x, mid)
                if (segs.includes("d")) hseg(x, bot)
                if (segs.includes("f")) vseg(l, top, mid)
                if (segs.includes("b")) vseg(r, top, mid)
                if (segs.includes("e")) vseg(l, mid, bot)
                if (segs.includes("c")) vseg(r, mid, bot)
                x += W + gap
            }
        }
    }

    // ---------- Now Playing ----------
    Component {
        id: nowPlaying
        Item {
            id: np
            readonly property bool isNowPlaying: true
            // up / down: the meter, the cover, the lyrics
            property string view: "meter"
            readonly property var views: ["meter", "cover", "lyrics"]
            function key(name) {
                if (name === "ok") { player.playPause(); return true }
                if (name === "right") { player.next(); return true }
                if (name === "left") { player.previous(); return true }
                if (name === "up" || name === "down") {
                    const i = views.indexOf(view)
                    view = views[(i + (name === "down" ? 1 : views.length - 1)) % views.length]
                    return true
                }
                return false
            }
            function tick(d) {      // the mouse wheel: volume, the slider follows
                if (view === "lyrics" && !lyrics.synced) { lyricsView.scroll(d); return }
                player.changeVolume(-d * 0.03)
                c4.showVolume()
            }
            // the needle needs the sound's level: cava runs only while this shows and music plays
            readonly property bool metering: view === "meter" && player.playing && StackView.status === StackView.Active
            onMeteringChanged: meter.active = metering
            Component.onDestruction: meter.active = false

            readonly property string bits: c4.src ? "24" : "16"
            readonly property string khz: c4.src ? "192" : "44.1"

            // the song's title, centred under the status row
            Text {
                y: 33 * c4.u
                x: 14 * c4.u; width: parent.width - 28 * c4.u
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                visible: np.view !== "cover"
                text: player.title || "No song"
                color: c4.gold
                font.family: c4.face; font.pixelSize: 12 * c4.u
            }

            // --- the meter ---
            Item {
                id: vu
                visible: np.view === "meter"
                anchors.fill: parent
                readonly property real x0: 35 * c4.u
                readonly property real x1: 268 * c4.u
                readonly property real base: 84 * c4.u
                readonly property var upper: c4.microWatts ? ["0.05", "0.1", "0.5", "1.0", "5.0", "10", "50", "100"]
                                                           : ["2", "20", "200", "2000"]
                Text {
                    visible: c4.microWatts
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 49 * c4.u
                    text: "MICRO WATTS"
                    color: c4.dim
                    font.family: c4.face; font.pixelSize: 6.5 * c4.u; font.bold: true
                }
                Repeater {      // the upper numbers
                    model: vu.upper
                    Text {
                        required property var modelData
                        required property int index
                        x: vu.x0 + (vu.x1 - vu.x0) * index / (vu.upper.length - 1) - width / 2
                        y: 57 * c4.u
                        text: modelData
                        color: c4.gold
                        font.family: c4.face; font.pixelSize: 7.5 * c4.u
                    }
                }
                Repeater {      // ticks: tall at the numbers, short between
                    model: 61
                    Rectangle {
                        required property int index
                        readonly property bool major: index % 20 === 0 || (c4.microWatts && index % Math.round(60 / 7) === 0) || index === 60
                        x: vu.x0 + (vu.x1 - vu.x0) * index / 60 - width / 2
                        width: Math.max(1, 1.4 * c4.u)
                        height: (major ? 16 : 7) * c4.u
                        y: vu.base - height
                        color: c4.gold
                    }
                }
                Rectangle { x: vu.x0; y: vu.base - 4 * c4.u; width: vu.x1 - vu.x0; height: Math.max(1, 1.2 * c4.u); color: c4.gold }
                Repeater {      // -60 .. 0 dB
                    model: 7
                    Text {
                        required property int index
                        x: vu.x0 + (vu.x1 - vu.x0) * index / 6 - width / 2
                        y: 88 * c4.u
                        text: String(-60 + index * 10)
                        color: c4.gold
                        font.family: c4.face; font.pixelSize: 7.5 * c4.u
                    }
                }
                Text {
                    visible: c4.microWatts
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 99 * c4.u
                    text: "DECIBELS"
                    color: c4.dim
                    font.family: c4.face; font.pixelSize: 6.5 * c4.u; font.bold: true
                }
                // the needle: red over gold; -60 dB at rest, follows the music's level while it plays
                readonly property real db: np.metering ? -60 + 60 * Math.pow(meter.level, 0.8) : -60
                Item {
                    id: needle
                    x: vu.x0 + (vu.x1 - vu.x0) * (vu.db + 60) / 60 - width / 2
                    Behavior on x { SmoothedAnimation { velocity: 900 * c4.u } }
                    y: (c4.microWatts ? 108 : 101) * c4.u
                    width: 2.6 * c4.u; height: 22 * c4.u
                    Rectangle { width: parent.width; height: parent.height / 2; color: c4.red }
                    Rectangle { y: parent.height / 2; width: parent.width; height: parent.height / 2; color: c4.gold }
                }
            }

            // --- the cover (not on the real one: the art it would never show) ---
            Item {
                visible: np.view === "cover"
                anchors.fill: parent
                Rectangle {
                    x: 14 * c4.u; y: 32 * c4.u
                    width: 92 * c4.u; height: width
                    color: "#15130d"
                    border.width: Math.max(1, c4.u); border.color: c4.faint
                    Image {
                        anchors.fill: parent; anchors.margins: Math.max(1, c4.u)
                        source: player.artUrl
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        sourceSize: Qt.size(200, 200)
                    }
                }
                Column {
                    x: 116 * c4.u; y: 38 * c4.u
                    width: parent.width - x - 14 * c4.u
                    spacing: 5 * c4.u
                    Text { width: parent.width; elide: Text.ElideRight; text: player.title || "No song"; color: c4.gold; font.family: c4.face; font.pixelSize: 13 * c4.u; font.bold: true }
                    Text { width: parent.width; elide: Text.ElideRight; text: player.artist; color: Qt.darker(c4.gold, 1.2); font.family: c4.face; font.pixelSize: 11 * c4.u }
                    Text { width: parent.width; elide: Text.ElideRight; text: player.album; color: c4.dim; font.family: c4.face; font.pixelSize: 10 * c4.u }
                    Text { text: "EQ  " + c4.eq; color: c4.dim; font.family: c4.face; font.pixelSize: 8 * c4.u; font.bold: true; topPadding: 6 * c4.u }
                }
            }

            // --- the lyrics ---
            LyricsView {
                id: lyricsView
                visible: np.view === "lyrics"
                x: 14 * c4.u; y: 52 * c4.u
                width: parent.width - 28 * c4.u; height: 76 * c4.u
                u: c4.u
                font: c4.face
                textColor: c4.gold
                dimColor: c4.faint
                size: 11
            }

            // the divider: a soft grey sheen
            Rectangle {
                y: 128 * c4.u
                x: 20 * c4.u; width: parent.width - 40 * c4.u; height: 6 * c4.u
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "transparent" }
                    GradientStop { position: 0.5; color: "#3a3936" }
                    GradientStop { position: 1; color: "transparent" }
                }
                Rectangle {
                    anchors.top: parent.bottom
                    width: parent.width; height: 6 * c4.u
                    gradient: Gradient {
                        GradientStop { position: 0; color: Qt.rgba(0.12, 0.12, 0.11, 0.8) }
                        GradientStop { position: 1; color: "transparent" }
                    }
                }
            }

            // play mark + progress line with a red dot
            Text {
                x: 22 * c4.u; y: 141 * c4.u
                text: player.playing ? "▶" : "❙❙"
                color: c4.gold
                font.family: c4.face; font.pixelSize: (player.playing ? 9 : 6) * c4.u
            }
            Item {
                id: bar
                x: 41 * c4.u; y: 146 * c4.u
                width: 82 * c4.u; height: 2 * c4.u
                readonly property real frac: player.length > 0 ? Math.min(1, player.position / player.length) : 0
                Rectangle { anchors.fill: parent; color: c4.faint }
                Rectangle { width: parent.width * bar.frac; height: parent.height; color: c4.gold }
                Rectangle {
                    x: parent.width * bar.frac - width / 2; anchors.verticalCenter: parent.verticalCenter
                    width: 5.5 * c4.u; height: width; radius: width / 2
                    color: c4.red
                }
            }
            Text {
                x: 27 * c4.u; y: 156 * c4.u
                text: c4.hms(player.position) + "/" + c4.hms(player.length)
                color: c4.gold
                font.family: "DejaVu Sans Mono"; font.bold: true; font.pixelSize: 8 * c4.u
            }

            // BIT and KHZ
            Text { x: 194 * c4.u; y: 137 * c4.u; text: "BIT"; color: c4.gold; font.family: c4.face; font.pixelSize: 7.5 * c4.u; font.bold: true }
            Seg7 { x: 194 * c4.u; y: 149 * c4.u; text: np.bits; digitH: 19 * c4.u }
            Text { x: 245 * c4.u; y: 137 * c4.u; text: "KHZ"; color: c4.gold; font.family: c4.face; font.pixelSize: 7.5 * c4.u; font.bold: true }
            Seg7 { x: 245 * c4.u; y: 149 * c4.u; text: np.khz; digitH: 19 * c4.u }

            // the "file name": artist.album, as the real one shows the file
            Text {
                y: 181 * c4.u
                x: 24 * c4.u; width: parent.width - 48 * c4.u
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideMiddle
                text: [player.artist, player.album].filter(s => !!s).join(" · ")
                color: c4.gold
                font.family: c4.face; font.pixelSize: 10 * c4.u
            }
            Text {
                y: 203 * c4.u
                anchors.horizontalCenter: parent.horizontalCenter
                text: player.currentLabel
                color: c4.dim
                font.family: c4.face; font.pixelSize: 7.5 * c4.u
            }
            MouseArea {     // click the screen: play / pause
                anchors.fill: parent; z: -1
                onClicked: player.playPause()
            }
        }
    }
}
