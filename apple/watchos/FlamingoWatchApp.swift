import SwiftUI

@main
struct FlamingoWatchApp: App {
    var body: some Scene {
        WindowGroup { Root() }
    }
}

private let pink = Color(red: 1, green: 0.22, blue: 0.56)

/// The parts of the app's map file the watch draws and lists.
struct Island: Decodable {
    struct Geo: Decodable { let land: [[Double]]; let islands, lakes: [Outline] }
    struct Outline: Decodable { let pts: [[Double]] }
    struct Region: Decodable, Identifiable { let id, short, color: String }
    struct Category: Decodable, Identifiable { let id, one, color: String }
    struct Spot: Decodable, Identifiable { let id, name, cat: String; let region, note: String?; let x, y: Double? }
    let disclaimer: String
    let map: Geo
    let regions: [Region]
    let categories: [Category]
    var places: [Spot]

    static let shared: Island = {
        let url = Bundle.main.url(forResource: "leonida", withExtension: "json")!
        var island = try! JSONDecoder().decode(Island.self, from: Data(contentsOf: url))
        island.places.removeAll { $0.cat == "people" }
        return island
    }()

    func category(_ id: String) -> Category? { categories.first { $0.id == id } }
    func color(_ place: Spot) -> Color { Color(hex: category(place.cat)?.color ?? "") }
}

private extension Color {
    init(hex: String) {
        let v = UInt32(hex.dropFirst(), radix: 16) ?? 0x8E8E93
        self.init(red: Double((v >> 16) & 255) / 255, green: Double((v >> 8) & 255) / 255, blue: Double(v & 255) / 255)
    }
}

/// All of Leonida with a dot for each place. Places you've been go grey; one place can be picked out.
private struct IslandMap: View {
    let places: [Island.Spot]
    let visited: Set<String>
    var focus: Island.Spot?

    var body: some View {
        Canvas { g, size in
            let s = min(size.width / 807, size.height / 1152)
            let off = CGPoint(x: (size.width - 807 * s) / 2 - 96 * s, y: (size.height - 1152 * s) / 2 - 24 * s)
            func at(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * s + off.x, y: y * s + off.y) }
            func shape(_ pts: [[Double]]) -> Path {
                var p = Path()
                p.addLines(pts.map { at($0[0], $0[1]) })
                p.closeSubpath()
                return p
            }
            func dot(_ c: CGPoint, _ r: Double) -> Path { Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)) }
            let island = Island.shared, land = Color(red: 0.2, green: 0.27, blue: 0.3)
            g.fill(shape(island.map.land), with: .color(land))
            for i in island.map.islands { g.fill(shape(i.pts), with: .color(land)) }
            for l in island.map.lakes { g.fill(shape(l.pts), with: .color(.black)) }
            for p in places {
                guard let x = p.x, let y = p.y else { continue }
                let color = visited.contains(p.id) ? Color.white.opacity(0.4) : island.color(p)
                g.fill(dot(at(x, y), max(1.6, size.width / 90)), with: .color(color.opacity(focus == nil ? 1 : 0.35)))
            }
            if let x = focus?.x, let y = focus?.y {
                g.fill(dot(at(x, y), 6), with: .color(.white))
                g.fill(dot(at(x, y), 4), with: .color(pink))
            }
        }
        .accessibilityLabel(focus.map { "Map of Leonida with \($0.name) marked" } ?? "Map of Leonida")
    }
}

private struct Root: View {
    /// The phone sends its progress: a line, the places you've been and the next one to go to.
    @StateObject private var phone = Glance()
    private let island = Island.shared

    var body: some View {
        let visited = Set((phone.rows.first?["visited"] ?? "").split(separator: ",").map(String.init))
        NavigationStack {
            List {
                NavigationLink {
                    IslandMap(places: island.places, visited: visited).navigationTitle("Leonida")
                } label: {
                    IslandMap(places: island.places, visited: visited).frame(height: 150).frame(maxWidth: .infinity)
                }
                .listRowBackground(Color.black)
                if !phone.summary.isEmpty {
                    Text(phone.summary).font(.headline).foregroundStyle(pink).listRowBackground(Color.clear)
                }
                if let id = phone.rows.first?["next"], let next = island.places.first(where: { $0.id == id }) {
                    NavigationLink { PlaceView(place: next, visited: visited) } label: { two(next.name, "Next stop") }
                }
                ForEach(island.regions) { region in
                    let here = island.places.filter { $0.region == region.id }
                    let seen = here.filter { visited.contains($0.id) }.count
                    NavigationLink {
                        RegionView(title: region.short, places: here, visited: visited)
                    } label: {
                        HStack(spacing: 8) {
                            Circle().fill(Color(hex: region.color)).frame(width: 10, height: 10)
                            two(region.short, seen == 0 ? "\(here.count) places" : "\(seen) of \(here.count) seen")
                        }
                    }
                }
                Text(island.disclaimer).font(.footnote).foregroundStyle(.secondary).listRowBackground(Color.clear)
            }
            .navigationTitle("Flamingo")
        }
    }
}

private func two(_ title: String, _ detail: String) -> some View {
    VStack(alignment: .leading, spacing: 2) {
        Text(title).font(.headline).lineLimit(2)
        Text(detail).font(.caption2).foregroundStyle(.secondary)
    }
}

private struct RegionView: View {
    let title: String
    let places: [Island.Spot]
    let visited: Set<String>

    var body: some View {
        List(places) { place in
            NavigationLink {
                PlaceView(place: place, visited: visited)
            } label: {
                HStack(spacing: 8) {
                    Circle().fill(Island.shared.color(place)).frame(width: 10, height: 10)
                    two(place.name, Island.shared.category(place.cat)?.one ?? "")
                    if visited.contains(place.id) {
                        Spacer()
                        Image(systemName: "checkmark").foregroundStyle(pink).accessibilityLabel("Visited")
                    }
                }
            }
        }
        .navigationTitle(title)
    }
}

private struct PlaceView: View {
    let place: Island.Spot
    let visited: Set<String>

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text(place.name).font(.headline)
                Text(Island.shared.category(place.cat)?.one ?? "").font(.caption2).foregroundStyle(Island.shared.color(place))
                if let note = place.note { Text(note) }
                IslandMap(places: Island.shared.places, visited: visited, focus: place).frame(height: 160).frame(maxWidth: .infinity)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
