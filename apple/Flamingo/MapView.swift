import SwiftUI

enum Route: Hashable, Identifiable {
    case search, layers, left, pin(String), send(String), place(String), region(String), mission(String), collectible(String), layer(String), list(String), trip(String), run, plan([String], Int), hundred, report(String)
    var id: String { "\(self)" }
}

struct Cam: Equatable { var s: CGFloat = 1, x: CGFloat = 0, y: CGFloat = 0 }

// The map's camera and what is picked, shared by the map and the sheet.
@MainActor
final class MapModel: ObservableObject {
    @Published var cam = Cam()
    @Published var selected: String?
    @Published var filter: String?
    @Published var route: Route?
    @Published var wanted: String?      // a place asked for from outside the app
    @Published var hits: [String]?      // search matches, drawn as lettered pins while search is open
    @Published var peek = false         // search sheet folded down to show the matches
    var query = ""                      // what's being searched, for when Back returns to it
    @Published var find = 0             // counts up when Find is chosen, to put the cursor back in the search box
    @Published var trip: [String]?      // a planned route: stops in order, drawn as numbered pins joined by a line
    @Published var aim = false          // a cross in the middle of the map you can see, to say where a wrong pin belongs
    var size: CGSize = .zero
    var fitS: CGFloat = 1
    var sheetInset: CGFloat = 0         // how much of the map the sheet covers; 0 beside the iPad column
    static let minZoom: CGFloat = 0.45   // small enough to fit all of it above a phone's card
    static let maxZoom: CGFloat = 14    // times the scale that fits all of Leonida
    var maxS: CGFloat { fitS * Self.maxZoom }
    // at full height the sheet hides the map anyway, so leave the camera some room to work with
    private var covered: CGFloat { route == nil ? 0 : min(sheetInset, size.height * 0.6) }

    // the land's bounds, islands and Keys included
    static let bounds: CGRect = {
        let pts = D.data.map.land + D.data.map.islands.flatMap(\.pts)
        let xs = pts.map { $0[0] }, ys = pts.map { $0[1] }
        return CGRect(x: xs.min()! - 20, y: ys.min()! - 20, width: xs.max()! - xs.min()! + 40, height: ys.max()! - ys.min()! + 50)
    }()

    // what floats over the map's edges: chips and the dock on iPhone, nothing much on Mac
    #if os(macOS)
    static let fitTop: CGFloat = 24, fitBottom: CGFloat = 24, top: CGFloat = 40, bottom: CGFloat = 40, pad: CGFloat = 60
    static let panel: CGFloat = 361   // the column of cards and its divider
    // the column is about to take its share of the window: frame things for the map that's left
    private func makeRoom() {
        guard route == nil, size.width > Self.panel * 1.5 else { return }
        let whole = cam.s <= fitS * 1.02
        size.width -= Self.panel; fitS = fit().s
        if whole { cam = fit() } else { cam.x -= Self.panel / 2 }
    }
    #else
    static let fitTop: CGFloat = 70, fitBottom: CGFloat = 110, top: CGFloat = 110, bottom: CGFloat = 140, pad: CGFloat = 80
    private func makeRoom() {}
    #endif

