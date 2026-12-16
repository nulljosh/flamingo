import SwiftUI
import AppKit

// The pointer on the map. Two fingers on a trackpad move it, a pinch or a mouse wheel zooms at the pointer, and a right
// click offers to drop a pin there. Clicks and drags pass through to the map underneath.
struct MapPointer: NSViewRepresentable {
    @EnvironmentObject var model: MapModel
    @EnvironmentObject var store: Store
    func makeNSView(context: Context) -> PointerView { let v = PointerView(); v.model = model; v.store = store; return v }
    func updateNSView(_ v: PointerView, context: Context) { v.model = model; v.store = store }

    final class PointerView: NSView {
        weak var model: MapModel?
        weak var store: Store?
        private var monitor: Any?
        static weak var current: PointerView?
        override var isFlipped: Bool { true }
        override func hitTest(_ p: NSPoint) -> NSView? { nil }
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let m = monitor { NSEvent.removeMonitor(m); monitor = nil }
            guard window != nil else { return }
            Self.current = self
            monitor = NSEvent.addLocalMonitorForEvents(matching: [.scrollWheel, .magnify, .rightMouseDown]) { [weak self] e in
                self?.take(e) == true ? nil : e
            }
        }
        deinit { if let m = monitor { NSEvent.removeMonitor(m) } }

        // true when the map used the event
        private func take(_ e: NSEvent) -> Bool {
            guard let model, e.window == window, window?.attachedSheet == nil, !isHiddenOrHasHiddenAncestor else { return false }
            let p = convert(e.locationInWindow, from: nil)
            guard bounds.contains(p), visibleRect.contains(p) else { return false }
            switch e.type {
            case .magnify:
                model.zoomNow(1 + e.magnification, at: p)
            case .scrollWheel where e.modifierFlags.contains(.command) || !e.hasPreciseScrollingDeltas:
                model.zoomNow(exp(e.scrollingDeltaY * (e.hasPreciseScrollingDeltas ? 0.01 : 0.12)), at: p)
            case .scrollWheel:
                model.cam = model.clamp(Cam(s: model.cam.s, x: model.cam.x + e.scrollingDeltaX, y: model.cam.y + e.scrollingDeltaY))
            case .rightMouseDown:
                menu(at: p, e)
            default: return false
            }
            return true
        }
        private var spot = CGPoint.zero
        private func menu(at p: CGPoint, _ e: NSEvent) {
            spot = p
            let m = NSMenu()
            for (t, a) in [(tr("Drop a Pin Here"), #selector(dropPin)), (tr("Zoom In Here"), #selector(zoomIn)), (tr("Show All of Leonida"), #selector(showAll))] {
                let i = NSMenuItem(title: t, action: a, keyEquivalent: ""); i.target = self; m.addItem(i)
            }
            NSMenu.popUpContextMenu(m, with: e, for: self)
        }
        @objc private func dropPin() {
            guard let model, let store else { return }
            model.open(.pin(store.addPin(x: (spot.x - model.cam.x) / model.cam.s, y: (spot.y - model.cam.y) / model.cam.s)))
        }
        @objc private func zoomIn() { model?.zoom(2, at: spot) }
        @objc private func showAll() { if let model { model.go(model.fit()) } }
    }
}

extension MapModel {
    // follows the fingers, so no animation
    func zoomNow(_ f: CGFloat, at p: CGPoint) {
        let s = min(max(cam.s * f, fitS * 0.7), maxS), k = s / cam.s
        cam = clamp(Cam(s: s, x: p.x - (p.x - cam.x) * k, y: p.y - (p.y - cam.y) * k))
    }
}

// Saves a picture of the app's own window, for QA.
enum Shot {
    @MainActor static func openSettings() {
        let item = NSApp.mainMenu?.items.first?.submenu?.items.first { $0.keyEquivalent == "," }
        if let item, let act = item.action { NSApp.sendAction(act, to: item.target, from: item) }
    }
    // the newest window: Settings when it's open, the map otherwise
    #if DEBUG
    // The iPhone widget at each size, light, dark and tinted: -qaWidget, with -qaVisited for some progress
    @MainActor static func widgets(_ store: Store) {
        let p = Little.Progress(store), sizes: [(String, LittleView.Form, CGFloat, CGFloat)] = [("small", .small, 170, 170), ("medium", .medium, 364, 170), ("large", .large, 364, 382)]
        for (look, scheme, plain) in [("light", ColorScheme.light, false), ("dark", .dark, false), ("tinted", .dark, true)] {
            NSApp.appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
            for (name, form, w, h) in sizes {
                let r = ImageRenderer(content: LittleView(progress: p, form: form, plain: plain).frame(width: w, height: h).background(plain ? Color(hex: "#3a3a3c") : LittleView.sea).clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous)).environment(\.colorScheme, scheme))
                r.scale = 3
                let path = FileManager.default.temporaryDirectory.appendingPathComponent("widget-\(name)-\(look).png").path
                guard let image = r.cgImage, let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]), (try? png.write(to: URL(fileURLWithPath: path))) != nil else { print("QA FAIL widget \(name) \(look)"); continue }
                print("QA PASS \(path)")
            }
        }
    }
    // Draws this run's windows as the active ones while they stay in the background, so a picture never takes over the screen.
    @MainActor static func lookActive() {
        let yes: @convention(block) (AnyObject) -> Bool = { _ in true }
        for w in NSApp.windows where w.frame.width > 400 {
            for s in ["isKeyWindow", "isMainWindow", "hasKeyAppearance", "_hasKeyAppearance", "hasMainAppearance", "_hasMainAppearance", "_hasActiveAppearance", "_hasActiveControls"] {
                class_replaceMethod(type(of: w), NSSelectorFromString(s), imp_implementationWithBlock(yes), "B@:")
            }
            for n in [NSWindow.didBecomeKeyNotification, NSWindow.didBecomeMainNotification] { NotificationCenter.default.post(name: n, object: w) }
        }
        NotificationCenter.default.post(name: NSApplication.didBecomeActiveNotification, object: NSApp)
    }
    #endif
    @MainActor static func save(_ name: String) {
        let path = FileManager.default.temporaryDirectory.appendingPathComponent(name).path
        guard let w = NSApp.windows.filter({ $0.isVisible && $0.frame.width > 400 }).max(by: { $0.windowNumber < $1.windowNumber }) else { print("QA FAIL \(name): no window"); return }
        let image = CGWindowListCreateImage(.null, .optionIncludingWindow, CGWindowID(w.windowNumber), [.boundsIgnoreFraming, .bestResolution])
        guard let image, let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else { print("QA FAIL \(name): no picture"); return }
        do { try png.write(to: URL(fileURLWithPath: path)); print("QA PASS \(path)") } catch { print("QA FAIL \(error.localizedDescription)") }
    }
}
