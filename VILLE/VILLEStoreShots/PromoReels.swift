//
//  PromoReels.swift
//  VILLEStoreShots
//
//  Swipes through the reels of a promo video on the iPhone while Xcode
//  records the screen (store/promo/README.md). Only with the reviews that
//  store/promo/record-device-test.sh hands over: any other run, like the
//  store screenshots', skips it.
//

import XCTest

nonisolated final class PromoReels: XCTestCase {
    /// How long each reel stays still: longer than any cut needs.
    private let hold: TimeInterval = 3

    @MainActor
    func testReels() throws {
        continueAfterFailure = false
        let environment = ProcessInfo.processInfo.environment
        guard let reviews = environment["PROMO_REVIEWS"], let count = environment["PROMO_COUNT"].flatMap(Int.init) else {
            throw XCTSkip("no promo reviews: this one runs from store/promo/record-device-test.sh")
        }
        let posters = environment["PROMO_POSTERS"] ?? "1"

        // Once through to download the art, so the take has no skeletons.
        let rehearsal = launch(reviews, posters: posters)
        settle(4)
        for _ in 0..<count {
            settle(1.5)
            rehearsal.swipeUp()
        }
        XCTAssertTrue(rehearsal.descendants(matching: .any)["fin"].waitForExistence(timeout: 5), "never reached the end card")
        rehearsal.terminate()

        let app = launch(reviews, posters: posters)
        var moments: [String] = []
        let start = Date()
        func mark(_ name: String) { moments.append(String(format: "%.2f %@", Date().timeIntervalSince(start), name)) }

        settle(hold + 2)
        for reel in 1...count {
            mark("swipe from \(reel)")
            flick(app, take: reel)
            settle(hold)
        }
        XCTAssertTrue(app.descendants(matching: .any)["fin"].exists, "the take didn't end on the end card")
        settle(hold)
        mark("keep reading")
        app.buttons["Keep reading"].tap()
        settle(hold)
        mark("end")

        let notes = XCTAttachment(string: moments.joined(separator: "\n"))
        notes.name = "moments"
        notes.lifetime = .keepAlways
        add(notes)
    }

    /// The video about Bookmarks: reads, saves some, passes one by, then finds
    /// them in People and opens the first one again. PROMO_SAVES says what to do
    /// on each reel after the first, "1" to bookmark it and "0" to pass it by.
    @MainActor
    func testBookmarks() throws {
        continueAfterFailure = false
        let environment = ProcessInfo.processInfo.environment
        guard let reviews = environment["PROMO_REVIEWS"], let saves = environment["PROMO_SAVES"], let reopen = environment["PROMO_REOPEN"] else {
            throw XCTSkip("no promo reviews: this one runs from store/promo/record-device-test.sh")
        }
        var moments: [String] = []
        // Once through to download the art, then the take.
        for isTake in [false, true] {
            let app = launch(reviews, posters: "1")
            let start = Date()
            func mark(_ name: String) {
                if isTake { moments.append(String(format: "%.2f %@", Date().timeIntervalSince(start), name)) }
            }
            settle(hold + 3)
            for (index, save) in saves.enumerated() {
                mark("swipe to \(index + 2)")
                flick(app, take: index)
                settle(hold)
                guard save == "1" else { continue }
                let bookmark = try XCTUnwrap(
                    app.buttons.matching(NSPredicate(format: "label == 'Bookmark'")).allElementsBoundByIndex.first(where: \.isHittable),
                    "no bookmark on reel \(index + 2)"
                )
                mark("bookmark \(index + 2)")
                bookmark.tap()
                settle(hold)
            }
            mark("people")
            app.buttons["people"].tap()
            settle(hold)
            let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Bookmarks'")).firstMatch
            XCTAssertTrue(row.waitForExistence(timeout: 5), "People has no Bookmarks row")
            mark("bookmarks")
            row.tap()
            settle(hold)
            // PROMO_BROWSE=1: a look down the list first, and on to the next
            // bookmarks once one is open.
            let browses = environment["PROMO_BROWSE"] == "1"
            if browses {
                mark("scroll the list")
                flick(app, take: 2, velocity: 900)
                settle(hold)
            }
            let film = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", reopen)).firstMatch
            XCTAssertTrue(film.waitForExistence(timeout: 5), "\(reopen) isn't in Bookmarks")
            mark("open \(reopen)")
            XCTAssertTrue(film.isHittable, "\(reopen) isn't on screen")
            film.tap()
            settle(hold)
            for next in 0..<(browses ? 2 : 0) {
                mark("scroll the page \(next + 1)")
                flick(app, take: next, velocity: 1100)
                settle(hold)
            }
            settle(2)
            mark("end")
            app.terminate()
        }

        let notes = XCTAttachment(string: moments.joined(separator: "\n"))
        notes.name = "moments"
        notes.lifetime = .keepAlways
        add(notes)
    }

    /// The app's page as the App Store shows it on this iPhone, for the end of
    /// the video. It looks and never taps anything there. The page comes in the
    /// language of the iPhone and its account: launch arguments don't change it.
    @MainActor
    func testStorePage() throws {
        guard let page = ProcessInfo.processInfo.environment["PROMO_STORE"].flatMap(URL.init(string:)) else {
            throw XCTSkip("no store page: this one runs from store/promo/record-device-test.sh")
        }
        let store = XCUIApplication(bundleIdentifier: "com.apple.AppStore")
        XCUIDevice.shared.system.open(page)
        XCTAssertTrue(store.wait(for: .runningForeground, timeout: 15), "the App Store didn't open")
        settle(9)
        let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        picture.name = "store-page"
        picture.lifetime = .keepAlways
        add(picture)
        store.terminate()
    }

    @MainActor
    private func launch(_ reviews: String, posters: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-StoreScreenshots", "8-promo", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        // The iPhone's own larger text, only for this launch: the video shows
        // the whole screen inside a frame, so it's seen smaller.
        if let size = ProcessInfo.processInfo.environment["PROMO_TEXT"], !size.isEmpty {
            app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategory\(size)"]
        }
        app.launchEnvironment = ["PROMO_REVIEWS": reviews, "PROMO_POSTERS": posters]
        for name in ["PROMO_APPEARANCE", "PROMO_BACKDROPS"] {
            app.launchEnvironment[name] = ProcessInfo.processInfo.environment[name]
        }
        app.launch()
        XCTAssertTrue(app.buttons["people"].waitForExistence(timeout: 15), "the feed didn't appear")
        return app
    }

    /// A thumb's swipe: from the lower right, a little different each time,
    /// so the app scrolls and settles as it does in the hand.
    @MainActor
    private func flick(_ app: XCUIApplication, take: Int, velocity: CGFloat = 1500) {
        let sway = [0.0, 0.03, -0.02, 0.04, 0.01, -0.03, 0.02][take % 7]
        let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.7 + sway, dy: 0.74 + sway / 2))
        let to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.66 + sway, dy: 0.36 - sway))
        from.press(forDuration: 0.01, thenDragTo: to, withVelocity: XCUIGestureVelocity(velocity + sway * 6000), thenHoldForDuration: 0)
    }

    @MainActor
    private func settle(_ seconds: TimeInterval) {
        _ = XCTWaiter.wait(for: [XCTestExpectation(description: "settle")], timeout: seconds)
    }
}
