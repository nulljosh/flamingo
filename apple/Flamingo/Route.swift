import SwiftUI

// A port of web/app/route.js: the shortest open path through a set of pins. Nearest neighbour from every start, then 2-opt.
enum Trip {
    static func length(_ pts: [CGPoint]) -> Double {
        zip(pts, pts.dropFirst()).reduce(0) { $0 + hypot($1.0.x - $1.1.x, $1.0.y - $1.1.y) }
    }
    static func order(_ pts: [CGPoint]) -> [Int] {
        let n = pts.count
        if n < 3 { return Array(0..<n) }
        func d(_ a: Int, _ b: Int) -> Double { hypot(pts[a].x - pts[b].x, pts[a].y - pts[b].y) }
        var best: [Int] = [], bestLen = Double.infinity
        for s in 0..<n {
            var left = Array(0..<n).filter { $0 != s }, out = [s]
            while !left.isEmpty {
                let last = out.last!
                let k = left.indices.min { d(last, left[$0]) < d(last, left[$1]) }!
                out.append(left.remove(at: k))
            }
            let len = zip(out, out.dropFirst()).reduce(0) { $0 + d($1.0, $1.1) }
            if len < bestLen { best = out; bestLen = len }
        }
        var o = best, better = true
        while better {
            better = false
            for i in 0..<(n - 1) {
                for j in (i + 1)..<n {
                    let before = (i > 0 ? d(o[i - 1], o[i]) : 0) + (j < n - 1 ? d(o[j], o[j + 1]) : 0)
                    let after = (i > 0 ? d(o[i - 1], o[j]) : 0) + (j < n - 1 ? d(o[i], o[j + 1]) : 0)
                    if after < before - 1e-9 { o.replaceSubrange(i...j, with: o[i...j].reversed()); better = true }
                }
            }
        }
        return o
    }
    // the n places closest to a point, nearest first, with the distance in map units
    static func closest(_ ps: [Place], to at: CGPoint, _ n: Int) -> [(p: Place, d: Double)] {
        var all: [(p: Place, d: Double)] = []
        for p in ps {
            let dx = Double(p.point.x - at.x), dy = Double(p.point.y - at.y)
            all.append((p: p, d: (dx * dx + dy * dy).squareRoot()))
        }
        all.sort { a, b in a.d != b.d ? a.d < b.d : a.p.id < b.p.id }
        return Array(all.prefix(n))
    }
    static func distance(_ units: Double) -> String {
        let m = units * (D.data.metresPerUnit ?? 15)
        return m < 950 ? "\(max(10, Int((m / 10).rounded()) * 10)) m" : String(format: "%.1f km", m / 1000)
    }
    // the run through what is left in a region: unvisited pins you can see, in route order
    static func stops(_ region: String, _ s: Store.State) -> [Place] {
        let ps = D.pinned.filter { $0.region == region && $0.cat != "people" && $0.cat != "vehicle" && s.visited[$0.id] == nil && !s.hidden.contains($0.cat) }
        return order(ps.map(\.point)).map { ps[$0] }
    }
}

// what's near a spot that you haven't done yet, and how far it is as the crow flies
struct NearbySection: View {
    let at: CGPoint
    let count: Int
    var skip = ""
    var set: String? = nil   // only the rest of this set of collectibles
    @EnvironmentObject var store: Store
    var body: some View {
        let left = set.flatMap { Finds.sets[$0] }?.filter { $0.id != skip && store.s.visited[$0.id] == nil } ?? D.pinned.filter { $0.id != skip && !["people", "vehicle", "district"].contains($0.cat) && store.s.visited[$0.id] == nil && !store.s.hidden.contains($0.cat) }
        let near = Trip.closest(left, to: at, count)
        if !near.isEmpty {
            Section(set == nil ? tr("Left to do nearby") : tr("Next nearest")) {
                ForEach(near, id: \.p.id) { n in PlaceRow(p: n.p, sub: "\(Trip.distance(n.d)) · \(n.p.kindName ?? D.cats[n.p.cat]!.one)") }
            }
        }
    }
}

