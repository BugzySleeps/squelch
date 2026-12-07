.pragma library

// The software look of each iPod generation. Models.js picks one with lcd.ui.
//
//  "1g"   Original (2001): monochrome, Chicago, inverted black highlight, no covers
//  "mini" Mini (2004): 4-grey blue LCD, Chicago, dark gradient highlight, grey progress bar
//  "5g"   Nano 1st gen (2005): colour, Myriad-style, glossy aqua highlight, small cover, no reflection
//  "6g"   Classic / Nano 3rd & 4th gen (2007-08): split main menu, cover with reflection
//
// Each one has a light (stock) and a dark version: make(ui, lit, dark). `lit` = backlight on (mono screens).
// Gradients are always 4 stops at 0, 0.5, 0.51, 1 so QML can bind them directly.

function flat(c) { return [c, c, c, c] }

// the colours the screens used to hard-code, for the colour (5g/6g) themes
function extras(dark) {
    return dark ? {
        check: "#5aa8ff", sideBg: "#0b0c0e", sideLine: "#3a3d42",
        lyricsText: "#f1f2f4", lyricsDim: "#6f747b", artFrame: "#4a4e55", reflectFade: "#111214",
        via: "#8a9097", time: "#c9ccd1", scrubBorder: "#7fb8ff", pause: "#c9ccd1",
        battBorder: "#9aa0a8", battBody: "#1d1f22", battNub: "#9aa0a8", charge: "#f1f2f4",
        noArtTop: "#3a3d42", noArtBottom: "#1f2124", noArtNote: "#8a9097",
    } : {
        check: "#2a7fe2", sideBg: "#1b1c1f", sideLine: "#7c8188",
        lyricsText: "#0d0d0d", lyricsDim: "#9aa0a8", artFrame: "#9aa0a8", reflectFade: "white",
        via: "#8a8f96", time: "#2b2e33", scrubBorder: "#0f4fa8", pause: "#3c3f44",
        battBorder: "#55595f", battBody: "#f3f4f6", battNub: "#55595f", charge: "#1d1f22",
        noArtTop: "#e9ebee", noArtBottom: "#b9bec5", noArtNote: "#8d939b",
    }
}

function mono(t, bg, ink) {   // the mono screens use their ink/background for everything else
    return Object.assign(t, {
        check: ink, sideBg: bg, sideLine: ink, lyricsText: ink, lyricsDim: ink, artFrame: ink, reflectFade: bg,
        via: ink, time: ink, scrubBorder: ink, pause: ink, battBorder: ink, battBody: bg, battNub: ink, charge: ink,
        noArtTop: bg, noArtBottom: bg, noArtNote: ink,
    })
}

