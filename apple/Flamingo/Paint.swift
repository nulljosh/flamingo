import SwiftUI

// Colours, icons and curves, shared by the apps and the widget.
extension Color {
    init(hex: String) {
        var v: UInt64 = 0
        Scanner(string: hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))).scanHexInt64(&v)
        self.init(.sRGB, red: Double((v >> 16) & 0xff) / 255, green: Double((v >> 8) & 0xff) / 255, blue: Double(v & 0xff) / 255)
    }
    static let pink = Color(hex: "#ff3d8b")
    static let pinkFill = Color(hex: "#d91f6c")   // under white words
    static let ink = Color(hex: "#16181d")   // black and white pins
    // white or near-black, whichever reads better on this colour
    var inkOn: Color {
        #if os(macOS)
        guard let c = NSColor(self).usingColorSpace(.sRGB) else { return .white }
        let (r, g, b) = (c.redComponent, c.greenComponent, c.blueComponent)
        #else
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(self).getRed(&r, green: &g, blue: &b, alpha: &a)
        #endif
        func lin(_ v: CGFloat) -> CGFloat { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b) > 0.199 ? .ink : .white
    }
    // one colour for light mode, one for dark
    static func mode(_ light: String, _ dark: String) -> Color {
        #if os(macOS)
        Color(nsColor: NSColor(name: nil) { NSColor(Color(hex: $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light)) })
        #else
        Color(uiColor: UIColor { UIColor(Color(hex: $0.userInterfaceStyle == .dark ? dark : light)) })
        #endif
    }
}

// One of Flamingo's own drawings (scripts/icons.mjs), in the colour of the words around it.
struct Glyph: View {
    let id: String, size: CGFloat
    init(_ id: String, _ size: CGFloat) { self.id = id; self.size = size }
    var body: some View { Image("i-\(id)").renderingMode(.template).resizable().scaledToFit().frame(width: size, height: size).accessibilityHidden(true) }
}

// A round icon in a category colour, as on the pins.
struct Badge: View {
    let symbol: String
    let color: Color
    var size: CGFloat = 32
    var ink: Color? = nil
    var body: some View {
        Glyph(symbol, size * 0.64)
            .foregroundStyle(ink ?? color.inkOn)
            .frame(width: size, height: size)
            .background(color, in: Circle())
    }
}

// Catmull-Rom smoothing, the same curve the web app draws.
func smoothPath(_ pts: [[Double]], closed: Bool = true, t: Double = 0.5) -> Path {
    var p = Path()
    let n = pts.count
    guard n > 1 else { return p }
    func P(_ i: Int) -> CGPoint {
        let k = closed ? ((i % n) + n) % n : max(0, min(n - 1, i))
        return CGPoint(x: pts[k][0], y: pts[k][1])
    }
    p.move(to: P(0))
    for i in 0..<(closed ? n : n - 1) {
        let p0 = P(i - 1), p1 = P(i), p2 = P(i + 1), p3 = P(i + 2)
        let c1 = CGPoint(x: p1.x + (p2.x - p0.x) * t / 3, y: p1.y + (p2.y - p0.y) * t / 3)
        let c2 = CGPoint(x: p2.x - (p3.x - p1.x) * t / 3, y: p2.y - (p3.y - p1.y) * t / 3)
        p.addCurve(to: p2, control1: c1, control2: c2)
    }
    if closed { p.closeSubpath() }
    return p
}

func polygon(_ pts: [[Double]]) -> Path {
    var p = Path()
    guard let f = pts.first else { return p }
    p.move(to: CGPoint(x: f[0], y: f[1]))
    for q in pts.dropFirst() { p.addLine(to: CGPoint(x: q[0], y: q[1])) }
    p.closeSubpath()
    return p
}
