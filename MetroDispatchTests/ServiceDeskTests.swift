import XCTest
@testable import PSCoreEMS

final class ServiceDeskTests: XCTestCase {
    func testCatalogIsLargeAndDistinct() {
        let items = ServiceCatalog.all
        XCTAssertEqual(items.count, 152)
        XCTAssertEqual(Set(items.map(\.id)).count, items.count)
        XCTAssertEqual(ServiceCatalog.restocks.count, 48)
        XCTAssertEqual(ServiceCatalog.treatments.count, 48)
        XCTAssertEqual(Set(ServiceCatalog.restocks.map(\.key)).count, 48)
        XCTAssertEqual(Set(ServiceCatalog.treatments.map(\.magnitude)).count, Set(ServiceCatalog.treatments.map(\.magnitude)).count)
        XCTAssertTrue(ServiceCatalog.orders.allSatisfy { $0.kind != "treatment" })
    }
}

@MainActor
final class ServiceDeskFlowTests: XCTestCase {
    private func desk() -> GameStore {
        let game = GameStore(testing: true)
        game.state.started = true
        game.state.money = 5_000_000
        game.state.simSeconds = 8 * 3600
        game.state.hospitals = [Hospital(id: "gh", name: "Geraldton Hospital", coordinate: Geraldton.coordinate, beds: 10, occupied: 10, diversion: true)]
        game.state.vehicles = [Vehicle(
            id: "u1", callsign: "STJ 31", kind: .ambulance, stationId: "st",
            coordinate: Geraldton.coordinate, heading: 0, status: .available, code: 2,
            fuel: 40, condition: 50, odometerKm: 10, upgrade: 1, incidentId: nil, route: nil,
            progress: 0, speedKmh: 0, holdUntil: 0, mealQueued: false, routeToken: 0
        )]
        game.state.crew = [CrewMember(
            id: "c1", name: "Sam Lee", role: .paramedic, hourly: 46, fatigue: 20,
            hired: true, onDuty: true, overtime: false, unitId: "u1", shiftEndsAt: 99_000, fedAt: 0
        )]
        game.state.incidents = [Incident(
            id: "job", number: "STJ-9", priority: .p2, type: "Chest pain", coordinate: Geraldton.coordinate,
            address: "Marine Terrace", poiId: "p", patientName: "A", patientAge: 60, patientSex: "female",
            transcript: "", caller: "B", needsTransport: true, transportChosen: nil, hospitalId: "gh",
            hospitalName: "Geraldton Hospital", status: .onscene, unitId: "u1", openedAt: game.state.simSeconds,
            assignedAt: nil, responseMinutes: nil, sceneSeconds: 60, revenue: 0, linkedId: nil, closedAt: nil, transported: false
        )]
        game.soundOn = false
        return game
    }

    private func fingerprint(_ game: GameStore) -> String {
        let skill = game.state.crew.map { Int($0.skill) }
        let fuel = game.state.vehicles.map { Int($0.fuel) }
        let condition = game.state.vehicles.map { Int($0.condition) }
        let beds = game.state.hospitals.map(\.beds)
        let diversion = game.state.hospitals.map(\.diversion)
        return [
            String(game.state.money),
            String(describing: game.state.cupboard),
            String(game.state.stations.count),
            String(describing: skill),
            String(describing: fuel),
            String(describing: condition),
            String(describing: beds),
            String(describing: diversion),
            String(game.state.travelAid),
            String(game.state.fatigueCut),
            String(game.state.careGear),
            game.state.serviceDone.joined(separator: ",")
        ].joined(separator: "|")
    }

    func testEveryOrderChangesTheDesk() {
        let game = desk()
        for item in ServiceCatalog.orders {
            let before = fingerprint(game)
            game.performService(item.id)
            XCTAssertNotEqual(before, fingerprint(game), item.id)
        }
        let money = game.state.money
        let stations = game.state.stations.count
        for item in ServiceCatalog.orders where item.kind == "post" || item.kind == "course" || item.kind == "community" {
            game.performService(item.id)
        }
        XCTAssertEqual(game.state.money, money)
        XCTAssertEqual(game.state.stations.count, stations)
        XCTAssertFalse(game.state.hospitals[0].diversion)
        XCTAssertGreaterThan(game.state.hospitals[0].beds, 10)
        XCTAssertGreaterThan(game.state.crew[0].skill, 72)
        XCTAssertGreaterThan(game.state.vehicles[0].fuel, 40)
        XCTAssertGreaterThan(game.state.vehicles[0].condition, 50)
        XCTAssertGreaterThan(game.state.travelAid, 0)
        XCTAssertGreaterThan(game.state.fatigueCut, 0)
        XCTAssertGreaterThan(game.state.careGear, 0)
        XCTAssertEqual(game.state.cupboard.count, ServiceCatalog.restocks.count)
    }

    func testShortBudgetDoesNothing() {
        let game = desk()
        game.state.money = 1
        game.performService("stock-aspirin")
        XCTAssertTrue(game.state.cupboard.isEmpty)
        XCTAssertEqual(game.state.money, 1)
    }

    func testEveryTreatmentConsumesItsOwnStock() {
        let game = desk()
        game.giveCare("job", "care-aspirin")
        XCTAssertEqual(game.state.incidents[0].careBonus, 0)
        for item in ServiceCatalog.restocks {
            game.performService(item.id)
        }
        var expected = 0.0
        for item in ServiceCatalog.treatments {
            let before = game.state.cupboard[item.key, default: 0]
            game.giveCare("job", item.id)
            XCTAssertEqual(game.state.cupboard[item.key, default: 0], before - 1, item.id)
            expected += item.magnitude
            game.giveCare("job", item.id)
        }
        XCTAssertEqual(game.state.incidents[0].careBonus, expected, accuracy: 0.001)
        XCTAssertEqual(game.state.incidents[0].careGiven.count, ServiceCatalog.treatments.count)
    }
}
