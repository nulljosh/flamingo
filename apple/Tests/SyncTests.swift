import XCTest
@testable import Flamingo

// The same cases as tests/search.test.mjs, so the web and iPhone apps merge the same way.
@MainActor
final class SyncTests: XCTestCase {
    typealias P = Sync.Progress
    func pin(_ id: String, _ name: String) -> Store.MyPin { .init(id: id, name: name, note: "", x: 1, y: 2, at: 3) }

    func testTicksFromTwoDevicesBothSurvive() {
        let base = P(visited: ["a": 1, "b": 1], done: ["m": 1], found: ["f": 3, "g": 2], savePct: "10", fav: ["s": 1], pins: [pin("p1", "one"), pin("p2", "two")])
        let mine = P(visited: ["a": 1, "b": 1, "c": 5], done: [:], found: ["f": 5, "g": 2], savePct: "10", fav: ["s": 1], pins: [pin("p1", "renamed here"), pin("p2", "two")])
        let theirs = P(visited: ["a": 1, "d": 6], done: ["m": 1, "n": 2], found: ["f": 4, "g": 1], savePct: "25", fav: [:], pins: [pin("p1", "one"), pin("p3", "three")])
        let m = Sync.merge(base, mine, theirs)
        XCTAssertEqual(m.visited, ["a": 1, "c": 5, "d": 6])
        XCTAssertEqual(m.done, ["n": 2])
        XCTAssertEqual(m.found, ["f": 5, "g": 1])
        XCTAssertEqual(m.savePct, "25")
        XCTAssertEqual(m.fav, [:])
        XCTAssertEqual(m.pins.map(\.name), ["renamed here", "three"])
        XCTAssertEqual(Sync.merge(base, base, base), base)
    }
    // what the app hands the Home Screen widget, and that the widget's own reader still understands the map file
    func testWidget() {
        XCTAssertEqual(Little.shared?.places.count, D.data.places.count)
        XCTAssertFalse(Little.highways.isEmpty)
        let store = Store(), all = D.data.places.filter { $0.cat != "people" }
        store.s.visited = ["ocean-beach": 1]
        let one = Little.Progress(store), next = one.next
        XCTAssertEqual(one.visited, ["ocean-beach"]); XCTAssertEqual(one.line, "1 of \(all.count) visited")
        XCTAssertNotNil(next); XCTAssertNotEqual(next?.id, "ocean-beach")
        XCTAssertTrue(Little.save(one)); XCTAssertEqual(Little.saved(), one)
        store.s.visited = Dictionary(uniqueKeysWithValues: all.map { ($0.id, 1) })
        XCTAssertNil(Little.Progress(store).next)
        store.s.visited = [:]
    }
    func testReconcile() {
        let a = P(visited: ["a": 1], done: [:], found: [:], savePct: ""), b = P(visited: ["b": 2], done: [:], found: [:], savePct: "")
        XCTAssertEqual(Sync.reconcile(local: a, linked: false, dirty: false, base: nil, remote: b).1.visited, ["a": 1, "b": 2])   // first link
        XCTAssertEqual(Sync.reconcile(local: a, linked: true, dirty: true, base: nil, remote: b).1.visited, ["a": 1, "b": 2])     // synced before 4.3
        XCTAssertEqual(Sync.reconcile(local: a, linked: true, dirty: true, base: b, remote: b).1.visited, ["a": 1])               // b was unticked here
        XCTAssertEqual(Sync.reconcile(local: a, linked: true, dirty: false, base: a, remote: b).1, b)
    }
    func testUnion() {
        let a = P(visited: [:], done: ["m": 9], found: ["f": 3], savePct: "", fav: ["x": 5], pins: [pin("p1", "mine")])
        let b = P(visited: [:], done: ["m": 4], found: ["f": 1, "g": 4], savePct: "40", fav: ["x": 3, "y": 1], pins: [pin("p1", "theirs"), pin("p2", "other")])
        let u = Sync.union(a, b)
        XCTAssertEqual(u.done, ["m": 4]); XCTAssertEqual(u.found, ["f": 3, "g": 4]); XCTAssertEqual(u.savePct, "40")
        XCTAssertEqual(u.fav, ["x": 3, "y": 1]); XCTAssertEqual(u.pins.map(\.name), ["mine", "other"])
    }
    // the same routes as tests/route.test.mjs
    func testTrip() {
        XCTAssertEqual(Trip.order([]), [])
        XCTAssertEqual(Trip.order([CGPoint(x: 0, y: 0), CGPoint(x: 5, y: 5)]), [0, 1])
        let line = [30.0, 0, 20, 10].map { CGPoint(x: $0, y: 0) }, order = Trip.order(line)
        XCTAssertTrue(order == [1, 3, 2, 0] || order == [0, 2, 3, 1], "\(order)")
        let square = [CGPoint(x: 0, y: 0), CGPoint(x: 10, y: 10), CGPoint(x: 10, y: 0), CGPoint(x: 0, y: 10)]
        XCTAssertLessThanOrEqual(Trip.length(Trip.order(square).map { square[$0] }), 30 + 1e-9)
        let many = (0..<40).map { CGPoint(x: Double($0 * 37 % 101), y: Double($0 * 53 % 97)) }, out = Trip.order(many)
        XCTAssertEqual(out.sorted(), Array(0..<40))   // every point once
        XCTAssertLessThan(Trip.length(out.map { many[$0] }), Trip.length(many))
        let ps = [9.0, 1, 4].map { Place(id: "a\(Int($0))", name: "", cat: "", tag: "", note: "", region: nil, x: $0, y: 0, at: nil, kind: nil, code: nil) }
        XCTAssertEqual(Trip.closest(ps, to: .zero, 2).map { $0.p.id }, ["a1", "a4"])
        XCTAssertEqual(Trip.closest(ps, to: .zero, 9).count, 3)
        XCTAssertTrue(Trip.closest([], to: .zero, 5).isEmpty)
    }
    // the same save percentages as tests/search.test.mjs
    func testStory() {
        XCTAssertEqual([0.0, 25, 50, 100, -5].map { Story.missionsDone($0, total: 91) }, [0, 46, 91, 91, 0])
    }
    // the same links as tests/share.test.mjs
    func testMissionLinks() {
        XCTAssertEqual(Errand.encode(x: 1, y: 2, name: "A", note: "", from: ""), "10/20/A")
        XCTAssertEqual(Errand.encode(x: 1, y: 2, name: "A", note: "", from: "Jo"), "10/20/A//Jo")
        XCTAssertEqual(Errand.encode(x: 640.25, y: 540, name: "Stash / spot #1", note: "Under the <b>tower</b>\n50% off", from: "Jo/Ann"), "6403/5400/Stash%20%2F%20spot%20%231/Under%20the%20%3Cb%3Etower%3C%2Fb%3E%2050%25%20off/Jo%2FAnn")
        XCTAssertEqual(Errand.clean(String(repeating: "x", count: 99), 60).count, 60)
    }
    @MainActor func testRunCodes() {
        XCTAssertEqual(["shore-court-garage", "fl:003", "lake-leonida"].map(Run.code), ["TaQGS", "mq6y_", "NmZ-R"])   // links people have sent depend on these
        XCTAssertEqual(Run.link(["fl:003"]).absoluteString, "https://flamingo.jaybulb.com/app/#run/mq6y_")
        let mail = ReportScreen.mail(D.places["lake-leonida"]!, what: "It isn't there", to: nil, metres: 0, note: "", version: "9").absoluteString
        XCTAssertTrue(mail.hasPrefix("mailto:info@jaybulb.com?subject=Wrong%20pin%3A%20Lake%20Leonida&body=Pin%3A%20Lake%20Leonida%20(lake-leonida)%0AProblem%3A%20It%20isn't%20there%0A"), mail)
    }
    // the same sums as tests/hundred.test.mjs
    func testHundred() {
        XCTAssertEqual(D.data.hundred.map(\.rows.count), [12, 20, 3])
        XCTAssertEqual(Hundred.rows.reduce(0) { $0 + $1.pct }, 100)
        XCTAssertEqual(Hundred.shown(Hundred.total { _ in 0 }), "0"); XCTAssertEqual(Hundred.shown(Hundred.total { $0.need }), "100")
        XCTAssertEqual(Hundred.shown(Hundred.total { $0.id == "animals" ? 99 : $0.need }), "99.9")
        XCTAssertEqual(Hundred.quickest { $0.id == "flamingos" ? 99 : 0 }.first?.r.id, "flamingos")
        let at = CGPoint.zero, items = [5.0, 1, 3, 2].map { Place(id: "a\(Int($0))", name: "", cat: "", tag: "", note: "", region: nil, x: $0, y: 0, at: nil, kind: nil, code: nil) }
        XCTAssertEqual(Hundred.plan([(9, items)], from: at, minutes: 30, metresPerUnit: 1000).stops.map(\.id), ["a1", "a2", "a3", "a5"])
        let two = Hundred.plan([(2, items)], from: at, minutes: 30, metresPerUnit: 1000)
        XCTAssertEqual(two.stops.map(\.id), ["a1", "a2"]); XCTAssertEqual(two.minutes, 6)
        XCTAssertEqual(Hundred.plan([(9, items)], from: at, minutes: 7, metresPerUnit: 1000).stops.count, 2)
        for r in Hundred.rows { if case .layer(let id)? = r.route { XCTAssertNotNil(D.layers[id], r.id) } }
    }
    func testStreets() {
        XCTAssertEqual(Streets.points([10, 20, 5, -10, 0, 1]), [CGPoint(x: 1, y: 2), CGPoint(x: 1.5, y: 1), CGPoint(x: 1.5, y: 1.1)])
        XCTAssertGreaterThan(Streets.shared.streets.count, 20)
        XCTAssertGreaterThan(Streets.shared.highways.count, 10)
    }
    @MainActor func testFinds() {
        XCTAssertEqual(D.data.collectibles.reduce(0) { $0 + (Finds.sets[$1.id]?.count ?? 0) }, 763)
        for l in D.data.layers { XCTAssertEqual(Finds.sets[l.id]?.count, l.total, l.id) }   // shops and services too
        for c in D.data.collectibles where c.pre != nil {
            XCTAssertEqual(Finds.sets[c.id]?.count, c.total, c.id)
            XCTAssertTrue(Finds.sets[c.id]!.allSatisfy { $0.id.hasPrefix(c.pre! + ":") && D.regions[$0.region ?? ""] != nil }, c.id)
        }
        let store = Store(), c = D.collectibles["cocaine-flamingos"]!
        store.s.visited = [:]; store.s.found = [:]
        store.toggleVisited("fl:001"); store.toggleVisited("fl:002"); XCTAssertEqual(store.found(c), 2)
        store.step(c, 3); XCTAssertEqual(store.found(c), 5)   // three more counted by hand
        store.step(c, -9); XCTAssertEqual(store.found(c), 2)  // never below the ticks
        store.reset()
    }
    func testSearch() {
        let kinds = Search.run("jeweler", spoilers: false)
        XCTAssertFalse(kinds.isEmpty)
        XCTAssertTrue(Search.run("vise city", spoilers: false).contains { if case .region(let r) = $0 { r.id == "vice-city" } else { false } })
        XCTAssertTrue(Search.run("zzzz", spoilers: false).isEmpty)
        XCTAssertTrue(Search.run("garage", spoilers: false).contains { if case .place(let p) = $0 { p.id == "shore-court-garage" } else { false } })
    }
}
