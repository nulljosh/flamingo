import SwiftUI

// What the sheet shows: search, a place, a region, a mission, a collectible, or a list. One stack of cards inside it.
struct SheetRoot: View {
    @EnvironmentObject var model: MapModel
    @State private var start: Route   // decided once, when the card opens
    @State private var path: [Route]
    init(start: Route, filter: String? = nil) {
        if case .place(let id) = start, let set = D.places[id]?.set, D.layers[set] == nil { _start = State(initialValue: .collectible(set)); _path = State(initialValue: [start]) }
        // a shop picked while its kind fills the map: the list stays one step back
        else if case .place(let id) = start, let p = D.places[id], let set = p.set, p.cat == filter { _start = State(initialValue: .layer(set)); _path = State(initialValue: [start]) }
        else { _start = State(initialValue: start); _path = State(initialValue: []) }
    }
    #if os(macOS)
    // a navigation stack would put its back button in the window's toolbar, so the panel keeps its own
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                if !path.isEmpty {
                    Button { path.removeLast() } label: { Label(tr("Back"), systemImage: "chevron.left").font(.system(size: 13, weight: .medium)).padding(.vertical, 6).contentShape(Rectangle()) }
                        .keyboardShortcut("[", modifiers: .command)
                }
                Spacer()
                CloseButton().keyboardShortcut(.cancelAction)
            }
            .buttonStyle(.plain).padding(.horizontal, 16).padding(.top, 12)
            screen(path.last ?? start).id(path.last ?? start)
        }
        .environment(\.openCard) { path.append($0) }
    }
    #else
    var body: some View {
        NavigationStack(path: $path) {
            screen(start)
                .navigationDestination(for: Route.self) { screen($0) }
        }
        .environment(\.openCard) { path.append($0) }
    }
    #endif
    @ViewBuilder func screen(_ r: Route) -> some View {
        switch r {
        case .search: SearchScreen()
        case .layers: LayersScreen()
        case .left: LeftScreen()
        case .pin(let id): PinScreen(id: id)
        case .send(let id): SendScreen(id: id)
        case .place(let id): PlaceScreen(place: D.places[id]!)
        case .region(let id): RegionScreen(region: D.regions[id]!)
        case .mission(let id): MissionScreen(mission: D.missions[id]!)
        case .collectible(let id): CollectibleScreen(item: D.collectibles[id]!, onTop: path.isEmpty || path.last == r)
        case .layer(let id): LayerScreen(layer: D.layers[id]!, onTop: path.isEmpty || path.last == r)
        case .list(let id): ListScreen(cat: D.cats[id]!)
        case .trip(let id): TripScreen(region: D.regions[id]!)
        case .run: RunScreen()
        case .plan(let ids, let minutes): RunScreen(planned: ids, minutes: minutes)
        case .hundred: HundredScreen()
        case .report(let id): ReportScreen(place: D.places[id]!)
        }
    }
}

struct CloseButton: View {
    @EnvironmentObject var model: MapModel
    var body: some View {
        Button { model.route = nil; model.selected = nil } label: {
            Image(systemName: "xmark").font(.system(size: Size.close * 0.45, weight: .bold)).foregroundStyle(Color.secondary)
                .frame(width: Size.close, height: Size.close).background(Color.softFill, in: Circle())
        }
        .accessibilityLabel(tr("Close"))
    }
}

