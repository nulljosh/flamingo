import SwiftUI

// The same data file the web app reads (web/data/leonida.json, built by scripts/build-data.mjs).
struct Leonida: Decodable {
    let version: Int
    let updated: String
    let size: [Double]
    let disclaimer: String
    let metresPerUnit: Double?   // game metres per map unit
    let map: Geo
    let regions: [Region]
    let categories: [Category]
    let places: [Place]
    let missions: [Mission]
    let collectibles: [Collectible]
    let tips: [String: [String]]?   // by category id; added in 4.1, so optional for older data files

    struct Geo: Decodable {
        let land: [[Double]]
        let islands: [Island]
        let keys: [[Double]]
        let lakes: [Lake]
        let roads: [Road]
        let towns: [[Double]]   // built-up areas: cx, cy, rx, ry, street spacing
    }
    struct Island: Decodable { let id: String; let pts: [[Double]] }
    struct Lake: Decodable { let id: String; let pts: [[Double]] }
    struct Road: Decodable { let id: String; let name: String; let pts: [[Double]] }

    static let shared: Leonida = {
        guard let url = Bundle.main.url(forResource: "leonida", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let d = try? JSONDecoder().decode(Leonida.self, from: data) else { fatalError("leonida.json missing from the bundle") }
        return d
    }()

    lazy var placeByID: [String: Place] = Dictionary(uniqueKeysWithValues: places.map { ($0.id, $0) })
}

// Streets and highways (web/data/streets.json). Each line is whole numbers in tenths of a map unit: the first point, then the
// step to each next point. They're grouped by square of the map, so only the squares on screen are drawn.
struct Streets {
    struct Square { let box: CGRect; let path: Path }
    let streets, highways: [Square]

