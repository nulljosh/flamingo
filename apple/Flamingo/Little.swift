import SwiftUI
#if canImport(WidgetKit)
import WidgetKit
#endif

// The Home Screen widget: all of Leonida, a dot for each place you haven't been to, and the closest one to go to next.
// It reads the map file itself instead of the app's whole model, because a widget gets very little memory.
struct Little: Decodable {
    struct Geo: Decodable { let land: [[Double]]; let islands, lakes: [Shape]; let keys: [[Double]] }
    struct Shape: Decodable { let pts: [[Double]] }
    struct Area: Decodable { let id: String; let poly: [[Double]] }
    struct Kind: Decodable { let id, color: String }
    struct Spot: Decodable { let id, cat: String; let x, y: Double? }
    let map: Geo, regions: [Area], categories: [Kind], places: [Spot]

    static let shared: Little? = Bundle.main.url(forResource: "leonida", withExtension: "json").flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode(Little.self, from: $0) }

    // only the highways: whole numbers in tenths of a map unit, the first point and then each step
    private struct Streets: Decodable { let highways: [[Int]] }
    static let highways: Path = {
        var p = Path()
        guard let u = Bundle.main.url(forResource: "streets", withExtension: "json"), let d = try? Data(contentsOf: u), let f = try? JSONDecoder().decode(Streets.self, from: d) else { return p }
        for l in f.highways {
            var x = 0, y = 0, pts: [CGPoint] = []
            for i in stride(from: 0, to: l.count - 1, by: 2) { x += l[i]; y += l[i + 1]; pts.append(CGPoint(x: Double(x) / 10, y: Double(y) / 10)) }
            p.addLines(pts)
        }
        return p
    }()

    // What the app tells the widget, already in the player's language.
    struct Progress: Codable, Equatable {
        var percent = "0", line = "", next: Next? = nil, visited: [String] = []
        struct Next: Codable, Equatable { let id, name, sub, cat: String; let x, y: Double }
    }
    // It's left in a keychain group both can open. An app group would do the same, but can only be made by hand on Apple's
    // website, and adding one cancels the profiles the apps are signed with.
    private static let box: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "widget", kSecAttrAccount as String: "progress",
                                             kSecAttrAccessGroup as String: "QMM486NPYC.com.nulljosh.flamingo.shared"]
    static func saved() -> Progress? {
        var out: AnyObject?
        guard SecItemCopyMatching(box.merging([kSecReturnData as String: true]) { $1 } as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return nil }
        return try? JSONDecoder().decode(Progress.self, from: d)
    }
    static func save(_ p: Progress) -> Bool {
        guard let d = try? JSONEncoder().encode(p) else { return false }
        // readable while the phone is locked, so the widget can draw any time after the first unlock
        let new: [String: Any] = [kSecValueData as String: d, kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]
        let s = SecItemUpdate(box as CFDictionary, new as CFDictionary)
        return (s == errSecItemNotFound ? SecItemAdd(box.merging(new) { $1 } as CFDictionary, nil) : s) == errSecSuccess
    }
}

struct LittleMap: View {
    let progress: Little.Progress
    var close = false   // zoomed in on the next place, instead of all of Leonida
    var plain = false   // a tinted or clear Home Screen keeps only how solid each colour is, so there's no sea to draw
    @Environment(\.colorScheme) private var scheme
    private static let land = CGRect(x: 96, y: 24, width: 807, height: 1152)