    func fit(top: CGFloat = fitTop, bottom: CGFloat = fitBottom) -> Cam {
        let b = Self.bounds, w = size.width, h = size.height
        let s = min((w - 16) / b.width, (h - top - bottom) / b.height)
        return Cam(s: s, x: (w - b.width * s) / 2 - b.minX * s, y: top + (h - top - bottom - b.height * s) / 2 - b.minY * s)
    }
    func clamp(_ c: Cam) -> Cam {
        var c = c
        c.s = min(max(c.s, fitS * Self.minZoom), maxS)
        let W = D.data.size[0], H = D.data.size[1]
        c.x = min(max(c.x, size.width * 0.2 - W * c.s), size.width * 0.8)
        c.y = min(max(c.y, size.height * 0.2 - H * c.s), size.height * 0.8)
        return c
    }
    func go(_ c: Cam, animated: Bool = true) {
        if animated { withAnimation(.smooth(duration: 0.45)) { cam = clamp(c) } } else { cam = clamp(c) }
    }
    var aimAt: CGPoint {
        #if os(macOS)
        CGPoint(x: size.width / 2, y: size.height / 2)
        #else
        CGPoint(x: size.width / 2, y: min(size.height * 0.3, size.height - covered - 80))
        #endif
    }
    var aimed: CGPoint { CGPoint(x: (aimAt.x - cam.x) / cam.s, y: (aimAt.y - cam.y) / cam.s) }
    func focus(_ p: Place) {
        guard p.pinned else { return }
        let s = max(cam.s, fitS * 6)   // close enough that its neighbours stand apart
        go(Cam(s: s, x: aimAt.x - p.point.x * s, y: aimAt.y - p.point.y * s))
    }
    func zoomTo(_ items: [Place], bottom: CGFloat? = nil, closest: CGFloat = .infinity) {
        #if os(macOS)
        let bottom = Self.bottom
        #else
        let bottom = bottom ?? max(Self.bottom, covered + 16)   // the dock, or the sheet over it
        #endif
        let ps = items.filter(\.pinned)
        guard !ps.isEmpty else { return }
        let xs = ps.map { $0.point.x }, ys = ps.map { $0.point.y }
        let x0 = xs.min()!, x1 = xs.max()!, y0 = ys.min()!, y1 = ys.max()!
        let pad = Self.pad, top = Self.top, avail = size.height - top - bottom
        let s = min((size.width - pad * 2) / max(30, x1 - x0), (avail - pad) / max(30, y1 - y0), maxS, closest)
        go(Cam(s: s, x: size.width / 2 - (x0 + x1) / 2 * s, y: top + avail / 2 - (y0 + y1) / 2 * s))
    }
    // Beside the map, search brings its matches into view once you stop typing.
    func showHits() {
        guard route == .search, selected == nil, let h = hits else { return }
        zoomTo(h.compactMap { D.places[$0] }, closest: fitS * 6)
    }
    // A kind of shop on the map. When some are already in view, stay put: you want the one near you.
    func showShops(_ l: Layer) {
        let ps = Finds.sets[l.id] ?? []
        selected = nil; hits = nil; filter = l.cat   // Back to a search fills its matches in again
        let room = CGRect(x: 20, y: Self.top, width: size.width - 40, height: size.height - Self.top - max(Self.bottom, covered))
        if cam.s / fitS > 1.45, ps.contains(where: { room.contains(CGPoint(x: cam.x + $0.point.x * cam.s, y: cam.y + $0.point.y * cam.s)) }) { return }
        zoomTo(ps, bottom: size.width < 700 ? 356 : nil)
    }
    // a tapped group zooms to its places; when that gets no closer, all the way in, where groups fan out
    func openGroup(_ items: [Place]) {
        let was = cam
        zoomTo(items)
        if cam.s <= was.s * 1.02, let p = items.first(where: \.pinned)?.point {
            go(Cam(s: maxS, x: size.width / 2 - p.x * maxS, y: (Self.top + size.height - max(Self.bottom, covered + 16)) / 2 - p.y * maxS))
        }
    }
    func zoom(_ f: CGFloat, at p: CGPoint) {
        let s = min(max(cam.s * f, fitS * Self.minZoom), maxS), k = s / cam.s
        go(Cam(s: s, x: p.x - (p.x - cam.x) * k, y: p.y - (p.y - cam.y) * k))
    }
    func open(_ r: Route) {
        makeRoom()
        if r == .search { find += 1; query = "" }
        if case .place(let id) = r { selected = id; if let p = D.places[id] { focus(p) } }
        else if case .pin(let id) = r { selected = id }
        else { selected = nil }
        if r != .search { hits = nil; peek = false }
        route = r
    }
}

