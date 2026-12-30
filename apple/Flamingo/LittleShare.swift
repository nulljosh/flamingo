import SwiftUI
#if os(iOS)
import WidgetKit
#endif

// What the app leaves for the widget each time your progress changes.
extension Little.Progress {
    @MainActor init(_ store: Store) {
        let all = D.data.places.filter { $0.cat != "people" }, been = all.filter { store.s.visited[$0.id] != nil }
        percent = store.percent
        line = tr("{n} of {t} visited", ["n": been.count, "t": all.count])
        visited = been.map(\.id).sorted()
        // the closest place you haven't been to, starting from the last one you ticked, or the middle of Vice City
        let last = been.filter(\.pinned).max { store.s.visited[$0.id]! < store.s.visited[$1.id]! }?.point
        let from = last ?? D.regions["vice-city"].map { CGPoint(x: $0.label[0], y: $0.label[1]) } ?? .zero
        func far(_ p: Place) -> CGFloat { hypot(p.point.x - from.x, p.point.y - from.y) }
        next = all.filter { $0.pinned && store.s.visited[$0.id] == nil && $0.cat != "district" }.min { (far($0), $0.id) < (far($1), $1.id) }.map {
            .init(id: $0.id, name: $0.name, sub: [tr("Next"), $0.region.flatMap { D.regions[$0]?.short }].compactMap { $0 }.joined(separator: " · "), cat: $0.cat, x: $0.x!, y: $0.y!)
        }
    }
    @MainActor static func share(_ store: Store) {
        #if os(iOS)
        let now = Self(store)
        if now != Little.saved(), Little.save(now) { WidgetCenter.shared.reloadAllTimelines() }
        // the watch shows the same numbers as the widget, and ticks off what you've seen
        var row = ["visited": now.visited.joined(separator: ",")]
        if let next = now.next { row["next"] = next.id }
        WatchLink.shared.send(summary: "\(now.percent)% · \(now.line)", rows: [row])
        #endif
    }
}
