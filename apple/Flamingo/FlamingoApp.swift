import SwiftUI

@main
struct FlamingoApp: App {
    @StateObject private var store = Store()
    @StateObject private var model = MapModel()
    @StateObject private var account = Account()
    @Environment(\.scenePhase) private var phase
    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(model)
                .environmentObject(account)
                .onAppear { store.account = account; account.store = store; Task { await account.pull() }; Little.Progress.share(store) }
                .onOpenURL { u in   // a tap on the widget: flamingo://place/<id>
                    if u.host == "place", D.places[u.lastPathComponent] != nil { model.wanted = u.lastPathComponent }
                }
                // coming back to the app: take what other devices changed before this one pushes anything
                .onChange(of: phase) { _, p in if p == .active { Task { await account.pull() } } }
                .preferredColorScheme(store.scheme)
                .tint(Color.pink)
        }
    }
}

enum Tab { case map, story, settings }

// Two tabs and a search button in a floating glass dock, as on iOS 26. The sheet holds search and details.
struct RootView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var model: MapModel
    @EnvironmentObject var account: Account
    @Environment(\.horizontalSizeClass) private var hsize
    @State private var tab: Tab = .map
    @Namespace private var ns
    // a phone's card keeps showing its page while it slides away
    @State private var leaving: Route?
    private var shown: Route? { model.route ?? (hsize == .regular ? nil : leaving) }

    var body: some View {
        ZStack(alignment: .bottom) {
            MapScreen()
                .inspector(isPresented: Binding(get: { model.route != nil && tab == .map }, set: { if !$0 { model.route = nil; model.selected = nil } })) {
                    if let r = shown {
                        SheetRoot(start: r, filter: model.filter).id(r.id)
                            .background(GeometryReader { g in
                                let h = hsize == .regular ? 0 : g.size.height + g.safeAreaInsets.bottom   // a column beside the map covers none of it
                                Color.clear.onAppear { model.sheetInset = h }.onChange(of: h) { _, h in model.sheetInset = h }
                            })
                            .presentationDetents([.height(340), .medium, .large], selection: detent)
                            .presentationBackgroundInteraction(.enabled(upThrough: .medium))
                            .presentationBackground(.regularMaterial)
                            .inspectorColumnWidth(min: 340, ideal: 380, max: 440)
                    }
                }
                .ignoresSafeArea(.container, edges: .bottom)
                .onChange(of: model.route) { _, now in
                    if let now { leaving = now } else { DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { if model.route == nil { leaving = nil } } }
                }
            if tab == .story { StoryView(openLeft: { tab = .map; model.open(.left) }, openHundred: { tab = .map; model.open(.hundred) }).transition(.opacity) }
            if tab == .settings { SettingsView().transition(.opacity) }
            if tab == .map && store.s.hinted != true && (!store.isQA || ProcessInfo.processInfo.arguments.contains("-qaHint")) { hint.padding(.bottom, 92).padding(.trailing, inspectorInset).transition(.move(edge: .bottom).combined(with: .opacity)) }
            dock.padding(.bottom, 8).padding(.trailing, inspectorInset)
        }
        .background(Color.mode("#c2e7ee", "#07202a").ignoresSafeArea())
        .animation(.easeInOut(duration: 0.22), value: tab)
        .animation(.easeInOut(duration: 0.22), value: inspectorInset)
        .onAppear(perform: qa)
        .onChange(of: model.wanted, initial: true) { _, id in
            guard let id else { return }
            model.wanted = nil; tab = .map
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { model.open(.place(id)) }   // once the map knows its size
        }
    }

    // iPad: the inspector column takes the right edge, so centre the dock in the map column beside it
    private var inspectorInset: CGFloat { hsize == .regular && tab == .map && model.route != nil ? 380 : 0 }

    @State private var detentValue: PresentationDetent = .height(340)
    private var detent: Binding<PresentationDetent> {
        Binding(get: { shown == .search ? (model.peek ? .height(340) : .large) : detentValue },
                set: { d in if shown == .search { model.peek = d != .large } else { detentValue = d } })
    }

    // first run: three hints in one card, once
    private var hint: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(tr("Welcome to Leonida")).font(.title3.bold())
            ForEach([("map", tr("Tap a region to zoom in. Tap a pin for its card.")), ("search", tr("Search finds any place, mission or collectible.")), ("story", tr("Story tracks your run. Type your save % to jump in."))], id: \.0) { sym, text in
                HStack(alignment: .top, spacing: 12) { Glyph(sym, 22).foregroundStyle(Color.pink); Text(text).font(.subheadline).foregroundStyle(.secondary) }
            }
            Button { withAnimation { store.s.hinted = true } } label: { Text(tr("Got it")).font(.body.weight(.semibold)).frame(maxWidth: .infinity).frame(height: 48).foregroundStyle(.white).background(Color.pinkFill, in: Capsule()) }
                .buttonStyle(.plain)
        }
        .padding(20)
        .frame(maxWidth: 360)
        .glass(RoundedRectangle(cornerRadius: 28, style: .continuous), interactive: false)
        .padding(.horizontal, 16)
    }
    private var dock: some View {
        HStack(spacing: 12) {
            Spacer(minLength: 0)
            HStack(spacing: 0) {
                tabButton(.map, tr("Map"), "map")
                tabButton(.story, tr("Story"), "story")
                tabButton(.settings, tr("Settings"), "settings")
            }
            .padding(4)
            .glass(Capsule())
            if tab == .map {
                Button { model.open(.search) } label: {
                    Glyph("search", 26).foregroundStyle(.primary).frame(width: 64, height: 64)
                }
                .buttonStyle(.plain)
                .glass(Circle())
                .accessibilityLabel(tr("Search"))
                .transition(.scale.combined(with: .opacity))
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)   // always the full width, so the group stays centred with or without search
    }
    private func tabButton(_ t: Tab, _ title: String, _ symbol: String) -> some View {
        Button { tab = t } label: {
            VStack(spacing: 2) {
                Glyph(symbol, 26)
                Text(title).font(.system(size: 11, weight: .semibold))
            }
            .foregroundStyle(tab == t ? Color.pink : .primary)
            .frame(width: 84, height: 56)
            .background { if tab == t { Capsule().fill(Color.softFill).matchedGeometryEffect(id: "pill", in: ns) } }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(tab == t ? .isSelected : [])
    }

    // QA hooks for screenshots: -qaRoute place/<id>, -qaTab settings, -qaZoom <x>,<y>,<factor>
    private func qa() {
        let a = ProcessInfo.processInfo.arguments
        func arg(_ k: String) -> String? { a.firstIndex(of: k).flatMap { a.indices.contains($0 + 1) ? a[$0 + 1] : nil } }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            if arg("-qaTab") == "settings" { tab = .settings }
            if arg("-qaTab") == "story" { tab = .story }
            if let i = a.firstIndex(of: "-qaLogin"), a.indices.contains(i + 2) { Task { await account.signIn(a[i + 1], a[i + 2]) } }
            if let z = arg("-qaZoom")?.split(separator: ",").compactMap({ Double($0) }), z.count == 3 {
                let s = model.fitS * z[2]
                model.go(Cam(s: s, x: model.size.width / 2 - z[0] * s, y: model.size.height * 0.42 - z[1] * s), animated: false)
            }
            if let r = arg("-qaRoute") {
                let p = r.split(separator: "/").map(String.init)
                switch p.first {
                case "search": model.open(.search)
                case "layers": model.open(.layers)
                case "left": model.open(.left)
                case "pin": model.open(.pin(p[1]))
                case "place": model.open(.place(p[1]))
                case "region": model.open(.region(p[1]))
                case "list": model.open(.list(p[1]))
                case "trip": model.open(.trip(p[1]))
                default: break
                }
            }
        }
    }
}