struct MapScreen: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var model: MapModel
    @State private var start: Cam?
    #if os(macOS)
    static let controlsTop: CGFloat = 16
    #else
    static let controlsTop: CGFloat = 4
    #endif

    var body: some View {
        GeometryReader { geo in
            let full = whole(geo)
            ZStack {
                #if os(macOS)
                MapPointer()   // trackpad, wheel and right click; underneath, so it never gets in the way of a click
                #endif
                MapLayer(cam: model.cam, size: full, selected: model.selected, filter: model.filter, hits: model.trip ?? (model.route == .search ? model.hits : nil), numbered: model.trip != nil, st: store.s, fitS: model.fitS,
                         tapPlace: { model.open(.place($0)) }, tapGroup: { model.openGroup($0) }, tapPin: { model.open(.pin($0)) }, tapRegion: { openRegion($0, $1) })
                    .overlay {
                        if model.aim {
                            Image(systemName: "plus").font(.system(size: 40, weight: .light)).foregroundStyle(Color.pink).shadow(color: .white, radius: 1).shadow(color: .white, radius: 1)
                                .position(model.aimAt).allowsHitTesting(false).accessibilityHidden(true)
                        }
                    }
                    #if os(macOS)
                    .gesture(pan)
                    #else
                    .gesture(pan.simultaneously(with: pinch))
                    #endif
                    .simultaneousGesture(dropPin)
                    .onTapGesture(count: 2, coordinateSpace: .local) { model.zoom(2, at: $0) }
                    #if !os(macOS)
                    .ignoresSafeArea()   // under the status bar; on Mac the toolbar sits above the map
                    #endif
                VStack(spacing: 0) {
                    #if !os(macOS)
                    Chips()   // the Mac window has a sidebar for these
                    #endif
                    HStack { Spacer(); Controls() }.padding(.horizontal, 16).padding(.top, Self.controlsTop)
                    Spacer()
                }
            }
            .onAppear { setSize(full, first: true) }
            .onChange(of: full) { setSize($0, first: false) }
        }
        .ignoresSafeArea(edges: .bottom)
        .background(Color(hex: "#c2e7ee").opacity(0.0001))
    }

    // the map runs under the status bar, so it's that much taller than the room it's given
    private func whole(_ g: GeometryProxy) -> CGSize {
        #if os(macOS)
        g.size
        #else
        CGSize(width: g.size.width, height: g.size.height + g.safeAreaInsets.top)
        #endif
    }
    // on a phone a card would cover the region, so it only zooms in; the Mac has room beside the map
    private func openRegion(_ id: String, _ places: [Place]) {
        #if os(macOS)
        model.open(.region(id))
        #else
        model.openGroup(places)
        #endif
    }
    private func setSize(_ s: CGSize, first: Bool) {
        let was = model.size, wasFit = model.fitS
        if !first && s == was { return }
        model.size = s
        let f = model.fit()
        model.fitS = f.s
        // until you've moved the map, it fits the window; after that the same spot stays in the middle
        if first || (model.route == nil && model.cam.s <= wasFit * 1.02) { model.cam = f }
        // a column beside the map changes the width: keep the picked place in view
        else if let id = model.selected, let p = D.places[id] { model.focus(p) }
        else { model.cam.x += (s.width - was.width) / 2; model.cam.y += (s.height - was.height) / 2 }
    }
    private var pan: some Gesture {
        DragGesture(minimumDistance: 2)
            .onChanged { v in
                if start == nil { start = model.cam }
                guard let s0 = start else { return }
                model.cam = model.clamp(Cam(s: model.cam.s, x: s0.x + v.translation.width, y: s0.y + v.translation.height))
            }
            .onEnded { v in
                guard let s0 = start else { return }
                start = nil
                let flingX = (v.predictedEndTranslation.width - v.translation.width) * 0.6
                let flingY = (v.predictedEndTranslation.height - v.translation.height) * 0.6
                model.go(Cam(s: model.cam.s, x: s0.x + v.translation.width + flingX, y: s0.y + v.translation.height + flingY))
            }
    }
    // long-press the map to drop your own pin there
    private var dropPin: some Gesture {
        LongPressGesture(minimumDuration: 0.5).sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .local))
            .onEnded { v in
                guard case .second(true, let drag?) = v, hypot(drag.translation.width, drag.translation.height) < 8 else { return }
                let c = model.cam
                let id = store.addPin(x: (drag.startLocation.x - c.x) / c.s, y: (drag.startLocation.y - c.y) / c.s)
                Haptics.tap()
                model.open(.pin(id))
            }
    }
    #if !os(macOS)
    @State private var pinchStart: Cam?
    private var pinch: some Gesture {
        MagnifyGesture()
            .onChanged { v in
                if pinchStart == nil { pinchStart = model.cam }
                guard let c = pinchStart else { return }
                let s = min(max(c.s * v.magnification, model.fitS * MapModel.minZoom), model.maxS), k = s / c.s
                let a = v.startLocation
                model.cam = model.clamp(Cam(s: s, x: a.x - (a.x - c.x) * k, y: a.y - (a.y - c.y) * k))
                start = nil
            }
            .onEnded { _ in pinchStart = nil }
    }
    #endif
}

// Draws the map and places the pins for one camera. Animatable, so a camera change animates the map and pins together.
struct MapLayer: View, Animatable {
    var cam: Cam
    let size: CGSize
    let selected: String?
    let filter: String?
    let hits: [String]?
    var numbered = false               // hits are route stops: number them and join them
    let st: Store.State
    @Environment(\.accessibilityDifferentiateWithoutColor) private var byShape
    private var mono: Bool { st.contrast == true || byShape }   // the switch in Settings, or the system's own
    let fitS: CGFloat
    let tapPlace: (String) -> Void
    let tapGroup: ([Place]) -> Void
    var tapPin: (String) -> Void = { _ in }
    var tapRegion: (String, [Place]) -> Void = { _, _ in }
    @Environment(\.colorScheme) private var scheme