// rows
struct PlaceRow: View {
    let p: Place
    var letter: String? = nil
    var sub: String? = nil
    @EnvironmentObject var store: Store
    var body: some View {
        RowLink(value: Route.place(p.id)) {
            HStack(spacing: 12) {
                Badge(symbol: D.cats[p.cat]!.symbol, color: D.cats[p.cat]!.tint)
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 8) {
                        if let letter { Text(letter).font(.caption.weight(.bold)).foregroundStyle(.secondary).frame(minWidth: 20, minHeight: 20).background(Color.softFill, in: RoundedRectangle(cornerRadius: 6, style: .continuous)) }
                        Text(p.name).lineLimit(1)
                    }
                    Text(sub ?? D.where_(p)).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer()
                if store.s.visited[p.id] != nil { Image(systemName: "checkmark").font(.body.bold()).foregroundStyle(.green) }
            }
        }
    }
}
// a shop in the robbery list: a tick on the left that never leaves the list, the rest opens its card
struct TickRow: View {
    let p: Place
    let cat: Category
    @EnvironmentObject var store: Store
    var body: some View {
        let on = store.s.visited[p.id] != nil
        HStack(spacing: 4) {
            Button { store.toggleVisited(p.id) } label: {
                Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.system(size: 24)).foregroundStyle(on ? Color.green : Color.faint)
                    .frame(width: Size.tick, height: Size.tick).contentShape(Rectangle())
            }
            .buttonStyle(.borderless)   // keeps its own tap area inside a List row
            .accessibilityLabel("\(p.name), \(on ? cat.done : cat.todo)")
            .accessibilityAddTraits(on ? .isSelected : [])
            RowLink(value: Route.place(p.id)) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(p.name).foregroundStyle(on ? .secondary : .primary).lineLimit(1)
                    let sub = [p.kindName, p.pinned ? nil : tr("Spot not mapped yet")].compactMap { $0 }.joined(separator: " · ")
                    if !sub.isEmpty { Text(sub).font(.subheadline).foregroundStyle(.secondary).lineLimit(1) }
                }
            }
        }
        .listRowInsets(EdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 16))
    }
}
struct MissionRow: View {
    let m: Mission
    @EnvironmentObject var store: Store
    var body: some View {
        RowLink(value: Route.mission(m.id)) {
            HStack(spacing: 12) {
                Badge(symbol: "flag.fill", color: m.heist ? Color.pink : .gray)
                VStack(alignment: .leading, spacing: 1) {
                    Text(store.missionName(m) + (m.heist ? " · Heist" : "")).lineLimit(1)
                    Text("\(store.chapterName(m)) · \(store.who(m))").font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer()
                if store.s.done[m.id] != nil { Image(systemName: "checkmark").font(.body.bold()).foregroundStyle(.green) }
            }
        }
    }
}
struct RegionRow: View {
    let r: Region
    var body: some View {
        RowLink(value: Route.region(r.id)) {
            HStack(spacing: 12) {
                Image(systemName: "map.fill").font(.system(size: 15, weight: .semibold)).foregroundStyle(.white).frame(width: 32, height: 32).background(r.tint, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                VStack(alignment: .leading, spacing: 1) {
                    Text(r.name)
                    Text(r.inspiration).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                }
            }
        }
    }
}
struct CollectibleRow: View {
    let c: Collectible
    @EnvironmentObject var store: Store
    var body: some View {
        RowLink(value: Route.collectible(c.id)) {
            HStack(spacing: 12) {
                Badge(symbol: "sparkles", color: Color(hex: "#ff9500"))
                VStack(alignment: .leading, spacing: 1) {
                    Text(c.name)
                    Text(tr("{n} of {t} found", ["n": store.found(c), "t": c.total])).font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
    }
}

struct LayerRow: View {
    let l: Layer
    @EnvironmentObject var store: Store
    var body: some View {
        RowLink(value: Route.layer(l.id)) {
            HStack(spacing: 12) {
                Badge(symbol: l.symbol, color: l.tint)
                VStack(alignment: .leading, spacing: 1) {
                    Text(l.name)
                    Text((l.tick.map { tr("{n} of {t} {done}", ["n": store.seen(l), "t": l.total, "done": Words.many($0.done)]) } ?? tr("{n} in Leonida", ["n": l.total])) + (store.isOn(l) ? " · " + tr("on the map") : "")).font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
    }
}

struct SearchScreen: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var model: MapModel
    @State private var q = ""
    @State private var found: [Search.Hit] = []   // kept, so moving the map doesn't search again
    @State private var foundFor: String?
    @FocusState private var focused: Bool
    let cols = Array(repeating: GridItem(.flexible(), spacing: 8), count: 4)
    var body: some View {
        CardList {
            if q.trimmingCharacters(in: .whitespaces).isEmpty {
                let favs = (store.s.fav ?? [:]).keys.sorted().compactMap { D.places[$0] }, mine = store.s.pins ?? []
                if !favs.isEmpty || !mine.isEmpty {
                    Section(tr("Saved")) {
                        ForEach(favs) { PlaceRow(p: $0) }
                        ForEach(mine) { p in
                            RowLink(value: Route.pin(p.id)) {
                                HStack(spacing: 12) {
                                    Badge(symbol: "mappin", color: Color.pink)
                                    VStack(alignment: .leading, spacing: 1) { Text(p.name).lineLimit(1); Text(p.note.isEmpty ? tr("Your pin") : p.note).font(.subheadline).foregroundStyle(.secondary).lineLimit(1) }
                                }
                            }
                        }
                    }
                }
                let rq = store.s.recentQ ?? [], rp = (store.s.recentP ?? []).compactMap { D.places[$0] }
                if !rq.isEmpty || !rp.isEmpty {
                    Section {
                        if !rq.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(rq, id: \.self) { x in
                                        Button { q = x } label: { Label(x, systemImage: "magnifyingglass").font(.subheadline.weight(.medium)).padding(.horizontal, 12).frame(height: 34).background(Color.softFill, in: Capsule()) }
                                            .buttonStyle(.plain)
                                    }
                                }
                            }
                            .listRowBackground(Color.clear).listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                        }
                        ForEach(rp) { PlaceRow(p: $0) }
                    } header: {
                        HStack { Text(tr("Recents")); Spacer(); Button(tr("Clear")) { store.s.recentQ = []; store.s.recentP = [] }.font(.footnote.weight(.semibold)).textCase(nil) }
                    }
                }
                Section { RowLink(value: Route.hundred) { HundredLabel() }; RowLink(value: Route.left) { LeftLabel() } }
                if let n = store.s.run?.count, n > 0 { Section { RowLink(value: Route.run) { RunLabel(count: n) } } }
                Section(tr("Browse")) {
                    LazyVGrid(columns: cols, spacing: 12) {
                        ForEach(D.data.categories) { c in
                            TileLink(value: Route.list(c.id)) {
                                VStack(spacing: 6) {
                                    Badge(symbol: c.symbol, color: c.tint, size: Size.tile)
                                    // a single long word shrinks to fit; two words may take two lines
                                    Text(c.shortName).font(.caption).multilineTextAlignment(.center).lineLimit(c.shortName.contains(" ") ? 2 : 1).minimumScaleFactor(0.7).foregroundStyle(.primary)
                                }
                                .frame(maxWidth: .infinity)
                            }
                        }
                    }
                    .padding(.vertical, 6)
                }
                ForEach([true, false], id: \.self) { todo in Section(todo ? tr("Things to do") : tr("Shops & services")) {
                    LazyVGrid(columns: cols, spacing: 12) {
                        ForEach(D.kinds(todo: todo, spoilers: store.s.spoilers)) { l in
                            TileLink(value: Route.layer(l.id)) {
                                VStack(spacing: 6) {
                                    Badge(symbol: l.symbol, color: l.tint, size: Size.tile)
                                    Text(l.shortName).font(.caption).multilineTextAlignment(.center).lineLimit(l.shortName.contains(" ") ? 2 : 1).minimumScaleFactor(0.7).foregroundStyle(.primary)
                                }
                                .frame(maxWidth: .infinity)
                            }
                        }
                    }
                    .padding(.vertical, 6)
                } }
                Section(tr("Regions")) { ForEach(D.data.regions) { RegionRow(r: $0) } }
                Section { } footer: { Note(D.data.disclaimer) }
            } else {
                let hits = found
                if hits.isEmpty && foundFor != q {
                    Color.clear.frame(height: 1).listRowBackground(Color.clear)
                } else if hits.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "magnifyingglass").font(.system(size: 36, weight: .medium)).foregroundStyle(.tertiary)
                        Text(tr("Nothing called “{q}”", ["q": q])).font(.headline).multilineTextAlignment(.center)
                        Text(tr("Check the spelling, or browse by category.")).font(.subheadline).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 40).listRowBackground(Color.clear)
                } else {
                    let places: [Place] = hits.compactMap { if case .place(let p) = $0 { p } else { nil } }
                    let regions: [Region] = hits.compactMap { if case .region(let r) = $0 { r } else { nil } }
                    let missions: [Mission] = hits.compactMap { if case .mission(let m) = $0 { m } else { nil } }
                    let colls: [Collectible] = hits.compactMap { if case .collectible(let c) = $0 { c } else { nil } }
                    let kinds: [Layer] = hits.compactMap { if case .layer(let l) = $0 { l } else { nil } }
                    let shops: [Place] = hits.compactMap { if case .shop(let p) = $0 { p } else { nil } }
                    let lettered = (places.filter(\.pinned) + shops).prefix(26).map(\.id)
                    if !kinds.isEmpty { Section { ForEach(kinds) { LayerRow(l: $0) } } }
                    if !lettered.isEmpty {
                        Section {
                            Button { model.peek = true; model.zoomTo(lettered.compactMap { D.places[$0] }, bottom: 440) } label: {
                                Label(tr("Show {n} on the map", ["n": lettered.count]), systemImage: "map").font(.body.weight(.semibold)).frame(maxWidth: .infinity).frame(height: Size.button)
                                    .foregroundStyle(Color.pink).background(Color.softFill, in: Capsule())
                            }
                            .buttonStyle(.plain)
                            .listRowBackground(Color.clear).listRowInsets(EdgeInsets())
                        }
                    }
                    if !places.isEmpty { Section(tr("Places")) { ForEach(places) { PlaceRow(p: $0, letter: lettered.firstIndex(of: $0.id).map { String(UnicodeScalar(65 + $0)!) }) } } }
                    ForEach([true, false], id: \.self) { todo in
                        let some = shops.filter { D.layers[$0.set ?? ""]?.todo == todo }
                        if !some.isEmpty { Section(todo ? tr("Things to do") : tr("Shops & services")) { ForEach(some) { PlaceRow(p: $0, letter: lettered.firstIndex(of: $0.id).map { String(UnicodeScalar(65 + $0)!) }) } } }
                    }
                    if !regions.isEmpty { Section(tr("Regions")) { ForEach(regions) { RegionRow(r: $0) } } }
                    if !missions.isEmpty { Section(tr("Missions")) { ForEach(missions) { MissionRow(m: $0) } } }
                    if !colls.isEmpty { Section(tr("Collectibles")) { ForEach(colls) { CollectibleRow(c: $0) } } }
                }
            }
        }
        .safeAreaInset(edge: .top) {
            HStack(spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField(tr("Search Leonida"), text: $q).focused($focused).submitLabel(.search).autocorrectionDisabled().textFieldStyle(.plain)
                    if !q.isEmpty { Button { q = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary) }.buttonStyle(.plain) }
                }
                .padding(.horizontal, 12).frame(height: Size.field)
                .background(Color.softFill, in: Capsule())
                #if os(iOS)
                CloseButton()   // the Mac panel has one above
                #endif
            }
            .padding(.horizontal, 16).padding(.top, Size.phone ? 16 : 8).padding(.bottom, 8)
            .background(Color.page)   // the list scrolls under this, not through it
        }
        .noNavigationBar()
        .onAppear { if ProcessInfo.processInfo.environment["QA_QUERY"].map({ q = $0 }) == nil { focused = true; if q.isEmpty { q = model.query } }; updateHits() }
        .onChange(of: q) { _ in updateHits(); model.peek = false; model.query = q }
        .onChange(of: model.find) { _ in
            focused = true   // Find again, with search already open
            #if os(macOS)
            DispatchQueue.main.async { SearchBox.focus() }
            #endif
        }
        #if os(macOS)
        .task(id: q) { if !q.isEmpty { try? await Task.sleep(nanoseconds: 450_000_000); if !Task.isCancelled { model.showHits() } } }
        .task { for _ in 0..<3 { try? await Task.sleep(nanoseconds: 60_000_000); if !Task.isCancelled { SearchBox.focus() } } }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { n in
            let w = n.object as? NSWindow
            DispatchQueue.main.async { SearchBox.focus(w) }
        }
        #endif
        .onSubmit { store.remember(query: q) }
        .onDisappear { if !store.isQA { store.remember(query: q) } }
        .onChange(of: focused) { if $0 { model.peek = false } }
    }
}

