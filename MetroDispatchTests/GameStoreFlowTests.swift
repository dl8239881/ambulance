import XCTest
@testable import PSCoreEMS

@MainActor
final class GameStoreFlowTests: XCTestCase {
    private func desk() -> GameStore {
        let game = GameStore(testing: true)
        game.state.started = true
        game.state.money = EconomyRules.openingBalance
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
        XCTAssertLessThan(game.state.money, EconomyRules.openingBalance)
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

    func testReturningSecondmentRestoresDutyOnceAndKeepsSick() {
        let game = desk()
        let crew = game.makeCrew(role: .paramedic, hired: true)
        game.state.crew = [crew]
        game.state.crew[0].sick = true
        game.state.crew[0].onDuty = false
        game.state.secondments = [Secondment(
            id: "trip",
            personId: crew.id,
            personName: crew.name,
            kind: "Secondment",
            destination: "Geraldton Hospital",
            destinationCoordinate: Coordinate(latitude: -28.77, longitude: 114.62),
            origin: Coordinate(latitude: -28.7786, longitude: 114.6146),
            phase: TravelPhase.returning.rawValue,
            mode: "road",
            startedAt: game.state.simSeconds - 100,
            nextAt: game.state.simSeconds - 1,
            kilometers: 4
        )]
        game.stepTravel()
        XCTAssertTrue(game.state.secondments.isEmpty)
        XCTAssertTrue(game.state.crew[0].sick)
        XCTAssertFalse(game.state.crew[0].onDuty)
        game.stepTravel()
        XCTAssertTrue(game.state.crew[0].sick)
    }

    func testApprovedVehiclePurchaseRunsAndCountsTheSpend() {
        let game = desk()
        game.acceptManager(style: "Balanced")
        game.state.playerControl = false
        game.state.managerMode = true
        game.state.guardSpendLimit = 1_000
        game.state.guardAskPurchase = 500
        XCTAssertEqual(game.buyQuotedVehicle(kind: .bls, chassis: .sprinter, fit: .standard, used: false, finance: false), "Waiting in Approvals.")
        let approval = game.state.approvals[0]
        XCTAssertEqual(approval.kind, "vehicle")
        game.decideApproval(approval.id, allow: true)
        XCTAssertEqual(game.state.vehicles.count, 1)
        XCTAssertGreaterThanOrEqual(game.state.spendThisFortnight, approval.amount)
        XCTAssertTrue(game.state.approvals.isEmpty)
    }

    func testRejectedApprovalDoesNotBuy() {
        let game = desk()
        game.acceptManager(style: "Balanced")
        game.state.playerControl = false
        game.state.managerMode = true
        game.state.guardSpendLimit = 1_000
        game.state.guardAskPurchase = 500
        _ = game.buyQuotedVehicle(kind: .bls, chassis: .sprinter, fit: .standard, used: false, finance: false)
        let approval = game.state.approvals[0]
        game.decideApproval(approval.id, allow: false)
        XCTAssertTrue(game.state.vehicles.isEmpty)
        XCTAssertEqual(game.state.spendThisFortnight, 0)
    }

    func testPlayerPauseIsNotClearedByAFundingSheet() {
        let game = desk()
        game.state.speed = 0
        game.pauseForOverlay(true)
        game.pauseForOverlay(false)
        XCTAssertEqual(game.state.speed, 0)
        game.state.speed = 2
        game.pauseForOverlay(true)
        XCTAssertEqual(game.state.speed, 0)
        game.pauseForOverlay(false)
        XCTAssertEqual(game.state.speed, 2)
    }

    func testSedationUsesCrewSkillAndDoesNotRepeat() {
        let game = desk()
        var crew = game.makeCrew(role: .paramedic, hired: true)
        crew.skill = 90
        crew.unitId = "unit"
        game.state.crew = [crew]
        game.state.incidents = [sampleIncident(id: "job", unitId: "unit")]
        let before = game.state.incidents[0].sceneSeconds
        game.authoriseSedation("job", roll: 0)
        XCTAssertTrue(game.state.incidents[0].sedationAuthorised)
        XCTAssertLessThan(game.state.incidents[0].sceneSeconds, before)
        let held = game.state.incidents[0].sceneSeconds
        game.authoriseSedation("job", roll: 0.99)
        XCTAssertEqual(game.state.incidents[0].sceneSeconds, held)
        XCTAssertFalse(game.state.incidents[0].sedationFailed)
    }

    func testSecondmentChargesAndBlocksASecondTrip() {
        let game = desk()
        let crew = game.makeCrew(role: .paramedic, hired: true)
        game.state.crew = [crew]
        let before = game.state.money
        game.startSecondment(personId: crew.id, destination: "Geraldton Hospital")
        XCTAssertFalse(game.state.crew[0].onDuty)
        XCTAssertLessThan(game.state.money, before)
        XCTAssertEqual(game.state.secondments.count, 1)
        game.startSecondment(personId: crew.id, destination: "Geraldton Hospital")
        XCTAssertEqual(game.state.secondments.count, 1)
    }

    func testRePresentationIsOnlyScheduledForAttendedCalls() {
        let game = desk()
        game.state.incidents = [
            sampleIncident(id: "attended", unitId: nil),
            sampleIncident(id: "stood", unitId: nil),
            sampleIncident(id: "prank", unitId: nil),
            sampleIncident(id: "follow", unitId: nil)
        ]
        game.state.incidents[0].responseMinutes = 6
        game.state.incidents[0].patientId = "pat-1"
        game.state.incidents[2].prank = true
        game.state.incidents[2].responseMinutes = 4
        game.state.incidents[3].poiId = "follow"
        game.state.incidents[3].responseMinutes = 4
        game.closeCall(0, transported: false)
        game.closeCall(1, transported: false)
        game.closeCall(2, transported: false)
        game.closeCall(3, transported: true)
        XCTAssertEqual(game.state.returns.count, 1)
        XCTAssertEqual(game.state.returns[0].patientId, "pat-1")
        XCTAssertFalse(game.shouldRepresent(game.state.returns[0], roll: 0.5))
        XCTAssertTrue(game.shouldRepresent(ReturnRisk(id: "r", patientName: "A", patientId: "pat-1", dueAt: 0, monitored: false), roll: 0.05))
    }

    private func sampleIncident(id: String, unitId: String?) -> Incident {
        Incident(
            id: id,
            number: id,
            priority: .p2,
            type: "Chest pain",
            coordinate: Coordinate(latitude: -28.77, longitude: 114.61),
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
            unitId: unitId,
            openedAt: 0,
            assignedAt: 0,
            responseMinutes: nil,
            sceneSeconds: 80,
            revenue: 0,
            linkedId: nil,
            closedAt: nil,
            transported: false
        )
    }
}
