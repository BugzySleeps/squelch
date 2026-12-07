import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Shapes
import "Library.js" as Library

// The touchscreen players' software, on Android like the real ones:
//   HiBy  -> HiBy Music: library lists, Now Playing over the blurred cover, white controls,
//            tool row, Android's ◀ ● ■ bar
//   iBasso -> the launcher: a wallpaper with frosted "Mango Player" widget + toggle cards;
//            Mango Player itself is dark with orange accents
// Laid out in u = width / 300.
Item {
    id: ts
    property var prefs
    property var models: []
    property var currentModel
    property var finish
    // R4 home: icons + wallpaper slashes take the body's accent (green, orange); the black one stays orange
    readonly property color r4Accent: finish && finish.accent && !finish.dark ? finish.accent : "#f07a2a"
    signal modelPicked(string id)
    signal colorPicked(string name)

    readonly property real u: width / 300
    readonly property string brand: currentModel ? currentModel.brand : "hiby"
    readonly property bool mango: brand === "ibasso"
    // R6 Pro II: HiBy Music's newer look, yellow accents
    readonly property bool r6: !!currentModel && currentModel.home === "r6p2"
    // M500 (Hatsune Miku edition): the collab skin, pale blue-green with pink-red
    readonly property bool miku: !!currentModel && currentModel.home === "m500"
    readonly property color mikuTeal: "#39c5cd"
    readonly property color mikuPink: "#ff4f7b"
    readonly property color accent: mango ? "#ff9a1f" : r6 ? "#f5c22e" : miku ? mikuTeal : "#5aa9ff"
    readonly property bool eva: !!finish && finish.ui === "eva"      // R4 EVA edition
    readonly property color bg: mango ? "#121212" : eva ? "#000000" : "#0f1115"
    readonly property color barInk: eva ? "#f4d77a" : text
    readonly property color surface: mango ? "#1d1d1f" : "#1a1d23"
    readonly property color text: "#f2f3f5"
    readonly property color sub: "#9aa0a8"
    readonly property string sans: miku ? "Outfit" : "Source Sans 3"
    readonly property string icons: "Material Symbols Rounded"
    readonly property bool invertKeys: false
    // the launcher for this model (and finish: the R4 EVA edition has its own)
    readonly property Component homeComp: eva ? evaHome
        : ({ r4: r4Home, r8: r8Home, r6p2: r6Home, m500: mikuHome, dx260: mangoHome, dx320: dx320Home })[currentModel ? currentModel.home : ""] || hibyHome
    // a different launcher (model or EVA colour changed): swap it in at once, no transition (an animated
    // clear + push left the old page drawn under the new home)
    onHomeCompChanged: {
        if (stack.depth === 0) return            // not built yet: initialItem takes the new one
        stack.clear(StackView.Immediate)
        stack.push(homeComp, {}, StackView.Immediate)
    }

    // the wheel-model API, so Main can treat both screens alike
    function tick(d) {}
    function select() {}
    function back() { if (stack.depth > 1) stack.pop() }
    function home() { stack.pop(null) }
    function push(comp, props) { stack.push(comp, props || {}) }
    function message(title, heading, body) { push(messagePage, { title: title, heading: heading, body: body }) }
    function openPage(name) {
        if (name === "nowplaying") push(nowPlaying)
        else if (name === "settings") push(settingsPage)
        else if (name === "players") push(playersPage)
        else if (name === "models") { push(settingsPage); push(modelsPage) }
        else if (name === "spotify") push(spotifyPage)
        else if (name === "songs") library("songs", "Songs")
        else if (name === "playlists") library("playlists", "Playlists")
        else if (name === "library") push(r6 ? r6Library : miku ? mikuLibrary : libraryHome)
    }
    function showVolume() { if (miku) mikuVol.show(); else volToast.show() }
    function volume(d) { player.changeVolume(d * 0.04); showVolume() }

    // ---------- Spotify library ----------
    property int libRev: 0
    property bool wasSignedIn: spotify.signedIn
    Connections {
        target: spotify
        function onLibraryChanged() { ts.libRev++ }
        function onTracksReady(key) { ts.libRev++ }
        function onChanged() { if (spotify.signedIn !== ts.wasSignedIn) { ts.wasSignedIn = spotify.signedIn; ts.libRev++ } }
        function onNotice(text) { ts.message("Spotify", "Can't play", text) }
    }
    readonly property var nav: ({
        open: (kind, arg, title) => ts.push(Library.flowKinds.indexOf(kind) >= 0 ? flowPage : libraryPage,
                                            { kind: kind, arg: arg, title: title }),
        message: (t, h, b) => ts.message(t, h, b),
        nowPlaying: () => ts.push(nowPlaying),
        spotifySettings: () => ts.push(spotifyPage),
    })
    function library(kind, title) { nav.open(kind, null, title) }

    function fmt(t) {
        t = Math.max(0, Math.floor(t))
        const m = Math.floor(t / 60), s = t % 60
        return String(m).padStart(2, "0") + ":" + String(s).padStart(2, "0")
    }

    readonly property var page: stack.currentItem
    // pages say how they want the chrome: wallpaper behind, mini player, see-through bars
    //   backdrop: "art" (launcher wallpaper from the cover), "night" (same, darker), "stripes" (R4's
    //   orange/blue wallpaper), "cover" (Now Playing over the blurred cover)
    readonly property string backdropKind: page ? (page.backdrop || (page.wallpaper ? "art" : page.coverBackdrop ? "cover" : "")) : ""
    readonly property bool onWallpaper: backdropKind === "art" || backdropKind === "night" || backdropKind === "stripes" || backdropKind === "waves" || backdropKind === "sea"
    readonly property bool onCover: backdropKind === "cover"
    readonly property bool onFull: backdropKind === "full"
    readonly property bool gesture: !!currentModel && currentModel.nav === "gesture"

    Rectangle { anchors.fill: parent; color: ts.bg }

    // ---------- backdrops ----------
    // iBasso home: a wallpaper (the playing cover, blown up and blurred; green fields when nothing plays)
    // HiBy Now Playing: the cover, blurred and darkened
    Item {
        id: backdrop
        anchors.fill: parent
        visible: ts.onWallpaper || ts.onCover || ts.onFull
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0; color: ts.onWallpaper ? "#2f4a33" : "#1c1e24" }
                GradientStop { position: 0.5; color: ts.onWallpaper ? "#6b8a58" : "#15171c" }
                GradientStop { position: 1; color: ts.onWallpaper ? "#3b4d40" : "#0e0f12" }
            }
        }
        Image {
            id: backArt
            anchors.fill: parent
            source: player.artUrl
            sourceSize: Qt.size(200, 200)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            visible: false
        }
        MultiEffect {
            anchors.fill: parent
            source: backArt
            visible: backArt.status === Image.Ready
            blurEnabled: true
            blurMax: 64
            blur: 1
            saturation: ts.onCover ? 0.2 : 0.1
        }
        Rectangle {
            anchors.fill: parent
            readonly property real dim: ts.backdropKind === "night" ? 0.55 : ts.onCover ? 0.35 : 0.15
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.rgba(0, 0, 0, parent.dim) }
                GradientStop { position: 1; color: Qt.rgba(0, 0, 0, Math.min(0.85, parent.dim + 0.3)) }
            }
        }
        // R4's stock wallpaper (from the user's photo): dark navy "tech" slabs running down to the right,
        // each with a thin bright-blue top edge and a step in it; accent-coloured slabs in the top-right
        // and bottom corners, a lime stripe, a couple of silver stripes. Drawn in a frame rotated 50°
        // (x = along the slabs, y = across them), in u units.
        Canvas {
            id: techWall
            anchors.fill: parent
            visible: ts.backdropKind === "stripes"
            readonly property color acc: ts.r4Accent
            onAccChanged: requestPaint()
            onWidthChanged: requestPaint()
            onVisibleChanged: if (visible) requestPaint()
            onPaint: {
                const ctx = getContext("2d")
                ctx.reset()
                const u = ts.u
                const g0 = ctx.createLinearGradient(0, 0, 0, height)
                g0.addColorStop(0, "#07080f"); g0.addColorStop(1, "#090b16")
                ctx.fillStyle = g0
                ctx.fillRect(0, 0, width, height)
                ctx.save()
                ctx.scale(u, u)
                ctx.rotate(50 * Math.PI / 180)
                const poly = (pts, fill, edge) => {
                    ctx.beginPath()
                    ctx.moveTo(pts[0][0], pts[0][1])
                    for (let i = 1; i < pts.length; i++) ctx.lineTo(pts[i][0], pts[i][1])
                    ctx.closePath()
                    ctx.fillStyle = fill
                    ctx.fill()
                    if (edge) {      // bright line along the top edge only
                        ctx.beginPath()
                        ctx.moveTo(pts[0][0], pts[0][1])
                        for (let i = 1; i < 4; i++) ctx.lineTo(pts[i][0], pts[i][1])
                        ctx.strokeStyle = edge
                        ctx.lineWidth = 1.1
                        ctx.stroke()
                    }
                }
                // a slab from v0 to v1 whose top edge steps by dv at x = sx
                const slab = (v0, v1, sx, dv, fill, edge, x0, x1) => {
                    x0 = x0 === undefined ? -60 : x0; x1 = x1 === undefined ? 700 : x1
                    poly([[x0, v0], [sx, v0], [sx + 10, v0 + dv], [x1, v0 + dv], [x1, v1], [x0, v1]], fill, edge)
                }
                slab(-205, -150, 270, 9, "#0b0f22", "#22338a")
                slab(-122, -62, 330, -11, "#10152e", "#2a3d94")
                slab(-34, 24, 210, 10, "#0a0e20", "#1f2f7c")
                slab(58, 128, 390, -10, "#11162f", "#30459e")
                slab(168, 228, 300, 12, "#0b0f22", "#213282")
                slab(258, 330, 440, -9, "#0f142c", "#283b90")
                // accent slabs: two big ones across the top-right corner (bright, then deeper),
                // one in the bottom-left corner, a small bar at the bottom right
                const a1 = ctx.createLinearGradient(0, -202, 0, -158)
                a1.addColorStop(0, Qt.lighter(acc, 1.2)); a1.addColorStop(1, acc)
                slab(-202, -158, 205, 6, a1, Qt.lighter(acc, 1.6), 95, 340)
                const a3 = ctx.createLinearGradient(0, -155, 0, -110)
                a3.addColorStop(0, Qt.darker(acc, 1.05)); a3.addColorStop(1, Qt.darker(acc, 1.6))
                slab(-155, -110, 240, 6, a3, Qt.lighter(acc, 1.3), 80, 340)
                const a2 = ctx.createLinearGradient(0, 296, 0, 350)
                a2.addColorStop(0, Qt.darker(acc, 1.6)); a2.addColorStop(1, acc)
                slab(298, 352, 420, 0, a2, Qt.lighter(acc, 1.3), 370, 480)
                slab(158, 171, 545, 0, acc, null, 520, 585)
                // stripes
                slab(-240, -233, 270, 0, "#a4adbf", null, 225, 300)
                slab(-13, -9.5, 200, 0, "#c8f04e", null, 150, 262)
                slab(108, 112, 340, 0, "rgba(205,210,225,0.85)", null, 300, 395)
                slab(150, 153, 360, 0, "rgba(205,210,225,0.7)", null, 335, 420)
                ctx.restore()
                // lime triangle and the accent bar left of the clock (screen-aligned)
                ctx.save()
                ctx.scale(u, u)
                ctx.beginPath()
                ctx.moveTo(112, 300); ctx.lineTo(152, 336); ctx.lineTo(114, 336); ctx.closePath()
                ctx.fillStyle = "#b9e244"; ctx.fill()
                ctx.fillStyle = acc
                ctx.fillRect(34, 50, 4, 34)
                ctx.restore()
            }
        }
    }

    // R6 Pro II's stock wallpaper (review photos): deep violet with flowing bands, each edged by a thin
    // white line, sweeping down to the right
    Canvas {
        id: waveWall
        anchors.fill: parent
        visible: ts.backdropKind === "waves"
        onWidthChanged: requestPaint()
        onVisibleChanged: if (visible) requestPaint()
        onPaint: {
            const c = getContext("2d")
            c.reset()
            const u = ts.u, w = width, h = height
            const g = c.createLinearGradient(0, 0, w, h)
            g.addColorStop(0, "#14063a"); g.addColorStop(0.5, "#3a14a6"); g.addColorStop(1, "#1a0750")
            c.fillStyle = g; c.fillRect(0, 0, w, h)
            const curve = (i, x) => i * 17 * u - 160 * u + x * 0.55
                                    + 34 * u * Math.sin(x / (70 * u) + i * 0.35) + 12 * u * Math.sin(x / (23 * u) + i * 0.9)
            const shades = ["#2a0d85", "#4a1fc4", "#6a2ff0", "#33109c", "#8a4bff", "#22096e", "#5b25dc"]
            for (let i = 0; i < 46; i++) {
                c.beginPath()
                for (let x = 0; x <= w; x += 4 * u) c.lineTo(x, curve(i, x))
                for (let x = w; x >= 0; x -= 4 * u) c.lineTo(x, curve(i + 1, x))
                c.closePath()
                c.fillStyle = shades[(i * 3) % shades.length]
                c.globalAlpha = 0.85
                c.fill()
                c.globalAlpha = 1
                c.beginPath()
                for (let x = 0; x <= w; x += 4 * u) c.lineTo(x, curve(i, x))
                c.strokeStyle = i % 3 === 0 ? "rgba(255,255,255,0.85)" : "rgba(220,200,255,0.45)"
                c.lineWidth = (i % 3 === 0 ? 1.3 : 0.7) * u
                c.stroke()
            }
            // a darker veil at the top for the status bar and clock
            const v = c.createLinearGradient(0, 0, 0, h)
            v.addColorStop(0, "rgba(10,3,30,0.55)"); v.addColorStop(0.3, "rgba(10,3,30,0.1)"); v.addColorStop(1, "rgba(10,3,30,0.2)")
            c.fillStyle = v; c.fillRect(0, 0, w, h)
        }
    }

    // M500 wallpaper. The stock one is the collab illustration (a character on a beach) - not ours to
    // draw, so this keeps its setting: pale sky, glittering sea, a foam line and a glass bubble
    Canvas {
        id: seaWall
        anchors.fill: parent
        visible: ts.backdropKind === "sea" && mikuWalls.length === 0
        onWidthChanged: requestPaint()
        onVisibleChanged: if (visible) requestPaint()
        onPaint: {
            const c = getContext("2d")
            c.reset()
            const u = ts.u, w = width, h = height
            const g = c.createLinearGradient(0, 0, 0, h)
            g.addColorStop(0, "#74c9d4"); g.addColorStop(0.2, "#86d6df"); g.addColorStop(0.55, "#3fc0cf")
            g.addColorStop(0.85, "#4cbfcc"); g.addColorStop(1, "#7fcfd8")
            c.fillStyle = g; c.fillRect(0, 0, w, h)
            // glitter: short bright dashes on the water, denser towards the horizon
            let seed = 7
            const rnd = () => { seed = (seed * 16807) % 2147483647; return seed / 2147483647 }
            for (let i = 0; i < 420; i++) {
                const y = h * (0.12 + 0.6 * Math.pow(rnd(), 1.4)), x = rnd() * w
                c.globalAlpha = 0.25 + 0.6 * rnd()
                c.fillStyle = rnd() < 0.85 ? "#ffffff" : "#c9fbff"
                c.fillRect(x, y, (2 + 8 * rnd()) * u, Math.max(1, 0.8 * u))
            }
            c.globalAlpha = 1
            // foam: white wash curling in from the bottom left
            for (let k = 0; k < 3; k++) {
                c.beginPath()
                c.moveTo(0, h * (0.62 + k * 0.05))
                c.bezierCurveTo(w * 0.3, h * (0.56 + k * 0.05), w * 0.6, h * (0.76 + k * 0.03), w, h * (0.7 + k * 0.05))
                c.lineTo(w, h); c.lineTo(0, h); c.closePath()
                c.fillStyle = k === 2 ? "rgba(250,252,250,0.35)" : "rgba(255,255,255,0.22)"
                c.fill()
            }
            // the glass bubble (upper right), with its rim light and a soft reflection
            const bx = w * 0.72, by = h * 0.3, br = 44 * u
            const bg = c.createRadialGradient(bx - br * 0.3, by - br * 0.35, br * 0.1, bx, by, br)
            bg.addColorStop(0, "rgba(255,255,255,0.55)"); bg.addColorStop(0.6, "rgba(220,250,255,0.18)"); bg.addColorStop(1, "rgba(255,255,255,0.5)")
            c.beginPath(); c.arc(bx, by, br, 0, 2 * Math.PI); c.fillStyle = bg; c.fill()
            c.lineWidth = 1.2 * u; c.strokeStyle = "rgba(255,255,255,0.8)"; c.stroke()
            c.beginPath(); c.arc(bx, by, br * 0.78, Math.PI * 1.1, Math.PI * 1.45)
            c.lineWidth = 3 * u; c.strokeStyle = "rgba(255,255,255,0.7)"; c.stroke()
            // a few pink sparkles
            c.fillStyle = "rgba(255,112,150,0.85)"
            for (const [sx, sy, sr] of [[0.18, 0.2, 2.2], [0.86, 0.12, 1.6], [0.6, 0.48, 1.8], [0.1, 0.55, 1.4]]) {
                c.beginPath(); c.arc(w * sx, h * sy, sr * u, 0, 2 * Math.PI); c.fill()
            }
        }
    }

    // M500: the stock wallpaper (the user's own copies; Settings > Wallpaper picks one)
    Image {
        id: mikuWall
        anchors.fill: parent
        visible: ts.backdropKind === "sea" && mikuWalls.length > 0
        source: mikuWalls.length > 0 ? mikuWalls[Math.max(0, Math.min(mikuWalls.length - 1, ts.prefs.m500Wall))] : ""
        sourceSize: Qt.size(720, 1280)
        fillMode: Image.PreserveAspectCrop
        asynchronous: false
        smooth: true
    }

    // R4 Now Playing: the cover itself, sharp and full-bleed, darkened top and bottom for the text
    Item {
        anchors.fill: parent
        visible: ts.onFull
        Rectangle { anchors.fill: parent; color: "#0d1512" }
        Image {
            id: fullArt
            anchors.fill: parent
            source: ts.onFull ? player.artUrl : ""
            sourceSize: Qt.size(640, 640)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            mipmap: true
        }
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.rgba(0, 0, 0, 0.55) }
                GradientStop { position: 0.16; color: Qt.rgba(0, 0, 0, 0.12) }
                GradientStop { position: 0.5; color: Qt.rgba(0, 0, 0, 0.05) }
                GradientStop { position: 0.68; color: Qt.rgba(0, 0, 0, 0.35) }
                GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.8) }
            }
        }
    }

    // ---------- Android status bar ----------
    Item {
        id: status
        width: parent.width
        height: 20 * ts.u
        z: 3
        property date now: new Date()
        Timer { interval: 15000; running: true; repeat: true; onTriggered: status.now = new Date() }
        Row {
            x: 12 * ts.u
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2 * ts.u
            Text {      // M500: the clock sits on the left, before the volume
                visible: ts.miku
                text: Qt.formatTime(status.now, "hh:mm") + "  "
                color: ts.barInk
                font.family: ts.sans; font.bold: true; font.pixelSize: 10.5 * ts.u
                anchors.verticalCenter: parent.verticalCenter
            }
            Text {
                text: "volume_up"
                color: ts.barInk
                font.family: ts.icons; font.pixelSize: 12 * ts.u
                anchors.verticalCenter: parent.verticalCenter
            }
            Text {
                text: Math.round(player.volume * 100)
                color: ts.barInk
                font.family: ts.sans; font.bold: true; font.pixelSize: 10.5 * ts.u
                anchors.verticalCenter: parent.verticalCenter
            }
            Rectangle {     // R6 Pro II: the amp's class (A / AB) in a little box
                visible: ts.r6
                anchors.verticalCenter: parent.verticalCenter
                width: 11 * ts.u; height: 10 * ts.u; radius: 1.5 * ts.u
                color: "transparent"; border.width: Math.max(1, 0.8 * ts.u); border.color: ts.barInk
                Text { anchors.centerIn: parent; text: "A"; color: ts.barInk; font.family: ts.sans; font.bold: true; font.pixelSize: 8 * ts.u }
            }
        }
        Row {
            anchors.right: parent.right
            anchors.rightMargin: 10 * ts.u
            anchors.verticalCenter: parent.verticalCenter
            spacing: 3 * ts.u
            Text {      // R6 Pro II: the output's sample rate
                visible: ts.r6
                text: "44.1K"
                color: ts.barInk
                font.family: ts.sans; font.bold: true; font.pixelSize: 10 * ts.u
                anchors.verticalCenter: parent.verticalCenter
            }
            Text {
                visible: battery.present
                text: battery.level + "%"
                color: ts.barInk
                font.family: ts.sans; font.pixelSize: 10.5 * ts.u
                anchors.verticalCenter: parent.verticalCenter
            }
            Text {
                visible: battery.present
                text: battery.charging ? "battery_charging_full" : "battery_full"
                rotation: 90
                color: ts.barInk
                font.family: ts.icons; font.pixelSize: 13 * ts.u
                anchors.verticalCenter: parent.verticalCenter
            }
            Text {
                visible: !ts.miku
                text: Qt.formatTime(status.now, "hh:mm")
                color: ts.barInk
                font.family: ts.sans; font.bold: true; font.pixelSize: 10.5 * ts.u
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    // ---------- Android navigation bar: ◀ back, ● home, ■ apps (the players) ----------
    Rectangle {
        id: navBar
        z: 3
        anchors.bottom: parent.bottom
        width: parent.width
        height: (ts.gesture ? 16 : 34) * ts.u
        color: ts.onWallpaper || ts.onCover || ts.gesture ? "transparent" : "black"
        // HiBy: Android's gesture bar (tap = home)
        Rectangle {
            visible: ts.gesture
            anchors.centerIn: parent
            width: 90 * ts.u; height: 3 * ts.u; radius: height / 2
            color: ts.eva ? "#b4ec3c" : "#e8e8ea"
            MouseArea { anchors.fill: parent; anchors.margins: -8 * ts.u; cursorShape: Qt.PointingHandCursor; onClicked: ts.home() }
        }
        Row {
            visible: !ts.gesture
            anchors.centerIn: parent
            spacing: 62 * ts.u
            component NavKey: Item {
                id: nk
                signal clicked()
                default property alias content: holder.data
                width: 30 * ts.u; height: 30 * ts.u
                Rectangle { anchors.fill: parent; radius: width / 2; color: "white"; opacity: nkArea.pressed ? 0.15 : 0 }
                Item { id: holder; anchors.centerIn: parent; width: 12 * ts.u; height: 12 * ts.u }
                MouseArea { id: nkArea; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: nk.clicked() }
            }
            NavKey {
                onClicked: ts.back()
                Glyph { kind: "play"; rotation: 180; color: "#e8e8ea"; size: 12 * ts.u; height: 12 * ts.u; anchors.centerIn: parent }
            }
            NavKey {
                onClicked: ts.home()
                Rectangle { anchors.centerIn: parent; width: 11 * ts.u; height: width; radius: width / 2; color: "#e8e8ea" }
            }
            NavKey {
                onClicked: ts.push(playersPage)
                Rectangle { anchors.centerIn: parent; width: 10 * ts.u; height: width; radius: 1.5 * ts.u; color: "#e8e8ea" }
            }
        }
    }

    StackView {
        id: stack
        anchors { top: status.bottom; left: parent.left; right: parent.right; bottom: mini.visible ? mini.top : navBar.top }
        initialItem: ts.homeComp
        readonly property int dur: 200
        pushEnter: Transition {
            NumberAnimation { property: "x"; from: stack.width * 0.3; to: 0; duration: stack.dur; easing.type: Easing.OutCubic }
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: stack.dur }
        }
        pushExit: Transition { NumberAnimation { property: "opacity"; from: 1; to: 0; duration: stack.dur } }
        popEnter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: stack.dur } }
        popExit: Transition {
            NumberAnimation { property: "x"; from: 0; to: stack.width * 0.3; duration: stack.dur; easing.type: Easing.InCubic }
            NumberAnimation { property: "opacity"; from: 1; to: 0; duration: stack.dur }
        }
    }

    // ---------- mini player (library pages) ----------
    Rectangle {
        id: mini
        visible: player.hasTrack && !!ts.page && !ts.page.noMini
        anchors.bottom: navBar.top
        anchors.bottomMargin: ts.miku ? 4 * ts.u : 0
        x: ts.miku ? 6 * ts.u : 0
        width: parent.width - 2 * x
        height: 52 * ts.u
        color: ts.miku ? "#2fb6bf" : ts.surface
        radius: ts.miku ? 8 * ts.u : 0
        Rectangle {
            width: parent.width * (player.length > 0 ? player.position / player.length : 0)
            height: 2 * ts.u
            color: ts.miku ? "white" : ts.accent
        }
        MouseArea { anchors.fill: parent; onClicked: ts.push(nowPlaying) }
        Image {
            id: miniArt
            x: 10 * ts.u
            anchors.verticalCenter: parent.verticalCenter
            width: 36 * ts.u; height: width
            source: player.artUrl
            sourceSize: Qt.size(96, 96)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
        Column {
            anchors.left: miniArt.right
            anchors.leftMargin: 10 * ts.u
            anchors.right: ts.miku ? mikuMiniKeys.left : miniPlay.left
            anchors.rightMargin: 8 * ts.u
            anchors.verticalCenter: parent.verticalCenter
            Text {
                width: parent.width; elide: Text.ElideRight
                text: player.title; color: ts.text
                font.family: ts.sans; font.bold: true; font.pixelSize: 13 * ts.u
            }
            Text {
                width: parent.width; elide: Text.ElideRight
                text: player.artist; color: ts.miku ? Qt.rgba(1, 1, 1, 0.8) : ts.sub
                font.family: ts.sans; font.pixelSize: 11.5 * ts.u
            }
        }
        IconButton {
            id: miniPlay
            visible: !ts.miku
            anchors.right: parent.right
            anchors.rightMargin: 8 * ts.u
            anchors.verticalCenter: parent.verticalCenter
            icon: player.playing ? "pause" : "play_arrow"
            size: 28
            onClicked: player.playPause()
        }
        Row {       // M500: round white play + next keys with teal glyphs
            id: mikuMiniKeys
            visible: ts.miku
            anchors.right: parent.right; anchors.rightMargin: 8 * ts.u
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6 * ts.u
            Repeater {
                model: [{ i: () => player.playing ? "pause" : "play_arrow", a: () => player.playPause() },
                        { i: () => "skip_next", a: () => player.next() }]
                Rectangle {
                    required property var modelData
                    width: 30 * ts.u; height: width; radius: width / 2
                    color: mmk.pressed ? "#d8f4f6" : "white"
                    Text {
                        anchors.centerIn: parent
                        text: parent.modelData.i()
                        color: "#2fb6bf"
                        font.family: ts.icons; font.pixelSize: 21 * ts.u
                        font.variableAxes: ({ "FILL": 1 }); renderType: Text.CurveRendering
                    }
                    MouseArea { id: mmk; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: parent.modelData.a() }
                }
            }
        }
    }

    // ---------- volume toast ----------
    Rectangle {
        id: volToast
        z: 5
        anchors.horizontalCenter: parent.horizontalCenter
        y: 30 * ts.u
        width: parent.width - 60 * ts.u
        height: 36 * ts.u
        radius: height / 2
        color: Qt.rgba(0.12, 0.13, 0.15, 0.95)
        border.color: Qt.rgba(1, 1, 1, 0.08)
        opacity: 0
        Behavior on opacity { NumberAnimation { duration: 150 } }
        function show() { opacity = 1; volHide.restart() }
        Timer { id: volHide; interval: 1500; onTriggered: volToast.opacity = 0 }
        Text {
            id: volIcon
            x: 12 * ts.u
            anchors.verticalCenter: parent.verticalCenter
            text: player.volume <= 0.001 ? "volume_off" : player.volume < 0.5 ? "volume_down" : "volume_up"
            color: ts.text
            font.family: ts.icons; font.pixelSize: 18 * ts.u
        }
        Rectangle {
            anchors.left: volIcon.right; anchors.leftMargin: 10 * ts.u
            anchors.right: volNum.left; anchors.rightMargin: 10 * ts.u
            anchors.verticalCenter: parent.verticalCenter
            height: 4 * ts.u; radius: height / 2
            color: Qt.rgba(1, 1, 1, 0.15)
            Rectangle { height: parent.height; radius: parent.radius; width: parent.width * player.volume; color: ts.accent }
        }
        Text {
            id: volNum
            anchors.right: parent.right; anchors.rightMargin: 14 * ts.u
            anchors.verticalCenter: parent.verticalCenter
            text: Math.round(player.volume * 100)
            color: ts.text
            font.family: ts.sans; font.bold: true; font.pixelSize: 12 * ts.u
        }
    }

    // M500 volume (from a review photo): the screen dims, glowing teal rings rise from the bottom with
    // a wobbly sound-wave ring between them, the level in the middle under a speaker. (The real one
    // also has a chibi Miku bouncing on top - left out.)
    Item {
        id: mikuVol
        z: 6
        anchors.fill: parent
        visible: opacity > 0
        opacity: 0
        Behavior on opacity { NumberAnimation { duration: 180 } }
        function show() { opacity = 1; mikuVolHide.restart(); bump.restart() }
        Timer { id: mikuVolHide; interval: 1600; onTriggered: mikuVol.opacity = 0 }
        Rectangle { anchors.fill: parent; color: Qt.rgba(0, 0, 0, 0.9) }
        readonly property real cx: width / 2
        readonly property real cy: height - 40 * ts.u
        property real phase: 0
        NumberAnimation on phase { running: mikuVol.visible; from: 0; to: 2 * Math.PI; duration: 2400; loops: Animation.Infinite }
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {     // the big glowing ring: a dim track, the level drawn over it
                strokeColor: Qt.rgba(0.22, 0.77, 0.8, 0.25); strokeWidth: 9 * ts.u; fillColor: "transparent"
                PathAngleArc { centerX: mikuVol.cx; centerY: mikuVol.cy; radiusX: 150 * ts.u; radiusY: radiusX; startAngle: 180; sweepAngle: 180 }
            }
            ShapePath {
                strokeColor: ts.mikuTeal; strokeWidth: 5 * ts.u; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                PathAngleArc { centerX: mikuVol.cx; centerY: mikuVol.cy; radiusX: 150 * ts.u; radiusY: radiusX; startAngle: 180; sweepAngle: 180 * Math.max(0.01, player.volume) }
            }
            ShapePath {     // thin pale ring inside it
                strokeColor: Qt.rgba(0.85, 1, 1, 0.8); strokeWidth: 1.3 * ts.u; fillColor: "transparent"
                PathAngleArc { centerX: mikuVol.cx; centerY: mikuVol.cy; radiusX: 132 * ts.u; radiusY: radiusX; startAngle: 180; sweepAngle: 180 }
            }
            ShapePath {     // the sound-wave ring
                strokeColor: Qt.rgba(0.6, 0.9, 0.92, 0.55); strokeWidth: 1 * ts.u; fillColor: "transparent"
                PathPolyline {
                    path: {
                        const pts = [], n = 90, R = 108 * ts.u, amp = (3 + 9 * player.volume) * ts.u
                        for (let i = 0; i <= n; i++) {
                            const a = Math.PI + Math.PI * i / n
                            const r = R + amp * (Math.sin(i * 1.7 + mikuVol.phase * 2) * 0.6 + Math.sin(i * 4.3 - mikuVol.phase * 3) * 0.4)
                            pts.push(Qt.point(mikuVol.cx + r * Math.cos(a), mikuVol.cy + r * Math.sin(a)))
                        }
                        return pts
                    }
                }
            }
            ShapePath {     // inner ring
                strokeColor: ts.mikuTeal; strokeWidth: 1.6 * ts.u; fillColor: "transparent"
                PathAngleArc { centerX: mikuVol.cx; centerY: mikuVol.cy; radiusX: 70 * ts.u; radiusY: radiusX; startAngle: 180; sweepAngle: 180 }
            }
        }
        Rectangle {     // glow under the big ring
            x: mikuVol.cx - 160 * ts.u; y: mikuVol.cy - 160 * ts.u
            width: 320 * ts.u; height: 320 * ts.u; radius: width / 2
            color: "transparent"; border.width: 14 * ts.u; border.color: ts.mikuTeal
            opacity: 0.12
        }
        Column {
            id: mvNum
            anchors.horizontalCenter: parent.horizontalCenter
            y: mikuVol.cy - 46 * ts.u
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: player.volume <= 0.001 ? "volume_off" : "volume_up"
                color: "white"
                font.family: ts.icons; font.pixelSize: 20 * ts.u
                font.variableAxes: ({ "FILL": 1 }); renderType: Text.CurveRendering
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Math.round(player.volume * 100)
                color: "white"
                font.family: ts.sans; font.bold: true; font.pixelSize: 22 * ts.u
            }
            SequentialAnimation {     // the number hops each time it changes
                id: bump
                NumberAnimation { target: mvNum; property: "scale"; to: 1.15; duration: 70 }
                NumberAnimation { target: mvNum; property: "scale"; to: 1; duration: 160; easing.type: Easing.OutBack }
            }
        }
        Text {
            x: mikuVol.cx - 52 * ts.u; y: mikuVol.cy - 22 * ts.u
            text: "♪"; color: ts.mikuTeal; font.pixelSize: 12 * ts.u
        }
        Text {
            x: mikuVol.cx + 44 * ts.u; y: mikuVol.cy - 36 * ts.u
            text: "♪"; color: ts.mikuPink; font.pixelSize: 10 * ts.u
        }
    }

    // ---------- building blocks ----------
    component IconButton: Item {
        id: ib
        property string icon: ""
        property real size: 24
        property color color: ts.text
        property bool filled: false        // round accent background
        property bool fill: true           // filled glyph style
        signal clicked()
        width: (filled ? size * 1.9 : size * 1.5) * ts.u
        height: width
        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: ib.filled ? ts.accent : "white"
            opacity: ib.filled ? (ibArea.pressed ? 0.8 : 1) : (ibArea.pressed ? 0.12 : 0)
        }
        Text {
            anchors.centerIn: parent
            text: ib.icon
            color: ib.filled ? "#111" : ib.color
            font.family: ts.icons
            font.pixelSize: ib.size * ts.u
            font.variableAxes: ({ "FILL": ib.fill ? 1 : 0 })
            renderType: Text.CurveRendering     // the variable icon font's overlapping contours glitch otherwise
        }
        MouseArea { id: ibArea; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: ib.clicked() }
    }

    // Mango's round dark buttons (the play one has an orange ring)
    component RoundKey: Item {
        id: rk
        property string icon: ""
        property real d: 30
        property bool ring: false
        signal clicked()
        width: d * ts.u; height: width
        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: rkArea.pressed ? "#3a3a3c" : "#2a2a2c"
            opacity: 0.92
            border.width: rk.ring ? 1.6 * ts.u : 0
            border.color: "#e0913a"
        }
        Text {
            anchors.centerIn: parent
            text: rk.icon
            color: "#e9e9ea"
            font.family: ts.icons
            font.pixelSize: rk.d * 0.5 * ts.u
        }
        MouseArea { id: rkArea; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: rk.clicked() }
    }

    component Header: Item {
        id: hd
        property string title: ""
        property bool backButton: true
        width: parent ? parent.width : 0
        height: 44 * ts.u
        IconButton {
            visible: hd.backButton
            x: 4 * ts.u
            anchors.verticalCenter: parent.verticalCenter
            icon: "arrow_back"
            size: 22
            onClicked: ts.back()
        }
        Text {
            x: hd.backButton ? 46 * ts.u : 16 * ts.u
            anchors.verticalCenter: parent.verticalCenter
            text: hd.title
            color: ts.text
            font.family: ts.sans; font.bold: true
            font.pixelSize: (hd.backButton ? 18 : 24) * ts.u
        }
    }

    // A scrolling list page. items: [{ icon, label, sub, value: fn, check: fn, chevron, action }]
    component ListPage: Item {
        id: lp
        property string title: ""
        property var items: []
        property bool home: false
        Header { id: hdr; title: lp.title; backButton: !lp.home }
        ListView {
            anchors { top: hdr.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }
            clip: true
            model: lp.items
            boundsBehavior: Flickable.StopAtBounds
            ScrollIndicator.vertical: ScrollIndicator {}
            delegate: Item {
                id: row
                required property var modelData
                width: ListView.view.width
                height: 50 * ts.u
                Rectangle {
                    anchors.fill: parent
                    color: "white"
                    opacity: rowArea.pressed ? 0.08 : rowArea.containsMouse ? 0.04 : 0
                }
                Text {
                    visible: !!row.modelData.icon
                    x: 16 * ts.u
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.icon || ""
                    color: ts.accent
                    font.family: ts.icons; font.pixelSize: 22 * ts.u
                }
                Column {
                    x: row.modelData.icon ? 52 * ts.u : 16 * ts.u
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - x - (row.modelData.value ? 90 : 40) * ts.u
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: row.modelData.label
                        color: ts.text
                        font.family: ts.sans; font.pixelSize: 15 * ts.u
                    }
                    Text {
                        visible: !!row.modelData.sub
                        width: parent.width
                        elide: Text.ElideRight
                        text: row.modelData.sub || ""
                        color: ts.sub
                        font.family: ts.sans; font.pixelSize: 12 * ts.u
                    }
                }
                Text {
                    anchors.right: tail.left
                    anchors.rightMargin: 6 * ts.u
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.value ? row.modelData.value() : ""
                    color: ts.sub
                    font.family: ts.sans; font.pixelSize: 13 * ts.u
                }
                Text {
                    id: tail
                    anchors.right: parent.right
                    anchors.rightMargin: 12 * ts.u
                    anchors.verticalCenter: parent.verticalCenter
                    readonly property bool checked: row.modelData.check ? row.modelData.check() : false
                    text: checked ? "check" : row.modelData.chevron ? "chevron_right" : ""
                    color: checked ? ts.accent : ts.sub
                    font.family: ts.icons; font.pixelSize: 20 * ts.u
                }
                Rectangle {
                    anchors.bottom: parent.bottom
                    x: 16 * ts.u; width: parent.width - x
                    height: 1; color: Qt.rgba(1, 1, 1, 0.06)
                }
                MouseArea {
                    id: rowArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: row.modelData.action ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: if (row.modelData.action) row.modelData.action()
                }
            }
        }
    }

    readonly property var libraryItems: [
        { icon: "queue_music", label: "Playlists", chevron: true, action: () => ts.library("playlists", "Playlists") },
        { icon: "person", label: "Artists", chevron: true, action: () => ts.library("artists", "Artists") },
        { icon: "album", label: "Albums", chevron: true, action: () => ts.library("albums", "Albums") },
        { icon: "music_note", label: "Songs", chevron: true, action: () => ts.library("songs", "Songs") },
        { icon: "speaker_group", label: "Players", chevron: true, action: () => ts.push(playersPage) },
        { icon: "shuffle", label: "Shuffle all", action: () => { if (!player.shuffle) player.toggleShuffle(); ts.push(nowPlaying) } },
        { icon: "settings", label: "Settings", chevron: true, action: () => ts.push(settingsPage) },
    ]

    // ================= HiBy =================
    Component {
        id: hibyHome
        ListPage { title: "HiBy Music"; home: true; items: ts.libraryItems }
    }

    Component {
        id: hibyNowPlaying
        Item {
            id: hn
            readonly property bool coverBackdrop: true
            readonly property bool noMini: true
            property bool dragging: false
            property real dragFrac: 0
            readonly property real frac: dragging ? dragFrac
                                     : player.length > 0 ? Math.min(1, player.position / player.length) : 0
            readonly property real side: 18 * ts.u
            property bool lyricsOn: false

            // top: where it's playing from
            Item {
                id: top
                width: parent.width
                height: 40 * ts.u
                Column {
                    x: hn.side
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 120 * ts.u
                    Text {
                        text: "PLAYING FROM"
                        color: ts.sub
                        font.family: ts.sans; font.pixelSize: 8.5 * ts.u; font.letterSpacing: 1
                    }
                    Text {
                        width: parent.width; elide: Text.ElideRight
                        text: (player.album || player.currentLabel || "").toUpperCase()
                        color: ts.text
                        font.family: ts.sans; font.bold: true; font.pixelSize: 12 * ts.u
                    }
                }
                Row {
                    anchors.right: parent.right
                    anchors.rightMargin: 8 * ts.u
                    anchors.verticalCenter: parent.verticalCenter
                    IconButton { icon: "cast"; size: 18; fill: false; onClicked: ts.push(playersPage) }
                    IconButton { icon: "more_vert"; size: 18; onClicked: ts.push(settingsPage) }
                }
            }

            Text {
                visible: !player.hasTrack
                anchors.centerIn: parent
                width: parent.width - 40 * ts.u
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: "Nothing playing.\nPlay something in any music app and it shows up here."
                color: ts.sub
                font.family: ts.sans; font.pixelSize: 14 * ts.u
            }

            Column {
                visible: player.hasTrack
                anchors.top: top.bottom
                anchors.bottom: parent.bottom
                x: hn.side
                width: parent.width - 2 * hn.side
                spacing: 0
                readonly property real fixed: 210 * ts.u      // everything under the cover

                Item {
                    width: parent.width
                    height: Math.min(parent.width * 0.7, parent.height - parent.fixed)
                    // tap the cover for lyrics, tap the lyrics for the cover
                    LyricsView {
                        anchors.fill: parent
                        visible: hn.lyricsOn
                        u: ts.u
                        font: ts.sans
                        size: 14
                        textColor: "white"
                        dimColor: Qt.rgba(1, 1, 1, 0.55)
                        clickable: true
                        z: 2
                    }
                    MouseArea {
                        anchors.fill: parent
                        z: 1
                        cursorShape: Qt.PointingHandCursor
                        onClicked: hn.lyricsOn = !hn.lyricsOn
                    }
                    Image {
                        id: art
                        visible: !hn.lyricsOn
                        anchors.centerIn: parent
                        width: parent.height; height: width
                        source: player.artUrl
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        mipmap: true
                    }
                    Rectangle {
                        anchors.fill: art
                        visible: art.status !== Image.Ready && !hn.lyricsOn
                        color: ts.surface
                        Text { anchors.centerIn: parent; text: "music_note"; color: ts.sub; font.family: ts.icons; font.pixelSize: parent.width * 0.4 }
                    }
                }
                Item { width: 1; height: 14 * ts.u }
                Item {
                    width: parent.width
                    height: 40 * ts.u
                    Column {
                        width: parent.width - 70 * ts.u
                        Text {
                            width: parent.width; elide: Text.ElideRight
                            text: player.title; color: ts.text
                            font.family: ts.sans; font.bold: true; font.pixelSize: 18 * ts.u
                        }
                        Text {
                            width: parent.width; elide: Text.ElideRight
                            text: player.artist; color: ts.sub
                            font.family: ts.sans; font.pixelSize: 12 * ts.u
                        }
                    }
                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        IconButton { icon: "library_music"; size: 18; fill: false; onClicked: ts.home() }
                        IconButton { icon: "more_horiz"; size: 18; onClicked: ts.push(settingsPage) }
                    }
                }
                Item { width: 1; height: 10 * ts.u }

                // progress: thin white line, times under it, a format badge in the middle
                Item {
                    width: parent.width
                    height: 12 * ts.u
                    Rectangle {
                        id: track
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        height: 2 * ts.u
                        color: Qt.rgba(1, 1, 1, 0.22)
                        Rectangle { height: parent.height; width: parent.width * hn.frac; color: "white" }
                    }
                    Rectangle {
                        width: 8 * ts.u; height: width; radius: width / 2
                        color: "white"
                        x: (parent.width - width) * hn.frac
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -6 * ts.u
                        cursorShape: Qt.PointingHandCursor
                        function at(x) { return Math.max(0, Math.min(1, (x - 6 * ts.u) / track.width)) }
                        onPressed: m => { hn.dragging = true; hn.dragFrac = at(m.x) }
                        onPositionChanged: m => hn.dragFrac = at(m.x)
                        onReleased: m => {
                            hn.dragFrac = at(m.x)
                            if (player.length > 0) player.seekTo(hn.dragFrac * player.length)
                            hn.dragging = false
                        }
                    }
                }
                Item {
                    width: parent.width
                    height: 16 * ts.u
                    Text { text: ts.fmt(hn.frac * player.length); color: ts.sub; font.family: ts.sans; font.pixelSize: 9.5 * ts.u }
                    Rectangle {
                        anchors.centerIn: parent
                        width: badge.implicitWidth + 10 * ts.u; height: 12 * ts.u; radius: height / 2
                        color: Qt.rgba(1, 1, 1, 0.14)
                        Text {
                            id: badge
                            anchors.centerIn: parent
                            text: /spotify/i.test(player.current) ? "SPOTIFY 320K" : (player.currentLabel || "").toUpperCase()
                            color: ts.text
                            font.family: ts.sans; font.bold: true; font.pixelSize: 7.5 * ts.u
                        }
                    }
                    Text {
                        anchors.right: parent.right
                        text: player.length > 0 ? ts.fmt(player.length) : ""
                        color: ts.sub; font.family: ts.sans; font.pixelSize: 9.5 * ts.u
                    }
                }
                Item { width: 1; height: 4 * ts.u }

                // transport
                Item {
                    width: parent.width
                    height: 50 * ts.u
                    Row {
                        anchors.centerIn: parent
                        spacing: 12 * ts.u
                        IconButton {
                            anchors.verticalCenter: parent.verticalCenter
                            icon: player.loop === "Track" ? "repeat_one" : "repeat"; size: 18
                            color: player.loop === "None" ? ts.sub : ts.text
                            onClicked: player.cycleLoop()
                        }
                        IconButton { anchors.verticalCenter: parent.verticalCenter; icon: "skip_previous"; size: 28; onClicked: player.previous() }
                        IconButton { anchors.verticalCenter: parent.verticalCenter; icon: player.playing ? "pause" : "play_arrow"; size: 40; onClicked: player.playPause() }
                        IconButton { anchors.verticalCenter: parent.verticalCenter; icon: "skip_next"; size: 28; onClicked: player.next() }
                        IconButton {
                            anchors.verticalCenter: parent.verticalCenter
                            icon: "shuffle"; size: 18
                            color: player.shuffle ? ts.text : ts.sub
                            onClicked: player.toggleShuffle()
                        }
                    }
                }
                // tool row
                Item {
                    width: parent.width
                    height: 34 * ts.u
                    Row {
                        anchors.centerIn: parent
                        spacing: 18 * ts.u
                        IconButton { icon: "volume_down"; size: 17; color: ts.sub; fill: false; onClicked: ts.volume(-1) }
                        IconButton { icon: "volume_up"; size: 17; color: ts.sub; fill: false; onClicked: ts.volume(1) }
                        IconButton { icon: "speaker_group"; size: 17; color: ts.sub; fill: false; onClicked: ts.push(playersPage) }
                        IconButton { icon: "lyrics"; size: 17; color: hn.lyricsOn ? ts.text : ts.sub; fill: false; onClicked: hn.lyricsOn = !hn.lyricsOn }
                        IconButton { icon: "tune"; size: 17; color: ts.sub; fill: false; onClicked: ts.push(settingsPage) }
                    }
                }
            }
        }
    }

    // HiBy Music on the R4: the cover fills the whole screen; title on top, controls along the bottom
    // (repeat / heart, format badge + line, gold progress, thin transport keys)
    Component {
        id: hibyFullNowPlaying
        Item {
            id: fn
            readonly property string backdrop: "full"
            readonly property bool noMini: true
            property bool dragging: false
            property real dragFrac: 0
            readonly property real frac: dragging ? dragFrac
                                     : player.length > 0 ? Math.min(1, player.position / player.length) : 0
            readonly property real side: 16 * ts.u
            readonly property bool sp: /spotify/i.test(player.current)
            property bool lyricsOn: false
            // red heart when the song is in your Spotify liked songs
            readonly property bool liked: {
                ts.libRev
                const t = player.title, a = player.artist
                return !!t && spotify.signedIn && spotify.songs().some(s => s.name === t && (!a || a.indexOf(s.artist.split(",")[0]) >= 0))
            }

            component NpGlyph: Text {
                property real size: 20
                property bool thin: false
                color: "white"
                font.family: ts.icons
                font.pixelSize: size * ts.u
                font.variableAxes: ({ "FILL": 0, "wght": thin ? 200 : 300 })
                renderType: Text.CurveRendering
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                width: size * 1.6 * ts.u; height: width
                signal clicked()
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: parent.clicked() }
            }

            // top: ⌄  title / artist  ⋮
            Item {
                id: fTop
                y: 20 * ts.u
                width: parent.width
                height: 36 * ts.u
                NpGlyph { x: 6 * ts.u; anchors.verticalCenter: parent.verticalCenter; text: "keyboard_arrow_down"; size: 22; onClicked: ts.back() }
                Column {
                    anchors.centerIn: parent
                    width: parent.width - 90 * ts.u
                    Text {
                        width: parent.width; elide: Text.ElideRight
                        horizontalAlignment: Text.AlignHCenter
                        text: player.hasTrack ? player.title : "Nothing playing"
                        color: "white"
                        font.family: ts.sans; font.pixelSize: 14 * ts.u
                    }
                    Text {
                        width: parent.width; elide: Text.ElideRight
                        horizontalAlignment: Text.AlignHCenter
                        text: player.artist.toUpperCase()
                        color: Qt.rgba(1, 1, 1, 0.75)
                        font.family: ts.sans; font.pixelSize: 8 * ts.u
                    }
                }
                NpGlyph { anchors.right: parent.right; anchors.rightMargin: 6 * ts.u; anchors.verticalCenter: parent.verticalCenter
                        text: "more_vert"; size: 18; font.variableAxes: ({ "FILL": 1, "wght": 500 }); onClicked: ts.push(settingsPage) }
            }

            // the middle: tap the cover for lyrics
            Item {
                anchors.top: fTop.bottom
                anchors.bottom: fBottom.top
                width: parent.width
                Rectangle { anchors.fill: parent; visible: fn.lyricsOn; color: Qt.rgba(0, 0, 0, 0.55) }
                LyricsView {
                    anchors.fill: parent
                    anchors.margins: 10 * ts.u
                    visible: fn.lyricsOn
                    u: ts.u
                    font: ts.sans
                    size: 14
                    textColor: "white"
                    dimColor: Qt.rgba(1, 1, 1, 0.55)
                    clickable: true
                    z: 2
                }
                Text {
                    visible: !player.hasTrack
                    anchors.centerIn: parent
                    width: parent.width - 40 * ts.u
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    text: "Play something in any music app and it shows up here."
                    color: ts.sub
                    font.family: ts.sans; font.pixelSize: 13 * ts.u
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: fn.lyricsOn = !fn.lyricsOn }
            }

            Column {
                id: fBottom
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 18 * ts.u
                x: fn.side
                width: parent.width - 2 * fn.side

                // repeat ... heart
                Item {
                    width: parent.width
                    height: 30 * ts.u
                    NpGlyph {
                        x: -6 * ts.u; anchors.verticalCenter: parent.verticalCenter
                        text: player.loop === "Track" ? "repeat_one" : "repeat"; size: 19
                        opacity: player.loop === "None" ? 0.6 : 1
                        onClicked: player.cycleLoop()
                    }
                    NpGlyph {
                        anchors.right: parent.right; anchors.rightMargin: -6 * ts.u; anchors.verticalCenter: parent.verticalCenter
                        text: "favorite"; size: 19
                        color: fn.liked ? "#e8303a" : "white"
                        font.variableAxes: ({ "FILL": fn.liked ? 1 : 0, "wght": 300 })
                    }
                }
                // page dots
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 2.5 * ts.u
                    Repeater {
                        model: 3
                        Rectangle {
                            required property int index
                            width: 3 * ts.u; height: width; radius: width / 2
                            color: index === 0 ? "#f2c230" : Qt.rgba(1, 1, 1, 0.7)
                        }
                    }
                }
                Item { width: 1; height: 4 * ts.u }
                // format badge
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: fBadge.implicitWidth + 6 * ts.u; height: 9 * ts.u; radius: 2 * ts.u
                    color: "transparent"
                    border.width: Math.max(1, 0.6 * ts.u)
                    border.color: Qt.rgba(1, 1, 1, 0.8)
                    Text {
                        id: fBadge
                        anchors.centerIn: parent
                        text: fn.sp ? "OGG" : (player.currentLabel || "").toUpperCase()
                        color: "white"
                        font.family: ts.sans; font.pixelSize: 6.5 * ts.u
                    }
                }
                // ∞ (play order / shuffle)   format line   queue
                Item {
                    width: parent.width
                    height: 22 * ts.u
                    NpGlyph {
                        x: -6 * ts.u; anchors.verticalCenter: parent.verticalCenter
                        text: player.shuffle ? "shuffle" : "all_inclusive"; size: 19
                        onClicked: player.toggleShuffle()
                    }
                    Text {
                        anchors.centerIn: parent
                        width: parent.width - 70 * ts.u
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        text: fn.sp ? "44.1KHz  |  16bits  |  320Kbps" : player.album
                        color: "white"
                        font.family: ts.sans; font.pixelSize: 8.5 * ts.u
                    }
                    NpGlyph {
                        anchors.right: parent.right; anchors.rightMargin: -6 * ts.u; anchors.verticalCenter: parent.verticalCenter
                        text: "format_list_bulleted"; size: 18
                        onClicked: ts.home()
                    }
                }
                Item { width: 1; height: 8 * ts.u }
                // times above the bar
                Item {
                    width: parent.width
                    height: 12 * ts.u
                    Text { text: ts.fmt(fn.frac * player.length); color: "white"; font.family: ts.sans; font.pixelSize: 8 * ts.u }
                    Text {
                        anchors.right: parent.right
                        text: player.length > 0 ? ts.fmt(player.length) : ""
                        color: "white"; font.family: ts.sans; font.pixelSize: 8 * ts.u
                    }
                }
                // gold progress, white knob
                Item {
                    width: parent.width
                    height: 16 * ts.u
                    Rectangle {
                        id: fTrack
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        height: Math.max(1, 1.2 * ts.u)
                        color: Qt.rgba(1, 1, 1, 0.35)
                        Rectangle { height: parent.height; width: parent.width * fn.frac; color: "#f2c230" }
                    }
                    Rectangle {
                        width: 12 * ts.u; height: width; radius: width / 2
                        color: "white"
                        x: (parent.width - width) * fn.frac
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -6 * ts.u
                        cursorShape: Qt.PointingHandCursor
                        function at(x) { return Math.max(0, Math.min(1, (x - 6 * ts.u) / fTrack.width)) }
                        onPressed: m => { fn.dragging = true; fn.dragFrac = at(m.x) }
                        onPositionChanged: m => fn.dragFrac = at(m.x)
                        onReleased: m => {
                            fn.dragFrac = at(m.x)
                            if (player.length > 0) player.seekTo(fn.dragFrac * player.length)
                            fn.dragging = false
                        }
                    }
                }
                Item { width: 1; height: 14 * ts.u }
                // thin transport
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 26 * ts.u
                    NpGlyph { text: "skip_previous"; size: 30; thin: true; onClicked: player.previous() }
                    NpGlyph { text: player.playing ? "pause" : "play_arrow"; size: 32; thin: true; onClicked: player.playPause() }
                    NpGlyph { text: "skip_next"; size: 30; thin: true; onClicked: player.next() }
                }
            }
        }
    }

    // ================= iBasso =================
    // the launcher: wallpaper, Mango Player widget, toggles
    Component {
        id: mangoHome
        Item {
            readonly property bool wallpaper: true
            readonly property bool noMini: true
            readonly property real frac: player.length > 0 ? Math.min(1, player.position / player.length) : 0

            component Glass: Rectangle {
                radius: 12 * ts.u
                color: Qt.rgba(1, 1, 1, 0.13)
                border.color: Qt.rgba(1, 1, 1, 0.14)
                border.width: 1
            }

            Glass {
                id: widget
                x: 10 * ts.u; y: 14 * ts.u
                width: parent.width - 20 * ts.u
                height: 196 * ts.u

                MouseArea { anchors.fill: parent; onClicked: ts.push(nowPlaying) }
                Text {
                    x: 12 * ts.u; y: 10 * ts.u
                    text: "Mango Player"
                    color: "white"
                    font.family: ts.sans; font.pixelSize: 14 * ts.u
                }
                Text {
                    anchors.right: parent.right; anchors.rightMargin: 10 * ts.u
                    y: 9 * ts.u
                    text: "chevron_right"
                    color: "white"
                    font.family: ts.icons; font.pixelSize: 18 * ts.u
                }
                Image {
                    id: wArt
                    x: 12 * ts.u; y: 34 * ts.u
                    width: 92 * ts.u; height: width
                    source: player.artUrl
                    sourceSize: Qt.size(256, 256)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    visible: false
                }
                Rectangle {
                    id: wMask
                    anchors.fill: wArt
                    radius: 8 * ts.u
                    visible: false
                    layer.enabled: true
                }
                MultiEffect {
                    anchors.fill: wArt
                    source: wArt
                    maskEnabled: true
                    maskSource: wMask
                    visible: wArt.status === Image.Ready
                }
                Rectangle {
                    anchors.fill: wArt
                    radius: 8 * ts.u
                    visible: wArt.status !== Image.Ready
                    color: Qt.rgba(0, 0, 0, 0.25)
                    Text { anchors.centerIn: parent; text: "music_note"; color: "white"; font.family: ts.icons; font.pixelSize: 36 * ts.u }
                }
                Column {
                    anchors.left: wArt.right; anchors.leftMargin: 14 * ts.u
                    anchors.right: parent.right; anchors.rightMargin: 12 * ts.u
                    y: wArt.y + 14 * ts.u
                    spacing: 10 * ts.u
                    Text {
                        width: parent.width; elide: Text.ElideRight
                        text: player.hasTrack ? player.title : "Not playing"
                        color: "white"
                        font.family: ts.sans; font.pixelSize: 17 * ts.u
                    }
                    Text {
                        width: parent.width; elide: Text.ElideRight
                        text: player.artist
                        color: Qt.rgba(1, 1, 1, 0.8)
                        font.family: ts.sans; font.pixelSize: 11 * ts.u
                    }
                }
                // times + thin orange line
                Text {
                    x: 12 * ts.u; y: 136 * ts.u
                    text: ts.fmt(player.position)
                    color: "white"; font.family: ts.sans; font.pixelSize: 10 * ts.u
                }
                Text {
                    anchors.right: parent.right; anchors.rightMargin: 12 * ts.u
                    y: 136 * ts.u
                    text: ts.fmt(player.length)
                    color: "white"; font.family: ts.sans; font.pixelSize: 10 * ts.u
                }
                Rectangle {
                    x: 12 * ts.u; y: 152 * ts.u
                    width: parent.width - 24 * ts.u; height: Math.max(1, 1.2 * ts.u)
                    color: Qt.rgba(1, 1, 1, 0.3)
                    Rectangle {
                        height: parent.height
                        width: parent.width * parent.parent.parent.frac
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0; color: "#e8a24c" }
                            GradientStop { position: 1; color: "#f0c070" }
                        }
                    }
                }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 160 * ts.u
                    spacing: 36 * ts.u
                    RoundKey { anchors.verticalCenter: parent.verticalCenter; icon: "fast_rewind"; d: 28; onClicked: player.previous() }
                    RoundKey { anchors.verticalCenter: parent.verticalCenter; icon: player.playing ? "pause" : "play_arrow"; d: 34; ring: true; onClicked: player.playPause() }
                    RoundKey { anchors.verticalCenter: parent.verticalCenter; icon: "fast_forward"; d: 28; onClicked: player.next() }
                }
            }

            // quick toggles
            Glass {
                anchors.top: widget.bottom
                anchors.topMargin: 10 * ts.u
                x: widget.x
                width: widget.width
                height: 74 * ts.u
                Row {
                    anchors.centerIn: parent
                    spacing: 14 * ts.u
                    Repeater {
                        model: [
                            { icon: "library_music", label: "Library", on: () => false, act: () => ts.push(libraryHome) },
                            { icon: "speaker_group", label: "Players", on: () => false, act: () => ts.push(playersPage) },
                            { icon: "shuffle", label: "Shuffle", on: () => player.shuffle, act: () => player.toggleShuffle() },
                            { icon: "repeat", label: "Repeat", on: () => player.loop !== "None", act: () => player.cycleLoop() },
                            { icon: "settings", label: "Settings", on: () => false, act: () => ts.push(settingsPage) },
                        ]
                        Column {
                            required property var modelData
                            spacing: 4 * ts.u
                            width: 40 * ts.u
                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 32 * ts.u; height: width; radius: width / 2
                                color: parent.modelData.on() ? Qt.rgba(1, 1, 1, 0.85) : Qt.rgba(1, 1, 1, 0.2)
                                border.color: Qt.rgba(1, 1, 1, 0.35)
                                Text {
                                    anchors.centerIn: parent
                                    text: parent.parent.modelData.icon
                                    color: parent.parent.modelData.on() ? "#333" : "white"
                                    font.family: ts.icons; font.pixelSize: 17 * ts.u
                                }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: parent.parent.modelData.act() }
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: parent.modelData.label
                                color: Qt.rgba(1, 1, 1, 0.75)
                                font.family: ts.sans; font.pixelSize: 8.5 * ts.u
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: libraryHome
        ListPage { title: "Mango Player"; items: ts.libraryItems }
    }

    // Mango Player's own Now Playing (as on the DX320/DX260): big cover over a blurred backdrop,
    // format line, thin line with an orange dot, centred title, round dark keys with a gold ring on play
    Component {
        id: mangoNowPlaying
        Item {
            id: mn
            readonly property string backdrop: "cover"
            readonly property bool noMini: true
            property bool dragging: false
            property real dragFrac: 0
            readonly property real frac: dragging ? dragFrac
                                     : player.length > 0 ? Math.min(1, player.position / player.length) : 0
            readonly property real side: 16 * ts.u
            property bool lyricsOn: false

            // top: menu, settings
            IconButton { x: 4 * ts.u; y: 2 * ts.u; icon: "menu"; size: 20; fill: false; onClicked: ts.push(libraryHome) }
            IconButton { anchors.right: parent.right; anchors.rightMargin: 4 * ts.u; y: 2 * ts.u; icon: "settings"; size: 19; fill: false; onClicked: ts.push(settingsPage) }

            Column {
                anchors.top: parent.top
                anchors.topMargin: 40 * ts.u
                anchors.bottom: parent.bottom
                x: mn.side
                width: parent.width - 2 * mn.side
                readonly property real fixed: 190 * ts.u

                Item {
                    width: parent.width
                    height: Math.min(parent.width, parent.height - parent.fixed)
                    LyricsView {
                        anchors.fill: parent
                        visible: mn.lyricsOn
                        u: ts.u
                        font: ts.sans
                        size: 14
                        textColor: "#f0a040"
                        dimColor: Qt.rgba(1, 1, 1, 0.6)
                        clickable: true
                        z: 3
                    }
                    MouseArea {
                        anchors.fill: parent
                        z: 1
                        cursorShape: Qt.PointingHandCursor
                        onClicked: mn.lyricsOn = !mn.lyricsOn
                    }
                    Image {
                        id: mArt
                        anchors.centerIn: parent
                        width: parent.height; height: width
                        source: player.artUrl
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        mipmap: true
                        visible: false
                    }
                    Rectangle { id: mMask; anchors.fill: mArt; radius: 6 * ts.u; visible: false; layer.enabled: true }
                    MultiEffect { anchors.fill: mArt; source: mArt; maskEnabled: true; maskSource: mMask; visible: mArt.status === Image.Ready && !mn.lyricsOn }
                    Rectangle {
                        anchors.fill: mArt; radius: 6 * ts.u; visible: mArt.status !== Image.Ready && !mn.lyricsOn
                        color: Qt.rgba(1, 1, 1, 0.06)
                        Text { anchors.centerIn: parent; text: "music_note"; color: ts.sub; font.family: ts.icons; font.pixelSize: parent.width * 0.35 }
                    }
                    // ⋯ on the cover
                    Rectangle {
                        visible: !mn.lyricsOn
                        z: 2
                        anchors.right: mArt.right; anchors.bottom: mArt.bottom; anchors.margins: 10 * ts.u
                        width: 24 * ts.u; height: width; radius: width / 2
                        color: Qt.rgba(1, 1, 1, 0.22)
                        Text { anchors.centerIn: parent; text: "more_horiz"; color: "white"; font.family: ts.icons; font.pixelSize: 16 * ts.u }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: ts.push(playersPage) }
                    }
                }
                Item { width: 1; height: 10 * ts.u }
                // format line: source in orange, then the stream
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 6 * ts.u
                    readonly property bool sp: /spotify/i.test(player.current)
                    Text { text: parent.sp ? "SPOTIFY" : (player.currentLabel || "").toUpperCase(); color: "#e0913a"; font.family: ts.sans; font.pixelSize: 9 * ts.u }
                    Text { visible: parent.sp; text: "OGG"; color: ts.sub; font.family: ts.sans; font.pixelSize: 9 * ts.u }
                    Text { visible: parent.sp; text: "44.1kHz"; color: ts.sub; font.family: ts.sans; font.pixelSize: 9 * ts.u }
                    Text { visible: parent.sp; text: "320kbps"; color: ts.sub; font.family: ts.sans; font.pixelSize: 9 * ts.u }
                }
                Item { width: 1; height: 8 * ts.u }
                // total time above the line, elapsed under it
                Text {
                    anchors.right: parent.right
                    text: ts.fmt(player.length)
                    color: ts.sub; font.family: ts.sans; font.pixelSize: 10 * ts.u
                }
                Item {
                    width: parent.width
                    height: 10 * ts.u
                    Rectangle {
                        id: mTrack
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width; height: 1
                        color: Qt.rgba(1, 1, 1, 0.25)
                        Rectangle { height: 1; width: parent.width * mn.frac; color: "#e0913a" }
                    }
                    Rectangle {
                        width: 6 * ts.u; height: width; radius: width / 2; color: "#f0a040"
                        x: (parent.width - width) * mn.frac
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -8 * ts.u
                        cursorShape: Qt.PointingHandCursor
                        function at(x) { return Math.max(0, Math.min(1, (x - 8 * ts.u) / mTrack.width)) }
                        onPressed: m => { mn.dragging = true; mn.dragFrac = at(m.x) }
                        onPositionChanged: m => mn.dragFrac = at(m.x)
                        onReleased: m => {
                            mn.dragFrac = at(m.x)
                            if (player.length > 0) player.seekTo(mn.dragFrac * player.length)
                            mn.dragging = false
                        }
                    }
                }
                // elapsed · title/artist · play mode
                Item {
                    width: parent.width
                    height: 44 * ts.u
                    Text {
                        y: 4 * ts.u
                        text: ts.fmt(mn.frac * player.length)
                        color: ts.sub; font.family: ts.sans; font.pixelSize: 10 * ts.u
                    }
                    Column {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: parent.width - 90 * ts.u
                        y: 4 * ts.u
                        Text {
                            width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                            text: player.hasTrack ? player.title : "Not playing"
                            color: ts.text
                            font.family: ts.sans; font.pixelSize: 16 * ts.u
                        }
                        Text {
                            width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                            text: player.artist
                            color: ts.sub
                            font.family: ts.sans; font.pixelSize: 11 * ts.u
                        }
                    }
                    // play mode: in order → repeat all → repeat one → shuffle
                    IconButton {
                        anchors.right: parent.right
                        y: 0
                        icon: player.shuffle ? "shuffle" : player.loop === "Track" ? "repeat_one" : player.loop === "Playlist" ? "repeat" : "trending_flat"
                        size: 18; fill: false
                        color: ts.sub
                        onClicked: {
                            if (player.shuffle) { player.toggleShuffle(); if (player.loop !== "None") player.cycleLoop() }
                            else if (player.loop === "Track") { player.cycleLoop(); player.toggleShuffle() }
                            else player.cycleLoop()
                        }
                    }
                }
                // lyrics key (the cover's ⋯ opens the players)
                IconButton { icon: "lyrics"; size: 18; fill: false; color: mn.lyricsOn ? "#f0a040" : ts.sub; onClicked: mn.lyricsOn = !mn.lyricsOn }
                Item {
                    width: parent.width
                    height: 66 * ts.u
                    Row {
                        anchors.centerIn: parent
                        spacing: 26 * ts.u
                        RoundKey { anchors.verticalCenter: parent.verticalCenter; icon: "fast_rewind"; d: 40; onClicked: player.previous() }
                        RoundKey { anchors.verticalCenter: parent.verticalCenter; icon: player.playing ? "pause" : "play_arrow"; d: 54; ring: true; onClicked: player.playPause() }
                        RoundKey { anchors.verticalCenter: parent.verticalCenter; icon: "fast_forward"; d: 40; onClicked: player.next() }
                    }
                }
            }
        }
    }

    // ================= launchers =================
    // what the home screens' app icons open
    readonly property var apps: [
        { icon: "library_music", label: mango ? "Mango" : "HiBy Music", color: mango ? "#ff9a1f" : "#f2c230", act: () => ts.push(mango ? libraryHome : hibyHome) },
        { icon: "graphic_eq", label: "Spotify", color: "#1db954", act: () => ts.library("playlists", "Playlists") },
        { icon: "queue_music", label: "Playlists", color: "#7a5cff", act: () => ts.library("playlists", "Playlists") },
        { icon: "music_note", label: "Songs", color: "#ff4f6d", act: () => ts.library("songs", "Songs") },
        { icon: "album", label: "Albums", color: "#3aa0ff", act: () => ts.library("albums", "Albums") },
        { icon: "person", label: "Artists", color: "#18b48c", act: () => ts.library("artists", "Artists") },
        { icon: "speaker_group", label: "Players", color: "#7d8591", act: () => ts.push(playersPage) },
        { icon: "settings", label: "Settings", color: "#5c6470", act: () => ts.push(settingsPage) },
    ]

    // an app icon in one of three looks: "r4" (accent outline), "android" (round colour), "squircle"
    component AppIcon: Item {
        id: ai
        property var app
        property string look: "android"
        property bool label: true
        property real d: 40
        width: Math.max(d, 58) * ts.u
        height: (d + (label ? 16 : 0)) * ts.u
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: ai.d * ts.u; height: width
            radius: ai.look === "android" ? width / 2 : ai.look === "squircle" ? width * 0.28 : 6 * ts.u
            color: ai.look === "r4" ? "#151922" : ai.app.color
            border.width: ai.look === "r4" ? 1.5 * ts.u : 0
            border.color: ts.r4Accent
            gradient: ai.look === "r4" ? null : grad
            Gradient {
                id: grad
                GradientStop { position: 0; color: Qt.lighter(ai.app.color, 1.25) }
                GradientStop { position: 1; color: Qt.darker(ai.app.color, 1.1) }
            }
            Text {
                anchors.centerIn: parent
                text: ai.app.icon
                color: ai.look === "r4" ? ts.r4Accent : "white"
                font.family: ts.icons; font.pixelSize: ai.d * 0.52 * ts.u
            }
            opacity: aiArea.pressed ? 0.7 : 1
        }
        Text {
            visible: ai.label
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
            text: ai.app.label
            color: "white"
            style: Text.Raised; styleColor: Qt.rgba(0, 0, 0, 0.5)
            font.family: ts.sans; font.bold: ai.look === "r4"; font.pixelSize: 9.5 * ts.u
        }
        MouseArea { id: aiArea; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: ai.app.act() }
    }

    component Clock: Item {
        id: clk
        property date now: new Date()
        property real big: 40
        property bool dateBeside: true
        property bool heavy: false
        Timer { interval: 15000; running: true; repeat: true; onTriggered: clk.now = new Date() }
        width: childrenRect.width; height: childrenRect.height
        Text {
            id: hm
            text: Qt.formatTime(clk.now, "hh:mm")
            color: "white"
            font.family: ts.sans; font.weight: clk.heavy ? Font.Bold : Font.DemiBold; font.pixelSize: clk.big * ts.u
            font.letterSpacing: clk.heavy ? 1 * ts.u : 0
        }
        Column {
            x: clk.dateBeside ? hm.width + 8 * ts.u : 4 * ts.u
            y: clk.dateBeside ? hm.height * 0.18 : hm.height
            Text { text: Qt.formatDate(clk.now, "MM/dd"); color: "white"; font.family: ts.sans; font.weight: clk.heavy ? Font.DemiBold : Font.Normal; font.pixelSize: (clk.heavy ? 15 : 12) * ts.u }
            Text { text: Qt.formatDate(clk.now, "dddd"); color: "white"; font.family: ts.sans; font.weight: clk.heavy ? Font.DemiBold : Font.Normal; font.pixelSize: (clk.heavy ? 15 : 12) * ts.u }
        }
    }

    // HiBy R4's launcher tile (from the user's photo): a dark tile wider than tall with an accent outline,
    // the top-right corner cut off and a small notch at the bottom right. HiBy-style apps show an
    // accent line glyph; "full" apps show their own colour icon inside.
    component R4Icon: Item {
        id: ri
        property var app
        property bool label: true
        readonly property real tw: 42 * ts.u
        readonly property real th: 34 * ts.u
        width: 62 * ts.u
        height: th + (label ? 17 * ts.u : 0)
        Shape {
            x: (parent.width - ri.tw) / 2
            width: ri.tw; height: ri.th
            preferredRendererType: Shape.CurveRenderer
            opacity: riArea.pressed ? 0.7 : 1
            ShapePath {
                strokeColor: ts.r4Accent
                strokeWidth: 1.4 * ts.u
                fillColor: Qt.rgba(0.07, 0.08, 0.13, 0.92)
                joinStyle: ShapePath.MiterJoin
                readonly property real w: ri.tw
                readonly property real h: ri.th
                readonly property real c: 7 * ts.u
                readonly property real n: 4 * ts.u
                startX: 0; startY: 0
                PathLine { x: ri.tw - 7 * ts.u; y: 0 }
                PathLine { x: ri.tw; y: 7 * ts.u }
                PathLine { x: ri.tw; y: ri.th - 4 * ts.u }
                PathLine { x: ri.tw - 4 * ts.u; y: ri.th - 4 * ts.u }
                PathLine { x: ri.tw - 4 * ts.u; y: ri.th }
                PathLine { x: 0; y: ri.th }
                PathLine { x: 0; y: 0 }
            }
            // colour app icon (white-ish rounded square with the brand colour)
            Rectangle {
                visible: !!ri.app.full
                anchors.centerIn: parent
                width: 20 * ts.u; height: width; radius: 4 * ts.u
                color: ri.app.color
                Text {
                    anchors.centerIn: parent
                    text: ri.app.icon
                    color: "white"
                    font.family: ts.icons; font.pixelSize: 14 * ts.u
                }
            }
            // HiBy-style line glyph
            Text {
                visible: !ri.app.full
                anchors.centerIn: parent
                text: ri.app.icon
                color: ts.r4Accent
                font.family: ts.icons; font.pixelSize: 21 * ts.u
                font.variableAxes: ({ "FILL": 0, "wght": 300 })
                renderType: Text.CurveRendering
            }
        }
        Text {
            visible: ri.label
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
            text: ri.app.label
            color: "white"
            style: Text.Raised; styleColor: Qt.rgba(0, 0, 0, 0.6)
            font.family: ts.sans; font.bold: true; font.pixelSize: 9.5 * ts.u
        }
        MouseArea { id: riArea; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: ri.app.act() }
    }

    // HiBy R4: big bold clock + date, then the tiles in a plain 4-column grid
    // (columns at 52 / 113 / 176 / 236 u), and a dock of four without labels
    readonly property var r4Apps: [
        { app: apps[0], c: 0, r: 0 },
        { app: Object.assign({}, apps[1], { full: true }), c: 1, r: 0 },
        { app: apps[2], c: 2, r: 0 },
        { app: apps[3], c: 3, r: 0 },
        { app: apps[4], c: 0, r: 1 },
        { app: apps[5], c: 1, r: 1 },
        { app: { icon: "shuffle", label: "Shuffle", act: () => { if (!player.shuffle) player.toggleShuffle(); ts.push(ts.nowPlaying) } }, c: 2, r: 1 },
    ]
    readonly property var r4Dock: [
        { icon: "play_circle", label: "Now Playing", act: () => ts.push(ts.nowPlaying) },
        { icon: "folder_open", label: "Library", act: () => ts.push(hibyHome) },
        { icon: "speaker_group", label: "Players", act: () => ts.push(playersPage) },
        { icon: "settings", label: "Settings", act: () => ts.push(settingsPage) },
    ]
    Component {
        id: r4Home
        Item {
            readonly property string backdrop: "stripes"
            readonly property bool noMini: true
            readonly property var cols: [52, 113, 176, 236]   // even spacing: 61-63 u apart
            readonly property var rows: [150, 215]
            Clock { x: 44 * ts.u; y: 40 * ts.u; big: 44; heavy: true }
            Repeater {
                model: ts.r4Apps
                R4Icon {
                    required property var modelData
                    app: modelData.app
                    x: parent.cols[modelData.c] * ts.u - width / 2
                    y: parent.rows[modelData.r] * ts.u - th / 2
                }
            }
            Repeater {
                model: ts.r4Dock
                R4Icon {
                    required property var modelData
                    required property int index
                    app: modelData
                    label: false
                    x: parent.cols[index] * ts.u - width / 2
                    y: parent.height - 70 * ts.u
                }
            }
        }
    }

    // ================= HiBy R4 × EVA =================
    // The collab's launcher (from the user's image): black, an amber HUD frame (rules with ticks, corner
    // brackets), a dark maroon panel dotted with little rings; "標準時 Standard Time"; the clock in an amber
    // neon box with a "Live" tab, big white digits and h/時 m/分; a neon music card with three transport keys;
    // four lime neon hexagons. No logos (the original's card shows the NERV mark; here it's the cover art).
    readonly property color evaAmber: "#ffc23a"
    readonly property color evaOrange: "#ff9a2a"
    readonly property color evaLime: "#a6f03a"
    Component {
        id: evaHome
        Item {
            id: eh
            readonly property bool noMini: true
            property date now: new Date()
            Timer { interval: 5000; running: true; repeat: true; onTriggered: eh.now = new Date() }

            // HUD lines and the panel's rings
            Canvas {
                anchors.fill: parent
                onWidthChanged: requestPaint()
                onPaint: {
                    const ctx = getContext("2d"), u = ts.u
                    ctx.reset()
                    ctx.scale(u, u)
                    ctx.strokeStyle = "#d9a01e"
                    ctx.lineWidth = 0.9
                    const line = (x0, y0, x1, y1) => { ctx.beginPath(); ctx.moveTo(x0, y0); ctx.lineTo(x1, y1); ctx.stroke() }
                    // top and bottom rules, broken, with T ticks
                    for (const y of [15, 482]) {
                        const d = y < 100 ? 1 : -1
                        for (const [a, b] of [[8, 60], [66, 131], [137, 203], [209, 275], [281, 292]]) line(a, y, b, y)
                        for (const x of [70, 142, 214]) line(x, y, x, y + 4 * d)
                        line(8, y, 8, y + 4 * d); line(292, y, 292, y + 4 * d)
                    }
                    // little diagonals off the top rule
                    for (const x of [72, 146, 218]) line(x + 4, 19, x + 18, 30)
                    // side ticks ⊢ / ⊣ with a diagonal running in
                    for (const y of [128, 222, 316, 409]) { line(8, y - 3, 8, y + 3); line(8, y, 13, y); line(13, y, 20, y + 8) }
                    for (const y of [143, 237, 331, 424]) { line(292, y - 3, 292, y + 3); line(287, y, 292, y); line(287, y, 280, y - 8) }
                    // panel outline (thin, offset)
                    ctx.strokeStyle = "rgba(217,160,30,0.55)"
                    ctx.strokeRect(17, 25, 266, 447)
                }
            }
            Rectangle {     // the maroon panel
                x: 21 * ts.u; y: 29 * ts.u
                width: 258 * ts.u; height: 439 * ts.u
                radius: 3 * ts.u
                gradient: Gradient {
                    GradientStop { position: 0; color: "#4a1414" }
                    GradientStop { position: 0.55; color: "#3a0f10" }
                    GradientStop { position: 1; color: "#2a0909" }
                }
            }
            // rings dotted over the panel (pairs/triples at the ends of each row)
            Repeater {
                model: {
                    const out = []
                    for (const y of [52, 210, 395]) {
                        for (const x of [96, 150, 204]) out.push([x, y])
                        out.push([30, y - 6], [30, y + 6], [38, y], [271, y - 6], [271, y + 6], [263, y])
                    }
                    return out
                }
                Rectangle {
                    required property var modelData
                    x: (modelData[0] - 2.2) * ts.u; y: (modelData[1] - 2.2) * ts.u
                    width: 4.4 * ts.u; height: width; radius: width / 2
                    color: "transparent"
                    border.width: Math.max(1, 0.8 * ts.u); border.color: "#c98a1c"
                    opacity: 0.8
                }
            }

            // 標準時 Standard Time
            Rectangle { x: 25 * ts.u; y: 37 * ts.u; width: Math.max(1, 1.2 * ts.u); height: 36 * ts.u; color: ts.evaOrange }
            Rectangle { x: 117 * ts.u; y: 37 * ts.u; width: Math.max(1, 1.2 * ts.u); height: 36 * ts.u; color: ts.evaOrange }
            Text {
                x: 31 * ts.u; y: 34 * ts.u
                text: "標準時"
                color: ts.evaOrange
                font.family: "Noto Serif CJK JP"; font.weight: Font.Black; font.pixelSize: 27 * ts.u
            }
            Text {
                x: 44 * ts.u; y: 66 * ts.u
                text: "Standard Time"
                color: "#f2c9a0"
                font.family: ts.sans; font.pixelSize: 6.5 * ts.u
            }

            // ---- neon pieces (amber), glowing ----
            Item {
                anchors.fill: parent
                layer.enabled: true
                layer.effect: MultiEffect {
                    shadowEnabled: true
                    shadowColor: "#ff9d00"
                    shadowBlur: 0.55
                    shadowOpacity: 1
                    shadowHorizontalOffset: 0; shadowVerticalOffset: 0
                    blurMax: 16
                }
                // the clock box, with the "Live" tab on its top left
                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        strokeColor: ts.evaAmber
                        strokeWidth: 2 * ts.u
                        fillColor: "transparent"
                        joinStyle: ShapePath.MiterJoin
                        PathSvg {
                            readonly property real u: ts.u
                            path: `M ${49*u} ${87*u} L ${94*u} ${87*u} L ${103*u} ${95*u} L ${277*u} ${95*u} L ${277*u} ${171*u}
                                   L ${62*u} ${171*u} L ${62*u} ${114*u} L ${49*u} ${107*u} Z`
                        }
                    }
                }
                // music card + its three keys
                Rectangle {
                    x: 21 * ts.u; y: 224 * ts.u; width: 258 * ts.u; height: 95 * ts.u
                    radius: 3 * ts.u
                    color: "transparent"
                    border.width: 1.8 * ts.u; border.color: ts.evaAmber
                }
                Repeater {
                    model: 3
                    Rectangle {
                        required property int index
                        x: (21 + index * 87) * ts.u; y: 321 * ts.u
                        width: 84 * ts.u; height: 44 * ts.u
                        radius: 2 * ts.u
                        color: "transparent"
                        border.width: 1.8 * ts.u; border.color: ts.evaAmber
                    }
                }
                Rectangle {     // cover frame
                    x: 35 * ts.u; y: 239 * ts.u; width: 67 * ts.u; height: 67 * ts.u
                    color: "transparent"
                    border.width: 1.4 * ts.u; border.color: ts.evaAmber
                }
            }

            // clock text: Bebas Neue digits, split across the middle like a flip clock,
            // with a soft shadow under them
            Text { x: 63 * ts.u; y: 89 * ts.u; text: "Live"; color: ts.evaAmber; font.family: ts.sans; font.pixelSize: 10 * ts.u }
            component EvaDigits: Item {
                id: ed
                property string text
                width: dg.implicitWidth; height: 64 * ts.u
                Text {
                    id: dg
                    y: ed.height - baselineOffset
                    text: ed.text
                    color: "white"
                    font.family: "Bebas Neue"      // matched to the collab's clock (user installed it in ~/.local/share/fonts)
                    font.bold: true                // Bebas has one weight; the collab's digits are heavier
                    style: Text.Outline; styleColor: "white"
                    font.pixelSize: 88 * ts.u
                    font.letterSpacing: 1 * ts.u
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        shadowEnabled: true; shadowColor: "#000000"; shadowOpacity: 0.55
                        shadowBlur: 0.3; shadowHorizontalOffset: 0; shadowVerticalOffset: 2 * ts.u
                    }
                }
                Rectangle {     // the split
                    width: parent.width; height: Math.max(1, 1.3 * ts.u)
                    y: parent.height / 2
                    color: "#3a0f10"
                }
            }
            EvaDigits { x: 82 * ts.u; y: 102 * ts.u; text: Qt.formatTime(eh.now, "hh") }
            EvaDigits { x: 187 * ts.u; y: 102 * ts.u; text: Qt.formatTime(eh.now, "mm") }
            Text { x: 159 * ts.u; y: 103 * ts.u; text: "h"; color: ts.evaAmber; font.family: ts.sans; font.pixelSize: 10 * ts.u }
            Text { x: 158 * ts.u; y: 148 * ts.u; text: "時"; color: ts.evaOrange; font.family: "Noto Sans CJK JP"; font.bold: true; font.pixelSize: 11 * ts.u }
            Text { x: 263 * ts.u; y: 103 * ts.u; text: "m"; color: ts.evaAmber; font.family: ts.sans; font.pixelSize: 10 * ts.u }
            Text { x: 263 * ts.u; y: 148 * ts.u; text: "分"; color: ts.evaOrange; font.family: "Noto Sans CJK JP"; font.bold: true; font.pixelSize: 11 * ts.u }

            // music card contents
            Rectangle {
                x: 37 * ts.u; y: 241 * ts.u; width: 63 * ts.u; height: 63 * ts.u
                color: "#5a1c14"
                clip: true
                Image {
                    anchors.fill: parent
                    source: player.artUrl
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize: Qt.size(160, 160)
                }
                Text {
                    anchors.centerIn: parent
                    visible: !player.artUrl
                    text: "music_note"; color: "#ff4a3a"
                    font.family: ts.icons; font.pixelSize: 30 * ts.u
                }
            }
            Text {
                anchors.right: parent.right; anchors.rightMargin: 27 * ts.u
                y: 228 * ts.u
                visible: player.hasTrack
                text: /spotify/i.test(player.current) ? "SPOTIFY" : (player.currentLabel || "").toUpperCase()
                color: "#ff7a1a"
                font.family: ts.sans; font.bold: true; font.pixelSize: 9 * ts.u
            }
            Column {
                x: 113 * ts.u; y: 252 * ts.u
                width: 156 * ts.u
                spacing: 4 * ts.u
                Text {
                    width: parent.width; elide: Text.ElideRight
                    text: player.hasTrack ? player.title.toUpperCase() : "NOTHING PLAYING"
                    color: ts.evaAmber
                    font.family: ts.sans; font.pixelSize: 13 * ts.u
                }
                Text {
                    width: parent.width; elide: Text.ElideRight
                    visible: player.hasTrack
                    text: player.artist
                    color: "#f3e3d2"
                    font.family: ts.sans; font.pixelSize: 10 * ts.u
                }
            }
            MouseArea { x: 21 * ts.u; y: 224 * ts.u; width: 258 * ts.u; height: 95 * ts.u; cursorShape: Qt.PointingHandCursor; onClicked: ts.push(ts.nowPlaying) }
            Repeater {
                model: [
                    { icon: "fast_rewind", f: () => player.previous() },
                    { icon: player.playing ? "pause" : "play_arrow", f: () => player.playPause() },
                    { icon: "fast_forward", f: () => player.next() },
                ]
                Rectangle {
                    required property var modelData
                    required property int index
                    x: (21 + index * 87 + 6) * ts.u; y: 327 * ts.u
                    width: 72 * ts.u; height: 32 * ts.u
                    color: keyArea.pressed ? "#a3481f" : "#8a3a1c"
                    Text {
                        anchors.centerIn: parent
                        text: modelData.icon
                        color: "#ff3a58"
                        font.family: ts.icons; font.pixelSize: 24 * ts.u
                        font.variableAxes: ({ "FILL": 1 })
                        renderType: Text.CurveRendering
                    }
                    MouseArea { id: keyArea; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: modelData.f() }
                }
            }

            // four lime hexagons
            Item {
                anchors.fill: parent
                layer.enabled: true
                layer.effect: MultiEffect {
                    shadowEnabled: true; shadowColor: "#8ee020"; shadowBlur: 0.5; shadowOpacity: 0.9
                    shadowHorizontalOffset: 0; shadowVerticalOffset: 0
                    blurMax: 16
                }
                Repeater {
                    model: [
                        { icon: "library_music", f: () => ts.push(hibyHome) },
                        { icon: "queue_music", f: () => ts.library("playlists", "Playlists") },
                        { icon: "speaker_group", f: () => ts.push(playersPage) },
                        { icon: "settings", f: () => ts.push(settingsPage) },
                    ]
                    Item {
                        id: hex
                        required property var modelData
                        required property int index
                        readonly property real r: 26 * ts.u
                        x: [48, 115, 182, 250][index] * ts.u - r
                        y: 444 * ts.u - r * 0.87
                        width: 2 * r; height: 1.74 * r
                        Shape {
                            anchors.fill: parent
                            preferredRendererType: Shape.CurveRenderer
                            ShapePath {
                                strokeColor: ts.evaLime
                                strokeWidth: 2 * ts.u
                                fillColor: hexArea.pressed ? "#55701a" : "#3d5212"
                                joinStyle: ShapePath.MiterJoin
                                PathSvg {
                                    readonly property real r: hex.r
                                    readonly property real h: hex.height
                                    path: `M 0 ${h/2} L ${r/2} 0 L ${1.5*r} 0 L ${2*r} ${h/2} L ${1.5*r} ${h} L ${r/2} ${h} Z`
                                }
                            }
                        }
                        Shape {     // inner hexagon line
                            anchors.fill: parent
                            anchors.margins: 6 * ts.u
                            preferredRendererType: Shape.CurveRenderer
                            ShapePath {
                                strokeColor: Qt.rgba(0.65, 0.94, 0.23, 0.45)
                                strokeWidth: 1 * ts.u
                                fillColor: "transparent"
                                PathSvg {
                                    readonly property real w: hex.width - 12 * ts.u
                                    readonly property real h: hex.height - 12 * ts.u
                                    path: `M 0 ${h/2} L ${w/4} 0 L ${3*w/4} 0 L ${w} ${h/2} L ${3*w/4} ${h} L ${w/4} ${h} Z`
                                }
                            }
                        }
                        Text {
                            anchors.centerIn: parent
                            text: hex.modelData.icon
                            color: ts.evaLime
                            font.family: ts.icons; font.pixelSize: 26 * ts.u
                            font.variableAxes: ({ "FILL": 0, "wght": 400 })
                            renderType: Text.CurveRendering
                        }
                        MouseArea { id: hexArea; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: hex.modelData.f() }
                    }
                }
            }
        }
    }

    // HiBy R8 II: big clock and date, music widget, a dock of app icons
    Component {
        id: r8Home
        Item {
            readonly property string backdrop: "night"
            readonly property bool noMini: true
            Clock { x: 22 * ts.u; y: 34 * ts.u; big: 50; dateBeside: false }
            // music widget
            Rectangle {
                x: 14 * ts.u; y: 170 * ts.u
                width: parent.width - 28 * ts.u
                height: 92 * ts.u
                radius: 14 * ts.u
                color: Qt.rgba(0.1, 0.1, 0.11, 0.72)
                MouseArea { anchors.fill: parent; onClicked: ts.push(ts.nowPlaying) }
                Rectangle {
                    id: wIcon
                    x: 12 * ts.u; y: 12 * ts.u
                    width: 38 * ts.u; height: width; radius: 9 * ts.u
                    color: "#f2c230"
                    Image {
                        anchors.fill: parent; anchors.margins: 0
                        source: player.artUrl; sourceSize: Qt.size(96, 96)
                        fillMode: Image.PreserveAspectCrop; asynchronous: true
                        visible: status === Image.Ready
                    }
                }
                Column {
                    anchors.left: wIcon.right; anchors.leftMargin: 10 * ts.u
                    anchors.right: parent.right; anchors.rightMargin: 12 * ts.u
                    y: 14 * ts.u
                    Text { width: parent.width; elide: Text.ElideRight; text: player.hasTrack ? player.title : "HiBy Music"; color: "white"; font.family: ts.sans; font.bold: true; font.pixelSize: 13 * ts.u }
                    Text { width: parent.width; elide: Text.ElideRight; text: player.artist; color: Qt.rgba(1, 1, 1, 0.75); font.family: ts.sans; font.pixelSize: 11 * ts.u }
                }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom; anchors.bottomMargin: 4 * ts.u
                    spacing: 28 * ts.u
                    IconButton { icon: "fast_rewind"; size: 22; onClicked: player.previous() }
                    IconButton { icon: player.playing ? "pause" : "play_arrow"; size: 28; onClicked: player.playPause() }
                    IconButton { icon: "fast_forward"; size: 22; onClicked: player.next() }
                }
            }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 34 * ts.u
                spacing: 2 * ts.u
                Repeater {
                    model: [ts.apps[2], ts.apps[1], ts.apps[0], ts.apps[6], ts.apps[7]]
                    AppIcon { required property var modelData; app: modelData; look: "squircle"; d: 34; label: false }
                }
            }
        }
    }

    // iBasso DX320: a plain Android home, two rows of apps on the wallpaper
    Component {
        id: dx320Home
        Item {
            readonly property string backdrop: "art"
            readonly property bool noMini: true
            Grid {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 16 * ts.u
                columns: 4
                rowSpacing: 16 * ts.u
                columnSpacing: 8 * ts.u
                Repeater { model: ts.apps; AppIcon { required property var modelData; app: modelData; look: "android"; d: 38 } }
            }
        }
    }

    readonly property Component nowPlaying: mango ? mangoNowPlaying
                                          : currentModel && currentModel.np === "full" ? hibyFullNowPlaying
                                          : currentModel && currentModel.np === "ring" ? hibyRingNowPlaying
                                          : currentModel && currentModel.np === "miku" ? mikuNowPlaying : hibyNowPlaying

    // ================= HiBy R6 Pro II =================
    // From review photos (headfonics, mobileaudiophile): the stock purple "waves" wallpaper, a big thin
    // clock with the date under it, a dock of white rounded icons with purple glyphs; ◀ ● ■ keys.
    // HiBy Music here is the newer look: icon tabs + Title / Album / Artist / Playlist, album grid,
    // yellow accents; Now Playing has a big cover and a ring round the play key with the progress in yellow.
    readonly property color r6Glyph: "#6a35dc"
    readonly property var r6Dock: [
        { icon: "library_music", label: "HiBy Music", act: () => ts.push(r6Library) },
        { icon: "play_circle", label: "Now Playing", act: () => ts.push(ts.nowPlaying) },
        { icon: "graphic_eq", label: "Spotify", act: () => ts.push(spotifyPage) },
        { icon: "speaker_group", label: "Players", act: () => ts.push(playersPage) },
        { icon: "settings", label: "Settings", act: () => ts.push(settingsPage) },
    ]
    Component {
        id: r6Home
        Item {
            readonly property string backdrop: "waves"
            readonly property bool noMini: true
            property date now: new Date()
            Timer { interval: 15000; running: true; repeat: true; onTriggered: parent.now = new Date() }
            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 46 * ts.u
                spacing: 0
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatTime(parent.parent.now, "hh:mm")
                    color: "white"
                    font.family: ts.sans; font.weight: Font.Light; font.pixelSize: 64 * ts.u
                    font.letterSpacing: 1 * ts.u
                }
                Text {
                    anchors.right: parent.right; anchors.rightMargin: 4 * ts.u
                    text: Qt.formatDate(parent.parent.now, "ddd, MMM d")
                    color: Qt.rgba(1, 1, 1, 0.85)
                    font.family: ts.sans; font.pixelSize: 11 * ts.u
                }
            }
            // a small music card under the clock (HiBy's widget): the cover, the song, play
            Rectangle {
                visible: player.hasTrack
                x: 22 * ts.u; y: 170 * ts.u
                width: parent.width - 44 * ts.u; height: 58 * ts.u
                radius: 14 * ts.u
                color: Qt.rgba(0.08, 0.03, 0.2, 0.55)
                border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.12)
                MouseArea { anchors.fill: parent; onClicked: ts.push(ts.nowPlaying) }
                Image {
                    id: r6wArt
                    x: 9 * ts.u; anchors.verticalCenter: parent.verticalCenter
                    width: 40 * ts.u; height: width
                    source: player.artUrl; sourceSize: Qt.size(96, 96)
                    fillMode: Image.PreserveAspectCrop; asynchronous: true
                }
                Column {
                    anchors.left: r6wArt.right; anchors.leftMargin: 10 * ts.u
                    anchors.right: r6wPlay.left; anchors.rightMargin: 6 * ts.u
                    anchors.verticalCenter: parent.verticalCenter
                    Text { width: parent.width; elide: Text.ElideRight; text: player.title; color: "white"; font.family: ts.sans; font.bold: true; font.pixelSize: 12.5 * ts.u }
                    Text { width: parent.width; elide: Text.ElideRight; text: player.artist; color: Qt.rgba(1, 1, 1, 0.7); font.family: ts.sans; font.pixelSize: 10.5 * ts.u }
                }
                IconButton {
                    id: r6wPlay
                    anchors.right: parent.right; anchors.rightMargin: 6 * ts.u
                    anchors.verticalCenter: parent.verticalCenter
                    icon: player.playing ? "pause" : "play_arrow"; size: 24
                    onClicked: player.playPause()
                }
            }
            // the dock
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom; anchors.bottomMargin: 18 * ts.u
                spacing: 18 * ts.u
                Repeater {
                    model: ts.r6Dock
                    Rectangle {
                        required property var modelData
                        width: 38 * ts.u; height: width
                        radius: 10 * ts.u
                        color: "#f7f5ff"
                        opacity: r6dArea.pressed ? 0.7 : 1
                        Text {
                            anchors.centerIn: parent
                            text: parent.modelData.icon
                            color: ts.r6Glyph
                            font.family: ts.icons; font.pixelSize: 23 * ts.u
                            font.variableAxes: ({ "FILL": 1 })
                            renderType: Text.CurveRendering
                        }
                        MouseArea { id: r6dArea; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: parent.modelData.act() }
                    }
                }
            }
        }
    }

    // HiBy Music library (R6 Pro II): a row of icon tabs (you / music / playlists / cloud / streaming / search),
    // then Title / Album / Artist / Playlist with the current one in yellow; albums and playlists as a
    // three-across grid of covers with the name and artist under each
    Component {
        id: r6Library
        Item {
            id: rl
            property int tab: 1
            readonly property var tabs: ["Title", "Album", "Artist", "Playlist"]
            readonly property bool grid: tab === 1 || tab === 3
            readonly property var gridItems: {
                ts.libRev
                if (!spotify.signedIn) return []
                return tab === 1 ? spotify.albums().map(a => ({ label: a.name, sub: a.artist, art: a.art,
                                                                act: () => ts.nav.open("album", a, a.name) }))
                                 : spotify.playlists().map(p => ({ label: p.name, sub: p.owned ? "" : "Followed", art: p.art,
                                                                   act: () => ts.nav.open("playlist", p, p.name) }))
            }
            readonly property var listItems: {
                ts.libRev
                return Library.items(spotify, tab === 0 ? "songs" : tab === 2 ? "artists" : "albums", null, ts.nav)
            }
            Row {       // icon tabs
                id: iconTabs
                anchors.horizontalCenter: parent.horizontalCenter
                y: 6 * ts.u
                spacing: 20 * ts.u
                Repeater {
                    model: [{ i: "account_circle" }, { i: "music_note", on: true }, { i: "queue_music", t: 3 },
                            { i: "cloud", act: () => ts.push(sourcesPage) }, { i: "podcasts", act: () => ts.push(playersPage) },
                            { i: "search", act: () => ts.push(spotifyPage) }]
                    Text {
                        required property var modelData
                        text: modelData.i
                        color: modelData.on ? ts.accent : Qt.rgba(1, 1, 1, 0.72)
                        font.family: ts.icons; font.pixelSize: 21 * ts.u
                        font.variableAxes: ({ "FILL": modelData.on ? 1 : 0 })
                        renderType: Text.CurveRendering
                        MouseArea {
                            anchors.fill: parent; anchors.margins: -4 * ts.u
                            onClicked: { if (parent.modelData.act) parent.modelData.act(); else if (parent.modelData.t) rl.tab = parent.modelData.t }
                        }
                    }
                }
            }
            Row {       // text tabs
                id: textTabs
                x: 16 * ts.u; y: 38 * ts.u
                spacing: 26 * ts.u
                Repeater {
                    model: rl.tabs
                    Text {
                        required property var modelData
                        required property int index
                        text: modelData
                        color: index === rl.tab ? ts.accent : Qt.rgba(1, 1, 1, 0.8)
                        font.family: ts.sans; font.bold: index === rl.tab; font.pixelSize: 13 * ts.u
                        MouseArea { anchors.fill: parent; anchors.margins: -6 * ts.u; onClicked: rl.tab = parent.index }
                    }
                }
            }
            GridView {
                id: gv
                visible: rl.grid && spotify.signedIn
                anchors { top: textTabs.bottom; topMargin: 10 * ts.u; left: parent.left; right: parent.right; bottom: parent.bottom }
                leftMargin: 6 * ts.u
                clip: true
                cellWidth: (width - 12 * ts.u) / 3
                cellHeight: cellWidth + 34 * ts.u
                model: rl.gridItems
                boundsBehavior: Flickable.StopAtBounds
                ScrollIndicator.vertical: ScrollIndicator {}
                delegate: Item {
                    required property var modelData
                    width: gv.cellWidth; height: gv.cellHeight
                    Rectangle {
                        id: gArt
                        x: 3 * ts.u; width: parent.width - 6 * ts.u; height: width
                        color: "#2a2a2e"
                        Text { anchors.centerIn: parent; text: "album"; color: "#55555c"; font.family: ts.icons; font.pixelSize: 30 * ts.u }
                        Image {
                            anchors.fill: parent
                            source: parent.parent.modelData.art || ""
                            sourceSize: Qt.size(200, 200)
                            fillMode: Image.PreserveAspectCrop; asynchronous: true
                        }
                    }
                    Text {
                        anchors.top: gArt.bottom; anchors.topMargin: 3 * ts.u
                        x: 3 * ts.u; width: gArt.width; elide: Text.ElideRight
                        text: parent.modelData.label; color: ts.text
                        font.family: ts.sans; font.pixelSize: 11.5 * ts.u
                    }
                    Text {
                        y: gArt.height + 19 * ts.u
                        x: 3 * ts.u; width: gArt.width; elide: Text.ElideRight
                        text: parent.modelData.sub; color: ts.sub
                        font.family: ts.sans; font.pixelSize: 10 * ts.u
                    }
                    MouseArea { anchors.fill: parent; onClicked: parent.modelData.act() }
                }
            }
            ListView {
                visible: !gv.visible
                anchors { top: textTabs.bottom; topMargin: 8 * ts.u; left: parent.left; right: parent.right; bottom: parent.bottom }
                clip: true
                model: spotify.signedIn ? rl.listItems : Library.items(spotify, "songs", null, ts.nav)
                boundsBehavior: Flickable.StopAtBounds
                ScrollIndicator.vertical: ScrollIndicator {}
                delegate: Item {
                    id: lrow
                    required property var modelData
                    width: ListView.view.width; height: 46 * ts.u
                    Rectangle {
                        id: lArt
                        visible: !!lrow.modelData.art
                        x: 12 * ts.u; anchors.verticalCenter: parent.verticalCenter
                        width: 34 * ts.u; height: width; color: "#2a2a2e"
                        Image { anchors.fill: parent; source: lrow.modelData.art || ""; sourceSize: Qt.size(96, 96); fillMode: Image.PreserveAspectCrop; asynchronous: true }
                    }
                    Column {
                        x: lrow.modelData.art ? 56 * ts.u : 16 * ts.u
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - x - 16 * ts.u
                        Text { width: parent.width; elide: Text.ElideRight; text: lrow.modelData.label; color: ts.text; font.family: ts.sans; font.pixelSize: 13.5 * ts.u }
                        Text { visible: !!lrow.modelData.sub; width: parent.width; elide: Text.ElideRight; text: lrow.modelData.sub || ""; color: ts.sub; font.family: ts.sans; font.pixelSize: 11 * ts.u }
                    }
                    Rectangle { anchors.bottom: parent.bottom; x: 16 * ts.u; width: parent.width - x; height: 1; color: Qt.rgba(1, 1, 1, 0.06) }
                    MouseArea { anchors.fill: parent; onClicked: if (lrow.modelData.action) lrow.modelData.action() }
                }
            }
        }
    }

    // HiBy Music Now Playing on the R6 Pro II (photo): ⌄ + title/artist + ⋮; a big square cover; repeat and
    // heart beside its bottom; the format line ("44.1KHz | 24bits | 1622Kbps") between two icons; then
    // ⏮ — a ring with the elapsed / total time inside it and the progress drawn round it in yellow,
    // the play key in its middle tinted from the cover — ⏭
    Component {
        id: hibyRingNowPlaying
        Item {
            id: rn
            readonly property bool coverBackdrop: true
            readonly property bool noMini: true
            property bool lyricsOn: false
            readonly property real frac: player.length > 0 ? Math.min(1, player.position / player.length) : 0
            readonly property bool liked: {
                ts.libRev
                const t = player.title, a = player.artist
                return !!t && spotify.signedIn && spotify.songs().some(s => s.name === t && (!a || a.indexOf(s.artist.split(",")[0]) >= 0))
            }
            readonly property string format: player.current.indexOf("spotifyd") === 0 || player.current.indexOf("spotify") === 0
                                              ? "44.1KHz | 16bits | 320Kbps" : "44.1KHz | 16bits"

            Item {      // top: ⌄, title over artist, ⋮
                id: rtop
                width: parent.width; height: 44 * ts.u
                IconButton { x: 2 * ts.u; anchors.verticalCenter: parent.verticalCenter; icon: "keyboard_arrow_down"; size: 22; onClicked: ts.back() }
                Column {
                    anchors.centerIn: parent
                    width: parent.width - 100 * ts.u
                    Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: player.title || "Not playing"; color: ts.text; font.family: ts.sans; font.bold: true; font.pixelSize: 13 * ts.u }
                    Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: player.artist; color: ts.sub; font.family: ts.sans; font.pixelSize: 10.5 * ts.u }
                }
                IconButton { anchors.right: parent.right; anchors.rightMargin: 2 * ts.u; anchors.verticalCenter: parent.verticalCenter; icon: "more_vert"; size: 20; onClicked: ts.push(settingsPage) }
            }

            // the cover (tap: lyrics)
            Item {
                id: rcover
                x: 22 * ts.u; y: 50 * ts.u
                width: parent.width - 44 * ts.u; height: width
                Rectangle { anchors.fill: parent; color: "#1d1d22"; visible: !rnArt.visible
                    Text { anchors.centerIn: parent; text: "music_note"; color: "#4a4a52"; font.family: ts.icons; font.pixelSize: 70 * ts.u } }
                Image {
                    id: rnArt
                    anchors.fill: parent
                    visible: !rn.lyricsOn && status === Image.Ready
                    source: player.artUrl; sourceSize: Qt.size(600, 600)
                    fillMode: Image.PreserveAspectCrop; asynchronous: true; mipmap: true
                }
                Rectangle { anchors.fill: parent; visible: rn.lyricsOn; color: Qt.rgba(0, 0, 0, 0.45) }
                LyricsView {
                    visible: rn.lyricsOn
                    anchors.fill: parent; anchors.margins: 10 * ts.u
                    u: ts.u; font: ts.sans; textColor: "white"; dimColor: Qt.rgba(1, 1, 1, 0.4); size: 14; clickable: true
                }
                MouseArea { anchors.fill: parent; z: -1; onClicked: rn.lyricsOn = !rn.lyricsOn }
            }

            // under the cover: repeat ... heart, then queue-mode ... format ... list
            IconButton {
                x: 14 * ts.u; y: rcover.y + rcover.height + 6 * ts.u
                icon: player.loop === "Track" ? "repeat_one" : player.shuffle ? "shuffle" : player.loop === "Playlist" ? "repeat" : "sync"
                size: 19; fill: false
                color: player.shuffle || player.loop !== "None" ? ts.accent : ts.text
                onClicked: { if (player.loop === "None" && !player.shuffle) player.cycleLoop()
                             else if (player.loop === "Playlist") player.cycleLoop()
                             else if (player.loop === "Track") { player.cycleLoop(); player.toggleShuffle() }
                             else player.toggleShuffle() }
            }
            IconButton {
                anchors.right: parent.right; anchors.rightMargin: 14 * ts.u
                y: rcover.y + rcover.height + 6 * ts.u
                icon: "favorite"; size: 19; fill: rn.liked
                color: rn.liked ? "#ff4d6a" : ts.text
            }
            Item {
                id: fmtRow
                y: rcover.y + rcover.height + 36 * ts.u
                width: parent.width; height: 28 * ts.u
                IconButton { x: 14 * ts.u; anchors.verticalCenter: parent.verticalCenter; icon: "lyrics"; size: 18; fill: false; color: rn.lyricsOn ? ts.accent : ts.text; onClicked: rn.lyricsOn = !rn.lyricsOn }
                Text {
                    anchors.centerIn: parent
                    text: rn.format
                    color: ts.text
                    font.family: ts.sans; font.bold: true; font.pixelSize: 10.5 * ts.u
                }
                IconButton { anchors.right: parent.right; anchors.rightMargin: 14 * ts.u; anchors.verticalCenter: parent.verticalCenter; icon: "menu"; size: 19; onClicked: ts.push(r6Library) }
            }

            // the ring
            Item {
                id: ring
                readonly property real d: 150 * ts.u
                width: d; height: d
                anchors.horizontalCenter: parent.horizontalCenter
                y: fmtRow.y + fmtRow.height + 8 * ts.u
                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {     // outer ring
                        strokeColor: Qt.rgba(1, 1, 1, 0.55); strokeWidth: 1.4 * ts.u; fillColor: "transparent"
                        PathAngleArc { centerX: ring.d / 2; centerY: ring.d / 2; radiusX: ring.d / 2 - 2 * ts.u; radiusY: radiusX; startAngle: 0; sweepAngle: 360 }
                    }
                    ShapePath {     // inner ring
                        strokeColor: Qt.rgba(1, 1, 1, 0.3); strokeWidth: 1 * ts.u; fillColor: Qt.rgba(0, 0, 0, 0.18)
                        PathAngleArc { centerX: ring.d / 2; centerY: ring.d / 2; radiusX: ring.d / 2 - 12 * ts.u; radiusY: radiusX; startAngle: 0; sweepAngle: 360 }
                    }
                    ShapePath {     // progress, from the top, clockwise
                        strokeColor: ts.accent; strokeWidth: 2.6 * ts.u; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                        PathAngleArc { centerX: ring.d / 2; centerY: ring.d / 2; radiusX: ring.d / 2 - 2 * ts.u; radiusY: radiusX; startAngle: -90; sweepAngle: 360 * Math.max(0.002, rn.frac) }
                    }
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    x: 22 * ts.u
                    text: ts.fmt(player.position); color: ts.text
                    font.family: ts.sans; font.pixelSize: 10 * ts.u
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.right: parent.right; anchors.rightMargin: 22 * ts.u
                    text: ts.fmt(player.length); color: ts.text
                    font.family: ts.sans; font.pixelSize: 10 * ts.u
                }
                // the play key: the cover squeezed to a few pixels and blurred = its main colour
                Item {
                    id: key
                    anchors.centerIn: parent
                    width: 46 * ts.u; height: width
                    Rectangle { id: keyMask; anchors.fill: parent; radius: width / 2; visible: false; layer.enabled: true }
                    Rectangle { anchors.fill: parent; radius: width / 2; color: "#e8e2d0" }
                    Image { id: keyArt; anchors.fill: parent; source: player.artUrl; sourceSize: Qt.size(3, 3); smooth: true; visible: false }
                    MultiEffect {
                        anchors.fill: parent
                        source: keyArt
                        visible: keyArt.status === Image.Ready
                        maskEnabled: true; maskSource: keyMask
                        blurEnabled: true; blur: 1; blurMax: 32
                        brightness: 0.25; saturation: 0.1
                    }
                    Text {
                        anchors.centerIn: parent
                        text: player.playing ? "pause" : "play_arrow"
                        color: Qt.rgba(1, 1, 1, 0.95)
                        style: Text.Raised; styleColor: Qt.rgba(0, 0, 0, 0.25)
                        font.family: ts.icons; font.pixelSize: 26 * ts.u
                        font.variableAxes: ({ "FILL": 1 })
                        renderType: Text.CurveRendering
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: player.playPause() }
                }
                // drag round the ring to seek
                MouseArea {
                    anchors.fill: parent
                    z: -1
                    function seekAt(m) {
                        const a = Math.atan2(m.y - height / 2, m.x - width / 2) + Math.PI / 2
                        const f = ((a < 0 ? a + 2 * Math.PI : a) / (2 * Math.PI))
                        if (player.length > 0) player.seekTo(f * player.length)
                    }
                    onClicked: m => { const r = Math.hypot(m.x - width / 2, m.y - height / 2); if (r > width / 2 - 18 * ts.u) seekAt(m) }
                }
            }
            IconButton { anchors.verticalCenter: ring.verticalCenter; x: 18 * ts.u; icon: "skip_previous"; size: 26; onClicked: player.previous() }
            IconButton { anchors.verticalCenter: ring.verticalCenter; anchors.right: parent.right; anchors.rightMargin: 18 * ts.u; icon: "skip_next"; size: 26; onClicked: player.next() }
        }
    }

    // ================= HiBy Digital M500 (Hatsune Miku edition) =================
    // From HiBy's render + review photos (kajetblog, audiophile-heaven): the home has a frosted pill
    // clock with a pink colon, a frosted music card (cover in a pink frame, title, "HIBY MUSIC", ⏪ ⏸ ⏩)
    // and a dock of white rounded icons with teal / pink glyphs; gesture bar. Its HiBy Music is a collab
    // skin: teal header with icon tabs and text tabs, a dark list with a pink "Sequential play" key,
    // quality badges, a teal mini player.
    component MikuKey: Item {     // a white round key with a teal glyph (music card, mini player, Now Playing)
        id: mk
        property string icon: ""
        property real d: 30
        property real glyph: 0.68
        property bool plain: false        // just the glyph, white, no disc
        signal clicked()
        width: d * ts.u; height: width
        Rectangle {
            visible: !mk.plain
            anchors.fill: parent; radius: width / 2
            color: mkArea.pressed ? "#d8f4f6" : "white"
        }
        Text {
            anchors.centerIn: parent
            text: mk.icon
            color: mk.plain ? "white" : "#2fb6bf"
            opacity: mk.plain && mkArea.pressed ? 0.6 : 1
            font.family: ts.icons; font.pixelSize: mk.d * mk.glyph * ts.u
            font.variableAxes: ({ "FILL": 1 }); renderType: Text.CurveRendering
        }
        MouseArea { id: mkArea; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: mk.clicked() }
    }
    // frosted glass over the wallpaper: the bit of wallpaper behind it, blurred, then a tint
    component Frost: Item {
        id: fr
        property Item page          // the page it sits on (its x moves while pages slide)
        property real radius: 0
        property color tint: Qt.rgba(1, 1, 1, 0.3)
        ShaderEffectSource {
            id: frSrc
            anchors.fill: parent
            visible: false
            sourceItem: mikuWall
            live: true
            sourceRect: Qt.rect(fr.page.x + fr.x, status.height + fr.page.y + fr.y, fr.width, fr.height)
        }
        Rectangle { id: frMask; anchors.fill: parent; radius: fr.radius; visible: false; layer.enabled: true }
        MultiEffect {
            anchors.fill: parent
            source: frSrc
            visible: mikuWall.visible
            blurEnabled: true; blur: 1; blurMax: 48
            maskEnabled: true; maskSource: frMask
        }
        Rectangle { anchors.fill: parent; radius: fr.radius; color: fr.tint; border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.25) }
    }
    // the M500's own app icons (white tiles, teal art with pink touches)
    // the M500's own app icons: their art (cut from HiBy's render, assets/m500/icon0-3.png) on white tiles
    component MikuAppIcon: Rectangle {
        id: ai
        property int art: 0
        signal clicked()
        width: 54 * ts.u; height: width
        radius: 14 * ts.u
        color: aiArea.pressed ? "#e3f3f4" : Qt.rgba(0.985, 0.995, 1, 0.93)
        Image {
            anchors.fill: parent
            source: extras + "m500/icon" + ai.art + ".png"
            sourceSize: Qt.size(119, 119)
            smooth: true; mipmap: true
        }
        MouseArea { id: aiArea; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: ai.clicked() }
    }
    // M500 home, laid out from HiBy's screen (u from its 720-wide screen): frosted pill clock, the glass
    // bubble, the frosted music card, four app icons
    Component {
        id: mikuHome
        Item {
            id: mh
            readonly property string backdrop: "sea"
            readonly property bool noMini: true
            property date now: new Date()
            Timer { interval: 15000; running: true; repeat: true; onTriggered: mh.now = new Date() }
            // the clock pill (measured off HiBy's render), the chibi sticker sitting on its right end,
            // the digits in front of both
            Frost {
                id: pill
                page: mh
                x: 19 * ts.u; y: 38 * ts.u
                width: 205 * ts.u; height: 70 * ts.u
                radius: height / 2
                tint: Qt.rgba(0.62, 0.84, 0.88, 0.5)
            }
            Image {
                x: 113 * ts.u; y: 18 * ts.u
                width: 186.5 * ts.u; height: 116 * ts.u
                source: extras + "m500/chibi.png"
                sourceSize: Qt.size(345, 215)
                smooth: true; mipmap: true
            }
            Row {
                x: pill.x + 16 * ts.u
                anchors.verticalCenter: pill.verticalCenter
                spacing: 8 * ts.u
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Qt.formatTime(mh.now, "hh"); color: "white"
                    font.family: "Outfit"; font.pixelSize: 74 * ts.u; font.weight: Font.Normal
                }
                Column {        // the colon: pale dot over a pink one
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.verticalCenterOffset: 4 * ts.u
                    spacing: 14 * ts.u
                    Rectangle { width: 7 * ts.u; height: width; radius: width / 2; color: Qt.rgba(1, 0.75, 0.85, 0.75) }
                    Rectangle { width: 7 * ts.u; height: width; radius: width / 2; color: "#ee6f9c" }
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Qt.formatTime(mh.now, "mm"); color: "white"
                    font.family: "Outfit"; font.pixelSize: 74 * ts.u; font.weight: Font.Normal
                }
            }
            // the music card
            Frost {
                id: card
                page: mh
                x: 18 * ts.u; y: 257 * ts.u
                width: parent.width - 36 * ts.u; height: 133 * ts.u
                radius: 16 * ts.u
                tint: Qt.rgba(0.25, 0.58, 0.64, 0.66)
                MouseArea { anchors.fill: parent; onClicked: ts.push(ts.nowPlaying) }
                Rectangle {     // the cover in a pink frame
                    id: mcArt
                    x: 16 * ts.u; y: 13 * ts.u
                    width: 58 * ts.u; height: width
                    color: player.hasTrack ? "#f0a7bf" : Qt.rgba(1, 1, 1, 0.18)
                    Rectangle {
                        anchors.fill: parent; anchors.margins: 1.5 * ts.u
                        color: player.hasTrack ? "#bfe7ea" : Qt.rgba(1, 1, 1, 0.12)
                        Text { anchors.centerIn: parent; text: "music_note"; color: Qt.rgba(1, 1, 1, 0.75); font.family: ts.icons; font.pixelSize: 30 * ts.u }
                        Image {
                            anchors.fill: parent
                            source: player.artUrl; sourceSize: Qt.size(128, 128)
                            fillMode: Image.PreserveAspectCrop; asynchronous: true
                        }
                    }
                }
                Column {
                    x: 82 * ts.u
                    width: parent.width - x - 10 * ts.u
                    anchors.verticalCenter: mcArt.verticalCenter
                    spacing: 2 * ts.u
                    Text { width: parent.width; elide: Text.ElideRight; text: player.hasTrack ? player.title : "Nothing playing"; color: "white"; font.family: "Outfit"; font.weight: Font.Medium; font.pixelSize: 15.5 * ts.u }
                    Text { width: parent.width; elide: Text.ElideRight; text: player.hasTrack ? player.artist : "HIBY MUSIC"; color: "white"; font.family: "Outfit"; font.weight: Font.Medium; font.pixelSize: 12 * ts.u; font.capitalization: player.hasTrack ? Font.MixedCase : Font.AllUppercase }
                }
                Item {
                    width: parent.width; height: 40 * ts.u
                    y: 76 * ts.u
                    MikuKey { x: 52 * ts.u - width / 2; anchors.verticalCenter: parent.verticalCenter; plain: true; d: 40; glyph: 0.95; icon: "fast_rewind"; onClicked: player.previous() }
                    MikuKey { anchors.centerIn: parent; plain: true; d: 44; glyph: 1.0; icon: player.playing ? "pause" : "play_arrow"; onClicked: player.playPause() }
                    MikuKey { x: parent.width - 52 * ts.u - width / 2; anchors.verticalCenter: parent.verticalCenter; plain: true; d: 40; glyph: 0.95; icon: "fast_forward"; onClicked: player.next() }
                }
            }
            // the app icons
            Row {
                x: 12 * ts.u
                anchors.bottom: parent.bottom; anchors.bottomMargin: 22 * ts.u
                spacing: 22 * ts.u
                MikuAppIcon { art: 0; onClicked: ts.push(mikuLibrary) }
                MikuAppIcon { art: 1; onClicked: ts.push(mikuLibrary, { tab: 1 }) }
                MikuAppIcon { art: 2; onClicked: ts.push(mikuLibrary, { tab: 4 }) }
                MikuAppIcon { art: 3; onClicked: ts.push(settingsPage) }
            }
        }
    }

    // the collab HiBy Music library
    Component {
        id: mikuLibrary
        Item {
            id: ml
            property int tab: 0
            readonly property var tabs: ["Songs", "Albums", "Artists", "Folders", "Playlists"]
            readonly property var rows: {
                ts.libRev
                if (!spotify.signedIn) return Library.items(spotify, "songs", null, ts.nav)
                if (tab === 1) return spotify.albums().map(a => ({ label: a.name, sub: a.artist, art: a.art, more: true,
                                                                  action: () => ts.nav.open("album", a, a.name) }))
                if (tab === 2) return Library.items(spotify, "artists", null, ts.nav)
                if (tab === 3) return [{ label: "Folders are for local files", sub: "Squelch plays your streaming library" }]
                if (tab === 4) return spotify.playlists().map(p => ({ label: p.name, sub: p.owned ? "Playlist" : "Followed", art: p.art, more: true,
                                                                     action: () => ts.nav.open("playlist", p, p.name) }))
                return Library.items(spotify, "songs", null, ts.nav)
            }
            readonly property bool songsTab: tab === 0 && spotify.signedIn && spotify.songs().length > 0
            Rectangle { anchors.fill: parent; color: "#0b1315" }
            // teal header: icon tabs, then text tabs on a deeper band
            Rectangle {
                id: mlHead
                width: parent.width; height: 66 * ts.u
                color: ts.mikuTeal
                Row {
                    x: 12 * ts.u; y: 6 * ts.u
                    spacing: 22 * ts.u
                    Rectangle {     // you
                        width: 24 * ts.u; height: width; radius: width / 2; color: "white"
                        Text { anchors.centerIn: parent; text: "person"; color: "#9fdde2"; font.family: ts.icons; font.pixelSize: 20 * ts.u; font.variableAxes: ({ "FILL": 1 }); renderType: Text.CurveRendering }
                        MouseArea { anchors.fill: parent; onClicked: ts.push(spotifyPage) }
                    }
                    Repeater {
                        model: [{ i: "music_note", on: true }, { i: "queue_music", t: 4 }, { i: "cloud", act: () => ts.push(sourcesPage) },
                                { i: "radio_button_checked", act: () => ts.push(playersPage) }, { i: "search", act: () => ts.push(spotifyPage) }]
                        Text {
                            required property var modelData
                            text: modelData.i
                            color: "white"
                            opacity: modelData.on ? 1 : 0.8
                            font.family: ts.icons; font.pixelSize: 22 * ts.u
                            font.variableAxes: ({ "FILL": modelData.on ? 1 : 0 })
                            renderType: Text.CurveRendering
                            MouseArea {
                                anchors.fill: parent; anchors.margins: -4 * ts.u
                                onClicked: { if (parent.modelData.act) parent.modelData.act(); else if (parent.modelData.t) ml.tab = parent.modelData.t }
                            }
                        }
                    }
                }
                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width; height: 28 * ts.u
                    color: "#2aa7b0"
                    ListView {
                        anchors.fill: parent; anchors.leftMargin: 10 * ts.u
                        orientation: ListView.Horizontal
                        spacing: 20 * ts.u
                        clip: true
                        model: ml.tabs
                        boundsBehavior: Flickable.StopAtBounds
                        delegate: Item {
                            required property string modelData
                            required property int index
                            width: tabText.width; height: ListView.view.height
                            Text {
                                id: tabText
                                anchors.verticalCenter: parent.verticalCenter
                                text: parent.modelData
                                color: "white"
                                opacity: parent.index === ml.tab ? 1 : 0.82
                                font.family: ts.sans; font.bold: parent.index === ml.tab; font.pixelSize: 13 * ts.u
                            }
                            Rectangle {
                                visible: parent.index === ml.tab
                                anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter
                                width: 16 * ts.u; height: 2.5 * ts.u; radius: height / 2; color: "white"
                            }
                            MouseArea { anchors.fill: parent; anchors.margins: -6 * ts.u; onClicked: ml.tab = parent.index }
                        }
                    }
                }
            }
            // "Sequential play / N songs"
            Item {
                id: seqRow
                visible: ml.songsTab
                anchors.top: mlHead.bottom
                width: parent.width; height: visible ? 36 * ts.u : 0
                Rectangle {
                    id: seqKey
                    x: 12 * ts.u; anchors.verticalCenter: parent.verticalCenter
                    width: 22 * ts.u; height: width; radius: width / 2; color: ts.mikuPink
                    Text { anchors.centerIn: parent; anchors.horizontalCenterOffset: 1 * ts.u; text: "play_arrow"; color: "white"; font.family: ts.icons; font.pixelSize: 17 * ts.u; font.variableAxes: ({ "FILL": 1 }); renderType: Text.CurveRendering }
                }
                Text {
                    anchors.left: seqKey.right; anchors.leftMargin: 8 * ts.u
                    anchors.verticalCenter: parent.verticalCenter
                    textFormat: Text.StyledText
                    text: "<b>Sequential play</b> <font color='#8a9a9c'>/ " + (spotify.signedIn ? spotify.songs().length : 0) + " songs</font>"
                    color: "white"
                    font.family: ts.sans; font.pixelSize: 12.5 * ts.u
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: { const l = spotify.songs(); if (l.length) { spotify.playLiked(l[0].uri); ts.push(ts.nowPlaying) } }
                }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Qt.rgba(1, 1, 1, 0.07) }
            }
            ListView {
                anchors { top: seqRow.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }
                clip: true
                model: ml.rows
                boundsBehavior: Flickable.StopAtBounds
                ScrollIndicator.vertical: ScrollIndicator {}
                delegate: Item {
                    id: mrow
                    required property var modelData
                    width: ListView.view.width; height: 50 * ts.u
                    Item {
                        id: mrArt
                        x: 10 * ts.u; anchors.verticalCenter: parent.verticalCenter
                        width: 38 * ts.u; height: width
                        Rectangle {     // no cover: a faint disc mark, like the app's
                            anchors.centerIn: parent
                            visible: !mrImg.visible
                            width: 16 * ts.u; height: 5 * ts.u; radius: height / 2
                            color: Qt.rgba(1, 1, 1, 0.12)
                            Rectangle { anchors.centerIn: parent; width: 4 * ts.u; height: width; radius: width / 2; color: Qt.rgba(1, 1, 1, 0.3) }
                        }
                        Image {
                            id: mrImg
                            anchors.fill: parent
                            visible: !!mrow.modelData.art && status === Image.Ready
                            source: mrow.modelData.art || ""; sourceSize: Qt.size(96, 96)
                            fillMode: Image.PreserveAspectCrop; asynchronous: true
                        }
                    }
                    Column {
                        x: 58 * ts.u
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - x - 14 * ts.u
                        spacing: 2 * ts.u
                        Text { width: parent.width; elide: Text.ElideRight; text: mrow.modelData.label; color: ts.text; font.family: ts.sans; font.bold: true; font.pixelSize: 13 * ts.u }
                        Row {
                            visible: !!mrow.modelData.sub
                            width: parent.width
                            spacing: 4 * ts.u
                            Rectangle {     // quality badge (the app shows HR / SQ; Spotify is 320K)
                                visible: ml.tab === 0 && spotify.signedIn
                                anchors.verticalCenter: parent.verticalCenter
                                width: badge.width + 6 * ts.u; height: 10 * ts.u; radius: 2 * ts.u
                                color: "transparent"; border.width: 1; border.color: "#e6b94a"
                                Text { id: badge; anchors.centerIn: parent; text: "320K"; color: "#e6b94a"; font.family: ts.sans; font.bold: true; font.pixelSize: 7 * ts.u }
                            }
                            Text { width: parent.width - 40 * ts.u; elide: Text.ElideRight; text: mrow.modelData.sub || ""; color: ts.sub; font.family: ts.sans; font.pixelSize: 10.5 * ts.u }
                        }
                    }
                    Rectangle { anchors.bottom: parent.bottom; x: 58 * ts.u; width: parent.width - x; height: 1; color: Qt.rgba(1, 1, 1, 0.06) }
                    MouseArea { anchors.fill: parent; onClicked: if (mrow.modelData.action) mrow.modelData.action() }
                }
            }
        }
    }

    // Now Playing in the same skin (no photo of the M500's own Now Playing was found, so this one is made
    // up from its parts): dark, the cover in a teal glow, pink heart, a teal seek line with a pink knob,
    // white round play key
    Component {
        id: mikuNowPlaying
        Item {
            id: mn
            readonly property bool coverBackdrop: true
            readonly property bool noMini: true
            property bool lyricsOn: false
            readonly property real frac: player.length > 0 ? Math.min(1, player.position / player.length) : 0
            readonly property bool liked: {
                ts.libRev
                const t = player.title, a = player.artist
                return !!t && spotify.signedIn && spotify.songs().some(s => s.name === t && (!a || a.indexOf(s.artist.split(",")[0]) >= 0))
            }
            Rectangle { anchors.fill: parent; color: Qt.rgba(0.02, 0.09, 0.1, 0.55) }
            Item {
                id: mnTop
                width: parent.width; height: 40 * ts.u
                IconButton { x: 2 * ts.u; anchors.verticalCenter: parent.verticalCenter; icon: "keyboard_arrow_down"; size: 22; onClicked: ts.back() }
                Text {
                    anchors.centerIn: parent
                    text: "NOW PLAYING"
                    color: ts.mikuTeal
                    font.family: ts.sans; font.bold: true; font.pixelSize: 11 * ts.u; font.letterSpacing: 2 * ts.u
                }
                IconButton { anchors.right: parent.right; anchors.rightMargin: 2 * ts.u; anchors.verticalCenter: parent.verticalCenter; icon: "menu"; size: 20; onClicked: ts.push(mikuLibrary) }
            }
            Item {
                id: mnCover
                x: 30 * ts.u; y: 48 * ts.u
                width: parent.width - 60 * ts.u; height: width
                Rectangle {     // teal glow round it
                    anchors.fill: parent; anchors.margins: -7 * ts.u
                    radius: 16 * ts.u
                    color: "transparent"; border.width: 7 * ts.u; border.color: ts.mikuTeal
                    opacity: player.playing ? 0.22 : 0.1
                    Behavior on opacity { NumberAnimation { duration: 400 } }
                }
                Rectangle {
                    id: mnMask
                    anchors.fill: parent; radius: 10 * ts.u
                    color: "#16292c"
                    border.width: 1.5 * ts.u; border.color: ts.mikuTeal
                    Text { anchors.centerIn: parent; visible: mnArt.status !== Image.Ready; text: "music_note"; color: "#3c6a6f"; font.family: ts.icons; font.pixelSize: 70 * ts.u }
                }
                Image {
                    id: mnArt
                    anchors.fill: parent; anchors.margins: 1.5 * ts.u
                    visible: false
                    source: player.artUrl; sourceSize: Qt.size(600, 600)
                    fillMode: Image.PreserveAspectCrop; asynchronous: true; mipmap: true
                }
                Rectangle { id: mnArtMask; anchors.fill: mnArt; radius: 9 * ts.u; visible: false; layer.enabled: true }
                MultiEffect {
                    anchors.fill: mnArt
                    source: mnArt
                    visible: !mn.lyricsOn && mnArt.status === Image.Ready
                    maskEnabled: true; maskSource: mnArtMask
                }
                Rectangle { anchors.fill: parent; radius: 10 * ts.u; visible: mn.lyricsOn; color: Qt.rgba(0, 0, 0, 0.5) }
                LyricsView {
                    visible: mn.lyricsOn
                    anchors.fill: parent; anchors.margins: 10 * ts.u
                    u: ts.u; font: ts.sans; textColor: "white"; dimColor: Qt.rgba(1, 1, 1, 0.4); size: 14; clickable: true
                }
                MouseArea { anchors.fill: parent; z: -1; onClicked: mn.lyricsOn = !mn.lyricsOn }
            }
            Column {
                id: mnInfo
                x: 24 * ts.u; y: mnCover.y + mnCover.height + 14 * ts.u
                width: parent.width - 70 * ts.u
                spacing: 2 * ts.u
                Text { width: parent.width; elide: Text.ElideRight; text: player.title || "Not playing"; color: "white"; font.family: ts.sans; font.bold: true; font.pixelSize: 17 * ts.u }
                Text { width: parent.width; elide: Text.ElideRight; text: player.artist; color: ts.mikuTeal; font.family: ts.sans; font.pixelSize: 12 * ts.u }
            }
            IconButton {
                anchors.right: parent.right; anchors.rightMargin: 16 * ts.u
                anchors.verticalCenter: mnInfo.verticalCenter
                icon: "favorite"; size: 21; fill: mn.liked
                color: mn.liked ? ts.mikuPink : ts.text
            }
            // seek line: teal fill, pink knob; badges between the times
            Item {
                id: mnSeek
                x: 24 * ts.u; y: mnInfo.y + mnInfo.height + 16 * ts.u
                width: parent.width - 48 * ts.u; height: 14 * ts.u
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 3 * ts.u; radius: height / 2; color: Qt.rgba(1, 1, 1, 0.16) }
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width * mn.frac; height: 3 * ts.u; radius: height / 2; color: ts.mikuTeal }
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    x: parent.width * mn.frac - width / 2
                    width: 11 * ts.u; height: width; radius: width / 2
                    color: ts.mikuPink; border.width: 2 * ts.u; border.color: "white"
                }
                MouseArea {
                    anchors.fill: parent; anchors.margins: -6 * ts.u
                    onClicked: m => { if (player.length > 0) player.seekTo(Math.max(0, Math.min(1, (m.x - 6 * ts.u) / mnSeek.width)) * player.length) }
                }
            }
            Item {
                y: mnSeek.y + mnSeek.height + 2 * ts.u
                x: mnSeek.x; width: mnSeek.width; height: 14 * ts.u
                Text { text: ts.fmt(player.position); color: ts.sub; font.family: ts.sans; font.pixelSize: 10 * ts.u }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 4 * ts.u
                    Repeater {
                        model: player.current.indexOf("spotify") === 0 ? ["SPOTIFY", "320K"] : ["44.1kHz"]
                        Rectangle {
                            required property string modelData
                            width: bt.width + 8 * ts.u; height: 12 * ts.u; radius: 2 * ts.u
                            color: "transparent"; border.width: 1; border.color: "#e6b94a"
                            Text { id: bt; anchors.centerIn: parent; text: parent.modelData; color: "#e6b94a"; font.family: ts.sans; font.bold: true; font.pixelSize: 7.5 * ts.u }
                        }
                    }
                }
                Text { anchors.right: parent.right; text: ts.fmt(player.length); color: ts.sub; font.family: ts.sans; font.pixelSize: 10 * ts.u }
            }
            // transport
            Item {
                anchors.bottom: parent.bottom; anchors.bottomMargin: 14 * ts.u
                width: parent.width; height: 60 * ts.u
                IconButton {
                    x: 16 * ts.u; anchors.verticalCenter: parent.verticalCenter
                    icon: player.loop === "Track" ? "repeat_one" : player.shuffle ? "shuffle" : "repeat"
                    size: 20; fill: false
                    color: player.shuffle || player.loop !== "None" ? ts.mikuTeal : ts.sub
                    onClicked: { if (player.loop === "None" && !player.shuffle) player.cycleLoop()
                                 else if (player.loop === "Playlist") player.cycleLoop()
                                 else if (player.loop === "Track") { player.cycleLoop(); player.toggleShuffle() }
                                 else player.toggleShuffle() }
                }
                Row {
                    anchors.centerIn: parent
                    spacing: 18 * ts.u
                    MikuKey { anchors.verticalCenter: parent.verticalCenter; plain: true; d: 36; glyph: 0.85; icon: "skip_previous"; onClicked: player.previous() }
                    MikuKey { anchors.verticalCenter: parent.verticalCenter; d: 56; glyph: 0.66; icon: player.playing ? "pause" : "play_arrow"; onClicked: player.playPause() }
                    MikuKey { anchors.verticalCenter: parent.verticalCenter; plain: true; d: 36; glyph: 0.85; icon: "skip_next"; onClicked: player.next() }
                }
                IconButton {
                    anchors.right: parent.right; anchors.rightMargin: 16 * ts.u; anchors.verticalCenter: parent.verticalCenter
                    icon: "lyrics"; size: 20; fill: false
                    color: mn.lyricsOn ? ts.mikuTeal : ts.sub
                    onClicked: mn.lyricsOn = !mn.lyricsOn
                }
            }
        }
    }

    // ================= shared pages =================
    Component {
        id: playersPage
        ListPage {
            title: "Players"
            function build() {
                const list = player.players
                if (list.length === 0) return [{ label: "No music apps open" }]
                return list.map(p => ({
                    label: p.label,
                    sub: p.title,
                    check: () => player.current === p.id,
                    action: () => { player.choose(p.id); ts.push(ts.nowPlaying) }
                }))
            }
            items: build()
            Connections { target: player; function onPlayersListChanged() { items = build() } }
        }
    }

    Component {
        id: settingsPage
        ListPage {
            title: "Settings"
            items: (ts.miku && mikuWalls.length > 0 ? [
                { icon: "wallpaper", label: "Wallpaper", value: () => (ts.prefs.m500Wall + 1) + " of " + mikuWalls.length,
                  action: () => ts.prefs.m500Wall = (ts.prefs.m500Wall + 1) % mikuWalls.length },
            ] : []).concat([
                { icon: "devices", label: "Model", chevron: true, value: () => ts.currentModel.name, action: () => ts.push(modelsPage) },
                { icon: "palette", label: "Colour", chevron: true, value: () => ts.prefs.color, action: () => ts.push(colorsPage) },
                { icon: "shuffle", label: "Shuffle", value: () => player.shuffle ? "On" : "Off", action: () => player.toggleShuffle() },
                { icon: "repeat", label: "Repeat", value: () => ({ "None": "Off", "Playlist": "All", "Track": "One" })[player.loop] || "Off",
                  action: () => player.cycleLoop() },
                { icon: "cloud", label: "Sources", chevron: true, action: () => ts.push(sourcesPage) },
                { icon: "photo_library", label: "Cover Cache", value: () => imageCache.size,
                  action: () => { imageCache.clear(); ts.message("Cover Cache", "Cleared",
                      "Saved covers were deleted. They download again as you browse (and all your playlist covers after the next Spotify sync).") } },
                { icon: "info", label: "About", chevron: true, action: () => ts.message("About", "Squelch",
                    "A music remote for every app, dressed as the players you like.\n\n"
                    + "Click and scroll the screen · side buttons and knob work · ◀ back, ● home, ■ players · "
                    + "right-click the bezel for model and colour · M next model") },
            ])
        }
    }

    Component {
        id: modelsPage
        ListPage {
            title: "Model"
            items: ts.models.map(m => ({ label: m.name, check: () => ts.currentModel.id === m.id, action: () => ts.modelPicked(m.id) }))
        }
    }

    Component {
        id: colorsPage
        ListPage {
            title: "Colour"
            items: ts.currentModel.colors.map(c => ({ label: c.name, check: () => ts.prefs.color === c.name, action: () => ts.colorPicked(c.name) }))
        }
    }

    Component {
        id: sourcesPage
        ListPage {
            title: "Sources"
            readonly property var soon: (name, note) => () => ts.message(name, name, note)
            readonly property string anyApp: "\n\nUntil then, whatever its app plays still shows up in Now Playing."
            items: [
                { label: "Spotify", chevron: true, value: () => spotify.signedIn ? "On" : "Off", action: () => ts.push(spotifyPage) },
                { label: "SoundCloud", value: () => "Soon", action: soon("SoundCloud", "Needs a SoundCloud Artist Pro account for API keys." + anyApp) },
                { label: "YouTube Music", value: () => "Soon", action: soon("YouTube Music", "Planned." + anyApp) },
                { label: "Tidal", value: () => "Soon", action: soon("Tidal", "Planned." + anyApp) },
                { label: "Local Files", value: () => "Soon", action: soon("Local Files", "Planned: your ~/Music folder.") },
                { label: "Deezer", value: () => "App only", action: soon("Deezer", "Deezer isn't giving out new API access right now. Playing in Deezer's site or app still shows in Now Playing.") },
                { label: "Apple Music", value: () => "App only", action: soon("Apple Music", "Apple Music needs a paid Apple developer account. Playing it in a browser tab still shows in Now Playing.") },
            ]
        }
    }

    Component {
        id: libraryPage
        ListPage {
            property string kind: ""
            property var arg: null
            items: { ts.libRev; return Library.items(spotify, kind, arg, ts.nav) }
        }
    }

    Component {
        id: flowPage
        Item {
            id: fp
            property string title: ""
            property string kind: ""
            property var arg: null
            Header { id: fh; title: fp.title }
            CoverFlow {
                anchors { top: fh.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }
                u: ts.u
                clickable: true
                items: { ts.libRev; return Library.items(spotify, fp.kind, fp.arg, ts.nav) }
                bg: ts.bg
                textColor: ts.text
                subColor: ts.sub
                font: ts.sans
            }
        }
    }

    Component {
        id: spotifyPage
        ListPage {
            title: "Spotify"
            items: { ts.libRev; return Library.settings(spotify, ts.nav) }
        }
    }

    Component {
        id: messagePage
        Item {
            id: msg
            property string title: ""
            property string heading: ""
            property string body: ""
            Header { id: msgh; title: msg.title }
            Column {
                anchors.top: msgh.bottom
                anchors.topMargin: 30 * ts.u
                x: 24 * ts.u
                width: parent.width - 48 * ts.u
                spacing: 10 * ts.u
                Text {
                    width: parent.width; wrapMode: Text.WordWrap
                    text: msg.heading; color: ts.text
                    font.family: ts.sans; font.bold: true; font.pixelSize: 18 * ts.u
                }
                Text {
                    width: parent.width; wrapMode: Text.WordWrap
                    text: msg.body; color: ts.sub
                    font.family: ts.sans; font.pixelSize: 13.5 * ts.u
                    lineHeight: 1.2
                }
            }
        }
    }
}
