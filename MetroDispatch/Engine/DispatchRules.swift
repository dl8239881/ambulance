import Foundation

/// Pure dispatch, staffing, and funding rules. Views and MapKit stay outside this file.
enum DemandCurve {
    /// Mean sim-seconds between new 000 calls. Evening and morning are busier than the night.
    static func interval(hour: Int, midwest: Bool) -> Double {
        let hour = ((hour % 24) + 24) % 24
        let base: Double
        switch hour {
        case 7...9, 16...19: base = 280
        case 10...15: base = 440
        case 20...23, 0...1: base = 620
        default: base = 980
        }
        return midwest ? base * 1.3 : base
    }
}

struct UnitAdvice: Equatable, Identifiable {
    var id: String
    var callsign: String
    var meters: Double
    var etaSeconds: Int
    var staffed: Bool
}

enum UnitAdvisor {
    static func eta(meters: Double, code: Int) -> Int {
        let speed = code == 1 ? 22.0 : 14.0
        return Int((max(40, meters) / speed).rounded())
    }

    static func rank(_ units: [UnitAdvice]) -> [UnitAdvice] {
        units.filter(\.staffed).sorted {
            if $0.etaSeconds == $1.etaSeconds { return $0.meters < $1.meters }
            return $0.etaSeconds < $1.etaSeconds
        }
    }
}

enum OutcomeGrade: String, Codable, Equatable {
    case good, stable, poor

    var label: String {
        switch self {
        case .good: return "Good"
        case .stable: return "Stable"
        case .poor: return "Poor"
        }
    }
}

enum OutcomeScorer {
    static func grade(responseMinutes: Double, targetMinutes: Double, skill: Double, equipment: Int, waitMinutes: Double) -> OutcomeGrade {
        var score = 72.0
        let late = responseMinutes - targetMinutes
        if late > 0 {
            score -= late * 4
        } else {
            score += min(12, -late * 0.4)
        }
        score += (min(100, max(0, skill)) - 50) * 0.22
        score += Double(max(0, equipment)) * 6
        score -= max(0, waitMinutes) * 2.5
        if score >= 68 { return .good }
        if score >= 48 { return .stable }
        return .poor
    }
}

enum QueueRules {
    /// Sim seconds a 000 call can wait before it is dropped.
    static let dropAfter: Double = 8 * 60

    static func shouldDrop(wait: Double) -> Bool {
        wait >= dropAfter
    }
}

struct FundingLine: Codable, Hashable, Equatable {
    var label: String
    var amount: Double
}

struct FundingInput: Equatable {
    var responses: Int
    var onTarget: Int
    var goodOutcomes: Int
    var jobs: Int
    var answered: Int
    var dropped: Int
    var overspent: Bool
    var strikes: Int
    var streak: Int
    var coronerGood: Int = 0
    var coronerMissed: Int = 0
}

struct FundingResult: Equatable {
    var lines: [FundingLine]
    var total: Double
    var strikes: Int
    var streak: Int
    var unlockMidwest: Bool
    var note: String
}

enum FundingCycle {
    /// Later grants are one compressed watch, labelled as the fortnightly health payment.
    /// Two in-game days. At 8× that is about six real hours, so the grant does not arrive every half hour.
    static let watch: Double = 2 * 24 * 3600
    static let firstWatch: Double = 2 * 24 * 3600
    static let baseGrant = 1_500_000.0

