.pragma library

// Every body Squelch can wear. Sizes are the real fronts in millimetres;
// Shell draws them at `ppm` pixels per mm (the classic's 360x603 = 5.825).
//
// lcd: ui = which generation's software (Themes.js); native = the real LCD resolution;
//      units = how many layout units tall the LCD is (fewer = bigger text, fewer rows);
//      split = 6th-gen main menu with cover on the right; pixelate = draw at native resolution.
// wheel: cx, cy, d in mm; kind "click" | "ring" (labels on a ring round it).
//
// kind "dap" (HiBy, iBasso): touchscreen players. pad = room each side for buttons that stick out;
// screen = the display inside the glass; controls = side buttons/knobs { side, y, len, kind button|knob, act }.
// They share a smaller scale (DAP_PPM) so the tallest still fits on a 900 px screen.

var PPM = 5.825
var DAP_PPM = 4.6

function dapFinish(name, frame, opts) {
    opts = opts || {}
    return {
        name: name,
        face: frame,                     // the metal frame
        glass: opts.glass || "#0b0b0c",  // front glass round the screen
        knob: opts.knob || frame,
        accent: opts.accent || null,     // R4: strap slot lining (+ power key unless `power` is set)
        power: opts.power || null,       // power key colour
        keys: opts.keys || null,         // the other side keys
        light: opts.light || null,       // light strip colour
        ui: opts.ui || "",               // "eva": the EVA edition's home screen
        backPhoto: opts.backPhoto || "", // this colour's back is a photo (assets/backs)
        dark: !!opts.dark,
    }
}

function zuneFinish(name, metal, opts) {
    opts = opts || {}
    return { name: name, face: metal, dark: !!opts.dark }
}

function zune30Finish(name, body, rim, opts) {
    opts = opts || {}
    // rim: the translucent "doubleshot" edge; frame: "gun" (gunmetal) | "silver"; art: "halo" (printed lines);
    // ui: "v1" = the original 1.0 software look (small menu with a white bar over a picture)
    return { name: name, face: body, rim: rim, dark: !!opts.dark, backPhoto: opts.backPhoto || "",
             frame: opts.frame || "gun", art: opts.art || "", ui: opts.ui || "" }
}

function c4Finish(name, plate, wood, opts) {
    opts = opts || {}
    // plate: the brushed metal front; wood: the walnut shell; patina: how much dark wear in the grooves
    // and corners (the "antique" look); bezel: the screen frame (the Nickel one has a silver frame)
    return { name: name, face: plate, wood: wood, patina: opts.patina || 0, bezel: opts.bezel || plate, dark: false }
}

function anodised(name, face, opts) {
    opts = opts || {}
    return {
        name: name,
        face: face,
        dark: !!opts.dark,
        wheel: opts.wheel || (opts.dark ? "#1f2023" : "#f6f6f6"),
        label: opts.label || (opts.dark ? "#8b8e94" : "#b3b6bb"),
        center: opts.center || null,     // null = same as the face
        caps: opts.caps || null,
    }
}