    var body: some View {
        Canvas { ctx, size in
            guard let d = Little.shared else { return }
            let near = close ? progress.next.map { CGPoint(x: $0.x, y: $0.y) } ?? CGPoint(x: 600, y: 640) : nil
            let s = near == nil ? min(size.width / Self.land.width, size.height / Self.land.height) : size.width / 900, lw = 1 / s
            func c(_ light: String, _ dark: String) -> Color { Color(hex: scheme == .dark ? dark : light) }
            if let near { ctx.translateBy(x: size.width * 0.7 - near.x * s, y: size.height * 0.5 - near.y * s) }
            else { ctx.translateBy(x: size.width - Self.land.maxX * s, y: (size.height - Self.land.height * s) / 2 - Self.land.minY * s) }
            ctx.scaleBy(x: s, y: s)
            var all = smoothPath(d.map.land)
            for i in d.map.islands { all.addPath(smoothPath(i.pts)) }
            for k in d.map.keys {
                all.addPath(Path(ellipseIn: CGRect(x: -k[2], y: -k[3], width: k[2] * 2, height: k[3] * 2))
                    .applying(CGAffineTransform(rotationAngle: k[4] * .pi / 180).concatenating(CGAffineTransform(translationX: k[0], y: k[1]))))
            }
            if plain { ctx.fill(all, with: .color(.white.opacity(0.22))) } else {
                ctx.stroke(all, with: .color(c("#dff3f6", "#0f3542")), lineWidth: 5 * lw)
                ctx.fill(all, with: .color(c("#f7f8f9", "#23272c")))
                ctx.drawLayer { l in
                    l.clip(to: all)
                    let fills = ["mount-kalaga": c("#d4ebcb", "#1f3a25"), "grassrivers": c("#d2ece6", "#1b3a36"), "ambrosia": c("#e4f0d2", "#2b3524"), "vice-city": c("#e8ebef", "#2d3137")]
                    for r in d.regions { if let f = fills[r.id] { l.fill(polygon(r.poly), with: .color(f)) } }
                }
                for k in d.map.lakes { ctx.fill(smoothPath(k.pts), with: .color(c("#c2e7ee", "#07202a"))) }
            }
            if s > 0.2 { ctx.stroke(Little.highways, with: .color(plain ? .white.opacity(0.25) : c("#b4bec9", "#545d66")), style: StrokeStyle(lineWidth: (close ? 1.4 : 0.9) * lw, lineCap: .round, lineJoin: .round)) }
            let been = Set(progress.visited), tint = Dictionary(uniqueKeysWithValues: d.categories.map { ($0.id, Color(hex: $0.color)) })
            func dot(_ x: Double, _ y: Double, _ r: CGFloat) -> Path { Path(ellipseIn: CGRect(x: x - r * lw, y: y - r * lw, width: r * 2 * lw, height: r * 2 * lw)) }
            let r: CGFloat = close ? 4 : max(1.7, min(3.2, 13 * s))
            for p in d.places where p.cat != "people" && !been.contains(p.id) {
                guard let x = p.x, let y = p.y else { continue }
                if !plain { ctx.fill(dot(x, y, r + 0.7), with: .color(c("#ffffff", "#07202a"))) }
                ctx.fill(dot(x, y, r), with: .color(plain ? .white.opacity(0.7) : tint[p.cat] ?? .gray))
            }
            if let n = progress.next {   // the next one, as a pin you can find at a glance
                ctx.fill(dot(n.x, n.y, r + 8), with: .color((plain ? Color.white : .pink).opacity(0.25)))
                ctx.fill(dot(n.x, n.y, r + 4), with: .color(.white))
                ctx.fill(dot(n.x, n.y, r + 2), with: .color(plain ? .black : .pinkFill))
            }
        }
        .accessibilityHidden(true)
    }
}

struct LittleView: View {
    enum Form { case small, medium, large }
    let progress: Little.Progress, form: Form
    var plain = false

    private var count: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("\(progress.percent)%").font(.system(size: form == .small ? 22 : form == .medium ? 32 : 38, weight: .bold, design: .rounded)).monospacedDigit().minimumScaleFactor(0.6).lineLimit(1)
            if form != .small, !progress.line.isEmpty { Text(progress.line).font(.system(size: 13, weight: .medium)).opacity(0.75).lineLimit(2) }
        }
    }
    @ViewBuilder private var next: some View {
        if let n = progress.next {
            let tint = Little.shared?.categories.first { $0.id == n.cat }.map { Color(hex: $0.color) } ?? .pink
            VStack(alignment: .leading, spacing: 6) {
                if plain { Glyph(n.cat, 22) } else { Badge(symbol: n.cat, color: tint, size: 28) }
                Text(n.name).font(.system(size: 15, weight: .semibold)).lineLimit(2)
                Text(n.sub).font(.system(size: 12)).opacity(0.75).lineLimit(1)
            }
        }
    }
    var body: some View {
        ZStack(alignment: .topLeading) {
            LittleMap(progress: progress, close: form == .medium, plain: plain).padding(form == .large ? 14 : form == .small ? 8 : 0)
                // the words on the left stay clear of the land under them
                .mask { if form == .medium { LinearGradient(stops: [.init(color: .clear, location: 0.3), .init(color: .black, location: 0.52)], startPoint: .leading, endPoint: .trailing) } else { Color.black } }
            VStack(alignment: .leading, spacing: 0) {
                count
                Spacer(minLength: 4)
                if form != .small { next.frame(maxWidth: form == .large ? 130 : 170, alignment: .leading) }
            }
            .padding(form == .small ? 12 : 16)
        }
        .foregroundStyle(plain ? Color.white : Color.mode("#16323a", "#eaf6f8"))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(["\(progress.percent)%", progress.line, progress.next.map { "\($0.name), \($0.sub)" } ?? ""].filter { !$0.isEmpty }.joined(separator: ". "))
    }
    static let sea = Color.mode("#c2e7ee", "#07202a")
}
