import SwiftUI

// Your 100%: the game's own checklist (Pause, Progress, Stats), filled in from your ticks, and a plan for the time you've got.
// A port of web/app/hundred.js; scripts/hundred.mjs has the lines, and docs/research/hundred-percent.md where they come from.
struct HundredGroup: Decodable, Identifiable {
    let id: String
    var name: String
    var rows: [Row]
    struct Row: Decodable, Identifiable {
        let id: String
        var name: String
        let need, of: Int
        let pct: Double
        let fill, see: String?
        var sets: [String] { fill?.hasPrefix("items:") == true ? fill!.dropFirst(6).split(separator: ",").map(String.init) : [] }
        var cat: String? { fill?.hasPrefix("cat:") == true ? String(fill!.dropFirst(4)) : nil }
        // the card that shows it on the map; the story has a page of its own
        var route: Route? {
            if let cat { return .list(cat) }
            if let first = sets.first { return .collectible(first) }
            return see.map { .layer(String($0.dropFirst(6))) }
        }
    }
}
enum Hundred {
    typealias Row = HundredGroup.Row
    static let rows = D.data.hundred.flatMap(\.rows)
    static func share(_ r: Row, _ n: Int) -> Double { r.pct * min(1, Double(max(0, n)) / Double(r.need)) }
    static func total(_ have: (Row) -> Int) -> Double { rows.reduce(0) { $0 + share($1, have($1)) } }
    // shown as 99.9 until every line is full
    static func shown(_ p: Double) -> String {
        if p >= 100 - 1e-9 { return "100" }
        let t = (min(p, 99.9) * 10).rounded(.down) / 10
        return t == t.rounded() ? String(Int(t)) : String(format: "%.1f", t)
    }
    static func quickest(_ have: (Row) -> Int, _ n: Int = 3) -> [(r: Row, left: Int)] {
        rows.enumerated().filter { $0.element.fill != "missions" && $0.element.need > 1 && have($0.element) < $0.element.need }
            .map { (i: $0.offset, r: $0.element, left: $0.element.need - max(0, have($0.element))) }
            .sorted { a, b in let x = a.r.pct / Double(a.left), y = b.r.pct / Double(b.left); return x != y ? x > y : a.i < b.i }
            .prefix(n).map { (r: $0.r, left: $0.left) }
    }
    // always the closest thing that still counts, until the time is up: two minutes a stop and a kilometre a minute between them
    static func plan(_ sets: [(left: Int, items: [Place])], from at: CGPoint, minutes: Double, metresPerUnit: Double) -> (stops: [Place], minutes: Int) {
        var left = sets, out: [Place] = [], t = 0.0, p = at
        while out.count < Run.maxStops {
            var best: (d: Double, s: Int, i: Int, id: String)?
            for s in left.indices where left[s].left > 0 {
                for (i, x) in left[s].items.enumerated() {
                    let d = Double(hypot(x.point.x - p.x, x.point.y - p.y))
                    if best == nil || d < best!.d - 1e-9 || (abs(d - best!.d) <= 1e-9 && x.id < best!.id) { best = (d, s, i, x.id) }
                }
            }
            guard let b = best else { break }
            let cost = 2 + b.d * metresPerUnit / 1000
            if t + cost > minutes + 1e-9 { break }
            let x = left[b.s].items.remove(at: b.i)
            left[b.s].left -= 1; t += cost; p = x.point; out.append(x)
        }
        return (out, Int(t.rounded()))
    }
}
extension Store {
    func have(_ r: HundredGroup.Row) -> Int {
        if r.fill == "missions" { return D.data.missions.filter { s.done[$0.id] != nil }.count }
        if let cat = r.cat { return D.data.places.filter { $0.cat == cat && s.visited[$0.id] != nil }.count }
        if !r.sets.isEmpty { return r.sets.reduce(0) { $0 + (D.collectibles[$1].map(found) ?? 0) } }
        return s.found["hp:\(r.id)"] ?? 0
    }
    func setHave(_ r: HundredGroup.Row, _ n: Int) { s.found["hp:\(r.id)"] = max(0, min(r.of > 0 ? r.of : r.need, n)) }
    var percent: String { Hundred.shown(Hundred.total(have)) }
    // what still counts, set by set, for the planner
    var stillCounts: [(left: Int, items: [Place])] {
        Hundred.rows.filter { $0.fill != nil && $0.fill != "missions" && have($0) < $0.need }.map { r in
            (r.need - have(r), (r.cat.map { c in D.pinned.filter { $0.cat == c } } ?? r.sets.flatMap { Finds.sets[$0] ?? [] }).filter { $0.pinned && s.visited[$0.id] == nil })
        }
    }
}