var models = [
    {
        id: "original", name: "Original",
        back: { kind: "steel", logo: 20, logoY: 0.17, word: 9.5, textY: 0.48, cap: "5GB", small: ["Designed by Apple in California", "Assembled in Taiwan  ·  Model No.: M8541  ·  EMC No.: 1866"], smallY: 0.84 },
        w: 61.5, h: 102, r: 6.5, ppm: PPM,
        glossy: true,
        screen: { x: 9.5, y: 8.5, w: 42.5, h: 34, bezel: 1.3 },
        lcd: { ui: "1g", native: [160, 128], units: 165, split: false, pixelate: true },
        wheel: { kind: "ring", cx: 30.75, cy: 71, d: 40 },
        colors: [ anodised("White", "#f7f7f5", { wheel: "#e9eae8", label: "#7a7d80", center: "#efefed" }) ],
    },
    {
        id: "mini", name: "Mini",
        back: { kind: "anodised", logo: 15, logoY: 0.2, word: 8, sub: "mini", textY: 0.5, cap: "4GB", small: ["Designed by Apple in California  ·  Assembled in China", "Model No.: A1051  ·  EMC No.: 2005"], smallY: 0.85 },
        w: 50.8, h: 91, r: 6, ppm: PPM,
        caps: 3.2,
        screen: { x: 8.4, y: 9.5, w: 34, h: 27.2, bezel: 1.1 },
        lcd: { ui: "mini", native: [138, 110], units: 150, split: false, pixelate: true },
        wheel: { kind: "click", cx: 25.4, cy: 62.5, d: 33 },
        colors: [
            anodised("Silver", "#d5d7da", { center: "#eeeeee", label: "#a0a4aa", wheel: "#f2f2f2" }),
            anodised("Blue", "#86b6de", { center: "#eeeeee", label: "#78a8d3", wheel: "#f2f2f2" }),
            anodised("Pink", "#eeaac7", { center: "#eeeeee", label: "#e095b6", wheel: "#f2f2f2" }),
            anodised("Green", "#acd286", { center: "#eeeeee", label: "#94c26a", wheel: "#f2f2f2" }),
            anodised("Gold", "#ddc28f", { center: "#eeeeee", label: "#cdae73", wheel: "#f2f2f2" }),
        ],
    },
    {
        id: "classic", name: "Classic",
        back: { kind: "steel", logo: 21, logoY: 0.19, word: 9.5, textY: 0.5, cap: "80GB", small: ["Designed by Apple in California  ·  Assembled in China", "Model No.: A1238  ·  EMC No.: 2173"], smallY: 0.86 },
        w: 61.8, h: 103.5, r: 5.8, ppm: PPM,
        screen: { x: 4.46, y: 5.15, w: 52.9, h: 39.7, bezel: 1.03 },
        lcd: { ui: "6g", native: [320, 240], units: 240, split: true, pixelate: false },
        wheel: { kind: "click", cx: 30.9, cy: 73, d: 38.8 },
        colors: [
            anodised("Silver", "#e3e5e8"),
            anodised("Black", "#2c2d30", { dark: true }),
        ],
    },
    {
        id: "nano1", name: "Nano (1st gen)",
        back: { kind: "steel", logo: 12, logoY: 0.19, word: 6.5, sub: "nano", textY: 0.47, cap: "2GB", small: ["Designed by Apple in California", "Assembled in China", "Model No.: A1137"], smallY: 0.83, smallSize: 1.05 },
        w: 40, h: 90, r: 4, ppm: PPM,
        glossy: true,
        screen: { x: 5, y: 7, w: 30, h: 22.5, bezel: 0.9 },
        lcd: { ui: "5g", native: [176, 132], units: 150, split: false, pixelate: false },
        wheel: { kind: "click", cx: 20, cy: 62, d: 31 },
        colors: [
            anodised("White", "#f8f8f7", { wheel: "#f4f4f3", label: "#a9acb0" }),
            anodised("Black", "#141416", { dark: true, wheel: "#18181a", label: "#7d8086" }),
        ],
    },
    {
        id: "nano3", name: "Nano (3rd gen)",
        back: { kind: "steel", logo: 13, logoY: 0.12, word: 7, sub: "nano", textY: 0.47, cap: "8GB", small: ["Designed by Apple in California  ·  Assembled in China", "Model No.: A1236  ·  EMC No.: 2172"], smallY: 0.83 },
        w: 52.3, h: 69.8, r: 6.5, ppm: PPM,
        screen: { x: 5.65, y: 5.2, w: 41, h: 30.75, bezel: 0.9 },
        lcd: { ui: "6g", native: [320, 240], units: 240, split: true, pixelate: false },
        wheel: { kind: "click", cx: 26.15, cy: 51.5, d: 28 },
        colors: [
            anodised("Silver", "#dfe1e4", { center: "#eeeeee" }),
            anodised("Black", "#2a2b2e", { dark: true }),
            anodised("Pink", "#eb9fbf", { label: "#c9ccd0", center: "#eeeeee" }),
            anodised("Green", "#9fd07e", { label: "#c9ccd0", center: "#eeeeee" }),
            anodised("Blue", "#8ec2e8", { label: "#c9ccd0", center: "#eeeeee" }),
            anodised("Red", "#c8242b", { label: "#c9ccd0", center: "#eeeeee" }),
        ],
    },
    {
        id: "nano4", name: "Nano (4th gen)",
        back: { kind: "anodised", logo: 11, logoY: 0.18, word: 6.2, sub: "nano", textY: 0.46, cap: "8GB", small: ["Designed by Apple in California", "Assembled in China", "Model No.: A1285"], smallY: 0.84, smallSize: 1.05 },
        w: 38.7, h: 90.7, r: 10, ppm: PPM,
        curved: true,
        screen: { x: 4.35, y: 6.5, w: 30, h: 40, bezel: 0.9 },
        lcd: { ui: "6g", native: [240, 320], units: 300, split: false, pixelate: false },
        wheel: { kind: "click", cx: 19.35, cy: 69.5, d: 29 },
        colors: [
            anodised("Silver", "#dfe1e4", { center: "#eeeeee" }),
            anodised("Black", "#28292c", { dark: true }),
            anodised("Purple", "#a98bd6", { label: "#c9ccd0", center: "#eeeeee" }),
            anodised("Blue", "#5aa4e0", { label: "#c9ccd0", center: "#eeeeee" }),
            anodised("Green", "#8fcf5a", { label: "#c9ccd0", center: "#eeeeee" }),
            anodised("Yellow", "#ecd54e", { label: "#c9ccd0", center: "#eeeeee" }),
            anodised("Orange", "#f29a45", { label: "#c9ccd0", center: "#eeeeee" }),
            anodised("Red", "#d8323a", { label: "#c9ccd0", center: "#eeeeee" }),
            anodised("Pink", "#ee8fbd", { label: "#c9ccd0", center: "#eeeeee" }),
        ],
    },
    {
        id: "hibyr4", name: "HiBy R4", kind: "dap", brand: "hiby", home: "r4", nav: "gesture", np: "full",
        back: { kind: "r4" },
        w: 68.3, h: 129.6, r: 2.5, ppm: DAP_PPM, pad: 1.4,
        // silhouette (mm, clockwise): the strap lug stands up on the top left, square bottom corners
        outline: [[0, 7], [4.5, 0], [37, 0], [40.5, 2.6], [66.6, 2.6], [68.3, 4.3], [68.3, 127.8],
                  [66.5, 129.6], [0, 129.6]],
        // the black glass steps down under the lug
        glassShape: [[1.2, 15], [4.6, 11.6], [37.6, 11.6], [43.4, 3.8], [65.9, 3.8], [67.1, 5],
                     [67.1, 127.2], [65.9, 128.4], [1.2, 128.4]],
        lug: { x: 6, y: 2, w: 25, h: 7.4 },            // strap slot: cut through, lined with the accent colour
        light: { x: 46.5, y: 7, w: 16, h: 0.9, color: "#58a8ff" },
        screen: { x: 4.95, y: 14.6, w: 58.4, h: 103.9, r: 1.2 },
        controls: [   // round keys down the right side: power (accent), prev, play, next
            { side: "right", y: 20, len: 7, kind: "round", act: "power", power: true },
            { side: "right", y: 33, len: 6, kind: "round", act: "prev" },
            { side: "right", y: 44, len: 6, kind: "round", act: "play" },
            { side: "right", y: 55, len: 6, kind: "round", act: "next" },
            { side: "left", y: 24, len: 9, kind: "button", act: "volup" },
            { side: "left", y: 35, len: 9, kind: "button", act: "voldown" },
        ],
        colors: [
            dapFinish("Silver / Green", "#c9cbce", { accent: "#86e03c" }),
            dapFinish("Silver / Orange", "#c9cbce", { accent: "#f2652a" }),
            dapFinish("Black", "#36373c", { dark: true, accent: "#c9cbcf" }),
            // the 2024 Evangelion collab: purple frame, green slot + keys, orange power key + light
            dapFinish("EVA-01", "#5532c8", { dark: true, accent: "#3ddc3d", power: "#ff7a22",
                                             keys: "#45c43c", light: "#ff8a1f", ui: "eva" }),
        ],
    },
    {
        id: "hibyr8", name: "HiBy R8 II", kind: "dap", brand: "hiby", home: "r8", nav: "gesture",
        back: { kind: "alcantara" },
        w: 78, h: 149, r: 3.2, ppm: DAP_PPM, pad: 1.4,
        polished: true,
        screen: { x: 2.6, y: 3.2, w: 72.8, h: 141.5, r: 1.8 },
        controls: [   // no knob: a volume rocker, play, and a long power key on the right
            { side: "right", y: 24, len: 6.5, kind: "button", act: "volup" },
            { side: "right", y: 30.8, len: 6.5, kind: "button", act: "voldown" },
            { side: "right", y: 43, len: 5.5, kind: "button", act: "play" },
            { side: "right", y: 53, len: 11, kind: "button", act: "power" },
            { side: "left", y: 38, len: 9, kind: "button", act: "next" },
        ],
        colors: [
            dapFinish("Copper", "#8d4f43"),
            dapFinish("Noir", "#232326", { dark: true }),
        ],
    },
    {
        // HiBy R6 Pro II (2023): 147.45 x 75.2 x 15 mm, 5.9" 1080 x 2160 screen nearly edge to edge with a
        // slightly deeper chin; anodised aluminium frame. Left side from the top: microSD slot, play/pause,
        // a long prev | next rocker. Right side: a blue status LED, power, a long volume rocker.
        // (headfonics.com + mobileaudiophile.com review photos)
        id: "hibyr6p2", name: "HiBy R6 Pro II", kind: "dap", brand: "hiby", home: "r6p2", nav: "keys", np: "ring",
        back: { kind: "r6" },
        w: 75.2, h: 147.45, r: 2.4, ppm: DAP_PPM, pad: 1.4,
        screen: { x: 4.1, y: 4.4, w: 67, h: 134, r: 1.2 },
        controls: [
            { side: "left", y: 30, len: 10, kind: "slot" },
            { side: "left", y: 49, len: 9, kind: "button", act: "play" },
            { side: "left", y: 64, len: 11, kind: "button", act: "prev", join: "top" },
            { side: "left", y: 75, len: 11, kind: "button", act: "next", join: "bottom" },
            { side: "right", y: 13, len: 1.6, kind: "led" },
            { side: "right", y: 33, len: 9, kind: "button", act: "power" },
            { side: "right", y: 47, len: 11, kind: "button", act: "volup", join: "top" },
            { side: "right", y: 58, len: 11, kind: "button", act: "voldown", join: "bottom" },
        ],
        colors: [
            dapFinish("Purple", "#5b2fc9", { dark: true }),
            dapFinish("Black", "#2b2b30", { dark: true }),
        ],
    },
    {
        // HiBy Digital M500 (2025, the Hatsune Miku collab - the only edition sold): measured off HiBy's
        // straight-on render (11.47 px/mm), 68.5 x 118.5 mm, 5" 720x1280 under black glass with a deep
        // bottom bezel. Right side, cassette-deck style keys you press from the side, labels printed on
        // them: knurled volume knob, blue LED, power (pink), prev / play / next (white), fn (pink).
        // Left: microSD + lanyard.
        id: "m500", name: "HiBy Digital M500", kind: "dap", brand: "hiby", home: "m500", nav: "gesture", np: "miku",
        back: { kind: "m500" },
        w: 68.5, h: 118.5, r: 1.1, ppm: DAP_PPM, pad: 4.4,
        glassInset: 1.2,
        screen: { x: 5.2, y: 4.9, w: 58.1, h: 102.9, r: 0 },
        controls: [
            { side: "left", y: 24, len: 11, kind: "slot" },
            { side: "left", y: 103, len: 5, kind: "slot" },
            { side: "right", y: 15.1, len: 8.7, kind: "knob", act: "volume", out: 3.6 },
            { side: "right", y: 27.6, len: 1.6, kind: "led" },
            { side: "right", y: 32.3, len: 10.9, kind: "key", act: "power", label: "power", tone: "accent" },
            { side: "right", y: 44.7, len: 10.5, kind: "key", act: "prev", label: "prev" },
            { side: "right", y: 55.4, len: 10.5, kind: "key", act: "play", label: "play" },
            { side: "right", y: 66.1, len: 10.3, kind: "key", act: "next", label: "next" },
            { side: "right", y: 85.3, len: 9.6, kind: "key", act: "fn", label: "• fn", tone: "accent" },
        ],
        colors: [
            dapFinish("Miku", "#1fb5bd", { power: "#e04a70", keys: "#e4e3df", knob: "#b4b4b6", glass: "#141516", ui: "miku" }),
        ],
    },
    {
        // Sony Walkman A series KINGDOM HEARTS III Edition (NW-A55/KH3, Japan 2019, made to order): the NW-A55 in
        // Grayish Black with Sora engraved on the BACK - the front is the plain A55. Measured off Sony's straight-on
        // A55 shot (9.4 px/mm): 55.6 x 97.3 mm, near-square corners, black glass (rounded) set 4.4 mm in at the
        // sides, a 3.1" 480x800 screen. Right side, flush keys (they show as 2 px bumps in the front shot): power,
        // vol + / -, next, play, prev, HOLD slider; microSD cover on the left. Sony's own (non-Android) software.
        id: "a55kh3", name: "Sony Walkman A55 KINGDOM HEARTS III", kind: "dap", brand: "sony", home: "walkman",
        back: { kind: "walkman" },
        w: 55.6, h: 97.3, r: 0.8, ppm: DAP_PPM, pad: 1.4,
        glassRect: { x: 4.37, y: 6.5, w: 46.9, h: 84.5, r: 1.6 },
        screen: { x: 7.24, y: 11.95, w: 41.1, h: 67.4, r: 0 },
        controls: [
            { side: "left", y: 9, len: 14, kind: "slot" },
            { side: "right", y: 5.2, len: 5.7, kind: "button", act: "power", out: 0.55 },
            { side: "right", y: 17.1, len: 9.4, kind: "button", act: "volup", join: "top", out: 0.55 },
            { side: "right", y: 26.5, len: 9.4, kind: "button", act: "voldown", join: "bottom", out: 0.55 },
            { side: "right", y: 42.9, len: 3.9, kind: "button", act: "next", out: 0.55 },
            { side: "right", y: 51.0, len: 4.5, kind: "button", act: "play", out: 0.55 },
            { side: "right", y: 59.9, len: 4.4, kind: "button", act: "prev", out: 0.55 },
            { side: "right", y: 72.4, len: 7.6, kind: "hold", out: 0.5 },
        ],
        colors: [
            dapFinish("Grayish Black", "#3b3c3f", { dark: true, glass: "#040404", ui: "kh" }),
        ],
    },
    {
        id: "dx260", name: "iBasso DX260", kind: "dap", brand: "ibasso", home: "dx260", nav: "keys",
        back: { kind: "dx260" },
        w: 74.5, h: 123, r: 2.2, ppm: DAP_PPM, pad: 4.6,
        polished: true,
        screen: { x: 3.2, y: 4, w: 68.1, h: 110, r: 0.6 },
        controls: [
            { side: "right", y: 8, len: 13, kind: "knob", act: "volume", out: 4.2 },
            { side: "left", y: 16, len: 8, kind: "button", act: "power" },
            { side: "left", y: 36, len: 7, kind: "button", act: "prev" },
            { side: "left", y: 46, len: 8, kind: "button", act: "play" },
            { side: "left", y: 56, len: 7, kind: "button", act: "next" },
        ],
        colors: [
            dapFinish("Silver / Blue", "#d3d6da"),
            dapFinish("Silver / White", "#d3d6da"),
            dapFinish("Black", "#2a2b2e", { dark: true }),
        ],
    },
    {
        id: "dx320", name: "iBasso DX320", kind: "dap", brand: "ibasso", home: "dx320", nav: "keys",
        back: { kind: "dx320" },
        w: 77, h: 162, r: 6.5, ppm: DAP_PPM, pad: 4.6,
        screen: { x: 2.8, y: 4.6, w: 71.4, h: 151.5, r: 4 },
        ledStrip: { x: 6, y: 1.6, w: 26, color: "#3ee08a" },   // the glowing strip along the top edge
        controls: [   // silver knob with a polished cap, three small keys under it
            { side: "right", y: 14, len: 12, kind: "knob", act: "volume", out: 4.2, cap: true },
            { side: "right", y: 44, len: 7, kind: "button", act: "prev" },
            { side: "right", y: 54, len: 7, kind: "button", act: "play" },
            { side: "right", y: 64, len: 7, kind: "button", act: "next" },
        ],
        colors: [
            dapFinish("Black", "#232427", { dark: true, knob: "#c9ccd0" }),
            dapFinish("Titanium", "#8f8c87", { dark: true, knob: "#c9ccd0" }),
        ],
    },
    {
        // measured off the user's front-view photo; h includes the power key on the top edge
        id: "zunehd", name: "Zune HD", kind: "zune",
        back: { kind: "zunehd" },
        w: 52.7, h: 102.9, bodyH: 102.1, ppm: 6, pad: 1.2,
        screen: { x: 5.6, y: 7.0, w: 41.5, h: 73.2 },       // 3.3" OLED, 272 x 480
        colors: [
            zuneFinish("Platinum", "#cbc2b2"),
            zuneFinish("Black", "#2e2e31", { dark: true }),
        ],
    },
    {
        // Zune 30 (2006), measured off a straight-on photo: 61 x 111.8 mm, 3" 320x240 held portrait
        id: "zune30", name: "Zune 30", kind: "zune30",
        back: { kind: "zune30" },
        w: 61, h: 111.8, ppm: PPM,
        screen: { x: 6.9, y: 7.7, w: 47, h: 62.9 },
        colors: [
            zune30Finish("Brown", "#56403a", "#62763a", { dark: true }),
            zune30Finish("Black", "#1f2023", "#2c4f7e", { dark: true }),
            zune30Finish("White", "#ecebe7", "#d6dadc"),
            zune30Finish("Pink", "#e58bb5", "#f2bcd5"),
            zune30Finish("Red", "#ae1f2a", "#cf4a52", { dark: true }),
            zune30Finish("Magenta", "#b3266f", "#d25c9a", { dark: true }),
            zune30Finish("Orange", "#e3701f", "#f09a58"),
            // Halo 3 Edition (GameStop, June 2007) and its Military Edition: silver frame + ring, printed
            // tech lines on the front, the 1.0 software over a blue picture
            zune30Finish("Halo 3", "#2f3438", "#2e7480", { dark: true, frame: "silver", art: "halo", ui: "v1" }),
            zune30Finish("Halo 3 Military", "#45302a", "#7d7a40", { dark: true, frame: "silver", art: "halo", ui: "v1" }),
        ],
    },
    {
        // Colorfly Pocket HiFi C4 Pro (2011): 70 x 125 x 20 mm, black walnut shell, brushed brass front,
        // 2.4" 320 x 240 screen held landscape. Measured off the maker's straight-on product shots.
        id: "c4pro", name: "Colorfly C4 Pro", kind: "c4",
        back: { kind: "c4" },
        w: 70, h: 125, ppm: PPM,
        screen: { x: 10.6, y: 12.0, w: 48.8, h: 36.6 },
        colors: [
            c4Finish("Antique Brass", "#a8894c", "#4a2a18", { patina: 1 }),
            c4Finish("Bright Brass", "#c8ac6c", "#6a3d22", { patina: 0.35 }),
            c4Finish("Nickel", "#cdc3a6", "#5a3320", { patina: 0.3, bezel: "#d9d9d6" }),
        ],
    },
]