    var animatableData: AnimatablePair<CGFloat, AnimatablePair<CGFloat, CGFloat>> {
        get { AnimatablePair(cam.s, AnimatablePair(cam.x, cam.y)) }
        set { cam = Cam(s: newValue.first, x: newValue.second.first, y: newValue.second.second) }
    }

    static let priority = ["district", "safehouse", "landmark", "race", "store", "robbery", "business", "activity", "transport", "nature", "weapons", "waink", "meditation", "vehicle", "people"]
    static let land = smoothPath(D.data.map.land)
    static let islands = D.data.map.islands.map { smoothPath($0.pts) }
    static let keys: [Path] = D.data.map.keys.map { k in
        Path(ellipseIn: CGRect(x: -k[2], y: -k[3], width: k[2] * 2, height: k[3] * 2))
            .applying(CGAffineTransform(rotationAngle: k[4] * .pi / 180).concatenating(CGAffineTransform(translationX: k[0], y: k[1])))
    }
    static let roads = D.data.map.roads.map { smoothPath($0.pts, closed: false) }
    static let cover: [(Path, String)] = [("mount-kalaga", "forest"), ("grassrivers", "wetland"), ("ambrosia", "farm"), ("vice-city", "city")].compactMap { id, kind in
        D.regions[id].map { (polygon($0.poly), kind) }
    }
    static let towns: [CGRect] = D.data.map.towns.map { CGRect(x: $0[0] - $0[2], y: $0[1] - $0[3], width: $0[2] * 2, height: $0[3] * 2) }
    static let lakes = D.data.map.lakes.map { smoothPath($0.pts) }

    var dark: Bool { scheme == .dark }
    func c(_ light: String, _ darkHex: String) -> Color { Color(hex: dark ? darkHex : light) }

    var body: some View {
        let z = cam.s / fitS
        let overview = z < 1.45 && filter == nil && selected == nil && hits == nil
        let groups = overview ? [] : makeGroups()
        ZStack(alignment: .topLeading) {
            Canvas { ctx, _ in draw(&ctx, z: z) }
            // region cards when zoomed out, region names when in
            ForEach(D.data.regions) { r in
                let p = pt(r.label[0], r.label[1])
                if overview {
                    let n = D.data.places.filter { $0.region == r.id && $0.cat != "people" }   // the same count as the region's page
                    Button { tapRegion(r.id, n) } label: {
                        HStack(spacing: 8) {
                            Text(r.short).font(.system(size: 16, weight: .semibold)).foregroundStyle(.primary)
                            Text("\(n.count)").font(.system(size: 14, weight: .bold)).monospacedDigit().foregroundStyle(r.tint.inkOn)
                                .frame(minWidth: 30, minHeight: 30).padding(.horizontal, 2).background(r.tint, in: Capsule())
                        }
                        .padding(.leading, 16).padding(.trailing, 6).frame(height: 44)
                        .glass(Capsule())
                    }
                    .buttonStyle(.plain)
                    .position(x: min(max(p.x, CGFloat(r.short.count) * 4.6 + 44), size.width - CGFloat(r.short.count) * 4.6 - 44), y: p.y)
                    .accessibilityLabel("\(r.name), " + tr("{n} places", ["n": n.count]))
                } else if z < 3.4, !covered(p, r.short, groups) {
                    Text(r.short.uppercased()).font(.system(size: 12, weight: .bold)).tracking(1.6).foregroundStyle(.secondary)
                        .shadow(color: dark ? .black : .white, radius: 2).position(p).allowsHitTesting(false)
                }
            }
            labels(groups, z: z)
            if !overview && hits == nil {   // the open one shows whatever the filter
                ForEach((st.pins ?? []).filter { filter == nil || filter == "mypin" || $0.id == selected }) { p in
                    MyPinView(selected: p.id == selected)
                        .position(pt(p.x, p.y))
                        .zIndex(p.id == selected ? 2 : 0)
                        .onTapGesture { tapPin(p.id) }
                        .accessibilityLabel(tr("{name}, your pin", ["name": p.name])).accessibilityAddTraits(.isButton)
                }
            }
            ForEach(groups, id: \.key) { g in
                if g.items.count == 1, let p = g.items.first {
                    PinView(place: p, selected: p.id == selected, visited: st.visited[p.id] != nil, mono: mono, letter: hits?.firstIndex(of: p.id).map { numbered ? String($0 + 1) : String(UnicodeScalar(65 + $0)!) })
                        .position(g.at)
                        .zIndex(p.id == selected ? 1 : 0)
                        .onTapGesture { tapPlace(p.id) }
                        .hoverName(p.name)
                        .accessibilityAddTraits(.isButton)
                        .accessibilityLabel("\(p.name), \(D.cats[p.cat]?.one ?? "")")
                        .accessibilityValue(st.visited[p.id] != nil ? D.cats[p.cat]?.done ?? "" : "")
                        .accessibilityAction { tapPlace(p.id) }
                } else {
                    let all = g.items.allSatisfy { $0.set != nil && st.visited[$0.id] != nil }   // every one of them found
                    let color = mono ? (all ? .white : Color.ink) : D.cats[g.items[0].cat]?.tint ?? .gray
                    let stop = numbered ? hits?.firstIndex(of: g.items[0].id).map { $0 + 1 } : nil   // "8+": stop 8 and more beside it
                    Text(stop.map { "\($0)+" } ?? "\(g.items.count)").font(.system(size: 15, weight: .bold)).monospacedDigit().foregroundStyle(color.inkOn)
                        .frame(width: 36, height: 36).background(color, in: Circle())
                        .overlay(Circle().stroke(mono && all ? Color.ink : .white, lineWidth: 2))
                        .background(Circle().fill(color.opacity(0.22)).frame(width: 46, height: 46))
                        .shadow(color: .black.opacity(0.25), radius: 5, y: 3)
                        .opacity(all && !mono ? 0.5 : 1)
                        .position(g.at)
                        .onTapGesture { tapGroup(g.items) }
                        .accessibilityLabel(stop.map { tr("Stop {n} and {m} more. Zoom in.", ["n": $0, "m": g.items.count - 1]) } ?? tr("{n} places. Zoom in.", ["n": g.items.count]))
                }
            }
        }
        .frame(width: size.width, height: size.height)
        .background(c("#c2e7ee", "#07202a"))
    }