extension SearchScreen {
    func updateHits() {
        found = Search.run(q, spoilers: store.s.spoilers); foundFor = q
        let ids: [String] = found.compactMap { if case .place(let p) = $0, p.pinned { p.id } else { nil } } + found.compactMap { if case .shop(let p) = $0 { p.id } else { nil } }
        model.hits = ids.isEmpty ? nil : Array(ids.prefix(26))
        if ProcessInfo.processInfo.arguments.contains("-qaShowHits"), let h = model.hits {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { model.peek = true; model.zoomTo(h.compactMap { D.places[$0] }, bottom: 440) }
        }
    }
}

struct Header: View {
    let symbol: String
    let color: Color
    let title: String
    let sub: String
    var badge: (String, Color)? = nil
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Badge(symbol: symbol, color: color, size: Size.badge)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.title2.bold())
                Text(sub).font(.subheadline).foregroundStyle(.secondary)
                if let badge {
                    Text(badge.0).font(.caption.weight(.semibold)).foregroundStyle(badge.1)
                        .padding(.horizontal, 8).padding(.vertical, 3).background(badge.1.opacity(0.14), in: Capsule()).padding(.top, 6)
                }
            }
            Spacer(minLength: 0)
        }
    }
}

// icon and words close together on one line, for buttons
struct TightLabel: LabelStyle {
    func makeBody(configuration c: Configuration) -> some View { HStack(spacing: 6) { c.icon; c.title }.lineLimit(1).minimumScaleFactor(0.8) }
}

