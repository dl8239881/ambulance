import XCTest
@testable import PSCoreEMS

final class FieldExperienceTests: XCTestCase {
    func testTravelFactorFollowsWeatherNightRoadworksAndStandby() {
        XCTAssertEqual(FieldRules.travelFactor(weather: "Clear", hour: 10, roadworks: false, standby: false), 1)
        XCTAssertEqual(FieldRules.travelFactor(weather: "Heat", hour: 14, roadworks: false, standby: false), 0.90, accuracy: 0.001)
        XCTAssertEqual(FieldRules.travelFactor(weather: "Wind", hour: 11, roadworks: false, standby: false), 0.86, accuracy: 0.001)
        XCTAssertEqual(FieldRules.travelFactor(weather: "Fog", hour: 9, roadworks: false, standby: false), 0.80, accuracy: 0.001)
        XCTAssertEqual(FieldRules.travelFactor(weather: "Storm", hour: 15, roadworks: false, standby: false), 0.72, accuracy: 0.001)
        XCTAssertEqual(FieldRules.travelFactor(weather: "Heat", hour: 23, roadworks: false, standby: false), 0.90 * 0.88, accuracy: 0.001)
        XCTAssertEqual(FieldRules.travelFactor(weather: "Storm", hour: 2, roadworks: true, standby: true), 0.72 * 0.88 * 0.90 * 1.05, accuracy: 0.001)
    }

    func testFatigueRisesInHeatStormAndAtNight() {
        XCTAssertEqual(FieldRules.fatigueMultiplier(weather: "Clear", hour: 10), 1)
        XCTAssertEqual(FieldRules.fatigueMultiplier(weather: "Heat", hour: 13), 1.45, accuracy: 0.001)
        XCTAssertEqual(FieldRules.fatigueMultiplier(weather: "Storm", hour: 16), 1.15, accuracy: 0.001)
        XCTAssertEqual(FieldRules.fatigueMultiplier(weather: "Heat", hour: 1), 1.45 * 1.25, accuracy: 0.001)
    }

    func testHospitalOccupancyDiversionAndOffload() {
        XCTAssertEqual(FieldRules.nextOccupancy(occupied: 2, beds: 10, roll: 0), 3)
        XCTAssertEqual(FieldRules.nextOccupancy(occupied: 9, beds: 10, roll: 0), 8)
        XCTAssertFalse(FieldRules.diverting(occupied: 8, beds: 10))
        XCTAssertTrue(FieldRules.diverting(occupied: 10, beds: 10))
        XCTAssertTrue(FieldRules.clearDiversion(occupied: 8, beds: 10))
        XCTAssertFalse(FieldRules.clearDiversion(occupied: 9, beds: 10))
        XCTAssertEqual(FieldRules.offloadExtra(weather: "Storm"), 120)
        XCTAssertEqual(FieldRules.offloadExtra(weather: "Heat"), 60)
        XCTAssertEqual(FieldRules.offloadExtra(weather: "Clear"), 0)
    }

    func testWaitingCallsUpgradeAndWarnings() {
        XCTAssertEqual(FieldRules.upgraded(priority: .p4, waitedSeconds: 8 * 60), .p3)
        XCTAssertEqual(FieldRules.upgraded(priority: .p3, waitedSeconds: 10 * 60), .p2)
        XCTAssertEqual(FieldRules.upgraded(priority: .p2, waitedSeconds: 12 * 60), .p1)
        XCTAssertNil(FieldRules.upgraded(priority: .p1, waitedSeconds: 30 * 60))
        XCTAssertNil(FieldRules.upgraded(priority: .p3, waitedSeconds: 9 * 60))
        XCTAssertTrue(FieldRules.needsFuelWarning(fuel: 20))
        XCTAssertFalse(FieldRules.needsFuelWarning(fuel: 0))
        XCTAssertFalse(FieldRules.needsFuelWarning(fuel: 40))
        XCTAssertTrue(FieldRules.needsRest(fatigue: 80))
        XCTAssertFalse(FieldRules.needsRest(fatigue: 79))
    }

    func testBriefingsRoadworksAndDFES() {
        XCTAssertNotNil(FieldRules.briefing(hour: 7))
        XCTAssertNotNil(FieldRules.briefing(hour: 19))
        XCTAssertNil(FieldRules.briefing(hour: 8))
        XCTAssertNotNil(FieldRules.roadworks(roll: 5))
        XCTAssertNil(FieldRules.roadworks(roll: 1))
        XCTAssertTrue(FieldRules.dfesEligible("Road crash"))
        XCTAssertTrue(FieldRules.dfesEligible("Structure fire"))
        XCTAssertFalse(FieldRules.dfesEligible("Chest pain"))
        XCTAssertEqual(FieldRules.communityCost, 2_000)
        XCTAssertFalse(FieldRules.beachNote().isEmpty)
        XCTAssertTrue(FieldRules.statusLine(callsign: "STJ 31", status: "Available").contains("STJ 31"))
    }

