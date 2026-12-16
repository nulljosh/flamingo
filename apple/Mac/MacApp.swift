import SwiftUI

// The Mac app: a sidebar for regions and categories, the map, and one panel of cards beside it. Same data, screens and
// account as the iPhone app.
final class MacDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ app: NSApplication) -> Bool { true }
}

@main
struct FlamingoMacApp: App {
    @NSApplicationDelegateAdaptor(MacDelegate.self) private var delegate
    @StateObject private var store = Store()
    @StateObject private var model = MapModel()
    @StateObject private var account = Account()
    @StateObject private var ui = MacUI()
    @Environment(\.scenePhase) private var phase
    var body: some Scene {
        Window("Flamingo", id: "map") {
            MacRoot()
                .environmentObject(store).environmentObject(model).environmentObject(account).environmentObject(ui)
                .onAppear { store.account = account; account.store = store; Task { await account.pull() } }
                // coming back to the app: take what other devices changed before this one pushes anything
                .onChange(of: phase) { p in if p == .active { Task { await account.pull() } } }
                .preferredColorScheme(store.scheme)
                .tint(Color.pink)
        }
        .defaultSize(width: 1180, height: 760)
        .commands { commands }
        Settings {
            SettingsView()
                .environmentObject(store).environmentObject(account)
                .frame(width: 520, height: 640)
                .preferredColorScheme(store.scheme)
                .tint(Color.pink)
        }
    }

    @CommandsBuilder private var commands: some Commands {
        CommandGroup(after: .textEditing) {
            Button(tr("Find a Place…")) { ui.show(.search, model) }.keyboardShortcut("f")
        }
        CommandGroup(before: .sidebar) {
            Button(tr("Map")) { ui.pick(.map, model) }.keyboardShortcut("1")
            Button(tr("Story")) { ui.pick(.story, model) }.keyboardShortcut("2")
            Button(tr("What's Left")) { ui.pick(.left, model) }.keyboardShortcut("3")
            Divider()
            Button(tr("Zoom In")) { model.zoom(1.6, at: model.middle) }.keyboardShortcut("+").disabled(ui.side == .story)
            Button(tr("Zoom Out")) { model.zoom(1 / 1.6, at: model.middle) }.keyboardShortcut("-").disabled(ui.side == .story)
            Button(tr("Show All of Leonida")) { ui.showAll(model) }.keyboardShortcut("0")
            Button(tr("Choose Layers…")) { ui.show(.layers, model) }.keyboardShortcut("l")
            Divider()
        }
        CommandGroup(replacing: .help) {
            Link(tr("Flamingo on the Web"), destination: URL(string: "https://flamingo.jaybulb.com")!)
            Link(tr("Report a Wrong Pin"), destination: URL(string: "mailto:info@jaybulb.com?subject=Flamingo%20map")!)
        }
    }
}

// What the sidebar has picked.
@MainActor
final class MacUI: ObservableObject {
    enum Side: Hashable { case map, story, left, hundred, region(String), cat(String) }
    static let cats = D.data.categories.filter { !["mission", "collectible"].contains($0.id) }.sorted { (Chips.ids.firstIndex(of: $0.id) ?? 99) < (Chips.ids.firstIndex(of: $1.id) ?? 99) }
    @Published var side: Side? = .map

    func pick(_ s: Side, _ model: MapModel) {
        side = s
        model.filter = nil
        switch s {
        case .map: model.route = nil; model.selected = nil; model.hits = nil; model.go(model.fit())
        case .story: model.route = nil; model.selected = nil
        case .left: model.open(.left)
        case .hundred: model.open(.hundred)
        case .region(let id): model.open(.region(id))
        case .cat(let id):
            model.open(.list(id))
            if D.pinned.contains(where: { $0.cat == id }) { model.filter = id }
        }
    }
    // the sidebar follows the card that's open, however it was opened
    func follow(_ r: Route?, _ model: MapModel) {
        switch r {
        case .region(let id): side = .region(id)
        case .list(let id) where id != "mission": side = .cat(id)
        case .collectible: side = .cat("collectible")
        case .layer(let id): side = .cat(D.layers[id]?.todo == true ? "todo" : "service")
        case .place(let id) where D.places[id]?.set != nil: if let set = D.places[id]?.set, D.layers[set] == nil { side = .cat("collectible") }
        case .left: side = .left
        case .hundred: side = .hundred
        case nil: if side != .story { side = .map; model.filter = nil }
        default: break
        }
    }
    // a card on the map, whatever the sidebar shows
    func show(_ r: Route, _ model: MapModel) { if side != .map { side = .map }; model.filter = nil; model.open(r) }
    func showAll(_ model: MapModel) { if side == .story { side = .map }; model.go(model.fit()) }
}

