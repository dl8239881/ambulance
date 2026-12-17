import XCTest
@testable import PSCoreEMS

final class FatalCallTests: XCTestCase {
    func testFatalTypesAndBadges() {
        XCTAssertTrue(FatalCalls.isFatal("Fatal road crash"))
        XCTAssertTrue(FatalCalls.isFatal("Fatal drowning"))
        XCTAssertTrue(FatalCalls.isFatal("Non-survivable cardiac arrest"))
        XCTAssertTrue(FatalCalls.isFatal("Deceased on arrival"))
        XCTAssertTrue(FatalCalls.isFatal("Fatal farm incident"))
        XCTAssertFalse(FatalCalls.isFatal("Chest pain"))
        XCTAssertEqual(FatalCalls.badge(priority: .p2, fatal: true), "FATAL")
        XCTAssertEqual(FatalCalls.badge(priority: .p1, fatal: false), "P1")
        XCTAssertEqual(FatalCalls.badge(priority: .p2, fatal: false), "P2")
        XCTAssertEqual(FatalCalls.badge(priority: .p4, fatal: false), "P3")
        XCTAssertEqual(FatalCalls.symbol(priority: .p1, fatal: true), "cross.circle.fill")
    }
}

@MainActor
final class FatalDeskTests: XCTestCase {
    func testRecordingAFatalCallOpensTheCoroner() {
        let game = GameStore(testing: true)
        game.state.started = true
        game.state.simSeconds = 8 * 3600
        game.soundOn = false
        game.state.incidents = [Incident(
            id: "fatal", number: "STJ-9", priority: .p2, type: "Fatal road crash", coordinate: Geraldton.coordinate,
            address: "North West Coastal Highway", poiId: "p", patientName: "A", patientAge: 40, patientSex: "male",
            transcript: "", caller: "B", needsTransport: false, transportChosen: nil, hospitalId: nil, hospitalName: nil,
            status: .onscene, unitId: nil, openedAt: game.state.simSeconds, assignedAt: nil, responseMinutes: nil,
            sceneSeconds: 120, revenue: 0, linkedId: nil, closedAt: nil, transported: false
        )]
        game.recordFatal(at: 0)
        let call = game.state.incidents[0]
        XCTAssertTrue(call.fatal)
        XCTAssertTrue(call.deceased)
        XCTAssertEqual(call.reportableDeath, true)
        XCTAssertEqual(call.priority, .p1)
        XCTAssertNotNil(call.coronerCaseId)
        XCTAssertEqual(game.state.coronerCases.count, 1)
        XCTAssertTrue(game.state.radio.contains { $0.text.contains("FATAL") })
        XCTAssertTrue(FieldRules.dfesEligible(call.type) || call.fatal)
    }
}

final class LiveActivityStateTests: XCTestCase {
    func testPayloadBuildsTheIslandState() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let payload = LivePayload(
            incidentId: "fatal",
            incidentType: "Fatal road crash",
            address: "North West Coastal Highway, Geraldton",
            unit: "STJ 31 · On scene",
            badge: "FATAL",
            symbol: "cross.circle.fill",
            fatal: true,
            startedAt: start
        )
        let state = payload.state
        XCTAssertEqual(state.badge, "FATAL")
        XCTAssertEqual(state.symbol, "cross.circle.fill")
        XCTAssertEqual(state.incidentType, "Fatal road crash")
        XCTAssertEqual(state.address, "North West Coastal Highway, Geraldton")
        XCTAssertEqual(state.unit, "STJ 31 · On scene")
        XCTAssertEqual(state.startedAt, start)
        XCTAssertTrue(state.fatal)
        let data = try? JSONEncoder().encode(state)
        let decoded = data.flatMap { try? JSONDecoder().decode(DispatchAttributes.ContentState.self, from: $0) }
        XCTAssertEqual(decoded, state)
    }
}
