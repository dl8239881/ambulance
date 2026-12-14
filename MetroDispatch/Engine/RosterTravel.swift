import Foundation

enum ShiftClock {
    static func isDay(hour: Int) -> Bool {
        (7..<19).contains(((hour % 24) + 24) % 24)
    }

    static func name(hour: Int) -> String {
        isDay(hour: hour) ? "Day" : "Night"
    }

    static func crossedBoundary(from previousHour: Int, to hour: Int) -> Bool {
        isDay(hour: previousHour) != isDay(hour: hour)
    }
}

struct HandoverItem: Equatable {
    var kind: String
    var title: String
}

enum HandoverRules {
    static func checklist(openIncidents: Int, monitored: Int, coronerOpen: Int, unitsCommitted: Int) -> [HandoverItem] {
        var items: [HandoverItem] = []
        if openIncidents > 0 { items.append(HandoverItem(kind: "incidents", title: "\(openIncidents) open incidents")) }
        if monitored > 0 { items.append(HandoverItem(kind: "patients", title: "\(monitored) monitored patients")) }
        if coronerOpen > 0 { items.append(HandoverItem(kind: "coroner", title: "\(coronerOpen) coroner cases")) }
        if unitsCommitted > 0 { items.append(HandoverItem(kind: "units", title: "\(unitsCommitted) crews still out")) }
        return items
    }

    static func skippedCausesError(itemCount: Int, completed: Bool) -> Bool {
        itemCount > 0 && !completed
    }

    static func rushedCausesError(checked: Int, total: Int) -> Bool {
        total > 0 && checked < total
    }

    static func keptOnOvertime(committedToJob: Bool) -> Bool {
        committedToJob
    }

    static func reliefIsLate(sick: Bool, minutesLate: Int) -> Bool {
        sick || minutesLate >= 15
    }
}

enum TravelPhase: String, CaseIterable, Equatable {
    case departed, enRoute, onSite, returning, complete

    var label: String {
        switch self {
        case .departed: return "Departed"
        case .enRoute: return "En route"
        case .onSite: return "On site"
        case .returning: return "Returning"
        case .complete: return "Complete"
        }
    }
}

enum TravelRules {
    static func next(_ phase: TravelPhase) -> TravelPhase? {
        switch phase {
        case .departed: return .enRoute
        case .enRoute: return .onSite
        case .onSite: return .returning
        case .returning: return .complete
        case .complete: return nil
        }
    }

    static func mode(kilometers: Double) -> String {
        if kilometers > 180 { return "rfds" }
        if kilometers > 90 { return "charter" }
        return "road"
    }

    /// Sim seconds for one leg.
    static func legDuration(kilometers: Double, mode: String) -> Double {
        switch mode {
        case "rfds": return 45 * 60
        case "charter": return 55 * 60
        default: return max(8 * 60, (kilometers / 50) * 3600)
        }
    }

    static func cost(kilometers: Double, mode: String) -> Double {
        switch mode {
        case "rfds": return 1600
        case "charter": return 900
        default: return max(40, kilometers * 1.4)
        }
    }

    static func isWorking(_ phase: TravelPhase) -> Bool {
        phase == .onSite
    }
}

struct SiteStaffing: Equatable {
    var nursesOnSite: Int
    var minimum: Int

    var short: Bool { nursesOnSite < minimum }

    var rampMinutes: Double {
        if nursesOnSite <= 0 { return 70 }
        if short { return 40 }
        return 12
    }

    var bypass: Bool { nursesOnSite <= 0 }

    static let suggestions = ["Move staff", "Call overtime", "Hire agency", "Bypass"]
}
