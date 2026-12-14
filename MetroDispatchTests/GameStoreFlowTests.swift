import XCTest
@testable import PSCoreEMS

@MainActor
final class GameStoreFlowTests: XCTestCase {
    private func desk() -> GameStore {
        let game = GameStore(testing: true)
        game.state.started = true
        game.state.money = 500_000
        game.state.simSeconds = 8 * 3600
        game.state.stations = [Station(id: "st", name: "Geraldton", coordinate: Coordinate(latitude: -28.7786, longitude: 114.6146))]
        game.state.hospitals = [Hospital(id: "gh", name: "Geraldton Hospital", coordinate: Coordinate(latitude: -28.77, longitude: 114.62))]
        game.state.guardAskHire = false
        game.state.guardHeadcount = 24
        game.soundOn = false
        return game
    }

    func testBuyingAVehicleAssignsACrew() {
        let game = desk()
        let error = game.buyQuotedVehicle(kind: .bls, chassis: .sprinter, fit: .standard, used: false, finance: false)
        XCTAssertNil(error)
        XCTAssertEqual(game.state.vehicles.count, 1)
        let unitId = game.state.vehicles[0].id
        let crew = game.state.crew.filter { $0.unitId == unitId && $0.hired }
        XCTAssertEqual(crew.count, 2)
        XCTAssertLessThan(game.state.money, 500_000)
    }

    func testShiftEndClearsOvertimeAndBringsRelief() {
        let game = desk()
        XCTAssertNil(game.buyQuotedVehicle(kind: .bls, chassis: .sprinter, fit: .standard, used: false, finance: false))
        let unitId = game.state.vehicles[0].id
        guard let index = game.state.crew.firstIndex(where: { $0.unitId == unitId }) else {
            return XCTFail("Missing crew")
        }
        game.state.crew[index].overtime = true
        game.state.crew[index].shiftEndsAt = game.state.simSeconds - 10
        game.stepCrew(1)
        XCTAssertFalse(game.state.crew[index].overtime)
        XCTAssertFalse(game.state.crew[index].onDuty)
        XCTAssertNotNil(game.state.crew.first { $0.unitId == unitId && $0.onDuty && $0.id != game.state.crew[index].id })
    }

    func testSickCallReleasesTheUnit() {
        let game = desk()
        XCTAssertNil(game.buyQuotedVehicle(kind: .bls, chassis: .sprinter, fit: .standard, used: false, finance: false))
        let unitId = game.state.vehicles[0].id
        let person = game.state.crew.first { $0.unitId == unitId }!
        game.callInSick(person.id)
        let updated = game.state.crew.first { $0.id == person.id }!
        XCTAssertTrue(updated.sick)
        XCTAssertFalse(updated.onDuty)
        XCTAssertNil(updated.unitId)
        XCTAssertGreaterThan(updated.offUntil, game.state.simSeconds)
    }

    func testApprovedLeaveTakesThePersonOffTheTruck() {
        let game = desk()
        XCTAssertNil(game.buyQuotedVehicle(kind: .bls, chassis: .sprinter, fit: .standard, used: false, finance: false))
        let unitId = game.state.vehicles[0].id
        let person = game.state.crew.first { $0.unitId == unitId }!
        game.setLeave(person.id, approve: true)
        let updated = game.state.crew.first { $0.id == person.id }!
        XCTAssertTrue(updated.onLeave)
        XCTAssertFalse(updated.onDuty)
        XCTAssertNil(updated.unitId)
        XCTAssertEqual(updated.leaveAnnual, 7)
    }

    func testSupportUnitAssignAndRelease() {
        let game = desk()
        XCTAssertNil(game.buyQuotedVehicle(kind: .bls, chassis: .sprinter, fit: .standard, used: false, finance: false))
        XCTAssertNil(game.buyQuotedVehicle(kind: .rapid, chassis: .transit, fit: .basic, used: false, finance: false))
        let primary = game.state.vehicles[0]
        let support = game.state.vehicles[1]
        game.state.incidents = [Incident(
            id: "job",
            number: "STJ-1",
            priority: .p2,
            type: "Chest pain",
            coordinate: primary.coordinate,
            address: "Marine Terrace",
            poiId: "p",
            patientName: "Avery",
            patientAge: 40,
            patientSex: "female",
            transcript: "Pain",
            caller: "Casey",
            needsTransport: true,
            transportChosen: nil,
            hospitalId: nil,
            hospitalName: nil,
            status: .onscene,
            unitId: primary.id,
            openedAt: game.state.simSeconds,
            assignedAt: game.state.simSeconds,
            responseMinutes: 4,
            sceneSeconds: 40,
            revenue: 0,
            linkedId: nil,
            closedAt: nil,
            transported: false
        )]
        game.state.vehicles[0].incidentId = "job"
        game.state.vehicles[0].status = .onscene
        game.assignSupport(call: "job", unit: support.id)
        XCTAssertEqual(game.state.vehicles[1].supportIncidentId, "job")
        XCTAssertNil(game.state.vehicles[1].incidentId)
        XCTAssertEqual(game.state.incidents[0].supportUnitIds, [support.id])
        game.state.vehicles[0].supportIncidentId = "other"
        game.releaseSupport(0)
        XCTAssertNil(game.state.vehicles[1].supportIncidentId)
        XCTAssertEqual(game.state.vehicles[0].supportIncidentId, "other")
        XCTAssertTrue(game.state.incidents[0].supportUnitIds.isEmpty)
    }

    func testManagerSpendGuardSendsThePurchaseToApprovals() {
        let game = desk()
        game.acceptManager(style: "Balanced")
        game.state.playerControl = false
        game.state.managerMode = true
        game.state.guardSpendLimit = 1_000
        game.state.guardAskPurchase = 500
        game.state.spendThisFortnight = 900
        let before = game.state.money
        let error = game.buyQuotedVehicle(kind: .bls, chassis: .sprinter, fit: .standard, used: false, finance: false)
        XCTAssertEqual(error, "Waiting in Approvals.")
        XCTAssertEqual(game.state.money, before)
        XCTAssertTrue(game.state.vehicles.isEmpty)
        XCTAssertFalse(game.state.approvals.isEmpty)
        game.takeControl()
        XCTAssertTrue(game.state.playerControl)
        XCTAssertFalse(game.state.managerMode)
    }
}