    static func settle(_ input: FundingInput) -> FundingResult {
        var lines = [FundingLine(label: "Base WA Health grant", amount: baseGrant)]
        let compliance = input.responses == 0 ? 1.0 : Double(input.onTarget) / Double(max(1, input.responses))
        let responsePay = ((compliance - 0.7) * 6000).rounded()
        lines.append(FundingLine(label: "Response-time adjustment", amount: responsePay))
        let outcomeRate = input.jobs == 0 ? 1.0 : Double(input.goodOutcomes) / Double(max(1, input.jobs))
        let outcomePay = ((outcomeRate - 0.6) * 4000).rounded()
        lines.append(FundingLine(label: "Patient outcome adjustment", amount: outcomePay))
        let attempts = max(1, input.answered + input.dropped)
        let dropRate = Double(input.dropped) / Double(attempts)
        let dropPay = (-dropRate * 5000).rounded()
        lines.append(FundingLine(label: "Call-answer adjustment", amount: dropPay))

        var strikes = input.strikes
        var note = "Watch settled against the WA Health grant."
        if input.overspent {
            strikes += 1
            let cut = strikes >= 2 ? -3000.0 : -1200.0
            lines.append(FundingLine(label: "Overspend review", amount: cut))
            note = strikes >= 2 ? "A funding review cut this grant." : "The budget is overspent. The next review will cut harder."
        } else if strikes > 0 {
            strikes -= 1
        }

        var streak = input.streak
        if compliance >= 0.75 && dropRate < 0.15 && !input.overspent && input.coronerMissed == 0 {
            streak += 1
        } else {
            streak = 0
        }
        let coronerCases = input.coronerGood + input.coronerMissed
        if coronerCases > 0 {
            let rate = Double(input.coronerGood) / Double(coronerCases)
            let pay = ((rate - 0.5) * 2200).rounded()
            lines.append(FundingLine(label: "Coronial compliance", amount: pay))
        }
        if streak >= 2 {
            lines.append(FundingLine(label: "Performance grant", amount: 20_000))
        }
        let penalty = lines.filter { $0.amount < 0 }.reduce(0) { $0 + $1.amount }
        if penalty < -40_000 {
            lines.append(FundingLine(label: "Penalty cap", amount: -40_000 - penalty))
        }
        let total = lines.reduce(0) { $0 + $1.amount }
        return FundingResult(
            lines: lines,
            total: total,
            strikes: strikes,
            streak: streak,
            unlockMidwest: streak >= 2,
            note: note
        )
    }
}

enum StaffingRules {
    static func autoShare(skill: Double, fatigue: Double, accuracy: Double) -> Double {
        let skillPart = min(100, max(0, skill)) / 100
        let accuracyPart = min(100, max(0, accuracy)) / 100
        let drag = min(100, max(0, fatigue)) / 140
        return min(0.85, max(0, skillPart * 0.55 + accuracyPart * 0.35 - drag))
    }

    static func mistakeChance(accuracy: Double, fatigue: Double) -> Double {
        let base = (100 - min(100, max(0, accuracy))) / 220
        return min(0.45, base + min(100, max(0, fatigue)) / 400)
    }

    static func trainCost(level: Int) -> Double {
        650 * Double(max(0, level) + 1)
    }

    static func trainGain(level: Int) -> Double {
        max(4, 10 - Double(max(0, level)))
    }

    static func onShift(nightShift: Bool, hour: Int) -> Bool {
        let day = (7..<19).contains(((hour % 24) + 24) % 24)
        return nightShift ? !day : day
    }
}

enum BudgetRules {
    static let startCash = 1_500_000.0
    static let ambulance = 72_000.0
    static let console = 45_000.0
    static let equipment = 35_000.0
    static func upkeep(stations: Int) -> Double { Double(max(0, stations)) * 40 }
    static func signOn(hourly: Double) -> Double { hourly * 8 }
}

enum StationCatalog {
    struct Site: Equatable, Identifiable {
        var id: String { name }
        var name: String
        var latitude: Double
        var longitude: Double
        var cost: Int
        var midwest: Bool
    }

    static let sites: [Site] = [
        Site(name: "Geraldton", latitude: -28.7786, longitude: 114.6146, cost: 0, midwest: false),
        Site(name: "Rangeway", latitude: -28.7890, longitude: 114.6400, cost: 110_000, midwest: false),
        Site(name: "Bluff Point", latitude: -28.7370, longitude: 114.6220, cost: 110_000, midwest: false),
        Site(name: "Beachlands", latitude: -28.8030, longitude: 114.5980, cost: 120_000, midwest: false),
        Site(name: "Northampton", latitude: -28.3510, longitude: 114.6350, cost: 150_000, midwest: true),
        Site(name: "Dongara", latitude: -29.2510, longitude: 114.9330, cost: 150_000, midwest: true)
    ]
}

enum DispatcherDrafts {
    static let traits = ["Calm under pressure", "Fast typist", "Local roads", "Night owl", "Careful reader"]

    static func make(id: String, name: String, index: Int, hired: Bool) -> Dispatcher {
        let skill = min(92, 48 + Double(index % 5) * 7)
        return Dispatcher(
            id: id,
            name: name,
            skill: skill,
            speed: min(95, 50 + Double(index % 4) * 8),
            accuracy: min(96, 55 + Double((index + 2) % 5) * 6),
            trait: traits[index % traits.count],
            salary: 36 + Double(index % 6) * 4,
            fatigue: hired ? 6 : 0,
            hired: hired,
            onDuty: hired,
            nightShift: index % 2 == 1,
            training: 0
        )
    }
}
