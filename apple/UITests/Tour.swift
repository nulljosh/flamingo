import XCTest

// Taps through every screen and saves a screenshot of each to SHOTS, the iPhone twin of tests/qa.mjs.
final class Tour: XCTestCase {
    let app = XCUIApplication()
    let out = ProcessInfo.processInfo.environment["SHOTS"] ?? "/tmp/flamingo-shots"
    let theme = ProcessInfo.processInfo.environment["THEME"] ?? "light"

    func shot(_ name: String) {
        Thread.sleep(forTimeInterval: 1.2)
        try? FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "\(out)/ios-\(name)-\(theme).png"))
    }
    func check(_ ok: Bool, _ name: String) { print("QA \(ok ? "PASS" : "FAIL") \(theme): \(name)"); XCTAssertTrue(ok, name) }
    func tap(_ e: XCUIElement, _ name: String) {
        guard e.waitForExistence(timeout: 10) else { check(false, "find \(name)"); return }
        if e.isHittable { e.tap() } else { e.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap() }
        Thread.sleep(forTimeInterval: 0.8)
    }
    // the one you could actually press: the map under a sheet can hold a button with the same words
    func button(_ has: String) -> XCUIElement {
        let all = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", has))
        _ = all.firstMatch.waitForExistence(timeout: 10)
        return all.allElementsBoundByIndex.first { $0.isHittable } ?? all.firstMatch
    }
    func text(_ has: String) -> XCUIElement { app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", has)).firstMatch }
    func close() { tap(app.buttons["Close"].firstMatch, "Close") }

    // Three parts, so GitHub can run them side by side; each starts a fresh app.
    func start() {
        continueAfterFailure = true
        app.launch()
        if app.buttons["Got it"].waitForExistence(timeout: 10) { tap(app.buttons["Got it"], "the first-run card") }
    }

    func testLists() {
        start(); shot("map")

        // what's left, from Browse
        tap(app.buttons["Search"].firstMatch, "Search"); shot("browse")
        tap(button("What's left"), "What's left in Browse")
        check(text("missions").waitForExistence(timeout: 5), "What's left counts places and missions"); shot("left"); close()

        // the 100% checklist, and an hour's worth of it
        tap(app.buttons["Search"].firstMatch, "Search for the 100%")
        tap(button("Your 100%"), "Your 100%")
        check(text("How long have you got").waitForExistence(timeout: 5) || app.staticTexts["HOW LONG HAVE YOU GOT?"].exists, "the 100% page opens"); shot("hundred")
        tap(button("1 hour"), "1 hour"); Thread.sleep(forTimeInterval: 1)
        check(!button("1 hour").isHittable && app.buttons["Close"].firstMatch.exists, "an hour makes a run"); shot("plan"); close()

        // robberies: a tick counts, and the list stays put
        tap(app.buttons["Search"].firstMatch, "Search again")
        // the Run row from the hour above pushes the Browse grid down: scroll until the Robberies tile is on screen
        let robbery = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Robberies'")).firstMatch
        for _ in 0..<3 where robbery.exists && robbery.frame.minY > app.frame.height * 0.8 { app.swipeUp(velocity: .slow) }
        tap(button("Robberies"), "Robberies")
        check(text("0 of 35 hit").waitForExistence(timeout: 5), "35 shops, none hit")
        // a list only holds the rows near the screen: scroll down to the first shop, then back up to the count
        for _ in 0..<3 where !app.buttons.matching(NSPredicate(format: "label CONTAINS 'Mark hit'")).firstMatch.exists { app.swipeUp(velocity: .slow) }
        tap(button("Mark hit"), "the first shop's tick")
        for _ in 0..<3 where !text("1 of 35 hit").waitForExistence(timeout: 2) { app.swipeDown(velocity: .slow) }
        check(text("1 of 35 hit").exists, "a tick counts"); shot("robberies"); close()
    }

    func testFinds() {
        start()
        // collectibles: a set's pins, a tick, one of them, and back to the set
        tap(app.buttons["Collectibles"].firstMatch, "Collectibles"); tap(button("Cocaine flamingos"), "Cocaine flamingos"); shot("finds")
        check(text("of 125 needed").waitForExistence(timeout: 5), "a set opens")
        for _ in 0..<4 where !app.buttons["Flamingo 6, Mark found"].firstMatch.isHittable { app.swipeUp(velocity: .slow) }
        tap(app.buttons["Flamingo 6, Mark found"].firstMatch, "the first flamingo's tick")
        check(app.buttons["Flamingo 6, Found"].firstMatch.waitForExistence(timeout: 5), "a flamingo ticks off")
        // open one that's well inside the screen: a row cut off by the bottom edge doesn't take a tap
        let rows = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Flamingo ' AND NOT label CONTAINS ','")), high = app.frame.height
        func inView() -> XCUIElement? { rows.allElementsBoundByIndex.first { $0.isHittable && $0.frame.minY > high * 0.3 && $0.frame.maxY < high * 0.85 } }
        for _ in 0..<4 where inView() == nil { app.swipeUp(velocity: .slow) }
        tap(inView() ?? rows.firstMatch, "a flamingo's row")
        check(text("Next nearest").waitForExistence(timeout: 5) || app.staticTexts["NEXT NEAREST"].exists, "one of them opens, with the next nearest"); shot("find"); close()
        tap(app.buttons["All"].firstMatch, "All")

        // shops: a kind of shop, kept on the map with everything else
        tap(app.buttons["Services"].firstMatch, "Services"); shot("shops"); tap(button("Gas stations"), "Gas stations")
        check(text("57 in Leonida").waitForExistence(timeout: 5), "gas stations open"); shot("gas")
        let keep = app.switches.firstMatch
        if keep.waitForExistence(timeout: 5) { keep.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap(); Thread.sleep(forTimeInterval: 0.6) }
        check((keep.value as? String) == "1", "its switch turns on"); close()
        tap(app.buttons["All"].firstMatch, "All, with shops kept on")

        // things to do: hideouts with a tick, secrets left out
        tap(app.buttons["Things to do"].firstMatch, "Things to do"); shot("todo")
        check(!button("Secrets & easter eggs").exists, "secrets wait for the spoiler switch"); tap(button("Gang hideouts"), "Gang hideouts")
        check(text("40 in Leonida").waitForExistence(timeout: 5), "hideouts open"); shot("hideouts"); close()
        tap(app.buttons["All"].firstMatch, "All, after hideouts")
    }

    func testPlaces() {
        start()
        // a place card: visited, saved, what's near
        tap(app.buttons["Search"].firstMatch, "Search for a place")
        let field = app.textFields.firstMatch; tap(field, "the search field"); field.typeText("shore court"); shot("search")
        tap(button("Shore Court Garage"), "Shore Court Garage")
        tap(app.buttons["Mark visited"].firstMatch, "Mark visited")
        check(app.buttons["Visited"].firstMatch.waitForExistence(timeout: 5), "marking a place visited")
        check(text("Left to do nearby").exists || app.staticTexts["LEFT TO DO NEARBY"].exists, "a place card lists what's near"); shot("place")
        for _ in 0..<3 where !(text("Handy nearby").exists || app.staticTexts["HANDY NEARBY"].exists) { app.swipeUp(velocity: .slow) }
        check(text("Handy nearby").exists || app.staticTexts["HANDY NEARBY"].exists, "and the closest gas, guns and cash"); shot("handy"); close()

        // a route through a region
        tap(app.buttons["Show all of Leonida"].firstMatch, "Show all of Leonida"); shot("overview")
        tap(app.buttons["Search"].firstMatch, "Search for a region")
        let f2 = app.textFields.firstMatch; tap(f2, "the search field"); f2.typeText("ambrosia")
        tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Ambrosia'")).firstMatch, "Ambrosia"); shot("region")
        if app.buttons["Plan a route"].firstMatch.waitForExistence(timeout: 4) { tap(app.buttons["Plan a route"].firstMatch, "Plan a route"); shot("route") }
        close()

        // your own pin: press and hold the map
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.42)).press(forDuration: 1.0)
        check(app.buttons["Delete pin"].waitForExistence(timeout: 6) || app.textFields["Name"].exists, "press and hold drops a pin"); shot("mypin"); close()

        tap(app.buttons["Story"].firstMatch, "Story"); shot("story")
        tap(button("What's left"), "What's left in Story")
        check(app.buttons["Close"].firstMatch.waitForExistence(timeout: 6), "Story opens What's left on the map"); shot("left-from-story"); close()
        tap(app.buttons["Settings"].firstMatch, "Settings"); shot("settings")
    }

    // the widget on a real Home Screen: tick a place in the app, add the widget, look at it, tap it
    func testWidget() {
        start(); XCUIDevice.shared.press(.home)
        let home = XCUIApplication(bundleIdentifier: "com.apple.springboard"); Thread.sleep(forTimeInterval: 2)
        home.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7)).press(forDuration: 2.5)
        if home.buttons["Edit"].waitForExistence(timeout: 6) { home.buttons["Edit"].tap() }
        tap(home.buttons["Add Widget"].firstMatch, "Add Widget")
        let field = home.searchFields.firstMatch; tap(field, "the widget search"); field.typeText("Flamingo"); shot("widget-search")
        tap(home.staticTexts.matching(NSPredicate(format: "label == 'Flamingo'")).firstMatch, "Flamingo in the list"); Thread.sleep(forTimeInterval: 6); shot("widget-gallery")   // the previews take a moment
        home.swipeLeft(); Thread.sleep(forTimeInterval: 1)
        tap(home.buttons.matching(NSPredicate(format: "label CONTAINS 'Add Widget'")).firstMatch, "add it")
        if home.buttons["Done"].waitForExistence(timeout: 5) { home.buttons["Done"].tap() }
        Thread.sleep(forTimeInterval: 3); shot("widget")
        let w = home.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'of 131 visited'")).firstMatch
        check(w.waitForExistence(timeout: 10), "the widget shows your progress"); if w.exists { w.tap() }
        check(app.wait(for: .runningForeground, timeout: 10), "a tap opens the app"); shot("widget-opened")
        check(app.buttons["Mark visited"].firstMatch.waitForExistence(timeout: 8) || app.buttons["Mark hit"].firstMatch.exists, "on the next place's card")
    }
}
