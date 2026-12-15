import XCTest
@testable import PSCoreEMS

final class ClinicalGateTests: XCTestCase {
    func testPoliceAndSedationAndMonitoringGates() {
        XCTAssertTrue(ClinicalRules.needsPolice(type: "Suicidal patient"))
        XCTAssertTrue(ClinicalRules.needsPolice(type: "Violent patient"))
        XCTAssertFalse(ClinicalRules.needsPolice(type: "Chest pain"))
        XCTAssertTrue(ClinicalRules.maySedate(skill: 80, role: "paramedic"))
        XCTAssertFalse(ClinicalRules.maySedate(skill: 40, role: "paramedic"))
        XCTAssertFalse(ClinicalRules.maySedate(skill: 90, role: "emt"))
        XCTAssertFalse(ClinicalRules.mayMonitor(consent: false, legalOrder: false))
        XCTAssertTrue(ClinicalRules.mayMonitor(consent: true, legalOrder: false))
        XCTAssertTrue(ClinicalRules.mayMonitor(consent: false, legalOrder: true))
    }
}

final class EconomyBalanceTests: XCTestCase {
    func testFortnightGrantIsOneAndAHalfMillion() {
        XCTAssertEqual(EconomyRules.fortnightGrant, 1_500_000)
        XCTAssertEqual(EconomyRules.openingBalance, 1_500_000)
        XCTAssertEqual(FundingCycle.baseGrant, 1_500_000)
        XCTAssertEqual(BudgetRules.startCash, 1_500_000)
    }

    func testMidSizeServiceStaysInCredit() {
        let cost = EconomyRules.fortnightRecurring(EconomyRules.midSize)
        let share = cost / EconomyRules.fortnightGrant
        XCTAssertGreaterThan(EconomyRules.netFortnight(EconomyRules.midSize), 1_000_000)
        XCTAssertGreaterThan(share, 0)
        XCTAssertLessThan(share, 0.20)
    }

    func testStandardAmbulanceIsAtMostAQuarterOfTheGrant() {
        let quote = EconomyRules.quote(kind: .bls, chassis: .sprinter, fit: .standard, used: false)
        XCTAssertLessThanOrEqual(quote.price, EconomyRules.fortnightGrant * 0.25)
        XCTAssertEqual(quote.price, VehicleClass.bls.referencePrice)
    }

    func testOneFortnightBuysSeveralAmbulancesAfterRunningCosts() {
        let ambulance = EconomyRules.quote(kind: .bls, chassis: .sprinter, fit: .standard, used: false).price
        let mica = EconomyRules.quote(kind: .mica, chassis: .sprinter, fit: .standard, used: false).price
        let extra = EconomyRules.quote(kind: .rapid, chassis: .sprinter, fit: .standard, used: false).price
        let leftAfterFour = EconomyRules.fortnightGrant - EconomyRules.fortnightRecurring(EconomyRules.midSize) - ambulance * 4
        let leftAfterTwoMICA = EconomyRules.fortnightGrant - EconomyRules.fortnightRecurring(EconomyRules.midSize) - mica * 2 - extra
        XCTAssertGreaterThan(leftAfterFour, 40_000)
        XCTAssertGreaterThan(leftAfterTwoMICA, 40_000)
    }

    func testTopTierGearIsReachableWithinTwoFortnights() {
        let surplus = EconomyRules.netFortnight(EconomyRules.midSize)
        let latest = EconomyRules.quote(kind: .mica, chassis: .landcruiser, fit: .latest, used: false).price
        let superstation = EconomyRules.building(kind: .superstation, fit: .latest, remote: false, lease: false).upfront
        XCTAssertLessThanOrEqual(latest, surplus)
        XCTAssertLessThanOrEqual(superstation, surplus * 2)
    }

    func testNewerFitOutCostsMoreAndPerformsBetter() {
        let basic = EconomyRules.quote(kind: .bls, chassis: .sprinter, fit: .basic, used: false)
        let latest = EconomyRules.quote(kind: .bls, chassis: .sprinter, fit: .latest, used: false)
        XCTAssertGreaterThan(latest.price, basic.price)
        XCTAssertGreaterThan(latest.outcomeBonus, basic.outcomeBonus)
        XCTAssertLessThan(
            EconomyRules.quote(kind: .bls, chassis: .sprinter, fit: .standard, used: true).price,
            EconomyRules.quote(kind: .bls, chassis: .sprinter, fit: .standard, used: false).price
        )
    }

    func testFinanceIsCappedAtTwiceTheGrant() {
        XCTAssertTrue(EconomyRules.affordable(cash: 0, upfront: 72_000, finance: true, financedOutstanding: 0))
        XCTAssertFalse(EconomyRules.affordable(cash: 0, upfront: 72_000, finance: true, financedOutstanding: EconomyRules.financeCap))
        XCTAssertFalse(EconomyRules.affordable(cash: 1_000, upfront: 72_000, finance: false))
        XCTAssertEqual(EconomyRules.financeCap, 3_000_000)
    }

    func testHarshKPIsStayModest() {
        let harsh = FundingCycle.settle(FundingInput(
            responses: 12,
            onTarget: 0,
            goodOutcomes: 0,
            jobs: 12,
            answered: 0,
            dropped: 12,
            overspent: true,
            strikes: 3,
            streak: 0,
            coronerGood: 0,
            coronerMissed: 4
        ))
        XCTAssertGreaterThan(harsh.total, 1_400_000)
        let penalty = harsh.lines.filter { $0.amount < 0 }.reduce(0) { $0 + $1.amount }
        XCTAssertGreaterThanOrEqual(penalty, -40_000)
    }
}
