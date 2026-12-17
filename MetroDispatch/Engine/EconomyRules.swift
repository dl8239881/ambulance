import Foundation

enum VehicleClass: String, CaseIterable, Identifiable, Hashable {
    case ptv, bls, mica, bariatric, rural, rapid, mci, supervisor
    var id: String { rawValue }
    var title: String {
        switch self {
        case .ptv: return "Patient transport"
        case .bls: return "Standard ambulance"
        case .mica: return "MICA ambulance"
        case .bariatric: return "Bariatric ambulance"
        case .rural: return "4WD rural"
        case .rapid: return "Rapid response"
        case .mci: return "MCI support"
        case .supervisor: return "Duty officer"
        }
    }
    /// New price with the reference chassis and Standard fit-out.
    var referencePrice: Double {
        switch self {
        case .ptv: return 42_000
        case .bls: return 72_000
        case .mica: return 125_000
        case .bariatric: return 105_000
        case .rural: return 96_000
        case .rapid: return 38_000
        case .mci: return 190_000
        case .supervisor: return 48_000
        }
    }
}

enum ChassisMake: String, CaseIterable, Identifiable, Hashable {
    case sprinter, crafter, transit, landcruiser, ducato
    var id: String { rawValue }
    var title: String {
        switch self {
        case .sprinter: return "Sprinter"
        case .crafter: return "Crafter"
        case .transit: return "Transit"
        case .landcruiser: return "LandCruiser"
        case .ducato: return "Ducato"
        }
    }
    var priceFactor: Double {
        switch self {
        case .sprinter: return 1
        case .crafter: return 0.96
        case .transit: return 0.93
        case .landcruiser: return 1.06
        case .ducato: return 0.9
        }
    }
    var reliability: Double {
        switch self {
        case .sprinter: return 0.9
        case .crafter: return 0.86
        case .transit: return 0.82
        case .landcruiser: return 0.93
        case .ducato: return 0.8
        }
    }
    var economy: Double {
        switch self {
        case .sprinter: return 11
        case .crafter: return 10.5
        case .transit: return 12
        case .landcruiser: return 14
        case .ducato: return 10
        }
    }
    var topKmh: Double {
        switch self {
        case .sprinter: return 140
        case .crafter: return 135
        case .transit: return 130
        case .landcruiser: return 160
        case .ducato: return 125
        }
    }
}

enum FitTier: String, CaseIterable, Identifiable, Hashable {
    case basic, standard, advanced, latest
    var id: String { rawValue }
    var title: String {
        switch self {
        case .basic: return "Basic"
        case .standard: return "Standard"
        case .advanced: return "Advanced"
        case .latest: return "Latest-gen"
        }
    }
    var priceFactor: Double {
        switch self {
        case .basic: return 0.86
        case .standard: return 1
        case .advanced: return 1.18
        case .latest: return 1.35
        }
    }
    var outcomeBonus: Double {
        switch self {
        case .basic: return 0
        case .standard: return 4
        case .advanced: return 8
        case .latest: return 12
        }
    }
}

enum BuildingKind: String, CaseIterable, Identifiable, Hashable {
    case subcentre, station, superstation, dispatch, hub, accommodation, workshop
    var id: String { rawValue }
    var title: String {
        switch self {
        case .subcentre: return "Volunteer sub-centre"
        case .station: return "Standard station"
        case .superstation: return "Superstation"
        case .dispatch: return "Dispatch expansion"
        case .hub: return "Community hub"
        case .accommodation: return "Staff accommodation"
        case .workshop: return "Workshop"
        }
    }
    var referencePrice: Double {
        switch self {
        case .subcentre: return 110_000
        case .station: return 220_000
        case .superstation: return 480_000
        case .dispatch: return 140_000
        case .hub: return 160_000
        case .accommodation: return 150_000
        case .workshop: return 180_000
        }
    }
    var bays: Int {
        switch self {
        case .subcentre: return 1
        case .station: return 3
        case .superstation: return 6
        default: return 0
        }
    }
}

struct VehicleQuote: Equatable {
    var price: Double
    var reliability: Double
    var litresPer100: Double
    var topKmh: Double
    var perKm: Double
    var outcomeBonus: Double
}

struct BuildingQuote: Equatable {
    var upfront: Double
    var fortnightRent: Double
    var bays: Int
    var turnoutBonus: Double
    var maintenanceCut: Double
}

struct ServiceProfile: Equatable {
    var crews: Int
    var dispatchers: Int
    var nurses: Int
    var ambulances: Int
    var stations: Int
}

enum EconomyRules {
    static let fortnightGrant = 1_500_000.0
    static let openingBalance = 1_500_000.0

    static let midSize = ServiceProfile(crews: 4, dispatchers: 1, nurses: 0, ambulances: 2, stations: 1)

    static func quote(kind: VehicleClass, chassis: ChassisMake, fit: FitTier, used: Bool) -> VehicleQuote {
        let usedCut = used ? 0.68 : 1.0
        let price = (kind.referencePrice * chassis.priceFactor * fit.priceFactor * usedCut).rounded()
        return VehicleQuote(
            price: price,
            reliability: min(0.98, chassis.reliability * (used ? 0.75 : 1) + fit.outcomeBonus / 200),
            litresPer100: chassis.economy * (fit == .latest ? 0.95 : 1),
            topKmh: chassis.topKmh,
            perKm: chassis.economy * 0.18 * (used ? 1.3 : 1),
            outcomeBonus: fit.outcomeBonus
        )
    }

    static func building(kind: BuildingKind, fit: FitTier, remote: Bool, lease: Bool) -> BuildingQuote {
        let remoteFactor = remote ? 1.28 : 1.0
        let price = (kind.referencePrice * fit.priceFactor * remoteFactor).rounded()
        return BuildingQuote(
            upfront: lease ? (price * 0.12).rounded() : price,
            fortnightRent: lease ? (price * 0.035).rounded() : 0,
            bays: kind.bays,
            turnoutBonus: fit.outcomeBonus,
            maintenanceCut: kind == .workshop ? 0.25 : 0
        )
    }

    static func payroll(_ service: ServiceProfile, coroners: Int = 0, manager: Bool = false, overtimeCrews: Int = 0) -> Double {
        Double(service.crews) * 24_000
            + Double(service.dispatchers) * 32_000
            + Double(service.nurses) * 26_000
            + Double(max(0, coroners)) * 18_000
            + (manager ? 4_200 : 0)
            + Double(max(0, overtimeCrews)) * 12_000
    }

    static func runningCosts(_ service: ServiceProfile, rent: Double = 0) -> Double {
        Double(service.stations) * 14_000 + Double(service.ambulances) * 9_000 + rent
    }

    static func fortnightRecurring(_ service: ServiceProfile, rent: Double = 0) -> Double {
        payroll(service) + runningCosts(service, rent: rent)
    }

    static func netFortnight(_ service: ServiceProfile, rent: Double = 0) -> Double {
        fortnightGrant - fortnightRecurring(service, rent: rent)
    }

    static func repayment(principal: Double, fortnights: Int = 8) -> Double {
        let span = max(1, fortnights)
        return (principal * 1.06 / Double(span)).rounded()
    }

    static let financeCap = fortnightGrant * 2

    static func affordable(cash: Double, upfront: Double, finance: Bool, financedOutstanding: Double = 0) -> Bool {
        if finance {
            return financedOutstanding + upfront <= financeCap
        }
        return cash >= upfront
    }

    static func outstanding(payments: [(payment: Double, remaining: Int)]) -> Double {
        payments.reduce(0) { $0 + $1.payment * Double($1.remaining) }
    }
}