function byId(id) {
    for (var i = 0; i < models.length; i++)
        if (models[i].id === id) return models[i]
    return models[2]
}

function colorOf(model, name) {
    for (var i = 0; i < model.colors.length; i++)
        if (model.colors[i].name === name) return model.colors[i]
    return model.colors[0]
}

// Thickness of each player in mm (for the 3D view), from spec sheets (2026-12-05): Apple tech specs; HiBy R4 129.6x68.3x18.5,
// R8 II 149x78x23, R6 Pro II 147.45x75.2x15; M500 118.5x68.5x17; Sony NW-A55 10.8; iBasso DX260 123x74.5x17.5,
// DX320 162x77x17; Zune HD 8.9, Zune 30 0.58 in (14.7); Colorfly C4 Pro 70x125x20
var depths = {
    original: 19.9, mini: 12.7, classic: 10.5, nano1: 6.9, nano3: 6.5, nano4: 6.2,
    hibyr4: 18.5, hibyr8: 23, hibyr6p2: 15, m500: 17, a55kh3: 10.8,
    dx260: 17.5, dx320: 17, zunehd: 8.9, zune30: 14.7, c4pro: 20,
}
function depthOf(m) { return depths[m.id] || 10 }

// How each player's sides curve into the front and the back (radius in mm; 0.4 = a tiny chamfer on a flat, boxy
// side). From photos: the iPod mini and nano 4G are rounded tubes; the steel-back iPods have a flat front and a back
// that curves round the edge; Zune 30, Walkman A55, DX320 and the walnut C4 have rounded backs; the Zune HD's back
// curves slightly; the HiBy R4 / R6 Pro II / R8 II / M500 and iBasso DX260 have flat, square sides.
var edgeProfiles = {
    original: { front: 1.2, back: 8 }, mini: { front: 4.5, back: 6 }, classic: { front: 0.8, back: 4.5 },
    nano1: { front: 0.6, back: 3 }, nano3: { front: 0.6, back: 3.5 }, nano4: { front: 2.6, back: 3.4 },
    zunehd: { front: 0.6, back: 3 }, zune30: { front: 2.5, back: 6 }, a55kh3: { front: 1.6, back: 3.2 },
    dx320: { front: 1, back: 6 }, c4pro: { front: 2.5, back: 6 },
    hibyr4: { front: 0.4, back: 0.4 }, hibyr6p2: { front: 0.5, back: 0.5 }, hibyr8: { front: 0.6, back: 0.6 },
    m500: { front: 0.4, back: 0.4 }, dx260: { front: 0.4, back: 0.5 },
}
function edgeOf(m) {
    const e = edgeProfiles[m.id] || { front: 0.6, back: 0.6 }
    const d = depths[m.id] || 10
    // never more than the thickness allows
    const f = Math.min(e.front, d * 0.5), b = Math.min(e.back, d - f)
    return { front: f, back: b }
}