struct PlaceScreen: View {
    let place: Place
    @EnvironmentObject var store: Store
    @EnvironmentObject var model: MapModel
    var body: some View {
        let cat = D.cats[place.cat]!
        let tag: (String, Color) = place.tag == "confirmed" ? (tr("Confirmed by Rockstar"), .green) : place.tag == "spotted" ? (tr("Seen in official footage"), .blue)
            : place.tag == "guide" ? (tr("Found in the game by players"), .teal) : (tr("Fan theory"), .orange)
        let here = D.data.places.filter { $0.at == place.id }
        let ms = D.data.missions.filter { $0.at == place.id }
        CardList {
            Section {
                VStack(alignment: .leading, spacing: 14) {
                    Header(symbol: cat.symbol, color: cat.tint, title: place.name, sub: D.where_(place), badge: tag)
                    Text(place.note).font(.body)
                    HStack(spacing: 8) {
                        let v = store.s.visited[place.id] != nil
                        if !cat.shop {
                            Button { store.toggleVisited(place.id) } label: {
                                Label(v ? cat.done : cat.todo, systemImage: "checkmark").labelStyle(TightLabel()).frame(maxWidth: .infinity).frame(height: Size.button)
                                    .foregroundStyle(v ? .white : Color.pink).background(v ? Color.pink : Color.softFill, in: Capsule())
                            }
                        }
                        let f = store.s.fav?[place.id] != nil
                        Button { store.toggleFav(place.id) } label: {
                            Label(f ? tr("Saved") : tr("Save"), systemImage: f ? "star.fill" : "star").labelStyle(TightLabel()).padding(.horizontal, 16).frame(maxWidth: cat.shop ? .infinity : nil).frame(height: Size.button)
                                .foregroundStyle(f ? .white : Color.pink).background(f ? Color.pink : Color.softFill, in: Capsule())
                        }
                        ShareLink(item: URL(string: "https://flamingo.jaybulb.com/app/#place/\(place.id)")!) {
                            Label(tr("Share"), systemImage: "square.and.arrow.up").labelStyle(.iconOnly).frame(width: Size.button, height: Size.button)
                                .foregroundStyle(Color.pink).background(Color.softFill, in: Capsule())
                        }
                    }
                    .font(.body.weight(.semibold)).buttonStyle(.plain)
                }
                .listRowBackground(Color.clear).listRowInsets(EdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 4))
            }
            if place.pinned { Section { StopButton(id: place.id) } }
            if let code = place.code {
                Section { LabeledContent(tr("Safe code")) { Text(code).font(.title3.weight(.semibold)).monospacedDigit().foregroundStyle(.primary).textSelection(.enabled) } }
            }
            if place.pinned {
                NearbySection(at: place.point, count: 3, skip: place.id, set: place.set)
                TodoSection(at: place.point, skip: place.id, set: place.set)
                HandySection(at: place.point, skip: place.id, set: place.set)
            }
            if let parent = place.at.flatMap({ D.places[$0] }) { Section(tr("Found at")) { PlaceRow(p: parent) } }
            if !here.isEmpty { Section(tr("Here")) { ForEach(here) { PlaceRow(p: $0) } } }
            if !ms.isEmpty { Section(tr("Missions that start here")) { ForEach(ms) { MissionRow(m: $0) } } }
            if let r = place.region.flatMap({ D.regions[$0] }) {
                Section { RegionRow(r: r) } header: { Text(tr("Region")) } footer: { Note(place.pinned ? tr("Pin positions are approximate.") : tr("It's in the game, but we don't have its exact spot yet.")) }
            }
            Section { RowLink(value: Route.report(place.id)) { Label(tr("Report a mistake"), systemImage: "exclamationmark.bubble").foregroundStyle(Color.pink) } }
        }
        .cardChrome()
        .onAppear {
            model.selected = place.id; model.focus(place)
            if let set = place.set, D.layers[set] != nil { return }   // from a search or another card the map stays as it was
            if place.set != nil { model.filter = place.cat } else if !store.isQA { store.remember(place: place.id) }
        }
    }
}

