import Foundation

struct MonitorCase: Codable, Identifiable, Hashable {
    var id: String
    var patientName: String
    var consent: Bool
    var legalOrder: Bool
    var active: Bool
    var startedAt: Double
    var note: String
}

struct OpsManager: Codable, Hashable {
    var id: String
    var name: String
    var style: String
    var skill: Double
    var salary: Double
    var fatigue: Double
    var hired: Bool
    var onLeave: Bool
}

struct DeskApproval: Codable, Identifiable, Hashable {
    var id: String
    var title: String
    var detail: String
    var kind: String
    var amount: Double
    var createdAt: Double
}

struct ManagerNote: Codable, Identifiable, Hashable {
    var id: String
    var text: String
    var at: Double
}

enum ClinicalRules {
    static func needsPolice(type: String) -> Bool {
        let text = type.lowercased()
        return text.contains("suicid") || text.contains("violent") || text.contains("assault") || text.contains("weapon")
    }

    static func maySedate(skill: Double, role: String) -> Bool {
        let clinical = role == "paramedic" || role == "supervisor"
        return clinical && skill >= 70
    }

    static func mayMonitor(consent: Bool, legalOrder: Bool) -> Bool {
        consent || legalOrder
    }
}

enum RosterRules {
    static func sickChance(fatigue: Double, winter: Bool) -> Double {
        let tired = min(100, max(0, fatigue)) / 400
        return min(0.35, 0.02 + tired + (winter ? 0.04 : 0))
    }

    static func coverOrder() -> [String] {
        ["Overtime", "Move staff", "Agency", "Leave the gap"]
    }
}

enum ManagerRules {
    static func withinSpend(spent: Double, amount: Double, limit: Double) -> Bool {
        spent + amount <= limit
    }

    static func needsApproval(amount: Double, askAbove: Double) -> Bool {
        amount >= askAbove
    }
}