    func pt(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: cam.x + x * cam.s, y: cam.y + y * cam.s) }

    func draw(_ ctx: inout GraphicsContext, z: CGFloat) {
        ctx.translateBy(x: cam.x, y: cam.y)
        ctx.scaleBy(x: cam.s, y: cam.s)
        let lw = 1 / cam.s
        var all = Self.land
        for i in Self.islands { all.addPath(i) }
        for k in Self.keys { all.addPath(k) }
        ctx.stroke(all, with: .color(c("#dff3f6", "#0b2a35")), lineWidth: 10 * lw)
        ctx.fill(all, with: .color(c("#f7f8f9", "#1d2024")))
        ctx.drawLayer { l in
            l.clip(to: all)
            let fills = ["forest": c("#d4ebcb", "#1c3021"), "wetland": c("#d2ece6", "#18302d"), "farm": c("#e4f0d2", "#252d20"), "city": c("#e8ebef", "#26292e")]
            for (p, kind) in Self.cover { l.fill(p, with: .color(fills[kind]!)) }
            if st.regions { for r in D.data.regions { l.fill(polygon(r.poly), with: .color(r.tint.opacity(dark ? 0.2 : 0.16))) } }
            for t in Self.towns { l.fill(Path(ellipseIn: t), with: .color(c("#e9ecef", "#26292e"))) }
        }
        ctx.stroke(Self.land, with: .color(c("#a9cfd8", "#2c3640")), lineWidth: 1.4 * lw)
        for e in Self.lakes {
            ctx.fill(e, with: .color(c("#c2e7ee", "#07202a"))); ctx.stroke(e, with: .color(c("#a9cfd8", "#2c3640")), lineWidth: lw)
        }
        // streets get wider as you zoom in; from far out only the highways show. No land clip, so bridges show.
        let seen = CGRect(x: -cam.x / cam.s, y: -cam.y / cam.s, width: size.width / cam.s, height: size.height / cam.s).insetBy(dx: -4, dy: -4)
        let road = min(5, max(1, z * 0.4)) * lw
        func stroke(_ squares: [Streets.Square], _ color: Color, _ width: CGFloat) {
            for s in squares where s.box.intersects(seen) { ctx.stroke(s.path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round)) }
        }
        if z > 1.8 { stroke(Streets.shared.streets, c("#c3ccd6", "#3f464e"), road) }
        stroke(Streets.shared.highways, c("#9fabb8", "#5d6771"), road * 1.6)
        if numbered, let h = hits, h.count > 1 {
            let line = Path { p in p.addLines(h.compactMap { D.places[$0]?.point }) }
            ctx.stroke(line, with: .color(Color.pink), style: StrokeStyle(lineWidth: 3 * lw, lineCap: .round, lineJoin: .round, dash: [1 * lw, 7 * lw]))
        }
        for r in Self.roads { ctx.stroke(r, with: .color(c("#dde3e8", "#2a2f35")), style: StrokeStyle(lineWidth: 5 * lw, lineCap: .round)) }
        for r in Self.roads { ctx.stroke(r, with: .color(c("#ffffff", "#3a4047")), style: StrokeStyle(lineWidth: 3 * lw, lineCap: .round)) }
    }

    struct Group { var at: CGPoint; var items: [Place]; var sel: Bool; var key: String { items.map(\.id).joined(separator: ",") } }
    // places that are also one of the kinds of shop kept on the map
    var kept: Set<String> { hits == nil && filter == nil ? Set((st.on ?? []).flatMap { Finds.sets[$0] ?? [] }.filter { $0.set == nil }.map(\.id)) : [] }
    func visible(_ p: Place, _ kept: Set<String>) -> Bool {
        if p.id == selected { return true }
        if let h = hits { return h.contains(p.id) }
        let done = st.hideVisited && st.visited[p.id] != nil
        if let f = filter, f.hasPrefix("set:") { return !(done && D.cats[f]?.tick != nil) }   // the pool is that set already
        if let f = filter { return p.cat == f && !done }
        if let set = p.set { return st.on?.contains(set) == true && !(done && D.cats[p.cat]?.tick != nil) }
        if kept.contains(p.id) { return !(st.hideVisited && st.visited[p.id] != nil) }
        if st.hidden.contains(p.cat) { return false }
        if st.hideVisited && st.visited[p.id] != nil { return false }
        return p.cat != "people" && p.cat != "vehicle"
    }
    // a region's name gives way to pins on top of it
    func covered(_ p: CGPoint, _ name: String, _ groups: [Group]) -> Bool {
        let hw = CGFloat(name.count) * 5.2 + 4, box = CGRect(x: p.x - hw, y: p.y - 9, width: hw * 2, height: 18)
        return groups.contains { CGRect(x: $0.at.x - 18, y: $0.at.y - 18, width: 36, height: 36).intersects(box) }
    }
    // what search found; otherwise the filter's own pins, or the places and any shops kept on the map; plus the one that's open
    var pool: [Place] {
        var pins = hits.map { $0.compactMap { D.places[$0] } } ?? D.pins(for: filter)
        if hits == nil, filter == nil, let on = st.on, !on.isEmpty { pins += on.filter { st.spoilers || D.layers[$0]?.spoiler != true }.flatMap { Finds.sets[$0] ?? [] }.filter { $0.set != nil } }
        guard let id = selected, let p = D.places[id], p.pinned, !pins.contains(where: { $0.id == id }) else { return pins }
        return pins + [p]
    }
    func makeGroups() -> [Group] {
        let stops = numbered ? hits ?? [] : [], kept = kept
        let list = numbered ? stops.compactMap { D.places[$0] }.filter { $0.pinned } : pool.filter { visible($0, kept) }.sorted { (Self.priority.firstIndex(of: $0.cat) ?? 99) < (Self.priority.firstIndex(of: $1.cat) ?? 99) }
        let screen = CGRect(origin: .zero, size: size).insetBy(dx: -40, dy: -40)
        let fan = cam.s >= fitS * MapModel.maxZoom * 0.999   // zooming can't split a group any further
        var out: [Group] = []
        for p in list {
            let at = pt(p.point.x, p.point.y)
            if p.id != selected && !screen.contains(at) { continue }   // only what's on screen
            // the selected pin stands alone, except in a fan, where it keeps its spot
            if (st.cluster && hits == nil || numbered) && (fan || p.id != selected), let i = out.firstIndex(where: { (fan || !$0.sel) && abs($0.at.x - at.x) < 30 && abs($0.at.y - at.y) < 30 }) {
                out[i].items.append(p)
            } else { out.append(Group(at: at, items: [p], sel: p.id == selected)) }
        }
        return fan ? out.flatMap(fanned) : out
    }
    // a group's places side by side on a small circle, from the top, clockwise
    func fanned(_ g: Group) -> [Group] {
        let n = g.items.count
        if n == 1 { return [g] }
        let r = max(24, CGFloat(n) * 32 / (2 * .pi))
        return g.items.enumerated().map { i, p in
            let a = 2 * .pi * CGFloat(i) / CGFloat(n)
            return Group(at: CGPoint(x: g.at.x + r * sin(a), y: g.at.y - r * cos(a)), items: [p], sel: p.id == selected)
        }
    }
    @ViewBuilder func labels(_ groups: [Group], z: CGFloat) -> some View {
        let shown = labelPlacement(groups, z: z)
        ForEach(shown, id: \.0.id) { p, at in
            Text(p.name).font(.system(size: p.cat == "district" ? 13 : 12, weight: p.cat == "district" ? .bold : .semibold))
                .foregroundStyle(dark ? Color(hex: "#d1d1d6") : Color(hex: "#3a3a3c"))
                .shadow(color: dark ? .black.opacity(0.8) : .white, radius: 1.5).shadow(color: dark ? .black.opacity(0.8) : .white, radius: 3)
                .lineLimit(1).fixedSize()
                .frame(width: Self.labelWidth(p), alignment: labelOnLeft(p, at) ? .trailing : .leading)
                .position(x: labelOnLeft(p, at) ? at.x - gap(p) - Self.labelWidth(p) / 2 : at.x + gap(p) + Self.labelWidth(p) / 2, y: at.y)
                .allowsHitTesting(false)
        }
    }
    func gap(_ p: Place) -> CGFloat { p.id == selected ? 29 : 21 }   // a selected pin is bigger, so its name starts further out
    static func labelWidth(_ p: Place) -> CGFloat { CGFloat(p.name.count) * (p.cat == "district" ? 7.8 : 7.2) + 6 }
    // at the screen's right edge a label goes left of its pin
    func labelOnLeft(_ p: Place, _ at: CGPoint) -> Bool { let w = Self.labelWidth(p); return at.x + 20 + w > size.width - 4 && at.x - 20 - w > 4 }
    func labelPlacement(_ groups: [Group], z: CGFloat) -> [(Place, CGPoint)] {
        guard st.labels else { return [] }
        let pins = groups.map { CGRect(x: $0.at.x - 18, y: $0.at.y - 18, width: 36, height: 36) }
        var boxes: [CGRect] = [], out: [(Place, CGPoint)] = []
        let cands = groups.filter { $0.items.count == 1 }.map { ($0.items[0], $0.at) }
            .filter { p, _ in z > 2.2 || (p.cat == "district" && z > 1.35) || p.id == selected }
            .sorted { a, b in a.0.id == selected ? true : b.0.id == selected ? false : (Self.priority.firstIndex(of: a.0.cat) ?? 99) < (Self.priority.firstIndex(of: b.0.cat) ?? 99) }
        for (p, at) in cands {
            let w = Self.labelWidth(p)
            let box = CGRect(x: labelOnLeft(p, at) ? at.x - 20 - w : at.x + 20, y: at.y - 9, width: w, height: 18)
            let own = CGRect(x: at.x - 18, y: at.y - 18, width: 36, height: 36)
            // the selected place always keeps its name
            if p.id != selected && (boxes.contains(where: { $0.intersects(box) }) || pins.contains(where: { $0 != own && $0.intersects(box) })) { continue }
            boxes.append(box); out.append((p, at))
        }
        return out
    }
}

