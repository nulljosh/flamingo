import SwiftUI

// A port of web/app/share.js: a mission is one of your pins sent to a friend. Where it is, its name, a line from you and
// your first name all travel in the link, so nothing is kept on a server.
enum Errand {
    static let maxName = 60, maxNote = 300, maxFrom = 30
    // no line breaks, control characters or marks that flip the text's direction
    static func clean(_ s: String, _ n: Int) -> String {
        func bad(_ u: Unicode.Scalar) -> Bool { u.value < 0x20 || u.value == 0x7f || (0x200b...0x200f).contains(u.value) || (0x2028...0x202e).contains(u.value) || (0x2066...0x2069).contains(u.value) }
        var out = String.UnicodeScalarView(), gap = false
        for u in s.unicodeScalars { if bad(u) { if !gap { out.append(" ") }; gap = true } else { out.append(u); gap = false } }
        let t = String(out).trimmingCharacters(in: .whitespacesAndNewlines).unicodeScalars.prefix(n)
        return String(String.UnicodeScalarView(t))
    }
    // the characters JavaScript's encodeURIComponent leaves alone
    private static let plain = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.!~*'()")
    static func encode(x: Double, y: Double, name: String, note: String, from: String) -> String {
        var words = [clean(name, maxName), clean(note, maxNote), clean(from, maxFrom)]
        while words.count > 1, words.last == "" { words.removeLast() }
        return ([String(Int((x * 10).rounded())), String(Int((y * 10).rounded()))] + words.map { $0.addingPercentEncoding(withAllowedCharacters: plain) ?? "" }).joined(separator: "/")
    }
    static func link(_ p: Store.MyPin, from: String) -> URL {
        let name = p.name == tr("My pin") ? "" : p.name
        return URL(string: "https://flamingo.jaybulb.com/app/#go/" + encode(x: p.x, y: p.y, name: name, note: p.note, from: from)) ?? URL(string: "https://flamingo.jaybulb.com/app/")!
    }
    static func sentBy(_ from: String) -> String { from.isEmpty ? tr("Mission from a friend") : tr("Mission from {x}", ["x": from]) }
}