struct HundredLabel: View {
    @EnvironmentObject var store: Store
    var body: some View {
        HStack(spacing: 12) {
            Badge(symbol: "trophy.fill", color: Color.pink)
            VStack(alignment: .leading, spacing: 1) { Text(tr("Your 100%")).foregroundStyle(Color.primary); Text(tr("{p}% so far", ["p": store.percent])).font(.subheadline).foregroundStyle(Color.secondary) }
        }
    }
}

struct HundredScreen: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var model: MapModel
    @Environment(\.openCard) private var openCard
    @FocusState private var typing: String?
    @State private var tooShort = false
    var body: some View {
        ScrollViewReader { scroll in
            CardList {
                Section {
                    VStack(alignment: .leading, spacing: 14) {
                        Header(symbol: "trophy.fill", color: Color.pink, title: tr("Your 100%"), sub: tr("The game's own checklist, filled in from your ticks"))
                        (Text(store.percent).font(.system(size: 44, weight: .bold)) + Text("%").font(.title3).foregroundColor(.secondary)).monospacedDigit()
                        Bar(Int(Hundred.total(store.have).rounded()), of: 100, Color.pink).scaleEffect(y: 1.5)
                    }
                    .listRowBackground(Color.clear).listRowInsets(EdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 4))
                }
                Section {
                    HStack(spacing: 8) {
                        ForEach([(30, tr("30 min")), (60, tr("1 hour")), (120, tr("2 hours"))], id: \.0) { m, name in
                            Button { plan(m) } label: {
                                Text(name).font(.body.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8).frame(maxWidth: .infinity).frame(height: Size.button).foregroundStyle(Color.pink).background(Color.softFill, in: Capsule())
                            }
                        }
                    }
                    .buttonStyle(.plain).listRowBackground(Color.clear).listRowInsets(EdgeInsets())
                } header: { Text(tr("How long have you got?")) } footer: {
                    Note(tooShort ? tr("Nothing close enough for that. Try longer.") : tr("Lines up the closest things that still count, from the middle of your map or your last tick."))
                }
                let quick = Hundred.quickest(store.have)
                if !quick.isEmpty {
                    Section(tr("Closest to done")) {
                        ForEach(quick, id: \.r.id) { q in
                            let text = line(q.r.name, tr("{n} to go", ["n": q.left.formatted()]) + " · +\(Int(q.r.pct))%")
                            if q.r.fill != nil, let to = q.r.route { RowLink(value: to) { text } }
                            else { Button { withAnimation { scroll.scrollTo(q.r.id, anchor: .center) }; typing = q.r.id } label: { HStack { text; Spacer() }.contentShape(Rectangle()) }.buttonStyle(.plain) }
                        }
                    }
                }
                ForEach(D.data.hundred) { g in
                    Section {
                        ForEach(g.rows) { r in row(r).id(r.id) }
                    } header: {
                        HStack { Text(g.name); Spacer(); Text("\(g.rows.filter { store.have($0) >= $0.need }.count) / \(g.rows.count)").monospacedDigit() }
                    } footer: { if g.id == D.data.hundred.last?.id { Note(tr("A guess: what each line is worth comes from GTA Boss, not Rockstar. In the game it's under Pause, Progress, Stats.")) } }
                }
            }
        }
        .cardChrome()
        .onAppear { model.selected = nil; model.hits = nil }
        #if os(iOS)
        .toolbar { ToolbarItemGroup(placement: .keyboard) { Spacer(); Button(tr("Done")) { typing = nil } } }
        #endif
    }
    private func line(_ name: String, _ sub: String) -> some View {
        VStack(alignment: .leading, spacing: 1) { Text(name).foregroundStyle(Color.primary); Text(sub).font(.subheadline).foregroundStyle(Color.secondary).monospacedDigit() }
    }
    @ViewBuilder private func row(_ r: HundredGroup.Row) -> some View {
        let n = store.have(r), done = n >= r.need
        if r.fill != nil {
            let label = HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(r.name).foregroundStyle(Color.primary)
                    HStack(spacing: 8) { Bar(min(n, r.need), of: r.need, done ? Color.green : Color.pink).frame(maxWidth: 110); Text("\(n.formatted()) / \(r.need.formatted())").font(.subheadline).foregroundStyle(Color.secondary).monospacedDigit() }
                }
                Spacer(minLength: 0)
                if done { Image(systemName: "checkmark").font(.body.weight(.semibold)).foregroundStyle(Color.green) }
            }
            if let to = r.route { RowLink(value: to) { label } } else { label }
        } else if r.need == 1 {
            Button { store.setHave(r, done ? 0 : 1) } label: {
                HStack { Text(r.name).foregroundStyle(Color.primary); Spacer(); Image(systemName: done ? "checkmark.circle.fill" : "circle").font(.system(size: 24)).foregroundStyle(done ? Color.green : Color.faint) }.contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityAddTraits(done ? .isSelected : [])
        } else {
            HStack(spacing: 8) {
                line(r.name, r.of > r.need ? tr("{n} of {t} needed", ["n": r.need.formatted(), "t": r.of.formatted()]) : tr(r.of > 0 ? "All {n} needed" : "{n} needed", ["n": r.need.formatted()]))
                Spacer(minLength: 0)
                if let to = r.route {
                    Button { openCard(to) } label: { Image(systemName: "map").font(.system(size: 15, weight: .semibold)).foregroundStyle(Color.pink).frame(width: 36, height: 36).background(Color.softFill, in: Circle()) }
                        .buttonStyle(.plain).accessibilityLabel(tr("{x}: show on the map", ["x": r.name]))
                }
                TextField("0", text: Binding(get: { n > 0 ? String(n) : "" }, set: { store.setHave(r, Int($0.filter(\.isNumber).prefix(5)) ?? 0) }))
                    .numberField().multilineTextAlignment(.trailing).font(.body.weight(.semibold)).monospacedDigit().focused($typing, equals: r.id)
                    .padding(.horizontal, 12).frame(width: 72, height: Size.field).background(Color.softFill, in: Capsule()).accessibilityLabel(r.name)
            }
        }
    }
    // from the middle of the map once you've zoomed in, or else your last tick
    private var start: CGPoint {
        if model.cam.s / model.fitS > 1.45 { return CGPoint(x: (model.size.width / 2 - model.cam.x) / model.cam.s, y: (model.size.height / 2 - model.cam.y) / model.cam.s) }
        let last = store.s.visited.sorted { $0.value > $1.value }.lazy.compactMap { D.places[$0.key] }.first(where: \.pinned)
        return (last ?? D.places["jasons-house"]!).point
    }
    private func plan(_ minutes: Int) {
        let got = Hundred.plan(store.stillCounts, from: start, minutes: Double(minutes), metresPerUnit: D.data.metresPerUnit ?? 15)
        tooShort = got.stops.isEmpty
        if !tooShort { openCard(.plan(got.stops.map(\.id), got.minutes)) }
    }
}