extension MapModel { var middle: CGPoint { CGPoint(x: size.width / 2, y: size.height / 2) } }

struct MacRoot: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var model: MapModel
    @EnvironmentObject var ui: MacUI

    var body: some View {
        NavigationSplitView {
            Sidebar().navigationSplitViewColumnWidth(min: 220, ideal: 256, max: 320)
        } detail: {
            ZStack {
                HStack(spacing: 0) {
                    ZStack(alignment: .bottom) {
                        MapScreen()
                        if store.s.hinted != true && (!store.isQA || ProcessInfo.processInfo.arguments.contains("-qaHint")) { hint.padding(.bottom, 24) }
                    }
                    .clipped()
                    if let r = model.route {
                        Divider()
                        SheetRoot(start: r, filter: model.filter).id(r.id).frame(width: MapModel.panel - 1).background(Color.page)
                    }
                }
                if ui.side == .story { StoryView(openLeft: { ui.pick(.left, model) }, openHundred: { ui.pick(.hundred, model) }).background(Color.page) }
            }
            .navigationTitle(ui.side == .story ? tr("Story") : "Leonida")
            .toolbar {
                ToolbarItemGroup(placement: .primaryAction) {
                    Button { ui.showAll(model) } label: { Label(tr("Show all of Leonida"), systemImage: "arrow.up.left.and.arrow.down.right") }.help(tr("Show all of Leonida"))
                    Button { ui.show(.layers, model) } label: { Label { Text(tr("Layers")) } icon: { Glyph("layers", 18) } }.help(tr("Choose what shows on the map"))
                    Button { ui.show(.search, model) } label: { Label { Text(tr("Search")) } icon: { Glyph("search", 18) } }.help(tr("Find any place, mission or collectible"))
                }
            }
        }
        .frame(minWidth: 900, minHeight: 560)
        .toolbarBackground(Color.page, for: .windowToolbar).toolbarBackground(.visible, for: .windowToolbar)
        .onChange(of: model.route) { ui.follow($0, model) }
        .onAppear(perform: qa)
    }

    private var hint: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(tr("Welcome to Leonida")).font(.title3.bold())
            ForEach([("map", tr("Pick a region on the left, or click a pin for its card.")), ("pin", tr("Scroll to move, pinch to zoom, right-click to drop your own pin.")), ("story", tr("Story tracks your run. Type your save % to jump in."))], id: \.0) { sym, text in
                HStack(alignment: .top, spacing: 12) { Glyph(sym, 22).foregroundStyle(Color.pink); Text(text).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
            }
            HStack { Spacer(); Button(tr("Got it")) { withAnimation { store.s.hinted = true } }.buttonStyle(.borderedProminent).controlSize(.large).keyboardShortcut(.defaultAction) }
        }
        .padding(20).frame(width: 380)
        .glass(RoundedRectangle(cornerRadius: 20, style: .continuous), interactive: false)
    }

    // QA hooks for screenshots: -qaSide story|left|hundred|region/<id>|cat/<id>, -qaRoute place/<id>, -qaZoom <x>,<y>,<factor>, -qaSettings, -qaShot <name.png>
    private func qa() {
        let a = ProcessInfo.processInfo.arguments
        func arg(_ k: String) -> String? { a.firstIndex(of: k).flatMap { a.indices.contains($0 + 1) ? a[$0 + 1] : nil } }
        guard store.isQA else { return }
        #if DEBUG
        if a.contains("-qaWidget") { Shot.widgets(store); NSApp.terminate(nil); return }
        if a.contains("-qaDrive") { Drive(model: model, ui: ui, store: store).start(); return }
        #endif
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            if let s = arg("-qaSide")?.split(separator: "/").map(String.init) {
                switch s[0] { case "story": ui.pick(.story, model); case "left": ui.pick(.left, model); case "hundred": ui.pick(.hundred, model); case "region": ui.pick(.region(s[1]), model); case "cat": ui.pick(.cat(s[1]), model); default: break }
            }
            if let r = arg("-qaRoute")?.split(separator: "/").map(String.init) {
                switch r[0] { case "search": ui.show(.search, model); case "layers": ui.show(.layers, model); case "place": ui.show(.place(r[1]), model); case "trip": ui.show(.trip(r[1]), model); case "collectible": ui.show(.collectible(r[1]), model); case "layer": ui.show(.layer(r[1]), model); default: break }
            }
            if let z = arg("-qaZoom")?.split(separator: ",").compactMap({ Double($0) }), z.count == 3 {
                let s = model.fitS * z[2]
                model.go(Cam(s: s, x: model.size.width / 2 - z[0] * s, y: model.size.height / 2 - z[1] * s), animated: false)
            }
        }
        if a.contains("-qaFront") { NSApp.activate(ignoringOtherApps: true) }   // only where nobody is using the Mac
        #if DEBUG
        if arg("-qaShot") != nil, !a.contains("-qaFront") { DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { Shot.lookActive() } }   // once the window is there
        #endif
        if a.contains("-qaSettings") { DispatchQueue.main.asyncAfter(deadline: .now() + 1) { Shot.openSettings() } }
        if let out = arg("-qaShot") { DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) { Shot.save(out); NSApp.terminate(nil) } }
    }
}

