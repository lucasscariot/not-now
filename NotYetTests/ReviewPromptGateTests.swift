import XCTest
@testable import NotYet

final class ReviewPromptGateTests: XCTestCase {
    private let day: TimeInterval = 24 * 60 * 60
    private let start = Date(timeIntervalSince1970: 1_000_000)
    private var suiteName = ""
    private var defaults: UserDefaults!

    override func setUpWithError() throws {
        suiteName = "ReviewPromptGateTests.\(UUID().uuidString)"
        defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
    }

    func testAsksFromSecondDecisionOnly() {
        let gate = makeGate()

        XCTAssertFalse(gate.canAsk(decisionCount: 0, isForeground: true, now: start))
        XCTAssertFalse(gate.canAsk(decisionCount: 1, isForeground: true, now: start))
        XCTAssertTrue(gate.canAsk(decisionCount: 2, isForeground: true, now: start))
    }

    func testDoesNotAskDuringFirstLaunch() {
        let gate = makeGate(launches: 1)
        XCTAssertFalse(gate.canAsk(decisionCount: 5, isForeground: true, now: start))

        gate.recordLaunch()
        XCTAssertTrue(gate.canAsk(decisionCount: 5, isForeground: true, now: start))
    }

    func testLeavingForegroundDoesNotConsumeAnAsk() {
        let gate = makeGate()

        XCTAssertFalse(gate.canAsk(decisionCount: 2, isForeground: false, now: start))
        XCTAssertTrue(gate.canAsk(decisionCount: 2, isForeground: true, now: start))
    }

    func testAsksOncePerVersion() {
        let gate = makeGate(version: "1.0.0")
        gate.recordAsk(now: start)
        let later = start.addingTimeInterval(200 * day)

        XCTAssertFalse(gate.canAsk(decisionCount: 2, isForeground: true, now: later))
        XCTAssertTrue(
            makeGate(version: "1.1.0", launches: 0).canAsk(decisionCount: 2, isForeground: true, now: later)
        )
    }

    func testWaitsSixtyDaysBetweenAsks() {
        makeGate(version: "1.0.0").recordAsk(now: start)
        let gate = makeGate(version: "1.1.0")
        let boundary = start.addingTimeInterval(60 * day)

        XCTAssertFalse(gate.canAsk(decisionCount: 2, isForeground: true, now: boundary.addingTimeInterval(-1)))
        XCTAssertTrue(gate.canAsk(decisionCount: 2, isForeground: true, now: boundary))
    }

    func testAsksAtMostThreeTimesInAYear() {
        for index in 0..<3 {
            makeGate(version: "1.\(index).0").recordAsk(now: start.addingTimeInterval(Double(index) * 60 * day))
        }
        let gate = makeGate(version: "2.0.0")
        let yearAfterFirstAsk = start.addingTimeInterval(365 * day)

        XCTAssertFalse(gate.canAsk(decisionCount: 2, isForeground: true, now: yearAfterFirstAsk.addingTimeInterval(-1)))
        XCTAssertTrue(gate.canAsk(decisionCount: 2, isForeground: true, now: yearAfterFirstAsk))
    }

    private func makeGate(version: String = "1.0.0", launches: Int = 2) -> ReviewPromptGate {
        let gate = ReviewPromptGate(defaults: defaults, appVersion: version)
        for _ in 0..<launches {
            gate.recordLaunch()
        }
        return gate
    }
}