// what your friend will see when they open the link
struct MissionCard: View {
    let name: String, note: String, from: String
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(tr("New mission")).font(.caption.weight(.semibold)).padding(.horizontal, 8).padding(.vertical, 4).background(.black.opacity(0.28), in: Capsule()).padding(.bottom, 8)
            Text(name.isEmpty ? tr("Meet me here") : name).font(.title2.bold())
            Text(Errand.sentBy(from)).font(.body.weight(.semibold))
            if !note.isEmpty { Text(note).font(.body).padding(.top, 8) }
        }
        .foregroundStyle(.white).frame(maxWidth: .infinity, alignment: .leading).padding(20)
        .background(LinearGradient(colors: [Color(hex: "#b5135c"), Color(hex: "#d0206a"), Color(hex: "#c93a26")], startPoint: .top, endPoint: .bottom), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

// Send one of your pins as a mission. The preview is the card your friend gets.
struct SendScreen: View {
    let id: String
    @EnvironmentObject var store: Store
    var body: some View {
        if let p = store.s.pins?.first(where: { $0.id == id }) {
            let me = Errand.clean(store.s.me ?? "", Errand.maxFrom)
            CardList {
                Section {
                    MissionCard(name: p.name == tr("My pin") ? "" : p.name, note: Errand.clean(p.note, Errand.maxNote), from: me)
                        .listRowBackground(Color.clear).listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                }
                Section {
                    TextField(tr("Your first name (optional)"), text: Binding(get: { store.s.me ?? "" }, set: { store.s.me = String($0.prefix(Errand.maxFrom)) }))
                        .accessibilityLabel(tr("Your first name"))
                } footer: { Note(tr("Your friend's map opens on this card. The pin, the note and your name travel in the link and nowhere else.")) }
                Section {
                    ShareLink(item: Errand.link(p, from: me)) {
                        Label(tr("Send"), systemImage: "square.and.arrow.up").font(.body.weight(.semibold)).frame(maxWidth: .infinity).frame(height: Size.button)
                            .foregroundStyle(.white).background(Color.pink, in: Capsule())
                    }
                    .buttonStyle(.plain).listRowBackground(Color.clear).listRowInsets(EdgeInsets())
                }
            }
            .cardChrome()
        }
    }
}

// Your run: stops you pick, in your order. A shared one is all in its link, five letters a stop; codes match web/app/share.js.
enum Run {
    static let maxStops = 60
    private static let letters = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_")
    static func code(_ id: String) -> String {
        var h: UInt32 = 5381
        for b in id.utf8 { h = (h ^ UInt32(b)) &* 16777619 }
        h = (h ^ h >> 30) & 0x3fffffff
        return String([24, 18, 12, 6, 0].map { letters[Int(h >> UInt32($0) & 63)] })
    }
    static func link(_ ids: [String]) -> URL { URL(string: "https://flamingo.jaybulb.com/app/#run/" + ids.prefix(maxStops).map(code).joined())! }
    static func sum(_ stops: [Place]) -> String {
        let km = Trip.length(stops.map(\.point)) * (D.data.metresPerUnit ?? 15) / 1000
        return tr("{n} stops · about {km} km", ["n": stops.count, "km": km < 10 ? String(format: "%.1f", km) : String(Int(km.rounded()))])
    }
    static func count(_ n: Int) -> String { tr(n == 1 ? "{n} stop" : "{n} stops", ["n": n]) }
}
struct PillLabel: View {
    let text: String, symbol: String
    var on = false
    var body: some View {
        Label(text, systemImage: symbol).labelStyle(TightLabel()).font(.body.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8).padding(.horizontal, 12).frame(maxWidth: .infinity).frame(height: Size.button)
            .foregroundStyle(on ? .white : Color.pink).background(on ? Color.pink : Color.softFill, in: Capsule())
    }
}
struct RunLabel: View {
    let count: Int
    var body: some View {
        HStack(spacing: 12) {
            Badge(symbol: "point.topleft.down.curvedto.point.bottomright.up.fill", color: Color.pink)
            VStack(alignment: .leading, spacing: 1) { Text(tr("Your run")).foregroundStyle(Color.primary); Text(Run.count(count)).font(.subheadline).foregroundStyle(Color.secondary) }
        }
    }
}
// on a place's card: in or out of your run
struct StopButton: View {
    let id: String
    @EnvironmentObject var store: Store
    var body: some View {
        let run = store.s.run ?? [], on = run.contains(id), full = !on && run.count >= Run.maxStops
        Button { store.s.run = on ? run.filter { $0 != id } : run + [id] } label: {
            HStack(spacing: 12) {
                Badge(symbol: "point.topleft.down.curvedto.point.bottomright.up.fill", color: Color.pink)
                VStack(alignment: .leading, spacing: 1) {
                    Text(on ? tr("In your run") : tr("Add to your run")).foregroundStyle(Color.primary)
                    Text(full ? tr("A run holds {n} stops.", ["n": Run.maxStops]) : run.isEmpty ? tr("Line up stops, then share them") : Run.count(run.count)).font(.subheadline).foregroundStyle(Color.secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: on ? "checkmark" : "plus").font(.body.weight(.semibold)).foregroundStyle(Color.pink)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).disabled(full).accessibilityAddTraits(on ? .isSelected : [])
    }
}
struct RunScreen: View {
    var planned: [String]? = nil   // a plan for the time you've got; it's yours once you keep it
    var minutes = 0
    @EnvironmentObject var store: Store
    @EnvironmentObject var model: MapModel
    @Environment(\.openCard) private var openCard
    private var ids: [String] { planned ?? store.s.run ?? [] }
    var body: some View {
        let all = ids.compactMap { D.places[$0] }.filter(\.pinned)
        let stops = all.filter { store.s.spoilers || $0.set.flatMap { D.layers[$0]?.spoiler } != true }, hidden = all.count - stops.count
        let ticks = stops.filter { D.cats[$0.cat]?.shop == false }, done = ticks.filter { store.s.visited[$0.id] != nil }.count
        CardList {
            Section {
                VStack(alignment: .leading, spacing: 14) {
                    Header(symbol: "point.topleft.down.curvedto.point.bottomright.up.fill", color: Color.pink, title: planned == nil ? tr("Your run") : tr("About {n} minutes", ["n": minutes]), sub: Run.sum(stops))
                    if all.isEmpty { Text(tr("Open any place and tap Add to your run.")) }
                    else {
                        if !ticks.isEmpty { ProgressView(value: Double(done), total: Double(ticks.count)).tint(Color.pink); Text(tr("{n} of {t} done", ["n": done, "t": ticks.count])).font(.footnote).foregroundStyle(.secondary) }
                        if let planned {
                            Button { store.s.run = planned; openCard(.run) } label: { PillLabel(text: store.s.run?.isEmpty == false ? tr("Keep, and replace yours") : tr("Keep"), symbol: "checkmark", on: true) }
                        }
                        ShareLink(item: Run.link(all.map(\.id))) { PillLabel(text: tr("Share"), symbol: "square.and.arrow.up", on: planned == nil) }
                        if planned == nil { HStack(spacing: 8) {
                            if stops.count > 2 { Button { store.s.run = Trip.order(all.map(\.point)).map { all[$0].id }; show() } label: { PillLabel(text: tr("Shortest order"), symbol: "arrow.triangle.swap") } }
                            Button { store.s.run = []; model.route = nil; model.trip = nil } label: { PillLabel(text: tr("Clear"), symbol: "trash") }
                        } }
                    }
                }
                .buttonStyle(.plain).listRowBackground(Color.clear).listRowInsets(EdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 4))
            }
            if !stops.isEmpty {
                Section { ForEach(Array(stops.enumerated()), id: \.element.id) { i, p in PlaceRow(p: p, letter: String(i + 1)) } } footer: {
                    Note((hidden > 0 ? tr(hidden == 1 ? "{n} stop is a secret. Turn on spoilers in Settings to see it." : "{n} stops are secrets. Turn on spoilers in Settings to see them.", ["n": hidden]) + " " : "") + tr("The stops travel in the link and nowhere else."))
                }
            }
        }
        .cardChrome()
        .onAppear { model.selected = nil; model.hits = nil; model.filter = nil; show(); if model.route == .search { model.peek = true } }
        .onDisappear { model.trip = nil }
    }
    private func show() {
        let stops = ids.compactMap { D.places[$0] }.filter { $0.pinned && (store.s.spoilers || $0.set.flatMap { D.layers[$0]?.spoiler } != true) }
        model.trip = stops.map(\.id); model.zoomTo(stops)
    }
}

// A wrong pin: what's wrong, where it belongs, and an email the player sends themselves. The same words as the web's reportMail.
struct ReportScreen: View {
    let place: Place
    @EnvironmentObject var model: MapModel
    @Environment(\.openURL) private var openURL
    @State private var what = 0
    @State private var note = ""
    static let reasons = ["It's in the wrong place", "The name is wrong", "It isn't there", "Something else"]
    private var names: [String] { [tr("It's in the wrong place"), tr("The name is wrong"), tr("It isn't there"), tr("Something else")] }
    var body: some View {
        CardList {
            Section { Header(symbol: D.cats[place.cat]!.symbol, color: D.cats[place.cat]!.tint, title: tr("What's wrong?"), sub: place.name).listRowBackground(Color.clear).listRowInsets(EdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 4)) }
            Section {
                ForEach(0..<4, id: \.self) { i in
                    Button { what = i; model.aim = i == 0 } label: {
                        HStack { Text(names[i]).foregroundStyle(Color.primary); Spacer(); if what == i { Image(systemName: "checkmark").font(.body.weight(.semibold)).foregroundStyle(Color.pink) } }.contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).accessibilityAddTraits(what == i ? .isSelected : [])
                }
            } footer: { if what == 0 { Note(tr("Move the map until the cross is on the right spot.")) } }
            Section { TextField(tr("Anything else (optional)"), text: $note, axis: .vertical).lineLimit(2...5) }
            Section {
                Button { openURL(mail) } label: { PillLabel(text: tr("Write the email"), symbol: "envelope", on: true) }
                    .buttonStyle(.plain).listRowBackground(Color.clear).listRowInsets(EdgeInsets())
            } footer: { Note(tr("It opens in your mail app, filled in. You press send.")) }
        }
        .cardChrome()
        .onAppear { model.selected = place.id; model.aim = what == 0; model.focus(place) }
        .onDisappear { model.aim = false }
    }
    private var mail: URL {
        let to = model.aimed, m = place.pinned ? Int((hypot(to.x - place.point.x, to.y - place.point.y) * (D.data.metresPerUnit ?? 15)).rounded()) : 0
        return Self.mail(place, what: Self.reasons[what], to: what == 0 && (!place.pinned || m > 15) ? to : nil, metres: m, note: note)
    }
    static func mail(_ p: Place, what: String, to: CGPoint?, metres: Int, note: String, version: String = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "") -> URL {
        func at(_ q: CGPoint) -> String { String(format: "%.1f, %.1f", q.x, q.y) }
        var lines = ["Pin: \(p.name) (\(p.id))", "Problem: \(what)", p.pinned ? "Now: \(at(p.point))" : "Now: not on the map"]
        if let to { lines.append("Should be: \(at(to))" + (metres > 0 ? " (\(metres) m away)" : "")) }
        lines += ["Flamingo \(version)", "", Errand.clean(note, 500)]
        let ok = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.!~*'()")
        func esc(_ s: String) -> String { s.addingPercentEncoding(withAllowedCharacters: ok) ?? "" }
        return URL(string: "mailto:info@jaybulb.com?subject=\(esc("Wrong pin: \(p.name)"))&body=\(esc(lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines) + "\n"))")!
    }
}
