import SwiftUI

// The Mac app: a sidebar for regions and categories, the map, and one panel of cards beside it. Same data, screens and
// account as the iPhone app.
@main
struct FlamingoMacApp: App {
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
                .tint(.pink)
        }
        .defaultSize(width: 1180, height: 760)
        .commands { commands }
        Settings {
            SettingsView()
                .environmentObject(store).environmentObject(account)
                .frame(width: 520, height: 640)
                .preferredColorScheme(store.scheme)
                .tint(.pink)
        }
    }

    @CommandsBuilder private var commands: some Commands {
        CommandGroup(after: .textEditing) {
            Button("Find a Place…") { ui.show(.search, model) }.keyboardShortcut("f")
        }
        CommandGroup(before: .sidebar) {
            Button("Map") { ui.pick(.map, model) }.keyboardShortcut("1")
            Button("Story") { ui.pick(.story, model) }.keyboardShortcut("2")
            Button("What's Left") { ui.pick(.left, model) }.keyboardShortcut("3")
            Divider()
            Button("Zoom In") { model.zoom(1.6, at: model.middle) }.keyboardShortcut("+").disabled(ui.side == .story)
            Button("Zoom Out") { model.zoom(1 / 1.6, at: model.middle) }.keyboardShortcut("-").disabled(ui.side == .story)
            Button("Show All of Leonida") { ui.showAll(model) }.keyboardShortcut("0")
            Button("Choose Layers…") { ui.show(.layers, model) }.keyboardShortcut("l")
            Divider()
        }
        CommandGroup(replacing: .help) {
            Link("Flamingo on the Web", destination: URL(string: "https://flamingo.jaybulb.com")!)
            Link("Report a Wrong Pin", destination: URL(string: "mailto:info@jaybulb.com?subject=Flamingo%20map")!)
        }
    }
}

// What the sidebar has picked.
@MainActor
final class MacUI: ObservableObject {
    enum Side: Hashable { case map, story, left, region(String), cat(String) }
    @Published var side: Side? = .map

    func pick(_ s: Side, _ model: MapModel) {
        side = s
        model.filter = nil
        switch s {
        case .map: model.route = nil; model.selected = nil; model.hits = nil; model.go(model.fit())
        case .story: model.route = nil; model.selected = nil
        case .left: model.open(.left)
        case .region(let id): model.open(.region(id))
        case .cat(let id):
            model.open(.list(id)); model.filter = id
            model.zoomTo(D.pinned.filter { $0.cat == id })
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
    static let panel: CGFloat = 360

    var body: some View {
        NavigationSplitView {
            Sidebar().navigationSplitViewColumnWidth(min: 200, ideal: 230, max: 300)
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
                        SheetRoot(start: r).id(r.id).frame(width: Self.panel).background(Color.page)
                    }
                }
                if ui.side == .story { StoryView(openLeft: { ui.pick(.left, model) }).background(Color.page) }
            }
            .navigationTitle(ui.side == .story ? "Story" : "Leonida")
            .toolbar {
                ToolbarItemGroup(placement: .primaryAction) {
                    Button { ui.showAll(model) } label: { Label("Show all of Leonida", systemImage: "arrow.up.left.and.arrow.down.right") }.help("Show all of Leonida")
                    Button { ui.show(.layers, model) } label: { Label("Layers", systemImage: "square.3.layers.3d") }.help("Choose what shows on the map")
                    Button { ui.show(.search, model) } label: { Label("Search", systemImage: "magnifyingglass") }.help("Find any place, mission or collectible")
                }
            }
        }
        .frame(minWidth: 900, minHeight: 560)
        .onAppear(perform: qa)
    }

    private var hint: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Welcome to Leonida").font(.title3.bold())
            ForEach([("map", "Pick a region on the left, or click a pin for its card."), ("hand.draw", "Scroll to move, pinch to zoom, right-click to drop your own pin."), ("checklist", "Story tracks your run. Type your save % to jump in.")], id: \.0) { sym, text in
                HStack(alignment: .top, spacing: 12) { Image(systemName: sym).foregroundStyle(Color.pink).frame(width: 22); Text(text).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
            }
            HStack { Spacer(); Button("Got it") { withAnimation { store.s.hinted = true } }.buttonStyle(.borderedProminent).controlSize(.large).keyboardShortcut(.defaultAction) }
        }
        .padding(20).frame(width: 380)
        .glass(RoundedRectangle(cornerRadius: 20, style: .continuous), interactive: false)
    }

    // QA hooks for screenshots: -qaSide story|left|region/<id>|cat/<id>, -qaRoute place/<id>, -qaZoom <x>,<y>,<factor>, -qaSettings, -qaShot <name.png>
    private func qa() {
        let a = ProcessInfo.processInfo.arguments
        func arg(_ k: String) -> String? { a.firstIndex(of: k).flatMap { a.indices.contains($0 + 1) ? a[$0 + 1] : nil } }
        guard store.isQA else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            if let s = arg("-qaSide")?.split(separator: "/").map(String.init) {
                switch s[0] { case "story": ui.pick(.story, model); case "left": ui.pick(.left, model); case "region": ui.pick(.region(s[1]), model); case "cat": ui.pick(.cat(s[1]), model); default: break }
            }
            if let r = arg("-qaRoute")?.split(separator: "/").map(String.init) {
                switch r[0] { case "search": ui.show(.search, model); case "layers": ui.show(.layers, model); case "place": ui.show(.place(r[1]), model); case "trip": ui.show(.trip(r[1]), model); default: break }
            }
            if let z = arg("-qaZoom")?.split(separator: ",").compactMap({ Double($0) }), z.count == 3 {
                let s = model.fitS * z[2]
                model.go(Cam(s: s, x: model.size.width / 2 - z[0] * s, y: model.size.height / 2 - z[1] * s), animated: false)
            }
        }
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
                Label("Map", systemImage: "map").tag(MacUI.Side.map)
                Label("Story", systemImage: "checklist").badge(Text("\(D.data.missions.filter { store.s.done[$0.id] != nil }.count)/\(D.data.missions.count)")).tag(MacUI.Side.story)
                Label("What's left", systemImage: "circle.dashed").tag(MacUI.Side.left)
            }
            Section("Regions") {
                ForEach(D.data.regions) { r in
                    let spots = D.data.places.filter { $0.region == r.id && $0.cat != "people" }
                    Label { Text(r.name) } icon: { Image(systemName: "map.fill").foregroundStyle(r.tint) }
                        .badge(count(spots)).tag(MacUI.Side.region(r.id))
                }
            }
            Section("Places") {
                ForEach(Chips.ids.compactMap { D.cats[$0] }) { c in
                    Label { Text(c.shortName) } icon: { Image(systemName: c.symbol).foregroundStyle(c.tint) }
                        .badge(count(D.data.places.filter { $0.cat == c.id })).tag(MacUI.Side.cat(c.id))
                }
            }
        }
        .listStyle(.sidebar)
    }
    private func count(_ ps: [Place]) -> Text {
        let seen = ps.filter { store.s.visited[$0.id] != nil }.count
        return Text(seen > 0 ? "\(seen)/\(ps.count)" : "\(ps.count)").monospacedDigit()
    }
}
