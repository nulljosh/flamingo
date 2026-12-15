#if DEBUG
import SwiftUI
import AppKit

// Uses the app the way a person would, by sending its own window clicks, drags, scrolls and keys, and prints PASS or FAIL
// for each. It never touches the real pointer. Run: Flamingo -qaDrive
@MainActor
final class Drive {
    let model: MapModel, ui: MacUI, store: Store
    init(model: MapModel, ui: MacUI, store: Store) { self.model = model; self.ui = ui; self.store = store }
    private var fails = 0
    private var view: MapPointer.PointerView { MapPointer.PointerView.current! }
    private var window: NSWindow { view.window! }

    func start() { setvbuf(stdout, nil, _IOLBF, 0); Task { await run(); print(fails == 0 ? "QA ALL PASS" : "QA \(fails) FAILED"); exit(fails == 0 ? 0 : 1) } }
    private func check(_ ok: Bool, _ name: String, _ extra: String = "") { print("QA \(ok ? "PASS" : "FAIL") \(name)\(ok || extra.isEmpty ? "" : "  (\(extra))")"); if !ok { fails += 1 } }
    private func wait(_ s: Double = 0.9) async { try? await Task.sleep(nanoseconds: UInt64(s * 1e9)) }

    // points are on the map, from its top left
    private func mouse(_ t: NSEvent.EventType, _ p: CGPoint, _ clicks: Int = 1) {
        let at = view.convert(p, to: nil)
        if let e = NSEvent.mouseEvent(with: t, location: at, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: clicks, pressure: t == .leftMouseUp ? 0 : 1) { NSApp.sendEvent(e) }
    }
    private func click(_ p: CGPoint) async { mouse(.leftMouseDown, p); await wait(0.05); mouse(.leftMouseUp, p); await wait() }
    private func key(_ s: String, _ code: UInt16 = 0, _ mods: NSEvent.ModifierFlags = []) async {
        for t in [NSEvent.EventType.keyDown, .keyUp] {
            if let e = NSEvent.keyEvent(with: t, location: .zero, modifierFlags: mods, timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil, characters: s, charactersIgnoringModifiers: s, isARepeat: false, keyCode: code) { NSApp.sendEvent(e) }
        }
        await wait(0.12)
    }
    private func scroll(_ dx: Int32, _ dy: Int32, trackpad: Bool, at p: CGPoint) async {
        guard let c = CGEvent(scrollWheelEvent2Source: nil, units: trackpad ? .pixel : .line, wheelCount: 2, wheel1: dy, wheel2: dx, wheel3: 0) else { return }
        let s = window.convertPoint(toScreen: view.convert(p, to: nil))
        c.location = CGPoint(x: s.x, y: (NSScreen.screens.first?.frame.height ?? 0) - s.y)
        c.flags = []   // a made-up event starts with whatever keys are really held down
        c.setIntegerValueField(CGEventField(rawValue: 51)!, value: Int64(window.windowNumber))   // the window it belongs to
        c.setIntegerValueField(.mouseEventWindowUnderMousePointer, value: Int64(window.windowNumber))
        c.setIntegerValueField(.mouseEventWindowUnderMousePointerThatCanHandleThisEvent, value: Int64(window.windowNumber))
        if let e = NSEvent(cgEvent: c) { lastScroll = "window \(e.windowNumber) of \(window.windowNumber), precise \(e.hasPreciseScrollingDeltas), dy \(e.scrollingDeltaY), at \(view.convert(e.locationInWindow, from: nil))"; NSApp.sendEvent(e) }
        await wait(0.3)
    }
    private var lastScroll = ""
    private func spot(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: model.cam.x + x * model.cam.s, y: model.cam.y + y * model.cam.s) }

    private func run() async {
        await wait(2)
        // A window in the background ignores its first click, as every Mac app's does. For this run only, let it through, so
        // the test works without taking over the screen.
        var kinds: [AnyClass] = [], v: NSView? = window.contentView?.hitTest(CGPoint(x: window.frame.width / 2, y: window.frame.height / 2))
        while let x = v { kinds.append(type(of: x)); v = x.superview }
        let yes: @convention(block) (AnyObject, NSEvent?) -> Bool = { _, _ in true }
        for k in kinds { class_replaceMethod(k, #selector(NSView.acceptsFirstMouse(for:)), imp_implementationWithBlock(yes), "c@:@") }
        print("QA window is \(window.isKeyWindow ? "active" : "in the background")")
        // a region's card on the map
        let vice = D.regions["vice-city"]!
        let label = spot(vice.label[0], vice.label[1])
        await click(label)
        check(model.route == .region("vice-city"), "clicking a region opens it", "\(String(describing: model.route)), clicked \(label) in \(model.size), zoom \(model.cam.s / model.fitS)")
        check(ui.side == .region("vice-city"), "the sidebar follows", "\(String(describing: ui.side))")
        check(abs(view.bounds.width - model.size.width) < 2, "the map knows its size beside the panel", "\(view.bounds.width) and \(model.size.width)")

        // inside the panel: plan a route, then go back
        model.open(.trip("ambrosia")); await wait()
        check((model.trip?.count ?? 0) > 3, "a route numbers its stops")
        await key("\u{1b}", 53); await wait()
        check(model.route == nil && model.trip == nil, "Escape closes the card", "\(String(describing: model.route))")
        check(ui.side == .map, "closing a card goes back to Map")

        // a pin
        let p = D.places["shore-court-garage"]!
        model.go(Cam(s: model.maxS * 0.8, x: model.size.width / 2 - p.point.x * model.maxS * 0.8, y: model.size.height / 2 - p.point.y * model.maxS * 0.8), animated: false); await wait(0.4)
        await click(spot(p.point.x, p.point.y))
        check(model.selected == p.id, "clicking a pin opens its card", model.selected ?? "nothing")
        let at = spot(p.point.x, p.point.y)
        check(abs(at.x - model.size.width / 2) < 3 && abs(at.y - model.size.height / 2) < 3, "and puts it in the middle", "\(at) in \(model.size)")
        await key("\u{1b}", 53); await wait()

        // keyboard
        await key("f", 3, .command); await wait()
        check(model.route == .search, "Command F opens search", "\(String(describing: model.route))")
        for c in "ambrosia" { await key(String(c)) }
        await wait(0.5)
        check((model.hits?.count ?? 0) > 1, "typing finds places", "\(model.hits?.count ?? 0) matches")
        await key("\u{1b}", 53); await wait(0.4); if model.route != nil { await key("\u{1b}", 53); await wait(0.4) }
        check(model.route == nil, "Escape leaves search")
        await key("0", 29, .command); await wait()
        check(abs(model.cam.s - model.fitS) < 0.01, "Command 0 shows everything")
        var s = model.cam.s
        await key("=", 24, .command); await wait()
        check(model.cam.s > s * 1.3, "Command + zooms in", "\(model.cam.s / s)")
        await key("-", 27, .command); await wait()
        check(abs(model.cam.s - s) < s * 0.05, "Command - zooms out", "\(model.cam.s / s)")
        await key("2", 19, .command); await wait()
        check(ui.side == .story, "Command 2 opens Story")
        await key("1", 18, .command); await wait()
        check(ui.side == .map, "Command 1 goes back to the map")

        // wheel, trackpad, drag, double-click
        let mid = model.middle
        s = model.cam.s
        await scroll(0, 3, trackpad: false, at: mid)
        check(model.cam.s > s * 1.05, "a mouse wheel zooms", lastScroll)
        model.zoom(3, at: mid); await wait()
        var c = model.cam
        await scroll(30, 20, trackpad: true, at: mid)
        check(model.cam.s == c.s && (model.cam.x != c.x || model.cam.y != c.y), "two fingers move the map", "\(lastScroll), zoom \(c.s) to \(model.cam.s), x \(c.x) to \(model.cam.x), y \(c.y) to \(model.cam.y)")
        c = model.cam
        let a = CGPoint(x: 60, y: mid.y)
        mouse(.leftMouseDown, a); for i in 1...8 { mouse(.leftMouseDragged, CGPoint(x: a.x + CGFloat(i) * 12, y: a.y)); await wait(0.02) }; await wait(0.2); mouse(.leftMouseUp, CGPoint(x: a.x + 96, y: a.y)); await wait()
        check(model.cam.x - c.x > 50, "dragging moves the map", "\(model.cam.x - c.x)")

        // collectibles: a set's pins on the map, one opened from the map, ticked, and back to the set
        model.open(.collectible("shipwrecks")); await wait()
        check(model.filter == "set:shipwrecks", "a set puts its pins on the map", model.filter ?? "nothing")
        let w = Finds.sets["shipwrecks"]![0], k = model.maxS * 0.8
        model.go(Cam(s: k, x: model.size.width / 2 - w.point.x * k, y: model.size.height / 2 - w.point.y * k), animated: false); await wait(0.4)
        await click(spot(w.point.x, w.point.y))
        check(model.selected == w.id, "clicking a wreck opens its card", model.selected ?? "nothing")
        let set = D.collectibles["shipwrecks"]!, had = store.found(set)
        store.toggleVisited(w.id); check(store.found(set) == had + 1, "ticking it counts"); store.toggleVisited(w.id)
        await key("[", 33, .command); await wait()
        check(model.selected == nil && model.filter == "set:shipwrecks", "Back returns to the set", "\(model.selected ?? "none"), \(model.filter ?? "none")")
        await key("\u{1b}", 53); await wait()
        check(model.filter == nil, "closing it puts the pins away")

        // shops: a kind on the map, one of them, back to the list, and kept on the map with the places
        model.open(.layer("gas")); await wait()
        check(model.filter == "set:gas" && ui.side == .cat("service"), "a kind of shop puts its pins on the map", "\(model.filter ?? "nothing"), \(String(describing: ui.side))")
        let g = Finds.sets["gas"]![0]
        model.go(Cam(s: k, x: model.size.width / 2 - g.point.x * k, y: model.size.height / 2 - g.point.y * k), animated: false); await wait(1.5)   // a long list on a busy Mac can still be moving the map
        await click(spot(g.point.x, g.point.y))
        check(model.selected == g.id, "clicking a gas station opens its card", model.selected ?? "nothing")
        await key("[", 33, .command); await wait()
        check(model.selected == nil && model.filter == "set:gas", "Back returns to the list", "\(model.selected ?? "none"), \(model.filter ?? "none")")
        await key("\u{1b}", 53); await wait()
        let gas = D.layers["gas"]!; store.setOn(gas, true); await wait(0.4)
        await click(spot(g.point.x, g.point.y))
        check(model.filter == nil && model.selected == g.id, "a kind kept on the map can be clicked", "\(model.filter ?? "none"), \(model.selected ?? "nothing")")
        store.setOn(gas, false); await key("\u{1b}", 53); await wait()

        // things to do: a hideout ticks off, and secrets wait for the spoiler switch
        model.open(.layer("hideout")); await wait()
        let den = Finds.sets["hideout"]![0]
        check(ui.side == .cat("todo") && model.filter == "set:hideout", "things to do have their own place in the sidebar", String(describing: ui.side))
        store.toggleVisited(den.id); check(store.seen(D.layers["hideout"]!) == 1, "clearing a hideout counts"); store.toggleVisited(den.id)
        let eggs = { (on: Bool) in Search.run("easter egg", spoilers: on).contains { if case .layer(let l) = $0 { l.id == "secret" } else { false } } }
        check(!eggs(false) && eggs(true), "secrets stay out of search until spoilers are on")
        // Spanish, whichever language this run is in
        var d = D.data; Words.load()?.translate(&d)
        check(d.layers.first { $0.id == "gas" }?.name == "Gasolineras" && d.places.first { $0.id == "lake-leonida" }?.name == "Lago Leonida", "Spanish is in the app")
        store.s.contrast = true; await wait(0.3); check(store.s.contrast == true, "black and white pins turn on"); store.s.contrast = nil
        await key("\u{1b}", 53); await wait()

        // your own pin
        let before = store.s.pins?.count ?? 0
        let id = store.addPin(x: 640, y: 540); model.open(.pin(id)); await wait(0.5)
        check((store.s.pins?.count ?? 0) == before + 1 && model.route == .pin(id), "a dropped pin opens its card")
        store.s.pins?.removeAll { $0.id == id }; await wait(0.5)
        check(true, "deleting an open pin doesn't crash")
    }
}
#endif