struct PinView: View {
    let place: Place
    let selected: Bool
    let visited: Bool
    var mono = false   // black is left to do, white is done; the shape says what it is
    var letter: String? = nil
    var body: some View {
        let cat = D.cats[place.cat]!, tint = mono ? (visited ? .white : Color.ink) : cat.tint, on = tint.inkOn, rim = mono ? on : .white
        Group {
            if let letter {
                Text(letter).font(.system(size: 14, weight: .heavy)).foregroundStyle(on).frame(width: 30, height: 30).background(tint, in: Circle())
            } else {
                Badge(symbol: cat.symbol, color: tint, size: 30, ink: on)
            }
        }
            .overlay(Circle().stroke(rim, lineWidth: 2))
            .background(Circle().fill((mono ? Color.pink : cat.tint).opacity(selected ? 0.3 : 0)).frame(width: 48, height: 48))
            .overlay(alignment: .bottomTrailing) {
                if visited {
                    Image(systemName: "checkmark").font(.system(size: 7, weight: .black)).foregroundStyle(.white)
                        .frame(width: 13, height: 13).background(Color.green, in: Circle()).overlay(Circle().stroke(.white, lineWidth: 1.5)).offset(x: 3, y: 3)
                }
            }
            .shadow(color: .black.opacity(0.28), radius: 4, y: 3)
            .scaleEffect(selected ? 1.4 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.6), value: selected)
            .frame(width: 48, height: 48)
            .contentShape(Circle())
    }
}

