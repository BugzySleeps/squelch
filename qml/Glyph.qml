import QtQuick
import QtQuick.Shapes

// Small transport icons drawn as shapes: play, pause, playpause, prev, next, speaker, speakerLoud
Item {
    id: g
    property string kind: "play"
    property color color: "black"
    property real size: 16
    width: kind === "playpause" ? size * 1.4 : size
    height: size * 0.62

    readonly property real h: height
    readonly property real s: size

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: g.color
            strokeColor: "transparent"
            PathSvg {
                path: {
                    const h = g.h, s = g.s
                    const tri = (x, w, dir) => dir > 0
                        ? `M ${x} 0 L ${x + w} ${h / 2} L ${x} ${h} Z `
                        : `M ${x + w} 0 L ${x} ${h / 2} L ${x + w} ${h} Z `
                    const bar = (x, w) => `M ${x} 0 L ${x + w} 0 L ${x + w} ${h} L ${x} ${h} Z `
                    switch (g.kind) {
                    case "play": return tri(0, h * 0.9, 1)
                    case "pause": return bar(h * 0.1, h * 0.28) + bar(h * 0.55, h * 0.28)
                    case "playpause": return tri(0, h * 0.85, 1) + bar(h * 1.05, h * 0.22) + bar(h * 1.4, h * 0.22)
                    case "next": return tri(0, s * 0.4, 1) + tri(s * 0.4, s * 0.4, 1) + bar(s * 0.82, s * 0.1)
                    case "prev": return bar(0, s * 0.1) + tri(s * 0.12, s * 0.4, -1) + tri(s * 0.52, s * 0.4, -1)
                    case "speaker":
                    case "speakerLoud": {
                        let p = `M 0 ${h * 0.3} L ${h * 0.3} ${h * 0.3} L ${h * 0.7} 0 L ${h * 0.7} ${h} L ${h * 0.3} ${h * 0.7} L 0 ${h * 0.7} Z `
                        const waves = g.kind === "speakerLoud" ? 3 : 1
                        for (let i = 0; i < waves; i++) {
                            const x = h * (0.85 + i * 0.3), w = h * 0.12
                            p += `M ${x} ${h * (0.35 - i * 0.12)} L ${x + w} ${h * (0.35 - i * 0.12)} L ${x + w} ${h * (0.65 + i * 0.12)} L ${x} ${h * (0.65 + i * 0.12)} Z `
                        }
                        return p
                    }
                    default: return ""
                    }
                }
            }
        }
    }
}
