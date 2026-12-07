import QtQuick
import QtQuick.Shapes
import QtQuick.Window
import QtQuick.Controls
import QtCore
import "Models.js" as M

Window {
    id: win
    width: baseW
    height: baseH
    visible: true
    title: "Squelch"
    flags: Qt.Window | Qt.FramelessWindowHint     // it draws its own body; no title bar on any desktop
    color: "transparent"

    Settings {
        id: store
        property bool clicker: true
        property string model: "classic"
        property string color: "Silver"
        property bool backlight: true
        property bool dark: false        // iPod screens: dark theme
        property string colors: "{}"
        // Colorfly C4 Pro firmware settings
        property string c4Eq: "Normal"
        property bool c4Src: false
        property string c4Meter: "Decibels"
        property int m500Wall: 0
        property bool khTheme: true      // Walkman KH3: the Kingdom Hearts skin (else plain Walkman)
        property int c4Bright: 5
        property real zoom: 1            // the player's size: 1 = real size (resize the window, Ctrl+wheel, Ctrl+= / - / 0)     // each model's last colour, {"hibyr4": "EVA-01", ...}
    }
    function savedColors() { try { return JSON.parse(store.colors) || {} } catch (e) { return {} } }
    // remember the colour in use for the model in use (also picks up the colour from before this existed)
    Component.onCompleted: {
        Qt.callLater(updateMask)
        wm.floatSelf()
        const c = savedColors()
        if (!c[store.model]) { c[store.model] = store.color; store.colors = JSON.stringify(c) }
    }

    // Resizable: the whole player is laid out in millimetres x ppm, so zooming scales ppm and everything is drawn
    // natively at the new size (sharp text, icons, 3D, backs) - not a stretched picture
    readonly property real zoom: Math.max(0.5, Math.min(3, store.zoom))
    readonly property var baseModel: M.byId(store.model)
    readonly property var model: Object.assign({}, baseModel, { ppm: baseModel.ppm * zoom })
    function setZoom(z) {
        store.zoom = Math.max(0.5, Math.min(3, Math.round(z * 100) / 100))
        Qt.callLater(fitToModel)
    }
    readonly property var finish: M.colorOf(model, store.color)
    readonly property bool isDap: model.kind === "dap"
    readonly property bool isWalkman: isDap && model.brand === "sony"      // Sony's own software, not Android
    readonly property bool isZune: model.kind === "zune"
    readonly property bool isZune30: model.kind === "zune30"
    readonly property bool isC4: model.kind === "c4"
    // The device's real proportions: the only size Squelch comes in
    readonly property real bodyW: Math.round((model.w + 2 * (model.pad || 0)) * model.ppm)
    readonly property real bodyH: Math.round(model.h * model.ppm)
    // turned on its side (the Zune 30 while a video plays): the window swaps width and height
    readonly property bool landscape: isZune30 && !!screen && !!screen.landscape
    // A player that turns (the Zune 30, for video) lives in a see-through square big enough for it at any
    // angle (its diagonal), so turning never resizes the window - resizing mid-turn always showed a
    // half-drawn frame. Only the body takes clicks (an input mask); the rest of the square passes them through.
    readonly property bool canTurn: isZune30
    readonly property real turnSide: Math.ceil(Math.hypot(bodyW, bodyH)) + 2
    readonly property real baseW: canTurn ? turnSide : bodyW
    readonly property real baseH: canTurn ? turnSide : bodyH
    property bool turning: false
    property bool turned: false           // drives the body's rotation
    onLandscapeChanged: { turned = landscape; updateMask() }
    function updateMask() {
        if (!canTurn) { wm.clearMask(win); return }
        const w = turned ? bodyH : bodyW, h = turned ? bodyW : bodyH
        const z = liveScale
        wm.setMask(win, Math.round((width - w * z) / 2), Math.round((height - h * z) / 2), Math.round(w * z), Math.round(h * z))
    }
    onCanTurnChanged: updateMask()
    onBodyWChanged: Qt.callLater(updateMask)
    onLiveScaleChanged: if (canTurn) Qt.callLater(updateMask)
    readonly property bool sizeOff: !turning && (visibility === Window.FullScreen
                                    || Math.abs(width - baseW) > 2 || Math.abs(height - baseH) > 2)
    // brief mismatches happen while switching models; only complain if it sticks
    readonly property bool wrongSize: false       // (there's no wrong size any more: any size is the player, scaled)
    // while the window is being resized (or fullscreen) the player is shown scaled to fit at once; when the size
    // settles, that becomes the new zoom and the window snaps to the player's proportions
    readonly property real liveScale: Math.min(width / baseW, height / baseH)
    onSizeOffChanged: if (sizeOff && visibility !== Window.FullScreen) commitTimer.restart()
    Timer {
        id: commitTimer
        interval: 450
        onTriggered: {
            if (!win.sizeOff || win.turning || win.visibility === Window.FullScreen) return
            win.setZoom(win.zoom * win.liveScale)
        }
    }

    function fitToModel() {
        if (visibility === Window.FullScreen) showNormal()
        width = baseW
        height = baseH
        wm.fit(baseW, baseH)
    }

    // each model comes back in the colour you last chose for it (first time: the current colour if the
    // model has it, else its first)
    function setModel(id) {
        const saved = savedColors()[id]
        store.model = id
        store.color = M.colorOf(M.byId(id), saved || store.color).name
        fitToModel()
    }
    // side buttons and knob on the touchscreen players
    function dapAct(what) {
        if (what === "volup") { player.changeVolume(0.04); screen.showVolume() }
        else if (what === "voldown") { player.changeVolume(-0.04); screen.showVolume() }
        else if (what === "play" || what === "power") player.playPause()
        else if (what === "prev") player.previous()
        else if (what === "next") player.next()
        else if (what === "fn") openPage("nowplaying")     // M500's shortcut key
    }
    function setColor(name) {
        store.color = name
        const c = savedColors()
        c[store.model] = name
        store.colors = JSON.stringify(c)
    }

    readonly property var screen: screenLoader.item
    function openPage(name) { if (screen) screen.openPage(name) }
    function wheelTick(d) {
        if (store.clicker) clicker.click()
        screen.tick(d)
    }
    // Keys and the mouse wheel: "down" should still mean quieter on Now Playing
    function keyTick(d) {
        if (isDap) {                       // touch players: up/down is the volume buttons
            dapAct(d < 0 ? "volup" : "voldown")
            return
        }
        if (store.clicker) clicker.click()
        screen.tick(screen.invertKeys ? -d : d)
    }

    // ---------- 3D ----------
    // The player is a solid: its front (the working body + screen, live and clickable at any angle), its back
    // (Back.qml), four edge faces, and a stack of thin slices of its silhouette between front and back (so the
    // rounded corners and the side buttons read as solid from any angle). Every piece is a flat item placed in
    // 3D with its own matrix: centre · perspective · fit · pull back · rotate (tilt about x, spin about y) · piece.
    // Pieces facing away are hidden; the rest are stacked far to near.
    // Hold R and move the mouse to turn it any way (it stays where you leave it); tap R to bring it back to
    // the front (or, if it's already square on, to turn it around). Ctrl+drag / middle-drag turn it too.
    property real spin: 0                                     // degrees about the vertical axis
    property real tilt: 0                                     // degrees about the horizontal axis
    readonly property real spinA: spin * Math.PI / 180
    readonly property real tiltA: tilt * Math.PI / 180
    readonly property var rot: rotX(tiltA).times(rotY(spinA))
    readonly property real frontNz: rot.m33                   // how much the front faces you (1 = straight on)
    readonly property real spinCos: frontNz                   // (older name)
    readonly property bool facing: Math.abs(frontNz - 1) < 0.00005
    readonly property bool backShown: frontNz < 0
    readonly property bool atRest: Math.abs(tilt) < 0.01 && Math.abs(((spin % 180) + 180) % 180) < 0.01
    readonly property bool canSpin: !turned && !landscape
    readonly property real depthPx: M.depthOf(model) * model.ppm
    // how the sides curve into the front and the back (px)
    readonly property var edgeMm: M.edgeOf(model)
    readonly property real rFront: edgeMm.front * model.ppm
    readonly property real rBack: edgeMm.back * model.ppm
    readonly property real flatRun: Math.max(0, depthPx - rFront - rBack)          // the straight part of the side
    readonly property real flatMid: (rBack - rFront) / 2                            // its middle (z)
    readonly property real frameW: model.w * model.ppm
    readonly property real frameH: (model.bodyH || model.h) * model.ppm
    readonly property real cornerPx: (({ zunehd: 3.2, zune30: 4, c4pro: 5.5, a55kh3: 1.6 })[model.id] || model.r || 1) * model.ppm
    readonly property real camDist: 4200       // far away (a long lens): a close camera bloats the depth
    // the pull back: the corner nearest you sits on the window plane, so perspective never grows anything past it
    readonly property real nearZ: frameW / 2 * Math.abs(rot.m31) + frameH / 2 * Math.abs(rot.m32) + depthPx / 2 * Math.abs(rot.m33)
    // shrink to fit the turned box's outline in the window
    readonly property real fitK: Math.min(1,
        (stage.width / 2) / Math.max(1, frameW / 2 * Math.abs(rot.m11) + frameH / 2 * Math.abs(rot.m12) + depthPx / 2 * Math.abs(rot.m13) + (bodyW - frameW) / 2 * Math.abs(rot.m11)),
        (stage.height / 2) / Math.max(1, frameW / 2 * Math.abs(rot.m21) + frameH / 2 * Math.abs(rot.m22) + depthPx / 2 * Math.abs(rot.m23)))
    property bool ctrlDown: false
    function rotY(a) { const c = Math.cos(a), s = Math.sin(a); return Qt.matrix4x4(c, 0, s, 0,  0, 1, 0, 0,  -s, 0, c, 0,  0, 0, 0, 1) }
    function rotX(a) { const c = Math.cos(a), s = Math.sin(a); return Qt.matrix4x4(1, 0, 0, 0,  0, c, -s, 0,  0, s, c, 0,  0, 0, 0, 1) }
    function tr(x, y, z) { return Qt.matrix4x4(1, 0, 0, x,  0, 1, 0, y,  0, 0, 1, z,  0, 0, 0, 1) }
    readonly property var view: {
        const f = fitK
        const persp = Qt.matrix4x4(1, 0, 0, 0,  0, 1, 0, 0,  0, 0, 0, 0,  0, 0, -1 / camDist, 1)
        return tr(stage.width / 2, stage.height / 2, 0).times(persp)
                .times(Qt.matrix4x4(f, 0, 0, 0,  0, f, 0, 0,  0, 0, f, 0,  0, 0, 0, 1))
                .times(tr(0, 0, -nearZ)).times(rot)
    }
    function faceMatrix(local) { return view.times(local) }
    // which way a piece with normal n faces after turning (> 0: towards you)
    function facesYou(nx, ny, nz) { return rot.m31 * nx + rot.m32 * ny + rot.m33 * nz }

    // ---- the side wall, as tiles: rings of quads round the outline, one ring per band of the edge profile ----
    // Body space: x right, y down, z towards you (front face at +depth/2). Each tile: a rectangle item placed by
    // a matrix m (its local x along the outline, y along the profile), its outward normal n, size w x h.
    function ringPoints(inset) {
        const k = model.ppm
        if (model.outline) {        // polygon players (R4): the outline, pulled in towards the middle by `inset`
            const W = frameW, H = frameH
            return model.outline.map(p => {
                const x = p[0] * k - W / 2, y = p[1] * k - H / 2
                const L = Math.max(1, Math.hypot(x, y))
                return [x - x / L * inset, y - y / L * inset]
            })
        }
        const R = Math.max(cornerPx, inset), r = R - inset
        const hx = frameW / 2 - R, hy = frameH / 2 - R
        const pts = [], seg = 7
        for (const [cx, cy, a0] of [[hx, -hy, -90], [hx, hy, 0], [-hx, hy, 90], [-hx, -hy, 180]])
            for (let i = 0; i <= seg; i++) {
                const a = (a0 + 90 * i / seg) * Math.PI / 180
                pts.push([cx + Math.cos(a) * r, cy + Math.sin(a) * r])
            }
        return pts
    }
    // the profile: [z, inset] from the back to the front (quarter circles of the model's radii, flat between)
    function profile() {
        const D = depthPx, rb = rBack, rf = rFront, out = []
        const nb = rb > 1.5 ? 5 : 1, nf = rf > 1.5 ? 4 : 1
        for (let i = 0; i <= nb; i++) {
            const a = (Math.PI / 2) * i / nb                       // 0 = at the back face .. 90° = side
            out.push([-D / 2 + rb * (1 - Math.cos(a)), rb * (1 - Math.sin(a))])
        }
        for (let i = 1; i <= nf; i++) {
            const a = (Math.PI / 2) * (1 - i / nf)
            out.push([D / 2 - rf * (1 - Math.cos(a)), rf * (1 - Math.sin(a))])
        }
        return out
    }
    function quad(A, B, C, Dd, c) {     // corners (3D): A-B along the outline at the band's first edge, D-C at its second
        const sub = (p, q) => [p[0] - q[0], p[1] - q[1], p[2] - q[2]]
        const add = (p, q) => [p[0] + q[0], p[1] + q[1], p[2] + q[2]]
        const mul = (p, s) => [p[0] * s, p[1] * s, p[2] * s]
        const len = p => Math.hypot(p[0], p[1], p[2])
        const nrm = p => mul(p, 1 / Math.max(1e-6, len(p)))
        const cross = (p, q) => [p[1] * q[2] - p[2] * q[1], p[2] * q[0] - p[0] * q[2], p[0] * q[1] - p[1] * q[0]]
        let u = nrm(add(sub(B, A), sub(C, Dd)))
        const m0 = mul(add(A, B), 0.5), m1 = mul(add(Dd, C), 0.5)
        let v = sub(m1, m0)
        v = nrm(sub(v, mul(u, v[0] * u[0] + v[1] * u[1] + v[2] * u[2])))       // square to u
        const w = (len(sub(B, A)) + len(sub(C, Dd))) / 2 + 1.4
        const h = len(sub(m1, m0)) + 1.4
        let n = cross(u, v)
        const ctr = mul(add(m0, m1), 0.5)
        if (n[0] * ctr[0] + n[1] * ctr[1] + n[2] * ctr[2] < 0) { n = mul(n, -1); v = mul(v, -1) }  // outward
        // item (0..w, 0..h) -> ctr + u (x - w/2) + v (y - h/2)
        const t = sub(ctr, add(mul(u, w / 2), mul(v, h / 2)))
        return { w: w, h: h, n: n, c: c,
                 m: Qt.matrix4x4(u[0], v[0], n[0], t[0],  u[1], v[1], n[1], t[1],  u[2], v[2], n[2], t[2],  0, 0, 0, 1) }
    }
    readonly property var hull: {
        if (!canSpin) return []
        const prof = profile(), rings = prof.map(p => ringPoints(p[1]))
        const tiles = []
        for (let b = 0; b + 1 < prof.length; b++) {
            const r0 = rings[b], r1 = rings[b + 1], z0 = prof[b][0], z1 = prof[b + 1][0]
            if (Math.abs(z1 - z0) < 0.3 && Math.abs(prof[b + 1][1] - prof[b][1]) < 0.3) continue
            for (let i = 0; i < r0.length; i++) {
                const j = (i + 1) % r0.length
                const A = [r0[i][0], r0[i][1], z0], B = [r0[j][0], r0[j][1], z0]
                const C = [r1[j][0], r1[j][1], z1], Dd = [r1[i][0], r1[i][1], z1]
                if (Math.hypot(B[0] - A[0], B[1] - A[1]) < 0.2 && Math.hypot(C[0] - Dd[0], C[1] - Dd[1]) < 0.2) continue
                tiles.push(quad(A, B, C, Dd, null))
            }
        }
        // side keys: small boxes standing out of the straight part of the side
        if (isDap) for (const ctl of (model.controls || [])) {
            if (ctl.kind === "slot" || ctl.kind === "led") continue
            const k = model.ppm, sgn = ctl.side === "left" ? -1 : 1
            const out = (ctl.out || (ctl.kind === "knob" ? 2.2 : ctl.kind === "key" ? 3.6 : 1.1)) * k
            const x0 = sgn * frameW / 2, x1 = sgn * (frameW / 2 + out)
            const y0 = -frameH / 2 + ctl.y * k, y1 = y0 + ctl.len * k
            const zh = Math.min(depthPx * 0.24, Math.max(2.5 * k, flatRun / 2))
            const col = ctl.kind === "key" && ctl.tone === "accent" ? (finish.power || finish.face)
                      : ctl.kind === "key" ? (finish.keys || finish.face)
                      : ctl.kind === "knob" ? (finish.knob || finish.face)
                      : ctl.power && (finish.power || finish.accent) ? (finish.power || finish.accent)
                      : (finish.keys || finish.face)
            const zc = flatMid
            tiles.push(quad([x1, y0, zc + zh], [x1, y1, zc + zh], [x1, y1, zc - zh], [x1, y0, zc - zh], col))    // its face
            tiles.push(quad([x0, y0, zc + zh], [x1, y0, zc + zh], [x1, y1, zc + zh], [x0, y1, zc + zh], col))    // front side
            tiles.push(quad([x0, y0, zc - zh], [x1, y0, zc - zh], [x1, y1, zc - zh], [x0, y1, zc - zh], col))    // back side
            tiles.push(quad([x0, y0, zc + zh], [x1, y0, zc + zh], [x1, y0, zc - zh], [x0, y0, zc - zh], col))    // top
            tiles.push(quad([x0, y1, zc + zh], [x1, y1, zc + zh], [x1, y1, zc - zh], [x0, y1, zc - zh], col))    // bottom
        }
        return tiles
    }

    function moveOrSpin() { if (!ctrlDown && !rHeld) startSystemMove() }
    function poseTo(s, t) {
        poseAnim.stop()
        spinTo.to = s; tiltTo.to = t
        poseAnim.start()
    }
    function turnAround() {
        if (!canSpin) return
        if (atRest) poseTo((Math.round(spin / 180) + 1) * 180, 0)
        else poseTo(Math.round(spin / 180) * 180, 0)          // squared up again, nearest side
    }
    function faceFront() { poseTo(Math.round(spin / 360) * 360, 0) }
    ParallelAnimation {
        id: poseAnim
        NumberAnimation { id: spinTo; target: win; property: "spin"; duration: 650; easing.type: Easing.InOutCubic }
        NumberAnimation { id: tiltTo; target: win; property: "tilt"; duration: 650; easing.type: Easing.InOutCubic }
        onFinished: { win.spin = ((win.spin % 360) + 360) % 360; if (Math.abs(win.spin - 360) < 0.01) win.spin = 0 }
    }
    // switching models keeps the angle you left it at
    onCanSpinChanged: if (!canSpin) { poseAnim.stop(); spin = 0; tilt = 0 }

    // hold R: the mouse turns it
    property bool rHeld: false
    property bool rMoved: false
    property double rSince: 0
    property point lastHover: Qt.point(-1, -1)
    function rDown() { if (!canSpin) return; rHeld = true; rMoved = false; rSince = Date.now(); lastHover = Qt.point(-1, -1); poseAnim.stop() }
    function rUp() {
        if (!rHeld) return
        rHeld = false
        if (!rMoved && Date.now() - rSince < 350) turnAround()
    }
    function turnBy(dx, dy) {
        spin += dx * 0.6
        tilt -= dy * 0.6
    }

    Item {
        id: stage
        width: win.baseW; height: win.baseH
        anchors.centerIn: parent
        scale: win.liveScale

        HoverHandler {
            id: hover
            onPointChanged: {
                if (!win.rHeld) return
                const p = point.position
                if (win.lastHover.x >= 0) {
                    const dx = p.x - win.lastHover.x, dy = p.y - win.lastHover.y
                    if (Math.abs(dx) + Math.abs(dy) > 0.5) { win.rMoved = true; win.turnBy(dx, dy) }
                }
                win.lastHover = p
            }
        }

        // the edge: iPods with a steel back have it wrapping round the sides (mirror chrome); else the body colour
        readonly property color edge: win.finish.edge || (win.model.back && win.model.back.kind === "steel" ? "#c4c8ce" : win.finish.face)

        // ---- the back ----
        Item {
            id: backFace
            anchors.fill: parent
            readonly property real nz: -win.frontNz
            visible: win.canSpin && nz > 0.0005
            z: win.backShown ? 1000 : -1000
            // the back's flat face is smaller than the outline by the curve round its edge
            readonly property real sx: Math.max(0.5, (win.frameW - 2 * win.rBack) / win.frameW)
            readonly property real sy: Math.max(0.5, (win.frameH - 2 * win.rBack) / win.frameH)
            transform: Matrix4x4 {
                matrix: win.faceMatrix(win.tr(0, 0, -win.depthPx / 2).times(win.rotY(Math.PI))
                                       .times(Qt.matrix4x4(backFace.sx, 0, 0, 0,  0, backFace.sy, 0, 0,  0, 0, 1, 0,  0, 0, 0, 1))
                                       .times(win.tr(-backFace.width / 2, -backFace.height / 2, 0)))
            }
            // built fresh for each model / colour (a back reused across models kept a stale picture of the
            // old one and showed blank)
            Loader {
                id: backLoader
                anchors.centerIn: parent
                readonly property string key: win.model.id + "/" + win.finish.name
                onKeyChanged: { active = false; active = true }
                sourceComponent: Back {
                    model: win.model
                    finish: win.finish
                    onContextRequested: bodyMenu.popup()
                }
            }
            Rectangle { anchors.centerIn: parent; width: win.frameW; height: win.frameH; radius: win.cornerPx; color: "black"; opacity: (1 - backFace.nz) * 0.45; visible: opacity > 0.01 }
        }

        // ---- the body's side wall: a closed surface of small tiles following the outline round every corner and
        // through the curves into the front and back; each tile lit by how it faces the light; hidden when it
        // faces away. (A convex solid, so the tiles you can see never overlap.) Side keys are little boxes on it.
        Repeater {
            model: win.canSpin && !win.facing ? win.hull : []
            Rectangle {
                id: tile
                required property var modelData
                readonly property real nz: win.facesYou(modelData.n[0], modelData.n[1], modelData.n[2])
                visible: nz > 0.0005
                width: modelData.w; height: modelData.h
                antialiasing: true
                // light from the upper left, in front: n turned with the player
                readonly property real lit: {
                    const r = win.rot, n = modelData.n
                    const vx = r.m11 * n[0] + r.m12 * n[1] + r.m13 * n[2]
                    const vy = r.m21 * n[0] + r.m22 * n[1] + r.m23 * n[2]
                    const vz = r.m31 * n[0] + r.m32 * n[1] + r.m33 * n[2]
                    const d = -0.35 * vx - 0.5 * vy + 0.79 * vz
                    const spec = Math.pow(Math.max(0, -0.18 * vx - 0.26 * vy + 0.95 * vz), 18)
                    return 0.55 + 0.45 * Math.max(0, d) + 0.25 * spec
                }
                readonly property color base: modelData.c || stage.edge
                color: Qt.rgba(Math.min(1, base.r * lit), Math.min(1, base.g * lit), Math.min(1, base.b * lit), 1)
                transform: Matrix4x4 { matrix: win.view.times(tile.modelData.m) }
            }
        }

        // ---- the front: the real, working player ----
        Item {
            id: frontFace
            anchors.fill: parent
            // the flat front is smaller than the outline by the front curve; eased in as it turns, so it's full
            // size (and exact) straight on
            function fs(size) { return 1 - (2 * win.rFront * 0.9 / size) * (1 - win.frontNz) }
            visible: win.frontNz > 0.0005
            enabled: win.frontNz > 0.15                 // clickable at any angle you can see it at
            z: win.backShown ? -1000 : 1000
            transform: Matrix4x4 {
                matrix: win.facing ? Qt.matrix4x4() : win.faceMatrix(win.tr(0, 0, win.depthPx / 2)
                            .times(Qt.matrix4x4(frontFace.fs(win.frameW), 0, 0, 0,  0, frontFace.fs(win.frameH), 0, 0,  0, 0, 1, 0,  0, 0, 0, 1))
                            .times(win.tr(-frontFace.width / 2, -frontFace.height / 2, 0)))
            }
            // while turned, the front is drawn flat into a (live) texture and that is turned: icon-font glyphs
            // and curve-rendered shapes don't survive a perspective transform. It keeps updating and clicks
            // still reach it.
            Item {
                anchors.fill: parent
                layer.enabled: !win.facing
                layer.smooth: true
                layer.mipmap: true
                Loader {
                    id: bodyLoader
                    anchors.centerIn: parent
                    // turned a quarter anticlockwise for landscape video, like holding the real one sideways
                    rotation: win.turned ? -90 : 0
                    Behavior on rotation { NumberAnimation { duration: 350; easing.type: Easing.InOutCubic } }
                    sourceComponent: win.isDap ? dapBody : win.isZune ? zuneBody : win.isZune30 ? zune30Body : win.isC4 ? c4Body : wheelBody
                }
            }
            Rectangle {     // shade as it turns away
                anchors.centerIn: parent
                width: win.frameW; height: win.frameH; radius: win.cornerPx
                color: "black"; opacity: (1 - win.frontNz) * 0.35; visible: opacity > 0.01
            }
        }

        // turning with the mouse: Ctrl+drag or middle-drag anywhere; a plain drag while the back shows
        component SpinDrag: DragHandler {
            target: null
            property point last
            onActiveChanged: if (active) { poseAnim.stop(); last = Qt.point(0, 0) }
            onTranslationChanged: {
                if (!active) return
                win.turnBy(translation.x - last.x, translation.y - last.y)
                last = Qt.point(translation.x, translation.y)
            }
        }
        SpinDrag { enabled: win.canSpin && (win.ctrlDown || win.backShown); acceptedButtons: Qt.LeftButton }
        SpinDrag { enabled: win.canSpin; acceptedButtons: Qt.MiddleButton }
    }
    readonly property var shell: bodyLoader.item

    Component {
        id: wheelBody
        Shell {
            model: win.model
            finish: win.finish
            onTick: d => win.wheelTick(d)
            onZone: which => {
                if (which === "top") win.screen.back()
                else if (which === "bottom") player.playPause()
                else if (which === "left") player.previous()
                else if (which === "right") player.next()
                else win.screen.select()
            }
            onDragRequested: win.moveOrSpin()
            onContextRequested: bodyMenu.popup()
        }
    }
    Component {
        id: dapBody
        DapShell {
            model: win.model
            finish: win.finish
            onAct: what => win.dapAct(what)
            onKnob: d => { player.changeVolume(d * 0.02); win.screen.showVolume() }
            onDragRequested: win.moveOrSpin()
            onContextRequested: bodyMenu.popup()
        }
    }

    Component {
        id: zuneBody
        ZuneShell {
            model: win.model
            finish: win.finish
            onHomeKey: { if (store.clicker) clicker.click(); win.screen.home() }
            onMediaKey: win.screen.media()
            onPowerKey: player.playPause()
            onDragRequested: win.moveOrSpin()
            onContextRequested: bodyMenu.popup()
        }
    }

    Component {
        id: zune30Body
        Zune30Shell {
            model: win.model
            landscape: win.landscape
            finish: win.finish
            onTick: d => win.wheelTick(d)
            onSide: d => { if (store.clicker) clicker.click(); win.screen.side(d) }
            onSelect: { if (store.clicker) clicker.click(); win.screen.select() }
            onBack: { if (store.clicker) clicker.click(); win.screen.back() }
            onPlayPause: win.screen.playPause()      // the screen knows if it's playing its own media
            onDragRequested: win.moveOrSpin()
            onContextRequested: bodyMenu.popup()
        }
    }

    Component {
        id: c4Body
        C4Shell {
            model: win.model
            finish: win.finish
            volume: player.volume
            onKey: which => { if (store.clicker) clicker.click(); win.screen.key(which) }
            onVolumeSet: v => { player.changeVolume(v - player.volume) }
            onDragRequested: win.moveOrSpin()
            onContextRequested: bodyMenu.popup()
        }
    }

    Loader {
        id: screenLoader
        parent: win.shell ? win.shell.screenSlot : win.contentItem
        anchors.fill: parent
        sourceComponent: win.isWalkman ? walkmanScreen : win.isDap ? touchScreen : win.isZune ? zuneScreen : win.isZune30 ? zune30Screen : win.isC4 ? c4Screen : wheelScreen
    }
    // the display as a real panel under glass (over the screen, clicks pass through)
    ScreenGlass {
        parent: win.shell ? win.shell.screenSlot : win.contentItem
        anchors.fill: parent
        z: 50
        panel: ({ original: "mono", mini: "mono", zunehd: "oled" })[win.model.id] || "lcd"
        radius: (win.model.screen && win.model.screen.r ? win.model.screen.r : 0) * win.model.ppm
        spin: win.spin
        tilt: win.tilt
    }
    Component {
        id: wheelScreen
        Lcd {
            prefs: store
            cfg: win.model.lcd
            models: M.models
            currentModel: win.model
            onModelPicked: id => win.setModel(id)
            onColorPicked: name => win.setColor(name)
        }
    }
    Component {
        id: zune30Screen
        Zune30Screen {
            prefs: store
            finish: win.finish
            models: M.models
            currentModel: win.model
            onModelPicked: id => win.setModel(id)
            onColorPicked: name => win.setColor(name)
        }
    }
    Component {
        id: c4Screen
        C4Screen {
            prefs: store
            finish: win.finish
            models: M.models
            currentModel: win.model
            onModelPicked: id => win.setModel(id)
            onColorPicked: name => win.setColor(name)
        }
    }
    Component {
        id: zuneScreen
        ZuneScreen {
            prefs: store
            models: M.models
            currentModel: win.model
            onModelPicked: id => win.setModel(id)
            onColorPicked: name => win.setColor(name)
        }
    }
    Component {
        id: walkmanScreen
        WalkmanScreen {
            prefs: store
            models: M.models
            currentModel: win.model
            finish: win.finish
            onModelPicked: id => win.setModel(id)
            onColorPicked: name => win.setColor(name)
        }
    }
    Component {
        id: touchScreen
        TouchScreen {
            prefs: store
            models: M.models
            currentModel: win.model
            finish: win.finish
            onModelPicked: id => win.setModel(id)
            onColorPicked: name => win.setColor(name)
        }
    }

    // Resized or fullscreened: say so, offer the way back
    Rectangle {
        anchors.fill: parent
        visible: win.wrongSize
        color: "#1c1d20"
        z: 10
        // swallow clicks/wheel so nothing behind reacts
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onWheel: w => w.accepted = true }

        Column {
            anchors.centerIn: parent
            width: Math.min(parent.width - 40, 300)
            spacing: 14
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: "Wrong size"
                color: "white"
                font.family: "Source Sans 3"
                font.bold: true
                font.pixelSize: 26
            }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: "Squelch only comes in its real size: " + win.model.name + ", "
                      + win.baseW + "\u00a0×\u00a0" + win.baseH + "."
                color: "#b9bcc2"
                font.family: "Source Sans 3"
                font.pixelSize: 15
            }
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: label.implicitWidth + 40
                height: 40
                radius: height / 2
                color: back.pressed ? "#1667d0" : back.containsMouse ? "#3d8ee9" : "#2a7fe2"
                Text {
                    id: label
                    anchors.centerIn: parent
                    text: "Back to default size"
                    color: "white"
                    font.family: "Source Sans 3"
                    font.bold: true
                    font.pixelSize: 15
                }
                MouseArea {
                    id: back
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: win.fitToModel()
                }
            }
        }
    }

    // Right-click the body: model and colour
    Menu {
        id: bodyMenu
        popupType: Popup.Window
        MenuItem { text: win.atRest ? (win.backShown ? "Turn to the Front" : "Turn Around") : "Square Up"; enabled: win.canSpin; onTriggered: win.turnAround() }
        MenuItem { text: "Face Front"; enabled: win.canSpin && !win.facing; onTriggered: win.faceFront() }
        Menu {
            id: modelMenu
            title: "Model"
            popupType: Popup.Window
            Instantiator {
                model: M.models
                delegate: MenuItem {
                    required property var modelData
                    text: modelData.name
                    checkable: true
                    checked: win.model.id === modelData.id
                    onTriggered: win.setModel(modelData.id)
                }
                onObjectAdded: (i, o) => modelMenu.insertItem(i, o)
                onObjectRemoved: (i, o) => modelMenu.removeItem(o)
            }
        }
        Menu {
            id: colorMenu
            title: "Colour"
            popupType: Popup.Window
            Instantiator {
                model: win.model.colors
                delegate: MenuItem {
                    required property var modelData
                    text: modelData.name
                    checkable: true
                    checked: win.finish.name === modelData.name
                    onTriggered: win.setColor(modelData.name)
                }
                onObjectAdded: (i, o) => colorMenu.insertItem(i, o)
                onObjectRemoved: (i, o) => colorMenu.removeItem(o)
            }
        }
    }

    // The mouse wheel and keys work as a stand-in for the click wheel
    WheelHandler {         // Ctrl + wheel: bigger / smaller
        target: null
        acceptedModifiers: Qt.ControlModifier
        onWheel: ev => win.setZoom(win.zoom * (ev.angleDelta.y > 0 ? 1.08 : 1 / 1.08))
    }
    WheelHandler {
        target: null
        acceptedModifiers: Qt.NoModifier
        enabled: !win.wrongSize && !win.isDap
        property real acc: 0
        onWheel: ev => {
            acc += -ev.angleDelta.y
            while (Math.abs(acc) >= 120) {
                win.keyTick(acc > 0 ? 1 : -1)
                acc -= acc > 0 ? 120 : -120
            }
        }
    }

    Item {
        focus: true
        Keys.onPressed: ev => {
            if (win.wrongSize) {
                if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter || ev.key === Qt.Key_Space) {
                    win.fitToModel()
                    ev.accepted = true
                }
                return
            }
            switch (ev.key) {
            case Qt.Key_Down: case Qt.Key_J: win.keyTick(1); break
            case Qt.Key_Up: case Qt.Key_K: win.keyTick(-1); break
            case Qt.Key_Right: case Qt.Key_L:
                if (win.isZune30 || win.isC4) screen.side(1); else screen.select()
                break
            case Qt.Key_Left: case Qt.Key_H:
                if (win.isZune30 || win.isC4) screen.side(-1); else screen.back()
                break
            case Qt.Key_Return: case Qt.Key_Enter:
                screen.select(); break
            case Qt.Key_Escape: case Qt.Key_Backspace:
                screen.back(); break
            case Qt.Key_Space: if (screen.playPause) screen.playPause(); else player.playPause(); break
            case Qt.Key_N: player.next(); break
            case Qt.Key_R: if (!ev.isAutoRepeat) win.rDown(); break
            case Qt.Key_Control: win.ctrlDown = true; return
            case Qt.Key_P: player.previous(); break
            case Qt.Key_Equal: case Qt.Key_Plus:
                if (ev.modifiers & Qt.ControlModifier) win.setZoom(win.zoom * 1.12); else return
                break
            case Qt.Key_Minus:
                if (ev.modifiers & Qt.ControlModifier) win.setZoom(win.zoom / 1.12); else return
                break
            case Qt.Key_0:
                if (ev.modifiers & Qt.ControlModifier) win.setZoom(1); else return
                break
            case Qt.Key_M: {                       // keyboard: next model
                const ms = M.models
                const i = ms.findIndex(m => m.id === win.model.id)
                win.setModel(ms[(i + 1) % ms.length].id)
                break
            }
            default: return
            }
            ev.accepted = true
        }
        Keys.onReleased: ev => {
            if (ev.key === Qt.Key_Control) win.ctrlDown = false
            else if (ev.key === Qt.Key_R && !ev.isAutoRepeat) { win.rUp(); ev.accepted = true }
        }
    }
}
