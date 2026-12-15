import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var store: Store
    @State private var confirmReset = false
    var body: some View {
        NavigationStack {
            Form {
                AccountSection()
                Section(tr("Progress")) {
                    let spots = D.data.places.filter { $0.cat != "people" }
                    HStack(spacing: 8) {
                        stat(spots.filter { store.s.visited[$0.id] != nil }.count, spots.count, tr("Places visited"))
                        stat(D.data.missions.filter { store.s.done[$0.id] != nil }.count, D.data.missions.count, tr("Missions done"))
                        stat(D.data.collectibles.reduce(0) { $0 + store.found($1) }, D.data.collectibles.reduce(0) { $0 + $1.total }, tr("Collectibles"))
                    }
                    .listRowBackground(Color.clear).listRowInsets(EdgeInsets())
                }
                Section(tr("Appearance")) {
                    Picker(tr("Appearance"), selection: $store.s.theme) {
                        Text(tr("System")).tag("system"); Text(tr("Light")).tag("light"); Text(tr("Dark")).tag("dark")
                    }
                    .pickerStyle(.segmented).labelsHidden()
                }
                Section(tr("Map")) {
                    Toggle(isOn: $store.s.labels) { row(tr("Place names"), tr("Show names next to pins when zoomed in")) }
                    Toggle(isOn: $store.s.regions) { row(tr("Region colours"), tr("Tint each of the six regions in its own colour")) }
                    Toggle(isOn: Binding(get: { store.s.contrast ?? false }, set: { store.s.contrast = $0 })) { row(tr("Black and white pins"), tr("Told apart by shape, not colour. Finished ones turn white.")) }
                    Toggle(isOn: $store.s.cluster) { row(tr("Group nearby pins"), tr("Merge pins that overlap into a count")) }
                    Toggle(tr("Hide visited places"), isOn: $store.s.hideVisited)
                }
                Section {
                    ForEach(D.data.categories.filter { c in c.id != "people" && c.id != "vehicle" && D.pinned.contains { $0.cat == c.id } }) { c in
                        Toggle(isOn: Binding(get: { !store.s.hidden.contains(c.id) }, set: { on in
                            if on { store.s.hidden.removeAll { $0 == c.id } } else { store.s.hidden.append(c.id) }
                        })) { HStack(spacing: 12) { Badge(symbol: c.symbol, color: c.tint, size: 30); Text(c.name) } }
                    }
                } header: { Text(tr("Show on the map")) } footer: { Note(tr("Characters and vehicles show from their chips, or on the place they belong to.")) }
                Section { Toggle(isOn: $store.s.spoilers) { row(tr("Show mission names and secrets"), tr("Off until you've played them")) } } header: { Text(tr("Spoilers")) }
                Section {
                    ShareLink(item: exportURL()) { Text(tr("Export progress")) }
                    Button(role: .destructive) { confirmReset = true } label: { Text(tr("Reset progress")) }
                        .confirmationDialog(tr("Reset all progress?"), isPresented: $confirmReset, titleVisibility: .visible) {
                            Button(tr("Reset progress"), role: .destructive) { store.reset() }
                        } message: { Text(tr("Visited places, finished missions and collectible counts are cleared.")) }
                } header: { Text(tr("Data")) } footer: { Note(tr("Progress stays on this device unless you sign in; then it syncs to your account at api.jaybulb.com. Nothing else is collected.")) }
                Section {
                    LabeledContent(tr("Version"), value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0")
                    LabeledContent(tr("Map data"), value: D.data.updated)
                    Link(tr("Source code"), destination: URL(string: "https://github.com/nulljosh/flamingo")!)
                    Link(tr("Map data: {x}", ["x": "GTADB (CC BY 4.0)"]), destination: URL(string: "https://map.gtadb.org")!)
                    Link(tr("Report a wrong pin"), destination: URL(string: "mailto:info@jaybulb.com?subject=Flamingo%20map")!)
                } header: { Text(tr("About")) } footer: {
                    Note([D.data.disclaimer, tr("Grand Theft Auto is a trademark of Take-Two Interactive."), tr("Place names come from the game, its trailers and Rockstar's site, checked against community maps."),
                          tr("Coastline and many pin positions: {x} map tiles and landmarks ({y}), traced and simplified.", ["x": "GTADB", "y": "CC BY 4.0, map.gtadb.org"]), tr("Collectible, shop and activity positions: {x}.", ["x": "GTAVIMap"])].joined(separator: " "))
                }
                #if os(iOS)
                Color.clear.frame(height: 60).listRowBackground(Color.clear)   // room for the dock
                #endif
            }
            .readableColumn()
            .navigationTitle(tr("Settings"))
        }
    }
    func row(_ t: String, _ s: String) -> some View { VStack(alignment: .leading, spacing: 2) { Text(t); Text(s).font(.subheadline).foregroundStyle(.secondary) } }
    func stat(_ n: Int, _ of: Int, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            (Text("\(n)").font(.system(size: 26, weight: .bold)) + Text(" / \(of)").font(.subheadline).foregroundColor(.secondary)).monospacedDigit()
            Text(label).font(.footnote).foregroundStyle(.secondary)
            Bar(n, of: max(1, of), Color.pink).padding(.top, 4)
        }
        .padding(Size.phone ? 14 : 10).frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.card, in: RoundedRectangle(cornerRadius: Size.phone ? 20 : 8, style: .continuous))
    }
    func exportURL() -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("flamingo-progress.json")
        let pins: [[String: Any]] = (store.s.pins ?? []).map { ["id": $0.id, "name": $0.name, "note": $0.note, "x": $0.x, "y": $0.y, "at": $0.at] }
        let body: [String: Any] = ["app": "flamingo", "exported": ISO8601DateFormatter().string(from: Date()), "visited": store.s.visited, "done": store.s.done, "found": store.s.found, "savePct": store.s.savePct ?? "", "saved": store.s.fav ?? [:], "pins": pins]
        if let d = try? JSONSerialization.data(withJSONObject: body, options: [.prettyPrinted, .sortedKeys]) { try? d.write(to: url) }
        return url
    }
}