// the closest of each thing you need on the way, from any spot on the map
struct HandySection: View {
    static let ids = ["gas", "spray", "guns", "atm", "mod"]
    let at: CGPoint
    var skip = ""
    var set: String? = nil
    var body: some View {
        let near: [(l: Layer, p: Place, d: Double)] = Self.ids.filter { $0 != set }.compactMap { id in
            guard let l = D.layers[id], let n = Trip.closest((Finds.sets[id] ?? []).filter { $0.id != skip }, to: at, 1).first else { return nil }
            return (l, n.p, n.d)
        }.sorted { $0.d < $1.d }
        if !near.isEmpty {
            Section(tr("Handy nearby")) { ForEach(near, id: \.l.id) { NearRow(l: $0.l, p: $0.p, d: $0.d) } }
        }
    }
}

// and the closest thing you haven't done yet of each kind, four at most
struct TodoSection: View {
    let at: CGPoint
    var skip = ""
    var set: String? = nil
    @EnvironmentObject var store: Store
    var body: some View {
        let near = D.kinds(todo: true, spoilers: false).filter { $0.tick != nil && $0.id != set }.compactMap { l -> (l: Layer, p: Place, d: Double)? in
            guard let n = Trip.closest((Finds.sets[l.id] ?? []).filter { $0.id != skip && store.s.visited[$0.id] == nil }, to: at, 1).first else { return nil }
            return (l, n.p, n.d)
        }.sorted { $0.d < $1.d }.prefix(4)
        if !near.isEmpty { Section(tr("To do nearby")) { ForEach(near, id: \.l.id) { NearRow(l: $0.l, p: $0.p, d: $0.d) } } }
    }
}

struct NearRow: View {
    let l: Layer, p: Place, d: Double
    var body: some View {
        RowLink(value: Route.place(p.id)) {
            HStack(spacing: 12) {
                Badge(symbol: l.symbol, color: l.tint)
                VStack(alignment: .leading, spacing: 1) {
                    Text(p.name).lineLimit(1)
                    Text("\(Trip.distance(d)) · \(l.one)").font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                }
            }
        }
    }
}

struct TripScreen: View {
    let region: Region
    @EnvironmentObject var store: Store
    @EnvironmentObject var model: MapModel
    @Environment(\.openCard) private var openCard
    var body: some View {
        let stops = Trip.stops(region.id, store.s)
        CardList {
            Section {
                VStack(alignment: .leading, spacing: 14) {
                    Header(symbol: "point.topleft.down.curvedto.point.bottomright.up.fill", color: region.tint, title: tr("Route through {x}", ["x": region.short]),
                           sub: Run.sum(stops))
                    Text(tr("The shortest order through every place you haven't visited, as the crow flies. Tick places off as you go and plan again."))
                    HStack(spacing: 8) {
                        Button { store.s.run = Array(stops.prefix(Run.maxStops).map(\.id)); openCard(.run) } label: { PillLabel(text: tr("Make it your run"), symbol: "plus") }
                        ShareLink(item: Run.link(stops.map(\.id))) { PillLabel(text: tr("Share"), symbol: "square.and.arrow.up") }
                    }
                    .buttonStyle(.plain)
                }
                .listRowBackground(Color.clear).listRowInsets(EdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 4))
            }
            Section { ForEach(Array(stops.enumerated()), id: \.element.id) { i, p in PlaceRow(p: p, letter: String(i + 1)) } }
        }
        .cardChrome()
        .onAppear { model.selected = nil; model.trip = stops.map(\.id); if model.route == .search { model.peek = true }; model.zoomTo(stops) }   // from search, fold the sheet down so the route shows
        .onDisappear { model.trip = nil }
    }
}