struct MyPinView: View {
    let selected: Bool
    var body: some View {
        Glyph("pin", 19).foregroundStyle(Color.pink.inkOn)
            .frame(width: 30, height: 30)
            .background(UnevenRoundedRectangle(topLeadingRadius: 15, bottomLeadingRadius: 3, bottomTrailingRadius: 15, topTrailingRadius: 15).fill(Color.pink).rotationEffect(.degrees(-45)))
            .shadow(color: .black.opacity(0.28), radius: 4, y: 3)
            .scaleEffect(selected ? 1.4 : 1).animation(.spring(response: 0.3, dampingFraction: 0.6), value: selected)
            .frame(width: 48, height: 48).contentShape(Rectangle())
    }
}

struct Chips: View {
    @EnvironmentObject var model: MapModel
    @EnvironmentObject var store: Store
    static let ids = ["robbery", "safehouse", "store", "business", "activity", "landmark", "race", "nature", "waink", "weapons", "transport", "vehicle", "people"]
    var body: some View {
        ScrollViewReader { strip in ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip(nil, tr("All"), nil, nil).id("all")
                // the rival maps keep "Hide found" on the map, not in Settings: one tap clears what you have done off it
                Button { store.s.hideVisited.toggle() } label: { face(tr("Hide found"), nil, nil, on: store.s.hideVisited, all: true) }
                    .buttonStyle(.plain).accessibilityAddTraits(store.s.hideVisited ? .isSelected : [])
                if let f = model.filter, f.hasPrefix("set:"), let c = D.cats[f] { chip(c.id, c.name, c.symbol, c.tint, closes: true) }
                Button { model.filter = nil; model.open(.list("collectible")) } label: { face(tr("Collectibles"), "collectible", Color(hex: "#ff9500"), on: false) }.buttonStyle(.plain)
                Button { model.filter = nil; model.open(.list("service")) } label: { face(tr("Services"), "service", Color(hex: "#0a84ff"), on: false) }.buttonStyle(.plain)
                Button { model.filter = nil; model.open(.list("todo")) } label: { face(tr("Things to do"), "todo", Color(hex: "#d6246e"), on: false) }.buttonStyle(.plain)
                ForEach(Self.ids.compactMap { D.cats[$0] }) { c in chip(c.id, c.shortName, c.symbol, c.tint) }
            }
            .padding(.horizontal, 16).padding(.vertical, 8)
        }
        .noEdgeShade()
        // the chip that takes a set off the map sits next to "All": bring it into view
        .onChange(of: model.filter) { f in if f?.hasPrefix("set:") == true { strip.scrollTo("all", anchor: .leading) } }
        }
    }
    func chip(_ id: String?, _ title: String, _ symbol: String?, _ color: Color?, closes: Bool = false) -> some View {
        let on = model.filter == id
        return Button {
            model.filter = (on && id != nil) ? nil : id
            if let f = model.filter { model.zoomTo(D.pins(for: f).filter { f.hasPrefix("set:") || $0.cat == f }) }
        } label: { face(title, symbol, color, on: on, all: id == nil, closes: closes) }
        .buttonStyle(.plain)
    }
    func face(_ title: String, _ symbol: String?, _ color: Color?, on: Bool, all: Bool = false, closes: Bool = false) -> some View {
            HStack(spacing: 6) {
                if let symbol, let color { if on { Glyph(symbol, 18) } else { Badge(symbol: symbol, color: color, size: 28) } }   // as on the pins, so the chips are the map's key
                Text(title).font(.system(size: 15, weight: .semibold))
                if closes { Image(systemName: "xmark").font(.system(size: 11, weight: .bold)) }
            }
            .foregroundStyle(on ? (all ? Color.paper : (color ?? .ink).inkOn) : .primary)
            .padding(.leading, symbol == nil ? 16 : 10).padding(.trailing, 16).frame(height: 44)
            .background { if on { Capsule().fill(color ?? .primary) } }
            .glass(Capsule())
    }
}

