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
        app.launch()
        XCTAssertTrue(app.buttons["people"].waitForExistence(timeout: 15), "the feed didn't appear")
        return app
    }

    /// A thumb's swipe: from the lower right, a little different each time,
    /// so the app scrolls and settles as it does in the hand.
    @MainActor
    private func flick(_ app: XCUIApplication, take: Int) {
        let sway = [0.0, 0.03, -0.02, 0.04, 0.01, -0.03, 0.02][take % 7]
        let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.7 + sway, dy: 0.74 + sway / 2))
        let to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.66 + sway, dy: 0.36 - sway))
        from.press(forDuration: 0.01, thenDragTo: to, withVelocity: XCUIGestureVelocity(1500 + sway * 6000), thenHoldForDuration: 0)
    }

    @MainActor
    private func settle(_ seconds: TimeInterval) {
        _ = XCTWaiter.wait(for: [XCTestExpectation(description: "settle")], timeout: seconds)
    }
}
