import Foundation

struct MonitorCase: Codable, Identifiable, Hashable {
    var id: String
    var patientName: String
    var consent: Bool
    var legalOrder: Bool
    var active: Bool
    var startedAt: Double
    var note: String
    var reviewAt: Double = 0
    var legalExpiresAt: Double = 0

    enum Key: String, CodingKey {
        case id, patientName, consent, legalOrder, active, startedAt, note, reviewAt, legalExpiresAt
    }

    init(id: String, patientName: String, consent: Bool, legalOrder: Bool, active: Bool, startedAt: Double, note: String, reviewAt: Double = 0, legalExpiresAt: Double = 0) {
        self.id = id
        self.patientName = patientName
        self.consent = consent
        self.legalOrder = legalOrder
        self.active = active
        self.startedAt = startedAt
        self.note = note
        self.reviewAt = reviewAt
        self.legalExpiresAt = legalExpiresAt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        id = try c.decode(String.self, forKey: .id)
        patientName = try c.decode(String.self, forKey: .patientName)
        consent = try c.decode(Bool.self, forKey: .consent)
        legalOrder = try c.decode(Bool.self, forKey: .legalOrder)
        active = try c.decode(Bool.self, forKey: .active)
        startedAt = try c.decode(Double.self, forKey: .startedAt)
        note = try c.decode(String.self, forKey: .note)
        reviewAt = (try? c.decodeIfPresent(Double.self, forKey: .reviewAt)) ?? 0
        legalExpiresAt = (try? c.decodeIfPresent(Double.self, forKey: .legalExpiresAt)) ?? 0
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: Key.self)
        try c.encode(id, forKey: .id)
        try c.encode(patientName, forKey: .patientName)
        try c.encode(consent, forKey: .consent)
        try c.encode(legalOrder, forKey: .legalOrder)
        try c.encode(active, forKey: .active)
        try c.encode(startedAt, forKey: .startedAt)
        try c.encode(note, forKey: .note)
        try c.encode(reviewAt, forKey: .reviewAt)
        try c.encode(legalExpiresAt, forKey: .legalExpiresAt)
    }
}

struct ReturnRisk: Codable, Identifiable, Hashable {
    var id: String
    var patientName: String
    var dueAt: Double
    var monitored: Bool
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
        return clinical && skill >= 75
    }

    static func sedationSucceeds(skill: Double, roll: Double) -> Bool {
        roll < min(0.92, max(0.05, skill / 120))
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