struct Controls: View {
    @EnvironmentObject var model: MapModel
    var body: some View {
        VStack(spacing: 0) {
            #if os(macOS)
            // layers and "show all" are in the window's toolbar
            button("plus", tr("Zoom in"), 36) { model.zoom(1.6, at: CGPoint(x: model.size.width / 2, y: model.size.height / 2)) }
            Divider().frame(width: 20)
            button("minus", tr("Zoom out"), 36) { model.zoom(1 / 1.6, at: CGPoint(x: model.size.width / 2, y: model.size.height / 2)) }
            #else
            button("layers", tr("Layers: choose what shows on the map"), 48) { model.filter = nil; model.open(.layers) }
            Divider().frame(width: 28)
            button("arrow.up.left.and.arrow.down.right", tr("Show all of Leonida"), 48) { model.go(model.fit()) }
            #endif
        }
        .buttonStyle(.plain)
        .glass(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
    private func button(_ symbol: String, _ label: String, _ size: CGFloat, _ act: @escaping () -> Void) -> some View {
        Button(action: act) { Group { if symbol == "layers" { Glyph(symbol, size * 0.5) } else { Image(systemName: symbol).font(.system(size: size * 0.36, weight: .semibold)) } }.frame(width: size, height: size).contentShape(Rectangle()) }
            .accessibilityLabel(label).hoverName(label)
    }
}