struct Sidebar: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var model: MapModel
    @EnvironmentObject var ui: MacUI
    var body: some View {
        List(selection: Binding(get: { ui.side }, set: { if let s = $0 { ui.pick(s, model) } })) {
            Section {
                Label { Text(tr("Map")) } icon: { Glyph("map", 18) }.tag(MacUI.Side.map)
                Label { Text(tr("Story")) } icon: { Glyph("story", 18) }.badge(Text("\(D.data.missions.filter { store.s.done[$0.id] != nil }.count)/\(D.data.missions.count)")).tag(MacUI.Side.story)
                Label { Text(tr("Collectibles")) } icon: { Glyph("collectible", 18) }.badge(Text("\(D.data.collectibles.reduce(0) { $0 + store.found($1) })/\(D.data.collectibles.reduce(0) { $0 + $1.total })")).tag(MacUI.Side.cat("collectible"))
                Label { Text(tr("Things to do")) } icon: { Glyph("todo", 18) }.badge(Text(D.kinds(todo: true, spoilers: store.s.spoilers).reduce(0) { $0 + $1.total }.formatted())).tag(MacUI.Side.cat("todo"))
                Label { Text(tr("Shops & services")) } icon: { Glyph("service", 18) }.badge(Text(D.kinds(todo: false, spoilers: true).reduce(0) { $0 + $1.total }.formatted())).tag(MacUI.Side.cat("service"))
                Label { Text(tr("Your 100%")) } icon: { Glyph("trophy", 18) }.badge(Text(store.percent + "%")).tag(MacUI.Side.hundred)
                Label { Text(tr("What's left")) } icon: { Glyph("left", 18) }.tag(MacUI.Side.left)
            }
            Section(tr("Regions")) {
                ForEach(D.data.regions) { r in
                    let spots = D.data.places.filter { $0.region == r.id && $0.cat != "people" }
                    Label { Text(r.short) } icon: { Badge(symbol: "region", color: r.tint, size: 19) }
                        .badge(count(spots)).tag(MacUI.Side.region(r.id))
                }
            }
            Section(tr("Places")) {
                ForEach(MacUI.cats) { c in
                    Label { Text(c.shortName) } icon: { Badge(symbol: c.symbol, color: c.tint, size: 19) }
                        .badge(count(D.data.places.filter { $0.cat == c.id })).tag(MacUI.Side.cat(c.id))
                }
            }
        }
        .listStyle(.sidebar)
        .scrollContentBackground(.hidden).background(Color.page)   // our cool grey, not the wallpaper's tint
    }
    private func count(_ ps: [Place]) -> Text {
        let seen = ps.filter { store.s.visited[$0.id] != nil }.count
        return Text(seen > 0 ? "\(seen)/\(ps.count)" : "\(ps.count)").monospacedDigit()
    }
}
