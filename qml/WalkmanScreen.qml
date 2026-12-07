import QtQuick
import QtQuick.Controls
import QtQuick.Shapes
import "Library.js" as Library

// Sony Walkman A50 software (NW-A55; the KINGDOM HEARTS III edition runs the same), laid out from Sony's
// Help Guide pictures and product shots, in its own 480 x 800 units (u = width / 480):
//   Playback: status row (play state, ◢ volume 000-120, battery), big square cover, times + track count,
//   a thin seek line, title / artist / album, ⇄ ⏮ ⏯ ⏭ ↻ in circles, and the four keys every screen has:
//   ↶ back · now playing · library · toolbox (options).
//   Library: four function circles, a 2 x 4 grid of categories with page dots, a mini player.
//   Lists: a title, rows with name / artist, the codec over the length, and "•••".
// Flick the playback screen down for the library (as on the player).
Item {
    id: wm
    property var prefs
    property var models: []
    property var currentModel
    property var finish
    signal modelPicked(string id)
    signal colorPicked(string name)

    readonly property real u: width / 480
    readonly property string sans: "Source Sans 3"
    readonly property string icons: "Material Symbols Rounded"
    // KINGDOM HEARTS III edition: a skin of its own (not on the real player - just nicer), after Nomura's KH1-era
    // watercolours: pale sky, soft clouds, sketchbook paper, blue ink, a hand-lettered title, Sora flying past the
    // big heart; the cover floats as a polaroid, light motes drift up. Settings > Theme turns it off.
    readonly property bool kh: !!finish && finish.ui === "kh" && !!prefs && prefs.khTheme
    readonly property color gold: "#e2b23c"
    readonly property color goldHi: "#fbe7a1"
    readonly property string serif: "Caveat"
    readonly property string hand: "Caveat"
    // night: light ink on dark slate paper under a midnight watercolour sky
    readonly property color navy: "#e8eefb"        // the ink (text, lines) - light on the dark paper
    readonly property color skyInk: "#7fb4f0"
    readonly property color paper: "#152342"
    readonly property color deep: "#0a1226"         // outlines / shadows
    readonly property color ink: kh ? navy : "#ffffff"
    readonly property color grey: kh ? "#4f73a8" : "#a6a6a6"
    readonly property color chrome: kh ? navy : ink        // status row + bottom keys
    readonly property color line: kh ? Qt.rgba(0.5, 0.7, 0.94, 0.22) : "#2e2e2e"
    readonly property color hi: kh ? "#22386a" : "#3c3c3c"          // a pressed / chosen tile
    readonly property bool invertKeys: false

    // ---------- what Main calls ----------
    function tick(d) {}
    function select() {}
    function back() { if (stack.depth > 1) stack.pop() }
    function home() { stack.pop(null) }
    function push(c, p) { stack.push(c, p || {}) }
    function message(title, heading, body) { push(messagePage, { title: title, body: (heading ? heading + "\n\n" : "") + body }) }
    function openPage(name) {
        if (name === "nowplaying") home()
        else if (name === "settings") push(settingsPage)
        else if (name === "players") push(playersPage)
        else if (name === "library" || name === "music") openLibrary()
        else if (name === "songs") nav.open("songs", null, "All Songs")
        else if (name === "playlists") nav.open("playlists", null, "Playlists")
        else if (name === "spotify") push(spotifyPage)
        else if (name === "models") { push(settingsPage); push(modelsPage) }
    }
    function showVolume() { vol.show() }
    function openLibrary() { push(kh ? khLibrary : libraryPage) }
    onKhChanged: { stack.clear(StackView.Immediate); stack.push(kh ? khPlayback : playback, {}, StackView.Immediate) }
    function volume(d) { player.changeVolume(d * 0.04); showVolume() }

    function fmt(t) {
        t = Math.max(0, Math.floor(t))
        return String(Math.floor(t / 60)).padStart(2, "0") + ":" + String(t % 60).padStart(2, "0")
    }
    // the Walkman's volume runs 0-120, shown with three digits
    readonly property string volText: String(Math.round(player.volume * 120)).padStart(3, "0")

    // ---------- library ----------
    property int libRev: 0
    Connections {
        target: spotify
        function onLibraryChanged() { wm.libRev++ }
        function onTracksReady(key) { wm.libRev++ }
        function onChanged() { wm.libRev++ }
        function onNotice(text) { wm.message("Spotify", "Can't play", text) }
    }
    readonly property var nav: ({
        open: (kind, arg, title) => wm.push(listPage, { kind: kind, arg: arg, title: title }),
        message: (t, h, b) => wm.message(t, h, b),
        nowPlaying: () => wm.home(),
        spotifySettings: () => wm.push(spotifyPage),
    })

    Rectangle { anchors.fill: parent; color: "black" }
    KhBackdrop { anchors.fill: parent; visible: wm.kh }

    // ---------- building blocks ----------
    component Icon: Text {
        property string name: ""
        property real size: 30
        property bool filled: true
        text: name
        color: wm.ink
        font.family: wm.icons; font.pixelSize: size * wm.u
        font.variableAxes: ({ "FILL": filled ? 1 : 0 })
        renderType: Text.CurveRendering
    }
    // a thin white ring with a glyph in it (⏮ ⏯ ⏭, and the library's function buttons)
    component Ring: Item {
        id: rg
        property real d: 70
        property string icon: ""
        property string label: ""          // text instead of an icon (DAC)
        property real glyph: 0.5
        property real stroke: 2
        signal clicked()
        width: d * wm.u; height: width
        Rectangle {
            anchors.fill: parent; radius: width / 2
            color: rgArea.pressed ? Qt.rgba(1, 1, 1, 0.18) : "transparent"
            border.width: rg.stroke * wm.u; border.color: wm.ink
        }
        Icon { visible: !rg.label; anchors.centerIn: parent; name: rg.icon; size: rg.d * rg.glyph }
        Text {
            visible: !!rg.label
            anchors.centerIn: parent
            text: rg.label; color: wm.ink
            font.family: wm.sans; font.bold: true; font.pixelSize: rg.d * 0.3 * wm.u
        }
        MouseArea { id: rgArea; anchors.fill: parent; anchors.margins: -6 * wm.u; cursorShape: Qt.PointingHandCursor; onClicked: rg.clicked() }
    }
    component Tap: Item {      // a plain icon that takes clicks
        id: tp
        property string icon: ""
        property real size: 34
        property color color: wm.ink
        property bool filled: false
        signal clicked()
        width: 64 * wm.u; height: 56 * wm.u
        Icon { anchors.centerIn: parent; name: tp.icon; size: tp.size; color: tp.color; filled: tp.filled; opacity: tpArea.pressed ? 0.5 : 1 }
        MouseArea { id: tpArea; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: tp.clicked() }
    }

    // status row: play state · ◢ volume · battery
    component StatusRow: Item {
        width: parent ? parent.width : 0
        height: 40 * wm.u
        Icon { x: 12 * wm.u; anchors.verticalCenter: parent.verticalCenter; name: player.playing ? "play_arrow" : "pause"; size: 28; color: wm.chrome }
        Row {
            x: 196 * wm.u
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4 * wm.u
            Shape {     // ◢
                width: 14 * wm.u; height: 14 * wm.u
                anchors.verticalCenter: parent.verticalCenter
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: wm.chrome; strokeColor: "transparent"
                    PathPolyline { path: [Qt.point(0, 14 * wm.u), Qt.point(14 * wm.u, 0), Qt.point(14 * wm.u, 14 * wm.u), Qt.point(0, 14 * wm.u)] }
                }
            }
            Text { text: wm.volText; color: wm.chrome; font.family: wm.sans; font.pixelSize: 22 * wm.u; anchors.verticalCenter: parent.verticalCenter }
        }
        Item {      // battery: an outline with up to three slanted bars
            x: parent.width - 66 * wm.u
            anchors.verticalCenter: parent.verticalCenter
            width: 46 * wm.u; height: 22 * wm.u
            Rectangle {
                width: parent.width - 4 * wm.u; height: parent.height
                color: "transparent"; border.width: 2.2 * wm.u; border.color: wm.chrome; radius: 2 * wm.u
                Row {
                    anchors.centerIn: parent
                    spacing: 3 * wm.u
                    Repeater {
                        model: 3
                        Rectangle {
                            required property int index
                            width: 8 * wm.u; height: 13 * wm.u
                            color: wm.chrome
                            visible: !battery.present || battery.level > index * 33
                            transform: Matrix4x4 { matrix: Qt.matrix4x4(1, -0.35, 0, 2 * wm.u, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }
                        }
                    }
                }
            }
            Rectangle { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; width: 3 * wm.u; height: 9 * wm.u; color: wm.chrome }
        }
    }

    // the four keys at the bottom of every screen
    component KeyRow: Item {
        width: parent ? parent.width : 0
        height: 60 * wm.u
        anchors.bottom: parent ? parent.bottom : undefined
        Tap { x: 60 * wm.u - width / 2; anchors.verticalCenter: parent.verticalCenter; icon: "undo"; size: 34; color: wm.chrome; onClicked: wm.back() }
        Item {      // go to playback: a filled screen with ▶ and a small return arrow
            x: 180 * wm.u - width / 2; width: 64 * wm.u; height: parent.height
            Rectangle {
                anchors.centerIn: parent; anchors.horizontalCenterOffset: -4 * wm.u; anchors.verticalCenterOffset: -3 * wm.u
                width: 30 * wm.u; height: 22 * wm.u; color: wm.chrome
                opacity: npArea.pressed ? 0.5 : 1
                Shape {
                    anchors.centerIn: parent; width: 10 * wm.u; height: 12 * wm.u
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath { fillColor: "black"; strokeColor: "transparent"
                        PathPolyline { path: [Qt.point(0, 0), Qt.point(10 * wm.u, 6 * wm.u), Qt.point(0, 12 * wm.u), Qt.point(0, 0)] } }
                }
            }
            Icon { x: parent.width / 2 + 6 * wm.u; y: parent.height / 2 + 1 * wm.u; name: "subdirectory_arrow_left"; size: 16; rotation: 180; color: wm.chrome }
            MouseArea { id: npArea; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: wm.home() }
        }
        Tap { x: 305 * wm.u - width / 2; anchors.verticalCenter: parent.verticalCenter; icon: "view_week"; size: 34; filled: false; color: wm.chrome; onClicked: wm.openLibrary() }
        Tap { x: 425 * wm.u - width / 2; anchors.verticalCenter: parent.verticalCenter; icon: "home_repair_service"; size: 34; filled: true; color: wm.chrome; onClicked: wm.push(settingsPage) }
    }

    // ⇄ ⏮ ⏯ ⏭ ↻
    component Transport: Item {
        id: tr
        property real big: 102
        property real small: 82
        width: parent ? parent.width : 0
        height: big * wm.u
        Tap {
            x: 31 * wm.u - width / 2; anchors.verticalCenter: parent.verticalCenter; size: 30
            icon: player.shuffle ? "shuffle" : "shuffle"
            color: player.shuffle ? wm.ink : wm.grey
            onClicked: player.toggleShuffle()
        }
        Ring { x: 120 * wm.u - width / 2; anchors.verticalCenter: parent.verticalCenter; d: tr.small; icon: "skip_previous"; onClicked: player.previous() }
        Ring { x: 240 * wm.u - width / 2; anchors.verticalCenter: parent.verticalCenter; d: tr.big; glyph: 0.55; icon: player.playing ? "pause" : "play_arrow"; onClicked: player.playPause() }
        Ring { x: 360 * wm.u - width / 2; anchors.verticalCenter: parent.verticalCenter; d: tr.small; icon: "skip_next"; onClicked: player.next() }
        Tap {
            x: 446 * wm.u - width / 2; anchors.verticalCenter: parent.verticalCenter; size: 30
            icon: player.loop === "Track" ? "repeat_one" : "repeat"
            color: player.loop !== "None" ? wm.ink : wm.grey
            onClicked: player.cycleLoop()
        }
    }

    // ================= KINGDOM HEARTS skin (KH1 watercolour) =================
    // watercolour sky: a pale blue wash, soft painted clouds, paper grain
    component KhBackdrop: Canvas {
        onWidthChanged: requestPaint()
        onVisibleChanged: if (visible) requestPaint()
        onPaint: {
            const c = getContext("2d"); c.reset()
            const w = width, h = height, u = wm.u
            const g = c.createLinearGradient(0, 0, 0, h)
            g.addColorStop(0, "#1b3270"); g.addColorStop(0.4, "#11214d"); g.addColorStop(0.8, "#0b1530"); g.addColorStop(1, "#070c1c")
            c.fillStyle = g; c.fillRect(0, 0, w, h)
            let s = 29
            const rnd = () => { s = (s * 16807) % 2147483647; return s / 2147483647 }
            // clouds: clusters of soft white puffs
            for (const [cx, cy, sc] of [[0.18, 0.12, 1.1], [0.82, 0.22, 0.9], [0.3, 0.42, 1.3], [0.78, 0.55, 1.0], [0.12, 0.7, 0.8], [0.6, 0.82, 1.2]]) {
                for (let k = 0; k < 14; k++) {
                    const x = w * cx + (rnd() - 0.5) * 150 * u * sc, y = h * cy + (rnd() - 0.5) * 50 * u * sc, r = (26 + rnd() * 40) * u * sc
                    const rg = c.createRadialGradient(x, y, 0, x, y, r)
                    rg.addColorStop(0, "rgba(150,180,240,0.10)"); rg.addColorStop(1, "rgba(150,180,240,0)")
                    c.fillStyle = rg; c.beginPath(); c.arc(x, y, r, 0, Math.PI * 2); c.fill()
                }
            }
            // watercolour blooms + paper grain
            for (let k = 0; k < 8; k++) {
                const x = rnd() * w, y = rnd() * h * 0.7, r = (40 + rnd() * 90) * u
                const rg = c.createRadialGradient(x, y, 0, x, y, r)
                rg.addColorStop(0, "rgba(90,140,230,0.14)"); rg.addColorStop(1, "rgba(90,140,230,0)")
                c.fillStyle = rg; c.beginPath(); c.arc(x, y, r, 0, Math.PI * 2); c.fill()
            }
            for (let k = 0; k < w * h / 60; k++) {
                c.fillStyle = rnd() < 0.5 ? "rgba(255,255,255,0.025)" : "rgba(0,0,0,0.05)"
                c.fillRect(rnd() * w, rnd() * h, 1.2, 1.2)
            }
            for (let k = 0; k < 70; k++) {       // stars
                c.globalAlpha = 0.3 + rnd() * 0.6
                c.fillStyle = rnd() < 0.25 ? "#fbe7a1" : "#ffffff"
                const r = (0.5 + rnd() * 1.3) * u
                c.beginPath(); c.arc(rnd() * w, rnd() * h * 0.8, r, 0, Math.PI * 2); c.fill()
            }
            c.globalAlpha = 1
        }
    }
    // every page paints its own background, so a page left behind by a page change can never show through
    component PageBack: Item {
        anchors.fill: parent
        z: -1
        Rectangle { anchors.fill: parent; color: "black" }
        KhBackdrop { anchors.fill: parent; visible: wm.kh }
    }
    component GoldRule: Canvas {        // a hand-drawn ink underline
        height: 6 * wm.u
        onWidthChanged: requestPaint()
        onPaint: {
            const c = getContext("2d"); c.reset()
            c.strokeStyle = wm.navy; c.lineWidth = 2 * wm.u; c.lineCap = "round"
            c.beginPath()
            for (let x = 0; x <= width; x += 6) c.lineTo(x, height / 2 + Math.sin(x * 0.05) * 1.2 * wm.u)
            c.stroke()
            c.globalAlpha = 0.35; c.beginPath()
            for (let x = 8; x <= width - 20; x += 6) c.lineTo(x, height / 2 + 2.2 * wm.u + Math.sin(x * 0.07 + 1) * wm.u)
            c.stroke()
        }
    }
    component Crown: Shape {            // the three-point crown, in ink
        property color fill: wm.gold
        width: 26 * wm.u; height: 20 * wm.u
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: parent.fill; strokeColor: wm.deep; strokeWidth: Math.max(1, 1.4 * wm.u); joinStyle: ShapePath.RoundJoin
            PathSvg { path: "M 0 " + 6 * wm.u + " L " + 7 * wm.u + " " + 12 * wm.u + " L " + 13 * wm.u + " 0 L " + 19 * wm.u + " " + 12 * wm.u + " L " + 26 * wm.u + " " + 6 * wm.u
                            + " L " + 23 * wm.u + " " + 20 * wm.u + " L " + 3 * wm.u + " " + 20 * wm.u + " Z" }
        }
    }
    component CommandBar: Item {        // a sheet of sketchbook paper (list rows, cards)
        id: cb
        property bool lit: false
        property real tilt: 0
        rotation: tilt
        Rectangle { anchors.fill: parent; anchors.topMargin: 3 * wm.u; anchors.leftMargin: 2 * wm.u; radius: 8 * wm.u; color: Qt.rgba(0, 0, 0, 0.35) }
        Rectangle {
            anchors.fill: parent; anchors.bottomMargin: 2 * wm.u
            radius: 8 * wm.u
            color: cb.lit ? "#22386a" : Qt.rgba(0.08, 0.14, 0.26, 0.88)
            border.width: Math.max(1, 1.5 * wm.u); border.color: cb.lit ? wm.skyInk : Qt.rgba(0.5, 0.7, 0.94, 0.3)
        }
    }
    component Bubble: Item {            // a white bubble key with a blue rim
        id: bb
        property real d: 80
        property string icon: ""
        signal clicked()
        width: d * wm.u; height: width
        Rectangle { anchors.centerIn: parent; width: parent.width * 1.3; height: width; radius: width / 2; color: wm.skyInk; opacity: 0.12 }
        Rectangle {
            anchors.fill: parent; radius: width / 2
            border.width: Math.max(1, 2.4 * wm.u); border.color: wm.skyInk
            gradient: Gradient {
                GradientStop { position: 0; color: bbArea.pressed ? "#20366c" : "#2f4c8f" }
                GradientStop { position: 1; color: "#111d3d" }
            }
            Rectangle { x: parent.width * 0.2; y: parent.height * 0.1; width: parent.width * 0.6; height: parent.height * 0.3; radius: height / 2; color: "white"; opacity: 0.16 }
        }
        Icon { anchors.centerIn: parent; name: bb.icon; size: bb.d * 0.5; color: wm.navy; filled: true }
        MouseArea { id: bbArea; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: bb.clicked() }
    }
    component Motes: Item {             // light motes drifting up (only while music plays)
        id: motes
        Repeater {
            model: 10
            Rectangle {
                id: mote
                required property int index
                readonly property real seed: (index * 0.6180339) % 1
                x: motes.width * seed; y: motes.height
                width: (3 + (index % 3) * 2) * wm.u; height: width; radius: width / 2
                color: index % 3 ? "white" : "#fff2c0"
                opacity: 0
                SequentialAnimation on y {
                    running: player.playing && motes.visible; loops: Animation.Infinite
                    PauseAnimation { duration: mote.index * 700 }
                    NumberAnimation { from: motes.height; to: -20; duration: 7000 + mote.index * 600; easing.type: Easing.InOutSine }
                }
                SequentialAnimation on opacity {
                    running: player.playing && motes.visible; loops: Animation.Infinite
                    PauseAnimation { duration: mote.index * 700 }
                    NumberAnimation { from: 0; to: 0.9; duration: 1600 }
                    NumberAnimation { from: 0.9; to: 0; duration: 5400 + mote.index * 600 }
                }
            }
        }
    }

    Component {
        id: khPlayback
        Item {
            id: kp
            property bool lyricsOn: false
            PageBack {}
            // the scene: Sora flying past the heart, fading into the page
            Image {
                id: scene
                width: parent.width; height: parent.height
                verticalAlignment: Image.AlignTop
                source: wm.kh ? extras + "kh/sora-flight.jpg" : ""
                fillMode: Image.PreserveAspectCrop; smooth: true; mipmap: true
                opacity: kp.lyricsOn ? 0.35 : 1
                Behavior on opacity { NumberAnimation { duration: 300 } }
            }
            Rectangle {
                width: parent.width; height: 560 * wm.u
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.rgba(0.04, 0.07, 0.15, 0.45) }
                    GradientStop { position: 0.12; color: Qt.rgba(0.04, 0.07, 0.15, 0.1) }
                    GradientStop { position: 0.72; color: Qt.rgba(0.04, 0.07, 0.15, 0.15) }
                    GradientStop { position: 1; color: Qt.rgba(0.08, 0.14, 0.26, 0.9) }
                }
            }
            Motes { width: parent.width; height: 520 * wm.u }
            LyricsView {
                visible: kp.lyricsOn
                x: 24 * wm.u; y: 60 * wm.u; width: parent.width - 48 * wm.u; height: 330 * wm.u
                u: wm.u; font: wm.sans; textColor: "white"; dimColor: Qt.rgba(1, 1, 1, 0.55); size: 26; clickable: true
            }
            Rectangle { width: parent.width; height: 40 * wm.u; color: Qt.rgba(0.04, 0.07, 0.15, 0.6) }
            StatusRow {}
            // the page, with a soft hand-cut top edge
            Shape {
                y: 462 * wm.u
                width: parent.width; height: parent.height - y
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: wm.paper; strokeColor: Qt.rgba(0.5, 0.7, 0.94, 0.55); strokeWidth: Math.max(1, 1.6 * wm.u)
                    PathSvg {
                        path: {
                            const w = kp.width, u = wm.u
                            let d = "M 0 " + 18 * u
                            for (let x = 0; x <= w; x += 24 * u) d += " Q " + (x + 12 * u) + " " + (8 + Math.sin(x * 0.03) * 6) * u + " " + (x + 24 * u) + " " + (14 + Math.cos(x * 0.05) * 5) * u
                            return d + " L " + w + " " + (800 * u) + " L 0 " + (800 * u) + " Z"
                        }
                    }
                }
            }
            // the cover: a polaroid floating on the page's edge
            Item {
                id: polaroid
                x: 26 * wm.u; y: 352 * wm.u
                width: 186 * wm.u; height: 212 * wm.u
                rotation: -5
                property real bob: 0
                transform: Translate { y: polaroid.bob }
                SequentialAnimation on bob {
                    running: player.playing; loops: Animation.Infinite
                    NumberAnimation { from: 0; to: -5 * wm.u; duration: 1900; easing.type: Easing.InOutSine }
                    NumberAnimation { from: -5 * wm.u; to: 0; duration: 1900; easing.type: Easing.InOutSine }
                }
                Rectangle { anchors.fill: parent; anchors.margins: -2 * wm.u; anchors.topMargin: 6 * wm.u; anchors.leftMargin: 4 * wm.u; color: Qt.rgba(0, 0, 0, 0.45); radius: 3 * wm.u }
                Rectangle { anchors.fill: parent; color: "#e4e9f4"; radius: 2 * wm.u; border.width: 1; border.color: Qt.rgba(0, 0, 0, 0.2) }
                Rectangle {
                    x: 10 * wm.u; y: 10 * wm.u; width: parent.width - 20 * wm.u; height: width
                    color: "#1d2f5a"
                    Icon { anchors.centerIn: parent; visible: khArt.status !== Image.Ready; name: "music_note"; size: 80; color: wm.skyInk }
                    Image {
                        id: khArt
                        anchors.fill: parent
                        source: player.artUrl; sourceSize: Qt.size(400, 400)
                        fillMode: Image.PreserveAspectCrop; asynchronous: true; mipmap: true
                    }
                }
                Crown { anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 24 * wm.u; scale: 0.8 }
                MouseArea { anchors.fill: parent; onClicked: kp.lyricsOn = !kp.lyricsOn }
            }
            // the song, in hand lettering
            Column {
                x: 228 * wm.u; y: 492 * wm.u
                width: parent.width - x - 18 * wm.u
                Text { width: parent.width; elide: Text.ElideRight; maximumLineCount: 2; wrapMode: Text.Wrap; text: player.title || "Nothing playing"; color: wm.navy; font.family: wm.hand; font.weight: Font.Bold; font.pixelSize: 38 * wm.u; lineHeight: 0.85 }
                Text { width: parent.width; elide: Text.ElideRight; text: player.artist; color: wm.skyInk; font.family: wm.hand; font.pixelSize: 28 * wm.u }
            }
            // where it is: an ink line with the crown riding it
            Item {
                id: inkLine
                x: 30 * wm.u; y: 598 * wm.u
                width: parent.width - 60 * wm.u; height: 20 * wm.u
                readonly property real f: player.length > 0 ? Math.min(1, player.position / player.length) : 0
                Canvas {
                    anchors.fill: parent
                    property real f: inkLine.f
                    onFChanged: requestPaint()
                    onWidthChanged: requestPaint()
                    onPaint: {
                        const c = getContext("2d"); c.reset()
                        const y = height / 2, w = width, u = wm.u
                        c.lineCap = "round"
                        c.strokeStyle = "rgba(127,180,240,0.25)"; c.lineWidth = 3 * u
                        c.beginPath(); for (let x = 0; x <= w; x += 5) c.lineTo(x, y + Math.sin(x * 0.04) * 1.5 * u); c.stroke()
                        c.strokeStyle = wm.navy; c.lineWidth = 3.4 * u
                        c.beginPath(); for (let x = 0; x <= w * f; x += 5) c.lineTo(x, y + Math.sin(x * 0.04) * 1.5 * u); c.stroke()
                    }
                }
                Crown { x: inkLine.width * inkLine.f - width / 2; y: -10 * wm.u; scale: 0.75 }
                MouseArea {
                    anchors.fill: parent; anchors.margins: -10 * wm.u
                    onClicked: m => { if (player.length > 0) player.seekTo(Math.max(0, Math.min(1, (m.x - 10 * wm.u) / inkLine.width)) * player.length) }
                }
                Text { y: 18 * wm.u; text: wm.fmt(player.position); color: wm.grey; font.family: wm.hand; font.pixelSize: 22 * wm.u }
                Text { y: 18 * wm.u; anchors.right: parent.right; text: wm.fmt(player.length); color: wm.grey; font.family: wm.hand; font.pixelSize: 22 * wm.u }
            }
            Item {
                width: parent.width; y: 640 * wm.u; height: 96 * wm.u
                Tap { x: 30 * wm.u - width / 2 + 10 * wm.u; anchors.verticalCenter: parent.verticalCenter; icon: "shuffle"; size: 30; color: player.shuffle ? wm.navy : Qt.rgba(0.91, 0.93, 0.98, 0.35); onClicked: player.toggleShuffle() }
                Bubble { x: 140 * wm.u - width / 2; anchors.verticalCenter: parent.verticalCenter; d: 62; icon: "skip_previous"; onClicked: player.previous() }
                Bubble { x: 240 * wm.u - width / 2; anchors.verticalCenter: parent.verticalCenter; d: 88; icon: player.playing ? "pause" : "play_arrow"; onClicked: player.playPause() }
                Bubble { x: 340 * wm.u - width / 2; anchors.verticalCenter: parent.verticalCenter; d: 62; icon: "skip_next"; onClicked: player.next() }
                Tap { x: 450 * wm.u - width / 2 - 10 * wm.u; anchors.verticalCenter: parent.verticalCenter; icon: player.loop === "Track" ? "repeat_one" : "repeat"; size: 30; color: player.loop !== "None" ? wm.navy : Qt.rgba(0.91, 0.93, 0.98, 0.35); onClicked: player.cycleLoop() }
            }
            KeyRow {}
            DragHandler {
                target: null
                yAxis.enabled: true; xAxis.enabled: false
                onActiveChanged: if (!active && centroid.position.y - centroid.pressPosition.y > 80 * wm.u) wm.openLibrary()
            }
        }
    }

    Component {
        id: khLibrary
        Item {
            PageBack {}
            StatusRow {}
            Crown { x: 26 * wm.u; y: 60 * wm.u }
            Text { x: 60 * wm.u; y: 40 * wm.u; text: "Library"; color: wm.navy; font.family: wm.hand; font.weight: Font.Bold; font.pixelSize: 52 * wm.u }
            GoldRule { x: 24 * wm.u; y: 102 * wm.u; width: 220 * wm.u }
            GridView {
                id: cards
                x: 16 * wm.u; y: 120 * wm.u
                width: parent.width - 32 * wm.u; height: 470 * wm.u
                cellWidth: width / 2; cellHeight: 76 * wm.u
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: wm.categories
                delegate: Item {
                    required property var modelData
                    required property int index
                    width: cards.cellWidth; height: cards.cellHeight
                    CommandBar {
                        anchors.fill: parent; anchors.margins: 7 * wm.u
                        tilt: [-1.4, 1, 0.6, -0.8, 1.3, -1.1][parent.index % 6]
                        lit: cardArea.pressed || cardArea.containsMouse
                        Icon { x: 14 * wm.u; anchors.verticalCenter: parent.verticalCenter; visible: !parent.parent.modelData.hr; name: parent.parent.modelData.icon || ""; size: 28; color: wm.skyInk }
                        Text { x: 12 * wm.u; anchors.verticalCenter: parent.verticalCenter; visible: !!parent.parent.modelData.hr; text: "HR"; color: wm.skyInk; font.family: wm.sans; font.bold: true; font.pixelSize: 18 * wm.u }
                        Text { x: 50 * wm.u; anchors.verticalCenter: parent.verticalCenter; text: parent.parent.modelData.label; color: wm.navy; font.family: wm.hand; font.weight: Font.Bold; font.pixelSize: 27 * wm.u }
                    }
                    MouseArea { id: cardArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: parent.modelData.go() }
                }
            }
            // now playing, on a strip of paper
            CommandBar {
                x: 18 * wm.u; y: 604 * wm.u; width: parent.width - 36 * wm.u; height: 124 * wm.u
                tilt: -0.6
                Rectangle {
                    id: miniArt
                    x: 12 * wm.u; anchors.verticalCenter: parent.verticalCenter
                    width: 84 * wm.u; height: width; color: "#e4e9f4"; border.width: 1; border.color: Qt.rgba(0, 0, 0, 0.3)
                    rotation: -4
                    Image { anchors.fill: parent; anchors.margins: 5 * wm.u; source: player.artUrl; sourceSize: Qt.size(160, 160); fillMode: Image.PreserveAspectCrop; asynchronous: true }
                    MouseArea { anchors.fill: parent; onClicked: wm.home() }
                }
                Text {
                    anchors.left: miniArt.right; anchors.leftMargin: 14 * wm.u; anchors.right: parent.right; anchors.rightMargin: 12 * wm.u
                    y: 10 * wm.u; elide: Text.ElideRight
                    text: player.title || "Nothing playing"; color: wm.navy; font.family: wm.hand; font.weight: Font.Bold; font.pixelSize: 30 * wm.u
                    MouseArea { anchors.fill: parent; onClicked: wm.home() }
                }
                Row {
                    anchors.left: miniArt.right; anchors.leftMargin: 30 * wm.u
                    y: 52 * wm.u
                    spacing: 18 * wm.u
                    Bubble { anchors.verticalCenter: parent.verticalCenter; d: 48; icon: "skip_previous"; onClicked: player.previous() }
                    Bubble { anchors.verticalCenter: parent.verticalCenter; d: 62; icon: player.playing ? "pause" : "play_arrow"; onClicked: player.playPause() }
                    Bubble { anchors.verticalCenter: parent.verticalCenter; d: 48; icon: "skip_next"; onClicked: player.next() }
                }
            }
            KeyRow {}
        }
    }

    // ---------- playback ----------
    Component {
        id: playback
        Item {
            id: pb
            property bool lyricsOn: false
            PageBack {}
            StatusRow { id: pbStatus }
            Item {
                id: cover
                x: 40 * wm.u; y: 42 * wm.u
                width: 400 * wm.u; height: width
                Rectangle {
                    anchors.fill: parent; color: "#1b1b1b"; visible: art.status !== Image.Ready || pb.lyricsOn
                    Icon { anchors.centerIn: parent; visible: !pb.lyricsOn; name: "music_note"; size: 120; color: "#444444" }
                }
                Image {
                    id: art
                    anchors.fill: parent
                    visible: !pb.lyricsOn
                    source: player.artUrl; sourceSize: Qt.size(600, 600)
                    fillMode: Image.PreserveAspectCrop; asynchronous: true; mipmap: true
                }
                LyricsView {
                    visible: pb.lyricsOn
                    anchors.fill: parent; anchors.margins: 16 * wm.u
                    u: wm.u; font: wm.sans; textColor: "white"; dimColor: Qt.rgba(1, 1, 1, 0.4); size: 26; clickable: true
                }
                MouseArea { anchors.fill: parent; z: -1; onClicked: pb.lyricsOn = !pb.lyricsOn }
            }
            // times, the track count, the seek line
            Item {
                id: times
                x: 17 * wm.u; y: 452 * wm.u
                width: parent.width - 34 * wm.u; height: 26 * wm.u
                Text { text: wm.fmt(player.position); color: wm.ink; font.family: wm.sans; font.pixelSize: 22 * wm.u }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: player.hasTrack ? "1/1" : "0/0"; color: wm.grey; font.family: wm.sans; font.pixelSize: 22 * wm.u
                }
                Text { anchors.right: parent.right; text: wm.fmt(player.length); color: wm.ink; font.family: wm.sans; font.pixelSize: 22 * wm.u }
            }
            Item {
                id: seek
                x: 17 * wm.u; y: 482 * wm.u
                width: parent.width - 34 * wm.u; height: 12 * wm.u
                readonly property real f: player.length > 0 ? Math.min(1, player.position / player.length) : 0
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 2 * wm.u; color: "#4a4a4a" }
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width * seek.f; height: 2 * wm.u; color: wm.ink }
                Rectangle { anchors.verticalCenter: parent.verticalCenter; x: parent.width * seek.f - width / 2; width: 10 * wm.u; height: width; radius: width / 2; color: wm.ink }
                MouseArea {
                    anchors.fill: parent; anchors.margins: -10 * wm.u
                    onClicked: m => { if (player.length > 0) player.seekTo(Math.max(0, Math.min(1, (m.x - 10 * wm.u) / seek.width)) * player.length) }
                }
            }
            // title / artist / album, with the lyrics icon and the quality badge beside the album
            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 500 * wm.u
                width: parent.width - 120 * wm.u
                Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: player.title || "No track"; color: wm.ink; font.family: wm.sans; font.pixelSize: 34 * wm.u }
                Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: player.artist; color: wm.grey; font.family: wm.sans; font.pixelSize: 27 * wm.u }
                Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: player.album; color: wm.grey; font.family: wm.sans; font.pixelSize: 27 * wm.u }
            }
            Tap { x: 6 * wm.u; y: 562 * wm.u; icon: "lyrics"; size: 30; color: pb.lyricsOn ? wm.ink : wm.grey; onClicked: pb.lyricsOn = !pb.lyricsOn }
            Rectangle {     // quality badge (the player shows HR for hi-res; Spotify streams are 320k)
                x: parent.width - 56 * wm.u; y: 576 * wm.u
                width: 40 * wm.u; height: 26 * wm.u; radius: 3 * wm.u
                color: "transparent"; border.width: 1.6 * wm.u; border.color: wm.grey
                Text { anchors.centerIn: parent; text: "320"; color: wm.grey; font.family: wm.sans; font.bold: true; font.pixelSize: 15 * wm.u }
            }
            Transport { y: 622 * wm.u }
            KeyRow {}
            // flick down = library (as on the player)
            DragHandler {
                target: null
                yAxis.enabled: true; xAxis.enabled: false
                onActiveChanged: if (!active && centroid.position.y - centroid.pressPosition.y > 80 * wm.u) wm.openLibrary()
            }
        }
    }

    // ---------- library ----------
    readonly property var categories: [
        { icon: "music_note", label: "All Songs", go: () => nav.open("songs", null, "All Songs") },
        { icon: "album", label: "Album", go: () => wm.push(albumsPage) },
        { icon: "person", label: "Artist", go: () => nav.open("artists", null, "Artist") },
        { icon: "library_music", label: "Genre", go: () => wm.message("Genre", "", "Spotify doesn't share genres for your songs.") },
        { icon: "calendar_month", label: "Release Year", go: () => wm.message("Release Year", "", "Spotify's library list doesn't include release years yet.") },
        { icon: "history_edu", label: "Composer", go: () => wm.message("Composer", "", "Spotify doesn't list composers.") },
        { icon: "playlist_play", label: "Playlists", go: () => nav.open("playlists", null, "Playlists") },
        { hr: true, label: "Hi-Res", go: () => wm.message("Hi-Res", "", "Spotify streams at 320 kbps, so nothing here is Hi-Res.") },
        // page 2
        { icon: "speaker_group", label: "Players", go: () => wm.push(playersPage) },
        { icon: "cloud", label: "Spotify", go: () => wm.push(spotifyPage) },
        { icon: "bookmark", label: "Bookmarks", go: () => nav.open("songs", null, "Bookmarks") },
        { icon: "folder", label: "Folder", go: () => wm.message("Folder", "", "Folders are for files on the player; Squelch plays your streaming library.") },
    ]
    Component {
        id: libraryPage
        Item {
            id: lib
            PageBack {}
            StatusRow {}
            Row {       // function buttons: FM radio, language study, USB-DAC, Bluetooth receiver
                x: 34 * wm.u; y: 50 * wm.u
                spacing: 34 * wm.u
                Ring { d: 66; stroke: 2.4; icon: "radio"; glyph: 0.45; onClicked: wm.message("FM Radio", "", "Squelch has no radio tuner.") }
                Ring { d: 66; stroke: 2.4; icon: "chat"; glyph: 0.45; onClicked: wm.message("Language Study", "", "Not on Squelch.") }
                Ring { d: 66; stroke: 2.4; label: "DAC"; onClicked: wm.message("USB-DAC", "", "Squelch is a remote; your computer is already the DAC.") }
                Ring { d: 66; stroke: 2.4; icon: "smartphone"; glyph: 0.45; onClicked: wm.push(playersPage) }
            }
            ListView {
                id: pages
                x: 14 * wm.u; y: 132 * wm.u
                width: parent.width - 28 * wm.u; height: 4 * 70 * wm.u
                orientation: ListView.Horizontal
                snapMode: ListView.SnapOneItem
                highlightRangeMode: ListView.StrictlyEnforceRange
                boundsBehavior: Flickable.StopAtBounds
                clip: true
                model: Math.ceil(wm.categories.length / 8)
                delegate: Grid {
                    required property int index
                    width: pages.width; height: pages.height
                    columns: 2
                    Repeater {
                        model: wm.categories.slice(index * 8, index * 8 + 8)
                        Rectangle {
                            required property var modelData
                            width: pages.width / 2; height: 70 * wm.u
                            color: catArea.pressed ? wm.hi : "transparent"
                            Icon { visible: !parent.modelData.hr; x: 14 * wm.u; anchors.verticalCenter: parent.verticalCenter; name: parent.modelData.icon || ""; size: 36 }
                            Rectangle {     // the boxed "HR"
                                visible: !!parent.modelData.hr
                                x: 16 * wm.u; anchors.verticalCenter: parent.verticalCenter
                                width: 32 * wm.u; height: 24 * wm.u; radius: 2 * wm.u
                                color: "transparent"; border.width: 2 * wm.u; border.color: wm.ink
                                Text { anchors.centerIn: parent; text: "HR"; color: wm.ink; font.family: wm.sans; font.bold: true; font.pixelSize: 14 * wm.u }
                            }
                            Text {
                                x: 64 * wm.u; anchors.verticalCenter: parent.verticalCenter
                                text: parent.modelData.label; color: wm.ink
                                font.family: wm.sans; font.pixelSize: 24 * wm.u
                            }
                            MouseArea { id: catArea; anchors.fill: parent; onClicked: parent.modelData.go() }
                        }
                    }
                }
            }
            Row {       // page dots
                anchors.horizontalCenter: parent.horizontalCenter
                y: pages.y + pages.height + 14 * wm.u
                spacing: 10 * wm.u
                Repeater {
                    model: pages.count
                    Rectangle {
                        required property int index
                        width: 8 * wm.u; height: width; radius: width / 2
                        color: index === pages.currentIndex ? wm.ink : "#666666"
                    }
                }
            }
            Rectangle { x: 14 * wm.u; y: 480 * wm.u; width: parent.width - 28 * wm.u; height: 1.5 * wm.u; color: "#5a5a5a" }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 494 * wm.u
                width: parent.width - 60 * wm.u; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                text: player.title || ""; color: wm.ink; font.family: wm.sans; font.pixelSize: 28 * wm.u
                MouseArea { anchors.fill: parent; onClicked: wm.home() }
            }
            Transport { y: 560 * wm.u; big: 96; small: 74 }
            KeyRow {}
        }
    }

    // albums: their own list (Library.js "albums" has no covers; the Walkman's album list shows them)
    Component {
        id: albumsPage
        ListPage {
            title: "Album"
            rows: { wm.libRev; return spotify.signedIn
                    ? spotify.albums().map(a => ({ label: a.name, sub: a.artist, art: a.art, action: () => wm.nav.open("album", a, a.name) }))
                    : Library.items(spotify, "albums", null, wm.nav) }
        }
    }

    Component {
        id: listPage
        ListPage {
            property string kind: ""
            property var arg: null
            rows: { wm.libRev; return Library.items(spotify, kind, arg, wm.nav) }
        }
    }

    // a titled list in the Walkman style
    component ListPage: Item {
        id: lp
        property string title: ""
        property var rows: []
        PageBack {}
        StatusRow { id: lpStatus }
        Text {
            x: 22 * wm.u; y: 50 * wm.u
            width: parent.width - 44 * wm.u; elide: Text.ElideRight
            text: lp.title; color: wm.ink; font.family: wm.kh ? wm.hand : wm.sans; font.weight: wm.kh ? Font.Bold : Font.Normal; font.pixelSize: (wm.kh ? 40 : 28) * wm.u
        }
        GoldRule { visible: wm.kh; x: 22 * wm.u; y: 90 * wm.u; width: parent.width - 44 * wm.u }
        ListView {
            id: lv
            x: 14 * wm.u; y: 96 * wm.u
            width: parent.width - 28 * wm.u
            height: parent.height - y - 66 * wm.u
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: lp.rows
            ScrollIndicator.vertical: ScrollIndicator {}
            delegate: Rectangle {
                id: row
                required property var modelData
                required property int index
                width: lv.width; height: 86 * wm.u
                color: wm.kh ? "transparent" : rowArea.pressed ? wm.hi : "transparent"
                border.width: 0
                Rectangle { anchors.top: parent.top; width: parent.width; height: 1.5 * wm.u; color: wm.line; visible: row.index > 0 && !wm.kh }
                Rectangle {     // a left/right frame, like the player's list box
                    visible: !wm.kh
                    anchors.fill: parent; color: "transparent"; border.width: 1.5 * wm.u; border.color: "#3a3a3a"
                }
                CommandBar {    // KH: each row a sheet of paper, placed by hand
                    visible: wm.kh
                    anchors.fill: parent; anchors.topMargin: 4 * wm.u; anchors.bottomMargin: 4 * wm.u
                    tilt: [-0.5, 0.4, -0.2, 0.5][row.index % 4]
                    lit: rowArea.pressed || rowArea.containsMouse
                }
                Image {
                    id: rowArt
                    visible: !!row.modelData.art
                    x: 10 * wm.u; anchors.verticalCenter: parent.verticalCenter
                    width: 64 * wm.u; height: width
                    source: row.modelData.art || ""; sourceSize: Qt.size(96, 96)
                    fillMode: Image.PreserveAspectCrop; asynchronous: true
                }
                Column {
                    x: row.modelData.art ? 86 * wm.u : 14 * wm.u
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - x - (row.modelData.length ? 140 : 70) * wm.u
                    Text { width: parent.width; elide: Text.ElideRight; text: row.modelData.label || ""; color: wm.ink; font.family: wm.sans; font.pixelSize: 26 * wm.u }
                    Text { visible: !!row.modelData.sub; width: parent.width; elide: Text.ElideRight; text: row.modelData.sub || ""; color: wm.grey; font.family: wm.sans; font.pixelSize: 21 * wm.u }
                }
                Column {        // codec over the length (Spotify streams Ogg Vorbis)
                    visible: !!row.modelData.length
                    anchors.right: dots.left; anchors.rightMargin: 8 * wm.u
                    anchors.verticalCenter: parent.verticalCenter
                    Text { anchors.right: parent.right; text: "OGG"; color: wm.ink; font.family: wm.sans; font.pixelSize: 19 * wm.u }
                    Text { anchors.right: parent.right; text: wm.fmt(row.modelData.length || 0).replace(/^0/, ""); color: wm.ink; font.family: wm.sans; font.pixelSize: 19 * wm.u }
                }
                Text {
                    id: dots
                    visible: !!row.modelData.action
                    anchors.right: parent.right; anchors.rightMargin: 12 * wm.u
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.chevron || row.modelData.check || row.modelData.value ? "" : "•••"
                    color: wm.ink; font.pixelSize: 18 * wm.u; font.letterSpacing: 1 * wm.u
                }
                Text {          // settings rows: their value / a check
                    visible: !!row.modelData.value || !!row.modelData.check
                    anchors.right: parent.right; anchors.rightMargin: 16 * wm.u
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.check ? (row.modelData.check() ? "✓" : "") : row.modelData.value ? row.modelData.value() : ""
                    color: wm.grey; font.family: wm.sans; font.pixelSize: 22 * wm.u
                }
                MouseArea { id: rowArea; anchors.fill: parent; hoverEnabled: wm.kh; onClicked: { if (row.modelData.action) row.modelData.action(); lv.model = Qt.binding(() => lp.rows) } }
            }
        }
        KeyRow {}
    }

    // ---------- toolbox / settings ----------
    Component {
        id: settingsPage
        ListPage {
            title: "Settings"
            rows: { wm.libRev; return [
                { label: "Model", value: () => wm.currentModel.name, action: () => wm.push(modelsPage) },
            ].concat(wm.finish && wm.finish.ui === "kh" ? [
                { label: "Theme", value: () => wm.prefs.khTheme ? "Kingdom Hearts" : "Walkman", action: () => wm.prefs.khTheme = !wm.prefs.khTheme },
            ] : []).concat([
                { label: "Colour", value: () => wm.prefs.color, action: () => wm.push(colorsPage) },
                { label: "Shuffle", value: () => player.shuffle ? "On" : "Off", action: () => player.toggleShuffle() },
                { label: "Repeat", value: () => ({ "None": "Off", "Playlist": "All", "Track": "1 Song" })[player.loop] || "Off", action: () => player.cycleLoop() },
                { label: "Players", value: () => "", action: () => wm.push(playersPage) },
                { label: "Spotify", value: () => spotify.signedIn ? "On" : "Off", action: () => wm.push(spotifyPage) },
                { label: "Cover Cache", value: () => imageCache.size, action: () => { imageCache.clear(); wm.message("Cover Cache", "Cleared", "Covers download again as you browse.") } },
                { label: "About", value: () => "", action: () => wm.message("About", "Squelch", "A music remote dressed as the players you like.\n\nThe side keys work (HOLD locks them). Flick the playback screen down for the library. Right-click the body for model and colour.") },
            ]) }
        }
    }
    Component { id: modelsPage; ListPage { title: "Model"; rows: wm.models.map(m => ({ label: m.name, check: () => wm.currentModel.id === m.id, action: () => wm.modelPicked(m.id) })) } }
    Component { id: colorsPage; ListPage { title: "Colour"; rows: wm.currentModel.colors.map(c => ({ label: c.name, check: () => wm.prefs.color === c.name, action: () => wm.colorPicked(c.name) })) } }
    Component { id: spotifyPage; ListPage { title: "Spotify"; rows: { wm.libRev; return Library.settings(spotify, wm.nav) } } }
    Component {
        id: playersPage
        ListPage {
            title: "Players"
            function build() {
                const l = player.players
                if (l.length === 0) return [{ label: "No music apps open" }]
                return l.map(p => ({ label: p.label, sub: p.title, check: () => player.current === p.id, action: () => { player.choose(p.id); wm.home() } }))
            }
            rows: build()
            Connections { target: player; function onPlayersListChanged() { rows = build() } }
        }
    }
    Component {
        id: messagePage
        Item {
            property string title: ""
            property string body: ""
            PageBack {}
            StatusRow {}
            Text { x: 22 * wm.u; y: 50 * wm.u; text: parent.title; color: wm.ink; font.family: wm.kh ? wm.hand : wm.sans; font.weight: wm.kh ? Font.Bold : Font.Normal; font.pixelSize: (wm.kh ? 40 : 28) * wm.u }
            GoldRule { visible: wm.kh; x: 22 * wm.u; y: 90 * wm.u; width: parent.width - 44 * wm.u }
            Text {
                x: 24 * wm.u; y: 110 * wm.u; width: parent.width - 48 * wm.u
                wrapMode: Text.WordWrap; lineHeight: 1.15
                text: parent.body; color: wm.grey; font.family: wm.sans; font.pixelSize: 24 * wm.u
            }
            KeyRow {}
        }
    }

    StackView {
        id: stack
        anchors.fill: parent
        initialItem: wm.kh ? khPlayback : playback
        pushEnter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 120 } }
        pushExit: Transition { NumberAnimation { property: "opacity"; from: 1; to: 0; duration: 120 } }
        onBusyChanged: if (!busy) for (let i = 0; i < depth - 1; i++) { const it = get(i, StackView.DontLoad); if (it) it.visible = false }
        popEnter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 120 } }
        popExit: Transition { NumberAnimation { property: "opacity"; from: 1; to: 0; duration: 120 } }
    }

    // ---------- volume (side keys) ----------
    Rectangle {
        id: vol
        z: 5
        anchors.horizontalCenter: parent.horizontalCenter
        y: 300 * wm.u
        width: 300 * wm.u; height: 140 * wm.u
        radius: 6 * wm.u
        color: wm.kh ? Qt.rgba(0.08, 0.14, 0.26, 0.96) : Qt.rgba(0.1, 0.1, 0.1, 0.94)
        border.width: 1.5 * wm.u; border.color: wm.kh ? wm.skyInk : "#555555"
        opacity: 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 120 } }
        function show() { opacity = 1; volHide.restart() }
        Timer { id: volHide; interval: 1400; onTriggered: vol.opacity = 0 }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 20 * wm.u
            spacing: 12 * wm.u
            Icon { name: player.volume <= 0.001 ? "volume_off" : "volume_up"; size: 44; anchors.verticalCenter: parent.verticalCenter }
            Text { text: wm.volText; color: wm.ink; font.family: wm.sans; font.pixelSize: 52 * wm.u; anchors.verticalCenter: parent.verticalCenter }
        }
        Rectangle {
            x: 30 * wm.u; y: 100 * wm.u
            width: parent.width - 60 * wm.u; height: 6 * wm.u; radius: height / 2
            color: "#4a4a4a"
            Rectangle {
                width: parent.width * player.volume; height: parent.height; radius: parent.radius
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: wm.kh ? "#2f6be0" : wm.ink }
                    GradientStop { position: 1; color: wm.kh ? "#8fd0ff" : wm.ink }
                }
            }
            Text { visible: wm.kh; anchors.right: parent.left; anchors.rightMargin: 6 * wm.u; anchors.verticalCenter: parent.verticalCenter; text: "♥"; color: wm.skyInk; font.pixelSize: 18 * wm.u }
        }
    }
}