// everything unfinished in one list: the next missions, the sets still short, then places by region
struct Leftover {
    let places: [Place], missions: [Mission], sets: [Collectible]
    @MainActor init(_ store: Store) {
        places = D.data.places.filter { $0.cat != "people" && store.s.visited[$0.id] == nil }
            .sorted { Place.before($0, $1) }
        missions = D.data.missions.filter { store.s.done[$0.id] == nil }
        sets = D.data.collectibles.filter { store.found($0) < ($0.need ?? $0.total) }
    }
    var text: String {
        let parts = [(places.count, "{n} place", "{n} places"), (missions.count, "{n} mission", "{n} missions"), (sets.count, "{n} set", "{n} sets")].filter { $0.0 > 0 }.map { tr($0.0 > 1 ? $0.2 : $0.1, ["n": $0.0]) }
        return parts.isEmpty ? tr("All done") : parts.joined(separator: " · ")
    }
}
struct LeftLabel: View {
    @EnvironmentObject var store: Store
    var body: some View {
        HStack(spacing: 12) {
            Badge(symbol: "checklist", color: Color.pink)
            VStack(alignment: .leading, spacing: 1) { Text(tr("What's left")).foregroundStyle(Color.primary); Text(Leftover(store).text).font(.subheadline).foregroundStyle(Color.secondary) }
        }
    }
}
struct LeftScreen: View {
    @EnvironmentObject var store: Store
    var body: some View {
        let l = Leftover(store)
        CardList {
            Section { Header(symbol: "checklist", color: Color.pink, title: tr("What's left"), sub: l.text).listRowBackground(Color.clear).listRowInsets(EdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 4)) }
            if !l.missions.isEmpty {
                Section {
                    ForEach(l.missions.prefix(3)) { MissionRow(m: $0) }
                    if l.missions.count > 3, D.cats["mission"] != nil { RowLink(value: Route.list("mission")) { Text(tr("All missions")).foregroundStyle(Color.pink) } }
                } header: { head(tr("Missions"), l.missions.count) }
            }
            if !l.sets.isEmpty { Section { ForEach(l.sets) { CollectibleRow(c: $0) } } header: { head(tr("Collectibles"), l.sets.count) } }
            let todo = D.kinds(todo: true, spoilers: store.s.spoilers).filter { $0.tick != nil && store.seen($0) < $0.total }
            if !todo.isEmpty { Section { ForEach(todo) { LayerRow(l: $0) } } header: { head(tr("Things to do"), todo.reduce(0) { $0 + $1.total - store.seen($1) }) } }
            ForEach(D.data.regions) { r in
                let g = l.places.filter { $0.region == r.id }
                if !g.isEmpty { Section { ForEach(g) { PlaceRow(p: $0) } } header: { head(r.name, g.count) } }
            }
            let un = l.places.filter { $0.region == nil }
            if !un.isEmpty { Section { ForEach(un) { PlaceRow(p: $0) } } header: { head(tr("Not placed yet"), un.count) } }
        }
        .cardChrome()
    }
    private func head(_ name: String, _ n: Int) -> some View { HStack { Text(name); Spacer(); Text(tr("{n} left", ["n": n])).monospacedDigit().textCase(nil) } }
}

struct RegionScreen: View {
    let region: Region
    @EnvironmentObject var store: Store
    @EnvironmentObject var model: MapModel
    var body: some View {
        let items = D.data.places.filter { $0.region == region.id && $0.cat != "people" }
            .sorted { Place.before($0, $1) }
        let seen = items.filter { store.s.visited[$0.id] != nil }.count
        CardList {
            Section {
                VStack(alignment: .leading, spacing: 14) {
                    Header(symbol: "map.fill", color: region.tint, title: region.name, sub: tr("Inspired by {x}", ["x": region.inspiration]))
                    Text(region.blurb)
                    Bar(seen, of: max(1, items.count), Color.pink)
                    Text(tr("{n} of {t} visited", ["n": seen, "t": items.count])).font(.footnote).foregroundStyle(.secondary)
                }
                .listRowBackground(Color.clear).listRowInsets(EdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 4))
            }
            if Trip.stops(region.id, store.s).count > 1 {
                Section { RowLink(value: Route.trip(region.id)) { Label(tr("Plan a route"), systemImage: "point.topleft.down.curvedto.point.bottomright.up").foregroundStyle(Color.pink) } }
            }
            Section(tr("Places")) { ForEach(items) { PlaceRow(p: $0) } }
        }
        .cardChrome()
        .onAppear { model.selected = nil; model.zoomTo(items) }
    }
}

