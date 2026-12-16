import XCTest
@testable import PSCoreEMS

final class ExpansionCatalogTests: XCTestCase {
    func testFiveHundredNinetyDistinctAdvancements() {
        let items = ExpansionCatalog.all
        XCTAssertEqual(items.count, 590)
        XCTAssertEqual(Set(items.map(\.id)).count, 590)
        XCTAssertEqual(ExpansionCatalog.channels.count, 8)
        XCTAssertEqual(ExpansionCatalog.canned.count, 100)
        XCTAssertEqual(ExpansionCatalog.blackspots.count, 40)
        XCTAssertEqual(ExpansionCatalog.research.count, 120)
        XCTAssertEqual(ExpansionCatalog.presentations.count, 60)
        XCTAssertEqual(EMSCopy.themes.count, 115)
    }
}

@MainActor
final class ExpansionFlowTests: XCTestCase {
    private func desk() -> GameStore {
        let game = GameStore(testing: true)
        game.state.started = true
        game.state.money = 10_000_000
        game.state.simSeconds = 8 * 3600
        game.state.hospitals = [Hospital(id: "gh", name: "Geraldton Hospital", coordinate: Geraldton.coordinate)]
        game.state.vehicles = [Vehicle(
            id: "u1", callsign: "STJ 31", kind: .ambulance, stationId: "st",
            coordinate: Geraldton.coordinate, heading: 0, status: .available, code: 2,
            fuel: 80, condition: 80, odometerKm: 10, upgrade: 1, incidentId: nil, route: nil,
            progress: 0, speedKmh: 0, holdUntil: 0, mealQueued: false, routeToken: 0
        )]
        game.state.crew = [CrewMember(
            id: "c1", name: "Sam Lee", role: .paramedic, hourly: 46, fatigue: 10,
            hired: true, onDuty: true, overtime: false, unitId: "u1", shiftEndsAt: 99_000, fedAt: 0
        )]
        game.soundOn = false
        return game
    }

    private func fingerprint(_ game: GameStore) -> String {
        var parts: [String] = []
        parts.append(String(game.state.money))
        parts.append(game.state.radioChannel)
        parts.append(game.state.scanPlan)
        parts.append(String(game.state.radioVolume))
        parts.append(String(game.state.radioSquelch))
        parts.append(game.state.unitStatusCode)
        parts.append(String(game.state.statusSpeed))
        parts.append(String(game.state.textStep))
        parts.append(String(game.state.hapticLevel))
        parts.append(game.state.priorityChannel)
        parts.append(String(game.state.themeIndex))
        parts.append(game.state.blackspotsDown.joined(separator: ","))
        parts.append(game.state.repeatersUp.joined(separator: ","))
        parts.append(String(game.state.extraCalls.count))
        parts.append(String(game.state.hospitals.count))
        parts.append(String(Int(game.state.crew[0].skill)))
        parts.append(String(game.state.cupboard.count))
        parts.append(String(game.state.careGear))
        parts.append(String(game.state.travelAid))
        parts.append(String(game.state.perks.count))
        parts.append(game.state.field.weather)
        return parts.joined(separator: "|")
    }

    func testEveryExpansionChangesTheDesk() {
        let game = desk()
        for item in ExpansionCatalog.all {
            let before = fingerprint(game)
            game.performExpansion(item.id)
            XCTAssertNotEqual(before, fingerprint(game), item.id)
            XCTAssertEqual(game.state.perks[item.id], item.magnitude, item.id)
        }
        XCTAssertEqual(game.state.perks.count, 590)
        XCTAssertGreaterThan(game.state.hospitals.count, 1)
        XCTAssertGreaterThan(game.state.crew[0].skill, 72)
        XCTAssertFalse(game.state.extraCalls.isEmpty)
    }

    func testResearchIsGated() {
        let game = desk()
        game.performExpansion("research-airway-1")
        XCTAssertNil(game.state.perks["research-airway-1"])
        game.performExpansion("research-airway-0")
        game.performExpansion("research-airway-1")
        XCTAssertNotNil(game.state.perks["research-airway-1"])
    }

    func testBlackspotAndRepeaterChangeRadioCheck() {
        let game = desk()
        let spot = ExpansionCatalog.blackspots[0]
        game.state.vehicles[0].coordinate = Coordinate(latitude: spot.latitude, longitude: spot.longitude)
        XCTAssertTrue(game.radioCheck().contains("loud and clear"))
        game.performExpansion(spot.id)
        XCTAssertTrue(game.radioCheck().contains("No reply"))
        game.performExpansion("repeater-0")
        XCTAssertTrue(game.radioCheck().contains("loud and clear"))
    }

    func testClosedSquelchBlocksCannedTraffic() {
        let game = desk()
        game.state.radioVolume = 0.2
        game.state.radioSquelch = 0.5
        game.performExpansion("msg-0")
        XCTAssertNil(game.state.perks["msg-0"])
        XCTAssertTrue(game.state.serviceNote.contains("Squelch"))
    }
}