    private struct File: Decodable { let highways, streets: [[Int]] }
    static let shared: Streets = {
        guard let url = Bundle.main.url(forResource: "streets", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let f = try? JSONDecoder().decode(File.self, from: data) else { return Streets(streets: [], highways: []) }
        return Streets(streets: squares(f.streets), highways: squares(f.highways))
    }()

    static func points(_ line: [Int]) -> [CGPoint] {
        var x = 0, y = 0, out: [CGPoint] = []
        for i in stride(from: 0, to: line.count - 1, by: 2) {
            x += line[i]; y += line[i + 1]
            out.append(CGPoint(x: Double(x) / 10, y: Double(y) / 10))
        }
        return out
    }
    static func squares(_ lines: [[Int]]) -> [Square] {
        var paths: [[Int]: Path] = [:]
        for l in lines where l.count >= 4 { paths[[l[0] / 1500, l[1] / 1500], default: Path()].addLines(points(l)) }
        return paths.values.map { Square(box: $0.boundingRect, path: $0) }
    }
}

struct Region: Decodable, Identifiable, Hashable {
    let id, name, short, color, blurb, inspiration: String
    let label: [Double]
    let poly: [[Double]]
    var tint: Color { Color(hex: color) }
}

struct Category: Decodable, Identifiable, Hashable {
    struct Tick: Decodable, Hashable { let todo, done: String }
    let id, name, one, color, symbol: String
    let tick: Tick?   // its own words for "Mark visited" and "Visited" (robberies: "Mark hit", "Hit")
    var todo: String { tick?.todo ?? "Mark visited" }
    var done: String { tick?.done ?? "Visited" }
    var tint: Color { Color(hex: color) }
    var shortName: String { String(name.split(separator: "&")[0].split(separator: ",")[0]).trimmingCharacters(in: .whitespaces) }
}

struct Place: Decodable, Identifiable, Hashable {
    let id, name, cat, tag, note: String
    let region: String?
    let x, y: Double?
    let at: String?
    let kind, code: String?   // robberies: pawn or jeweler, and the safe's code when known
    var kindName: String? { kind == "pawn" ? "Pawn shop" : kind == "jeweler" ? "Jeweller" : nil }
    var pinned: Bool { x != nil }
    var set: String? { cat.hasPrefix("set:") ? String(cat.dropFirst(4)) : nil }   // one of a set of collectibles
    // the order lists use: by kind of place, then by name
    static func before(_ a: Place, _ b: Place) -> Bool {
        let i = MapLayer.priority.firstIndex(of: a.cat) ?? 99, j = MapLayer.priority.firstIndex(of: b.cat) ?? 99
        return i != j ? i < j : a.name < b.name
    }
    var point: CGPoint { CGPoint(x: x ?? 0, y: y ?? 0) }
}

struct Mission: Decodable, Identifiable, Hashable {
    let id, chapterTitle: String
    let chapter, n: Int
    let name: String?
    let who: [String]
    let heist: Bool
    let at: String?
}

struct Collectible: Decodable, Identifiable, Hashable {
    let id, name, note: String
    let total: Int
    let need: Int?   // how many a 100% save needs
    let pre, one: String?   // only for a set with a pin for each: what its ids start with, and the word for one of them
    var cat: String { "set:\(id)" }
}

// Collectibles with known spots (web/data/items.json): per set, one row for each: id, x, y, region, name. Each is a pin like
// any place, in a category of its own, and its tick is kept with the visited places, as on the web.
enum Finds {
    private struct File: Decodable { let sets: [Group] }
    private struct Group: Decodable { let id: String; let items: [Row] }
    private struct Row: Decodable {
        let id, region, name: String, x, y: Double
        init(from d: Decoder) throws {
            var c = try d.unkeyedContainer()
            id = try c.decode(String.self); x = try c.decode(Double.self); y = try c.decode(Double.self)
            region = try c.decode(String.self); name = try c.decode(String.self)
        }
    }
    static let sets: [String: [Place]] = {
        guard let url = Bundle.main.url(forResource: "items", withExtension: "json"),
              let data = try? Data(contentsOf: url), let f = try? JSONDecoder().decode(File.self, from: data) else { return [:] }
        let notes = Dictionary(uniqueKeysWithValues: Leonida.shared.collectibles.map { ($0.id, $0.note) })
        return Dictionary(uniqueKeysWithValues: f.sets.map { s in
            (s.id, s.items.map { Place(id: $0.id, name: $0.name, cat: "set:\(s.id)", tag: "guide", note: notes[s.id] ?? "", region: $0.region, x: $0.x, y: $0.y, at: nil, kind: nil, code: nil) })
        })
    }()
}

enum D {
    static let data = Leonida.shared
    static let cats: [String: Category] = Dictionary(uniqueKeysWithValues: data.categories.map { ($0.id, $0) } + data.collectibles.filter { $0.pre != nil }.map {
        ($0.cat, Category(id: $0.cat, name: $0.name, one: $0.one ?? $0.name, color: "#ff9500", symbol: "sparkles", tick: .init(todo: "Mark found", done: "Found"))) })
    static let regions: [String: Region] = Dictionary(uniqueKeysWithValues: data.regions.map { ($0.id, $0) })
    static let places: [String: Place] = Dictionary(uniqueKeysWithValues: (data.places + Finds.sets.values.flatMap { $0 }).map { ($0.id, $0) })
    static let missions: [String: Mission] = Dictionary(uniqueKeysWithValues: data.missions.map { ($0.id, $0) })
    static let collectibles: [String: Collectible] = Dictionary(uniqueKeysWithValues: data.collectibles.map { ($0.id, $0) })
    static let pinned = data.places.filter { $0.pinned }
    // the pins a filter can show: a set's own, or the places
    static func pins(for filter: String?) -> [Place] { filter.flatMap { $0.hasPrefix("set:") ? Finds.sets[String($0.dropFirst(4))] : nil } ?? pinned }
    // a category with its own tick (robberies) is a full list to work through, so it also counts places without a pin
    static func counted(_ c: Category) -> [Place] { (c.tick == nil ? pinned : data.places).filter { $0.cat == c.id } }
    static func where_(_ p: Place) -> String { "\(p.kindName ?? cats[p.cat]?.one ?? "") · \(p.region.flatMap { regions[$0]?.name } ?? "Location not known yet")" }
}

extension Color {
    init(hex: String) {
        var v: UInt64 = 0
        Scanner(string: hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))).scanHexInt64(&v)
        self.init(.sRGB, red: Double((v >> 16) & 0xff) / 255, green: Double((v >> 8) & 0xff) / 255, blue: Double(v & 0xff) / 255)
    }
    static let pink = Color(hex: "#ff3d8b")
}