struct MissionScreen: View {
    let mission: Mission
    @EnvironmentObject var store: Store
    var body: some View {
        let done = store.s.done[mission.id] != nil
        CardList {
            Section {
                VStack(alignment: .leading, spacing: 14) {
                    Header(symbol: "flag.fill", color: mission.heist ? Color.pink : .gray, title: store.missionName(mission), sub: "\(store.chapterName(mission)) · " + tr("Mission {n}", ["n": mission.n]), badge: mission.heist ? ("Heist", Color.pink) : nil)
                    Text(tr("Played as {x}.", ["x": store.who(mission)]) + (store.s.spoilers ? "" : " " + tr("The name is hidden; turn on spoilers in Settings to see it.")))
                    Button { store.toggleDone(mission.id) } label: {
                        Label(done ? tr("Done") : tr("Mark done"), systemImage: "checkmark").font(.body.weight(.semibold)).frame(maxWidth: .infinity).frame(height: Size.button)
                            .foregroundStyle(done ? .white : Color.pink).background(done ? Color.pink : Color.softFill, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .listRowBackground(Color.clear).listRowInsets(EdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 4))
            }
            if let at = mission.at.flatMap({ D.places[$0] }) { Section(tr("Starts at")) { PlaceRow(p: at) } }
        }
        .cardChrome()
    }
}

struct CollectibleScreen: View {
    let item: Collectible
    var onTop = true   // false while one of its pins is open over it
    @EnvironmentObject var store: Store
    @EnvironmentObject var model: MapModel
    var body: some View {
        let n = store.found(item), t = store.ticked(item), pins = Finds.sets[item.id] ?? []
        CardList {
            Section {
                VStack(alignment: .leading, spacing: 16) {
                    Header(symbol: "sparkles", color: Color(hex: "#ff9500"), title: item.name, sub: tr("Collectible · {n} in Leonida", ["n": item.total]))
                    Text(item.note)
                    HStack {
                        stepButton("minus", -1)
                        Spacer()
                        (Text("\(n)").font(.system(size: 40, weight: .bold)) + Text(" / \(item.total)").font(.body).foregroundColor(.secondary)).monospacedDigit()
                        Spacer()
                        stepButton("plus", 1)
                    }
                    Bar(n, of: item.total, Color.pink)
                    if let need = item.need { Text(tr("{n} of {t} needed for a 100% save", ["n": need, "t": item.total]) + ". " + (n >= need ? tr("You have enough.") : tr("{n} to go.", ["n": need - n]))).font(.footnote.weight(.semibold)).monospacedDigit() }
                    // ramp jumps were counted with every other stunt until 4.2; that count stays saved under its old id
                    if item.id == "ramp-jumps", let old = store.s.found["stunt-jumps"], old > 0 {
                        Text(tr("You'd counted {n} stunts before they were split into four kinds.", ["n": old])).font(.footnote).foregroundStyle(.secondary)
                    }
                    if pins.isEmpty { Text(tr("We don't have their exact spots yet. Count them here as you find them.")).font(.footnote).foregroundStyle(.secondary) }
                    else { Text(.init((t > 0 && n > t ? tr("{n} ticked on the map; the rest you counted yourself.", ["n": t]) + " " : "") + tr("Tick them off below or on the map.") + " " + tr("Spots from {x}.", ["x": "[GTAVIMap](https://jeanropke.github.io/GTAVIMap/)"]))).font(.footnote).foregroundStyle(.secondary) }
                }
                .listRowBackground(Color.clear).listRowInsets(EdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 4))
            }
            if let cat = D.cats[item.cat] {
                ForEach(D.data.regions) { r in
                    let g = pins.filter { $0.region == r.id }
                    if !g.isEmpty {
                        Section { ForEach(g) { TickRow(p: $0, cat: cat) } } header: {
                            HStack { Text(r.name); Spacer(); Text("\(g.filter { store.s.visited[$0.id] != nil }.count) / \(g.count)").monospacedDigit() }
                        }
                    }
                }
            }
        }
        .cardChrome()
        .onAppear { if onTop && !pins.isEmpty { model.selected = nil; model.hits = nil; model.filter = item.cat; model.zoomTo(pins, bottom: model.size.width < 700 ? 356 : nil) } }
    }
    func stepButton(_ s: String, _ k: Int) -> some View {
        Button { store.step(item, k) } label: {
            Image(systemName: s).font(.title3.bold()).foregroundStyle(Color.pink).frame(width: 52, height: 52).background(Color.softFill, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(k > 0 ? tr("One more") : tr("One fewer"))
    }
}

// one kind of shop: what it's for, a switch to keep it on the map with everything else, and where they all are
struct LayerScreen: View {
    let layer: Layer
    var onTop = true
    @EnvironmentObject var store: Store
    @EnvironmentObject var model: MapModel
    var body: some View {
        let pins = Finds.sets[layer.id] ?? [], cat = D.cats[layer.cat]!
        CardList {
            Section {
                VStack(alignment: .leading, spacing: 14) {
                    Header(symbol: layer.symbol, color: layer.tint, title: layer.name, sub: tr("{n} in Leonida", ["n": layer.total]))
                    Text(layer.note)
                    if layer.tick != nil {
                        let seen = pins.filter { store.s.visited[$0.id] != nil }.count
                        Bar(seen, of: max(1, layer.total), Color.pink)
                        Text(tr("{n} of {t} {done}", ["n": seen, "t": layer.total, "done": Words.many(cat.done)])).font(.footnote).foregroundStyle(.secondary).monospacedDigit()
                    }
                }
                .listRowBackground(Color.clear).listRowInsets(EdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 4))
            }
            Section {
                Toggle(isOn: Binding(get: { store.isOn(layer) }, set: { store.setOn(layer, $0) })) {
                    VStack(alignment: .leading, spacing: 2) { Text(tr("Keep on the map")); Text(tr("Show these along with everything else")).font(.subheadline).foregroundStyle(.secondary) }
                }
                .tint(.green)
            }
            ForEach(D.data.regions) { r in
                let g = pins.filter { $0.region == r.id }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
                if !g.isEmpty {
                    Section { ForEach(g) { p in if layer.tick != nil { TickRow(p: p, cat: cat) } else { PlaceRow(p: p) } } } header: {
                        HStack { Text(r.name); Spacer(); Text("\(layer.tick == nil ? "" : "\(g.filter { store.s.visited[$0.id] != nil }.count) / ")\(g.count)").monospacedDigit() }
                    }
                }
            }
            Section { } footer: { Text(.init(tr("Spots from {x}.", ["x": "[GTAVIMap](https://jeanropke.github.io/GTAVIMap/)"]))) }
        }
        .cardChrome()
        .onAppear { if onTop { model.showShops(layer) } }
    }
}

struct ListScreen: View {
    let cat: Category
    @EnvironmentObject var store: Store
    @EnvironmentObject var model: MapModel
    var body: some View {
        CardList {
            Section {
                VStack(alignment: .leading, spacing: 14) {
                    Header(symbol: cat.symbol, color: cat.tint, title: cat.name, sub: subtitle)
                    if cat.tick != nil {
                        let items = D.counted(cat), hit = items.filter { store.s.visited[$0.id] != nil }.count
                        Bar(hit, of: max(1, items.count), Color.pink)
                        Text(tr("{n} of {t} {done}", ["n": hit, "t": items.count, "done": Words.many(cat.done)])).font(.footnote).foregroundStyle(.secondary).monospacedDigit()
                    }
                }
                .listRowBackground(Color.clear).listRowInsets(EdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 4))
            }
            if let tips = D.data.tips?[cat.id], !tips.isEmpty {
                Section(tr("Tips")) { ForEach(tips, id: \.self) { Text($0).font(.subheadline) } }
            }
            if cat.id == "mission" {
                ForEach(1...5, id: \.self) { ch in
                    let ms = D.data.missions.filter { $0.chapter == ch }
                    Section(store.chapterName(ms[0])) { ForEach(ms) { MissionRow(m: $0) } }
                }
            } else if cat.id == "service" || cat.id == "todo" {
                ForEach(D.data.layerGroups.filter { ($0.todo == true) == (cat.id == "todo") }) { g in Section(g.name) { ForEach(D.kinds(todo: cat.id == "todo", spoilers: store.s.spoilers).filter { $0.group == g.id }) { LayerRow(l: $0) } } }
                if cat.id == "todo", !store.s.spoilers { Section { } footer: { Note(tr("Secrets and easter eggs are hidden. Turn on spoilers in Settings to see them.")) } }
            } else if cat.id == "collectible" {
                Section { ForEach(D.data.collectibles) { CollectibleRow(c: $0) } }
            } else {
                let ticks = cat.tick != nil   // a list to tick off: mapped shops first, then the ones still to place
                let items = D.data.places.filter { $0.cat == cat.id }.sorted { ticks && $0.pinned != $1.pinned ? $0.pinned : $0.name < $1.name }
                ForEach(D.data.regions) { r in
                    let g = items.filter { $0.region == r.id }
                    if !g.isEmpty {
                        Section { ForEach(g) { row($0) } } header: {
                            HStack { Text(r.name); if ticks { Spacer(); Text("\(g.filter { store.s.visited[$0.id] != nil }.count) / \(g.count)").monospacedDigit() } }
                        }
                    }
                }
                let un = items.filter { $0.region == nil }
                if !un.isEmpty { Section(tr("Not placed yet")) { ForEach(un) { row($0) } } }
            }
        }
        .cardChrome()
        .onAppear { if D.pinned.contains(where: { $0.cat == cat.id }) { model.filter = cat.id; model.zoomTo(D.pinned.filter { $0.cat == cat.id }) } }
    }
    @ViewBuilder func row(_ p: Place) -> some View { if cat.tick != nil { TickRow(p: p, cat: cat) } else { PlaceRow(p: p) } }
    var subtitle: String {
        cat.id == "mission" ? tr("{n} of {t} done", ["n": D.data.missions.filter { store.s.done[$0.id] != nil }.count, "t": D.data.missions.count])
            : ["service", "todo"].contains(cat.id) ? tr("{n} in Leonida", ["n": D.kinds(todo: cat.id == "todo", spoilers: store.s.spoilers).reduce(0) { $0 + $1.total }.formatted()])
            : cat.id == "collectible" ? tr("{n} sets", ["n": D.data.collectibles.count]) : tr("{n} in Leonida", ["n": D.data.places.filter { $0.cat == cat.id }.count])
    }
}

// Every category on the map with its count, how many you've visited, and a switch. Show all / Hide all on top.
struct LayersScreen: View {
    @EnvironmentObject var store: Store
    var on: Int { D.data.layers.filter { store.isOn($0) && (store.s.spoilers || $0.spoiler != true) }.count }
    var cats: [Category] { D.data.categories.filter { c in c.id != "people" && c.id != "vehicle" && D.pinned.contains { $0.cat == c.id } } }
    var body: some View {
        CardList {
            Section {
                VStack(alignment: .leading, spacing: 14) {
                    Header(symbol: "square.3.layers.3d", color: Color.pink, title: tr("Layers"), sub: tr(on > 1 ? "{n} of {t} categories and {m} extras on the map" : on > 0 ? "{n} of {t} categories and {m} extra on the map" : "{n} of {t} categories on the map", ["n": cats.filter { !store.s.hidden.contains($0.id) }.count, "t": cats.count, "m": on]))
                    HStack(spacing: 8) {
                        wide(tr("Show all")) { store.s.hidden = [] }
                        wide(tr("Hide all")) { store.s.hidden = cats.map(\.id); store.s.on = [] }
                    }
                }
                .listRowBackground(Color.clear).listRowInsets(EdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 4))
            }
            Section {
                ForEach(cats) { c in
                    let items = D.counted(c), seen = items.filter { store.s.visited[$0.id] != nil }.count
                    Toggle(isOn: Binding(get: { !store.s.hidden.contains(c.id) }, set: { on in
                        if on { store.s.hidden.removeAll { $0 == c.id } } else { store.s.hidden.append(c.id) }
                    })) {
                        HStack(spacing: 12) {
                            Badge(symbol: c.symbol, color: store.s.hidden.contains(c.id) ? Color.gray.opacity(0.5) : c.tint)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(c.name).foregroundStyle(store.s.hidden.contains(c.id) ? .secondary : .primary)
                                HStack(spacing: 8) {
                                    Bar(seen, of: max(1, items.count), c.tint).frame(maxWidth: 110)
                                    Text("\(seen) / \(items.count) \(Words.many(c.done))").font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
                                }
                            }
                        }
                    }
                    .tint(.green)
                }
            } header: { Text(tr("Categories")) }
            ForEach(D.data.layerGroups) { g in
                Section {
                    ForEach(D.kinds(todo: g.todo == true, spoilers: store.s.spoilers).filter { $0.group == g.id }) { l in
                        Toggle(isOn: Binding(get: { store.isOn(l) }, set: { store.setOn(l, $0) })) {
                            HStack(spacing: 12) {
                                Badge(symbol: l.symbol, color: store.isOn(l) ? l.tint : Color.gray.opacity(0.5))
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(l.name).foregroundStyle(store.isOn(l) ? .primary : .secondary)
                                    Text(tr("{n} in Leonida", ["n": l.total])).font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
                                }
                            }
                        }
                        .tint(.green)
                    }
                } header: { Text(g.name) } footer: { if g.id == D.data.layerGroups.last?.id { Note(tr("Shops and things to do show once you zoom in. Characters and vehicles show from their chips.")) } }
            }
        }
        .cardChrome()
    }
    func wide(_ t: String, _ f: @escaping () -> Void) -> some View {
        Button(action: f) { Text(t).font(.body.weight(.semibold)).frame(maxWidth: .infinity).frame(height: Size.button).foregroundStyle(Color.pink).background(Color.softFill, in: Capsule()) }
            .buttonStyle(.plain)
    }
}