function make(ui, lit, dark) {
    switch (ui) {
    case "1g": {
        // dark: the LCD inverted - near-black green with pale lettering (the backlight still brightens it)
        const bg = dark ? (lit ? "#1d2a24" : "#161b16") : (lit ? "#b4dccf" : "#a4ad9c")
        const ink = dark ? (lit ? "#a8e2c8" : "#8f9a88") : "#141a14"
        return mono({
            ui: ui, mono: true, dark: !!dark,
            font: "ChicagoFLF", bold: false, size: 0.92,
            bg: bg, ink: ink, sub: ink, faint: ink,
            bar: flat(bg), barLine: ink, barText: ink,
            hl: flat(ink), hlText: bg, hlLine: "",
            chevron: "text", chevronColor: ink,
            scrollTrack: bg, scrollBorder: ink, scrollThumb: [ink, ink],
            track: [bg, bg], trackBorder: ink, fill: flat(ink), knob: ink,
            battery: "mono", play: ink, glyph: ink,
            art: "none", reflection: false,
            menu: ["playlists", "browse", "players", "settings", "backlight", "nowplaying"],
        }, bg, ink)
    }
    case "mini": {
        const bg = dark ? (lit ? "#1e2a33" : "#192026") : (lit ? "#cfe0ea" : "#b4bcc1")
        const ink = dark ? (lit ? "#d6e6f0" : "#aab4bb") : "#18222c"
        const mid = dark ? "#7d8b96" : "#56636f"
        const hl = dark ? ["#9fb1be", "#8396a4", "#788b99", "#6a7d8b"] : [mid, "#3c4853", "#2c3741", ink]
        return mono({
            ui: ui, mono: true, dark: !!dark,
            font: "ChicagoFLF", bold: false, size: 0.92,
            bg: bg, ink: ink, sub: ink, faint: mid,
            bar: [Qt.lighter(bg, 1.06), bg, bg, Qt.darker(bg, 1.08)], barLine: ink, barText: ink,
            hl: hl, hlText: dark ? "#10171c" : bg, hlLine: ink,
            chevron: "text", chevronColor: ink,
            scrollTrack: bg, scrollBorder: ink, scrollThumb: [mid, ink],
            track: [Qt.darker(bg, 1.08), bg], trackBorder: ink, fill: hl, knob: ink,
            battery: "mono", play: ink, glyph: ink,
            art: "none", reflection: false,
            menu: ["music", "players", "settings", "shufflesongs", "backlight", "nowplaying"],
        }, bg, ink)
    }
    case "5g":
        return Object.assign({
            ui: ui, mono: false, dark: !!dark,
            font: "Source Sans 3", bold: true, size: 1.05,
            bg: dark ? "#111214" : "white", ink: dark ? "#f1f2f4" : "#0d0d0d",
            sub: dark ? "#b4b8be" : "#3a3d42", faint: dark ? "#8a9097" : "#6b7077",
            bar: dark ? ["#3a3d42", "#2a2c30", "#232528", "#1b1c1f"] : ["#fdfdfd", "#e6e9ed", "#dde1e6", "#c7ccd3"],
            barLine: dark ? "#000000" : "#7f868f", barText: dark ? "#eeeff1" : "#111",
            hl: ["#b6dcfa", "#62acf0", "#3d92e8", "#6cb6f3"], hlText: "white", hlLine: "#2f7fd6",
            chevron: "shape", chevronColor: "#8a8f96",
            scrollTrack: dark ? "#222428" : "#e9ebee", scrollBorder: dark ? "#44484e" : "#a9aeb5", scrollThumb: ["#8cc6f6", "#3b8fe6"],
            track: dark ? ["#2a2c30", "#1d1f22"] : ["#e3e6ea", "#fafbfc"], trackBorder: dark ? "#5a5f66" : "#80868e",
            fill: ["#b6dcfa", "#62acf0", "#3d92e8", "#6cb6f3"], knob: "#2a7fe2",
            battery: "color", play: "#2f7be0", glyph: dark ? "#b4b8be" : "#55595f",
            art: "small", reflection: false,
            menu: ["music", "players", "settings", "shufflesongs", "nowplaying"],
        }, extras(dark))
    default:   // "6g"
        return Object.assign({
            ui: "6g", mono: false, dark: !!dark,
            font: "Source Sans 3", bold: true, size: 1.05,
            bg: dark ? "#111214" : "white", ink: dark ? "#f1f2f4" : "#0d0d0d",
            sub: dark ? "#b4b8be" : "#3a3d42", faint: dark ? "#8a9097" : "#5d6168",
            bar: dark ? ["#3c3f44", "#2b2d31", "#25272a", "#1c1d20"] : ["#ffffff", "#eceef1", "#e5e8ec", "#d7dbe0"],
            barLine: dark ? "#000000" : "#8f959d", barText: dark ? "#eeeff1" : "#111",
            hl: ["#7dbdf7", "#3d8ee9", "#2a7fe2", "#1667d0"], hlText: "white", hlLine: "#1a5fc0",
            chevron: "shape", chevronColor: "#8a8f96",
            scrollTrack: dark ? "#222428" : "#e4e6e9", scrollBorder: dark ? "#44484e" : "#b9bdc3", scrollThumb: ["#6aa9ef", "#1f6fd6"],
            track: dark ? ["#2a2c30", "#1d1f22"] : ["#d9dce0", "#f4f5f7"], trackBorder: dark ? "#5a5f66" : "#7d838b",
            fill: ["#8cc4f8", "#3d8ee9", "#2a7fe2", "#1a68d2"], knob: "#2a7fe2",
            battery: "color", play: "#2f7be0", glyph: dark ? "#b4b8be" : "#55595f",
            art: "reflect", reflection: true,
            menu: ["music", "players", "settings", "shufflesongs", "nowplaying"],
        }, extras(dark))
    }
}
