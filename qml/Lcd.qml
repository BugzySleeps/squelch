import QtQuick
import QtQuick.Controls
import "Themes.js" as Themes
import "Library.js" as Library

// The LCD. Laid out in units (u): a model's LCD is cfg.units units tall. Each model wears its own generation's software (Themes.js);
// low-res models are drawn at their real resolution in the body for the chunky pixels.
Item {
    id: lcd
    property var prefs
    property var cfg
    property var models: []
    property var currentModel
    signal modelPicked(string id)
    signal colorPicked(string name)

    readonly property real u: height / cfg.units
    readonly property bool portrait: width < height
    readonly property var t: Themes.make(cfg.ui, prefs.backlight, prefs.dark)
    readonly property bool invertKeys: !!(stack.currentItem && stack.currentItem.invertKeys)
    clip: true

    layer.enabled: cfg.pixelate
    layer.textureSize: Qt.size(cfg.native[0], cfg.native[1])
    layer.smooth: false

    function tick(d) { if (stack.currentItem) stack.currentItem.tick(d) }
    function select() { if (stack.currentItem) stack.currentItem.select() }
    function back() { if (stack.depth > 1) stack.pop() }
    function push(comp, props) { stack.push(comp, props || {}) }
    function message(title, heading, body) {
        push(messagePage, { title: title, heading: heading, body: body })
    }
    function openPage(name) {
        if (name === "nowplaying") push(nowPlaying)
        else if (name === "settings") push(settingsMenu)
        else if (name === "players") push(playersMenu)
        else if (name === "music") push(musicMenu)
        else if (name === "models") { push(settingsMenu); push(modelsMenu) }
        else if (name === "spotify") push(spotifyMenu)
        else if (name === "songs") library("songs")
        else if (name === "playlists") library("playlists")
    }

    Rectangle { anchors.fill: parent; color: lcd.t.bg }

    StatusBar {
        id: bar
        z: 2
        width: parent.width
        u: lcd.u
        t: lcd.t
        title: stack.currentItem ? stack.currentItem.title : ""
    }

    StackView {
        id: stack
        anchors { top: bar.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }
        initialItem: mainMenu

        readonly property int dur: 220
        pushEnter: Transition { XAnimator { from: stack.width; to: 0; duration: stack.dur; easing.type: Easing.OutCubic } }
        pushExit: Transition { XAnimator { from: 0; to: -stack.width; duration: stack.dur; easing.type: Easing.OutCubic } }
        popEnter: Transition { XAnimator { from: -stack.width; to: 0; duration: stack.dur; easing.type: Easing.OutCubic } }
        popExit: Transition { XAnimator { from: 0; to: stack.width; duration: stack.dur; easing.type: Easing.OutCubic } }
    }

    // ---------- pages ----------
    component Menu_: MenuPage {
        u: lcd.u
        t: lcd.t
    }

    // ---------- Spotify library ----------
    property int libRev: 0          // bumped when the library (or a playlist's songs) changes
    property bool wasSignedIn: spotify.signedIn
    Connections {
        target: spotify
        function onLibraryChanged() { lcd.libRev++ }
        function onTracksReady(key) { lcd.libRev++ }
        function onChanged() { if (spotify.signedIn !== lcd.wasSignedIn) { lcd.wasSignedIn = spotify.signedIn; lcd.libRev++ } }
        function onNotice(text) { lcd.message("Spotify", "Can't Play", text) }
    }
    readonly property var nav: ({
        open: (kind, arg, title) => lcd.push(Library.flowKinds.indexOf(kind) >= 0 ? flowPage : libraryPage,
                                             { kind: kind, arg: arg, title: title }),
        message: (t, h, b) => lcd.message(t, h, b),
        nowPlaying: () => lcd.push(nowPlaying),
        spotifySettings: () => lcd.push(spotifyMenu),
    })
    function library(kind) { nav.open(kind, null, ({ playlists: "Playlists", artists: "Artists", albums: "Albums",
                                                     songs: "Songs", genres: "Genres" })[kind]) }
    readonly property var emptyLibrary: () => lcd.library("playlists")

    function shuffleSongs() {
        if (!player.shuffle) player.toggleShuffle()
        push(nowPlaying)
    }

    // every main-menu entry; each generation lists its own (Themes.js menu)
    readonly property var mainEntries: ({
        playlists: { label: "Playlists", chevron: true, action: () => lcd.emptyLibrary() },
        browse: { label: "Browse", chevron: true, action: () => lcd.push(browseMenu) },
        music: { label: "Music", chevron: true, action: () => lcd.push(musicMenu) },
        players: { label: "Players", chevron: true, action: () => lcd.push(playersMenu) },
        settings: { label: "Settings", chevron: true, action: () => lcd.push(settingsMenu) },
        shufflesongs: { label: "Shuffle Songs", action: () => lcd.shuffleSongs() },
        backlight: { label: "Backlight", action: () => lcd.prefs.backlight = !lcd.prefs.backlight },
        nowplaying: { label: "Now Playing", chevron: true, action: () => lcd.push(nowPlaying) },
    })

    Component {
        id: mainMenu
        Menu_ {
            title: "Squelch"
            split: lcd.cfg.split && !lcd.portrait
            items: lcd.t.menu.map(k => lcd.mainEntries[k])
        }
    }

    Component {
        id: musicMenu
        Menu_ {
            title: "Music"
            items: [
                { label: "Playlists", chevron: true, action: () => lcd.library("playlists") },
                { label: "Artists", chevron: true, action: () => lcd.library("artists") },
                { label: "Albums", chevron: true, action: () => lcd.library("albums") },
                { label: "Songs", chevron: true, action: () => lcd.library("songs") },
                { label: "Genres", chevron: true, action: () => lcd.library("genres") },
            ]
        }
    }

    Component {
        id: browseMenu
        Menu_ {
            title: "Browse"
            items: [
                { label: "Artists", chevron: true, action: () => lcd.library("artists") },
                { label: "Albums", chevron: true, action: () => lcd.library("albums") },
                { label: "Songs", chevron: true, action: () => lcd.library("songs") },
                { label: "Genres", chevron: true, action: () => lcd.library("genres") },
            ]
        }
    }

    Component {
        id: playersMenu
        Menu_ {
            title: "Players"
            function build() {
                const list = player.players
                if (list.length === 0)
                    return [{ label: "No music apps open", action: null }]
                return list.map(p => ({
                    label: p.label,
                    check: () => player.current === p.id,
                    action: () => { player.choose(p.id); lcd.push(nowPlaying) }
                }))
            }
            items: build()
            Connections {
                target: player
                function onPlayersListChanged() { items = build() }
            }
        }
    }

    Component {
        id: settingsMenu
        Menu_ {
            title: "Settings"
            items: [
                { label: "Model", chevron: true, value: () => lcd.currentModel.name,
                  action: () => lcd.push(modelsMenu) },
                { label: "Colour", chevron: true, value: () => lcd.prefs.color,
                  action: () => lcd.push(colorsMenu) },
                { label: "Shuffle", value: () => player.shuffle ? "Songs" : "Off", action: () => player.toggleShuffle() },
                { label: "Repeat", value: () => ({ "None": "Off", "Playlist": "All", "Track": "One" })[player.loop] || "Off",
                  action: () => player.cycleLoop() },
                { label: "Theme", value: () => lcd.prefs.dark ? "Dark" : "Light",
                  action: () => lcd.prefs.dark = !lcd.prefs.dark },
                { label: "Clicker", value: () => lcd.prefs.clicker ? "On" : "Off",
                  action: () => lcd.prefs.clicker = !lcd.prefs.clicker },
                { label: "Sources", chevron: true, action: () => lcd.push(sourcesMenu) },
                { label: "Cover Cache", value: () => imageCache.size,
                  action: () => { imageCache.clear(); lcd.message("Cover Cache", "Cleared",
                      "Saved covers were deleted. They download again as you browse.") } },
                { label: "About", chevron: true, action: () => lcd.message(
                    "About", "Squelch", "A click-wheel remote for every music app.\n\n"
                    + "Wheel or ↑↓ scroll · centre or Enter select · MENU or Esc back · M next model · "
                    + "right-click the body for model and colour") },
            ]
        }
    }

    Component {
        id: modelsMenu
        Menu_ {
            title: "Model"
            items: lcd.models.map(m => ({
                label: m.name,
                check: () => lcd.currentModel.id === m.id,
                action: () => lcd.modelPicked(m.id),
            }))
            Component.onCompleted: index = lcd.models.findIndex(m => m.id === lcd.currentModel.id)
        }
    }

    Component {
        id: colorsMenu
        Menu_ {
            title: "Colour"
            items: lcd.currentModel.colors.map(c => ({
                label: c.name,
                check: () => lcd.prefs.color === c.name,
                action: () => lcd.colorPicked(c.name),
            }))
            Component.onCompleted: index = Math.max(0, lcd.currentModel.colors.findIndex(c => c.name === lcd.prefs.color))
        }
    }

    Component {
        id: sourcesMenu
        Menu_ {
            title: "Sources"
            readonly property var soon: (name, note) => () => lcd.message(name, name, note)
            readonly property string anyApp: "\n\nUntil then, whatever its app plays still shows up in Now Playing."
            items: [
                { label: "Spotify", chevron: true, value: () => spotify.signedIn ? "On" : "Off", action: () => lcd.push(spotifyMenu) },
                { label: "SoundCloud", value: () => "Soon", action: soon("SoundCloud", "Needs a SoundCloud Artist Pro account for API keys." + anyApp) },
                { label: "YouTube Music", value: () => "Soon", action: soon("YouTube Music", "Planned." + anyApp) },
                { label: "Tidal", value: () => "Soon", action: soon("Tidal", "Planned." + anyApp) },
                { label: "Local Files", value: () => "Soon", action: soon("Local Files", "Planned: your ~/Music folder.") },
                { label: "Deezer", value: () => "App only", action: soon("Deezer", "Deezer isn't giving out new API access right now, so it can't be browsed here. Playing in Deezer's site or app still shows in Now Playing.") },
                { label: "Apple Music", value: () => "App only", action: soon("Apple Music", "Apple Music needs a paid Apple developer account. Playing it in a browser tab still shows in Now Playing.") },
            ]
        }
    }

    Component {
        id: libraryPage
        Menu_ {
            property string kind: ""
            property var arg: null
            items: { lcd.libRev; return Library.items(spotify, kind, arg, lcd.nav) }
        }
    }

    Component {
        id: flowPage
        Item {
            id: fp
            property string title: ""
            property string kind: ""
            property var arg: null
            function tick(d) { cf.tick(d) }
            function select() { cf.select() }
            CoverFlow {
                id: cf
                anchors.fill: parent
                u: lcd.u
                items: { lcd.libRev; return Library.items(spotify, fp.kind, fp.arg, lcd.nav) }
                mono: lcd.t.mono
                bg: lcd.t.mono ? lcd.t.bg : "black"
                textColor: lcd.t.mono ? lcd.t.ink : "white"
                subColor: lcd.t.mono ? lcd.t.ink : "#a0a4aa"
                font: lcd.t.font
                bold: lcd.t.bold
            }
        }
    }

    Component {
        id: spotifyMenu
        Menu_ {
            title: "Spotify"
            items: { lcd.libRev; return Library.settings(spotify, lcd.nav) }
        }
    }

    Component {
        id: nowPlaying
        NowPlayingPage {
            u: lcd.u
            t: lcd.t
            portrait: lcd.portrait
        }
    }

    Component {
        id: messagePage
        MessagePage {
            u: lcd.u
            t: lcd.t
        }
    }
}