// your own pin: name, note, delete
struct PinScreen: View {
    let id: String
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var store: Store
    @EnvironmentObject var model: MapModel
    var index: Int? { store.s.pins?.firstIndex { $0.id == id } }
    var body: some View {
        if let i = index, let pins = store.s.pins {
            CardList {
                Section {
                    Header(symbol: pins[i].from == nil ? "mappin" : "flag.fill", color: Color.pink, title: pins[i].name, sub: pins[i].from.map(Errand.sentBy) ?? tr("Your pin"))
                        .listRowBackground(Color.clear).listRowInsets(EdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 4))
                }
                Section {
                    TextField(tr("Name"), text: Binding(get: { index.flatMap { store.s.pins?[$0].name } ?? "" }, set: { v in if let i = index { store.s.pins?[i].name = v.isEmpty ? tr("My pin") : v } }))
                    TextField(tr("A note: what's here, what to come back for"), text: Binding(get: { index.flatMap { store.s.pins?[$0].note } ?? "" }, set: { v in if let i = index { store.s.pins?[i].note = v } }), axis: .vertical).lineLimit(3...6)
                } footer: { Note(tr("Only you see your pins.") + " " + tr("Sign in to keep them on every device.")) }
                Section {
                    if pins[i].from != nil {
                        let done = store.s.visited[id] != nil
                        Button { store.toggleVisited(id); Haptics.tap() } label: {
                            Label(done ? tr("Mission passed") : tr("Mark done"), systemImage: "checkmark").font(.body.weight(.semibold)).frame(maxWidth: .infinity).frame(height: Size.button)
                                .foregroundStyle(done ? .white : Color.pink).background(done ? Color.pink : Color.softFill, in: Capsule())
                        }
                        .buttonStyle(.plain).listRowBackground(Color.clear).listRowInsets(EdgeInsets())
                    } else {
                        RowLink(value: Route.send(id)) { Label(tr("Send as a mission"), systemImage: "paperplane.fill") }
                    }
                }
                NearbySection(at: CGPoint(x: pins[i].x, y: pins[i].y), count: 5)
                TodoSection(at: CGPoint(x: pins[i].x, y: pins[i].y))
                HandySection(at: CGPoint(x: pins[i].x, y: pins[i].y))
                Section {
                    Button(tr("Delete pin"), role: .destructive) { store.s.visited[id] = nil; store.s.pins?.remove(at: i); model.route = nil; model.selected = nil }
                }
            }
            .cardChrome()
        } else {   // deleted, here or on another device
            Color.clear.onAppear { if model.route == .pin(id) { model.route = nil; model.selected = nil } else { dismiss() } }
        }
    }
}