    func testBadgesUnlockFromRealCounters() {
        let first = FieldRules.earned(jobs: 1, responses: 0, onTarget: 0, answered: 0, dropped: 0, coroner: 0, community: 0, dfes: 0, standby: false, storm: false, tanksFull: false, already: [])
        XCTAssertEqual(first, ["first-job"])
        let more = FieldRules.earned(jobs: 10, responses: 3, onTarget: 3, answered: 5, dropped: 0, coroner: 1, community: 1, dfes: 1, standby: true, storm: true, tanksFull: true, already: ["first-job"])
        XCTAssertFalse(more.contains("first-job"))
        XCTAssertTrue(more.contains("ten-jobs"))
        XCTAssertTrue(more.contains("on-time"))
        XCTAssertTrue(more.contains("storm"))
        XCTAssertEqual(FieldRules.badgeCatalog.count, 10)
    }

    func testWeatherNamesStayInTheKnownSet() {
        let names = Set((0..<24).flatMap { hour in (0..<10).map { FieldRules.nextWeather(hour: hour, roll: $0).name } })
        XCTAssertEqual(names, ["Clear", "Heat", "Wind", "Storm", "Fog"])
    }
}

@MainActor
final class FieldDeskTests: XCTestCase {
    private func desk() -> GameStore {
        let game = GameStore(testing: true)
        game.state.started = true
        game.state.money = EconomyRules.openingBalance
        game.state.simSeconds = 8 * 3600
        game.state.hospitals = [Hospital(id: "gh", name: "Geraldton Hospital", coordinate: Coordinate(latitude: -28.77, longitude: 114.62), beds: 10, occupied: 4)]
        game.state.vehicles = [Vehicle(
            id: "u1", callsign: "STJ 31", kind: .ambulance, stationId: "st",
            coordinate: Coordinate(latitude: -28.7786, longitude: 114.6146),
            heading: 0, status: .available, code: 2, fuel: 90, condition: 95, odometerKm: 10,
            upgrade: 1, incidentId: nil, route: nil, progress: 0, speedKmh: 0, holdUntil: 0,
            mealQueued: false, routeToken: 0
        )]
        game.soundOn = false
        return game
    }

    func testCommunityPostSpendsAndShortFundsDoNot() {
        let game = desk()
        game.fundCommunityPost()
        XCTAssertEqual(game.state.field.community, 1)
        XCTAssertEqual(game.state.money, EconomyRules.openingBalance - FieldRules.communityCost)
        XCTAssertTrue(game.state.field.badges.contains("community"))
        game.state.money = 10
        game.fundCommunityPost()
        XCTAssertEqual(game.state.field.community, 1)
    }

    func testDFESOnlyForCrashAndFire() {
        let game = desk()
        game.state.incidents = [
            Incident(id: "crash", number: "STJ-1", priority: .p1, type: "Road crash", coordinate: Geraldton.coordinate, address: "Highway", poiId: "p", patientName: "A", patientAge: 30, patientSex: "male", transcript: "", caller: "B", needsTransport: true, transportChosen: nil, hospitalId: nil, hospitalName: nil, status: .pending, unitId: nil, openedAt: game.state.simSeconds, assignedAt: nil, responseMinutes: nil, sceneSeconds: 60, revenue: 0, linkedId: nil, closedAt: nil, transported: false),
            Incident(id: "chest", number: "STJ-2", priority: .p2, type: "Chest pain", coordinate: Geraldton.coordinate, address: "Marine Terrace", poiId: "q", patientName: "C", patientAge: 50, patientSex: "female", transcript: "", caller: "D", needsTransport: true, transportChosen: nil, hospitalId: nil, hospitalName: nil, status: .pending, unitId: nil, openedAt: game.state.simSeconds, assignedAt: nil, responseMinutes: nil, sceneSeconds: 60, revenue: 0, linkedId: nil, closedAt: nil, transported: false)
        ]
        game.requestDFES("chest")
        XCTAssertEqual(game.state.field.dfes, 0)
        game.requestDFES("crash")
        XCTAssertEqual(game.state.field.dfes, 1)
        game.requestDFES("crash")
        XCTAssertEqual(game.state.field.dfes, 1)
        XCTAssertTrue(game.state.field.badges.contains("dfes"))
    }

    func testStandbyAndALateCallUpgrade() {
        let game = desk()
        game.setStandby(true)
        XCTAssertTrue(game.state.field.standby)
        XCTAssertTrue(game.state.field.standbyUsed)
        XCTAssertTrue(game.state.field.badges.contains("standby"))
        game.state.incidents = [Incident(
            id: "late", number: "STJ-3", priority: .p2, type: "Fall", coordinate: Geraldton.coordinate,
            address: "Wandina", poiId: "w", patientName: "E", patientAge: 70, patientSex: "male",
            transcript: "", caller: "F", needsTransport: false, transportChosen: nil, hospitalId: nil,
            hospitalName: nil, status: .pending, unitId: nil, openedAt: game.state.simSeconds - 13 * 60,
            assignedAt: nil, responseMinutes: nil, sceneSeconds: 60, revenue: 0, linkedId: nil,
            closedAt: nil, transported: false
        )]
        game.state.field.nextPassAt = 0
        game.stepField()
        XCTAssertEqual(game.state.incidents[0].priority, .p1)
        XCTAssertGreaterThan(game.state.field.weatherUntil, game.state.simSeconds)
    }
}
