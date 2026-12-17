import Foundation

struct DeathFacts: Equatable {
    var sudden: Bool
    var unnatural: Bool
    var accidental: Bool
    var suicide: Bool
    var inCareOrCustody: Bool
    var doctorCanCertify: Bool
}

enum CoronerRules {
    /// WA-style reportable death test. Expected palliative deaths a doctor can certify are not reportable.
    static func isReportable(_ facts: DeathFacts) -> Bool {
        if facts.suicide || facts.accidental || facts.unnatural || facts.sudden || facts.inCareOrCustody {
            return true
        }
        return !facts.doctorCanCertify
    }

    static func facts(callType: String, resuscitationFailed: Bool) -> DeathFacts {
        let type = callType.lowercased()
        let palliative = type.contains("palliative")
        let accidental = type.contains("mva") || type.contains("fall") || type.contains("crash")
        let suicide = type.contains("suicide")
        let sudden = resuscitationFailed || type.contains("cardiac") || type.contains("collapse") || type.contains("overdose") || accidental || suicide
        return DeathFacts(
            sudden: sudden && !palliative,
            unnatural: suicide || type.contains("overdose") || accidental,
            accidental: accidental,
            suicide: suicide,
            inCareOrCustody: type.contains("custody") || type.contains("in care"),
            doctorCanCertify: palliative
        )
    }

    static func mayBeDeceased(callType: String, roll: Double) -> Bool {
        let type = callType.lowercased()
        if type.contains("palliative") { return roll < 0.62 }
        if type.contains("cardiac") { return roll < 0.4 }
        if type.contains("collapse") || type.contains("mva") || type.contains("fall") || type.contains("overdose") { return roll < 0.14 }
        return roll < 0.03
    }
}

enum CoronerStep {
    static let sequence = [
        "lifeExtinct", "assessed", "notified", "police", "transport", "conveyed", "documented", "closed"
    ]

    static func title(_ step: String) -> String {
        switch step {
        case "lifeExtinct": return "Life extinct confirmed"
        case "assessed": return "Reportable assessed"
        case "notified": return "Coroner notified"
        case "police": return "Police attending"
        case "transport": return "Coronial transport en route"
        case "conveyed": return "Conveyed to State Mortuary"
        case "documented": return "Documentation complete"
        case "closed": return "Closed"
        default: return step
        }
    }

    static func next(after step: String) -> String? {
        guard let index = sequence.firstIndex(of: step), index + 1 < sequence.count else { return nil }
        return sequence[index + 1]
    }
}

struct CoronerStaffProfile: Equatable {
    var skill: Double
    var speed: Double
    var accuracy: Double
    var liaison: Bool
}

struct CoronerAdvance: Equatable {
    var status: String
    var erred: Bool
    var skippedNotify: Bool
    var releaseCrew: Bool
}

enum CoronerDrafts {
    static func make(id: String, name: String, index: Int, hired: Bool) -> CoronerOfficer {
        let liaison = index % 2 == 0
        return CoronerOfficer(
            id: id,
            name: name,
            role: liaison ? "Liaison" : "Investigator",
            skill: min(94, 52 + Double(index % 4) * 8),
            speed: min(96, 48 + Double(index % 5) * 9),
            accuracy: min(97, 58 + Double((index + 1) % 4) * 7),
            salary: 40 + Double(index % 5) * 5,
            fatigue: hired ? 5 : 0,
            hired: hired,
            onDuty: hired,
            nightShift: index % 2 == 1,
            training: 0
        )
    }
}

enum CoronerAutomation {
    static func delay(for step: String, speed: Double) -> Double {
        let base: Double
        switch step {
        case "lifeExtinct": base = 30
        case "assessed": base = 45
        case "notified": base = 60
        case "police": base = 110
        case "transport": base = 160
        case "conveyed": base = 140
        case "documented": base = 70
        default: base = 40
        }
        let pace = max(0.4, 1.4 - min(100, max(0, speed)) / 100)
        return base * pace
    }

    static func errorChance(accuracy: Double, skill: Double) -> Double {
        let mixed = min(100, max(0, accuracy)) * 0.7 + min(100, max(0, skill)) * 0.3
        return max(0.02, (100 - mixed) / 320)
    }

    /// Advances one step. A low roll at assessment skips notification and flags a compliance error.
    static func advance(status: String, roll: Double, staff: CoronerStaffProfile) -> CoronerAdvance {
        let erred = roll < errorChance(accuracy: staff.accuracy, skill: staff.skill)
        if erred && status == "assessed" {
            return CoronerAdvance(status: "police", erred: true, skippedNotify: true, releaseCrew: false)
        }
        guard let next = CoronerStep.next(after: status) else {
            return CoronerAdvance(status: status, erred: false, skippedNotify: false, releaseCrew: false)
        }
        let release = staff.liaison && (next == "police" || next == "transport")
        return CoronerAdvance(status: next, erred: false, skippedNotify: false, releaseCrew: release)
    }
}
