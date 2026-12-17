import ActivityKit
import Foundation

extension Notification.Name {
    static let metroCommand = Notification.Name("metro.command")
    static let metroSnapshot = Notification.Name("metro.snapshot")
    static let metroMotion = Notification.Name("metro.motion")
}

struct DispatchAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var incidentId: String
        var incidentType: String
        var address: String
        var unit: String
        var badge: String
        var symbol: String
        var fatal: Bool
        var startedAt: Date
    }

    var serviceName: String
}

struct LivePayload: Codable, Hashable {
    var incidentId: String
    var incidentType: String
    var address: String
    var unit: String
    var badge: String
    var symbol: String
    var fatal: Bool
    var startedAt: Date

    var state: DispatchAttributes.ContentState {
        DispatchAttributes.ContentState(
            incidentId: incidentId,
            incidentType: incidentType,
            address: address,
            unit: unit,
            badge: badge,
            symbol: symbol,
            fatal: fatal,
            startedAt: startedAt
        )
    }
}

struct BoardCall: Codable, Hashable {
    var id: String
    var number: String
    var priority: Int
    var type: String
    var address: String
}

struct BoardUnit: Codable, Hashable {
    var id: String
    var callsign: String
    var status: String
    var fuel: Int
}

struct BoardTop: Codable, Hashable {
    var title: String
    var detail: String
    var priority: String
    var etaSeconds: Int
}

struct BoardSnapshot: Codable, Hashable {
    var place: String
    var pending: [BoardCall]
    var units: [BoardUnit]
    var top: BoardTop

    static let empty = BoardSnapshot(
        place: "",
        pending: [],
        units: [],
        top: BoardTop(title: "Board clear", detail: "Open a city", priority: "—", etaSeconds: 0)
    )
}

enum BoardStore {
    static let suite = "group.app.pscore.ems"
    static let key = "metro.board"

    static func write(_ snapshot: BoardSnapshot) {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        UserDefaults.standard.set(data, forKey: key)
        UserDefaults(suiteName: suite)?.set(data, forKey: key)
    }

    static func load() -> BoardSnapshot {
        let data = UserDefaults(suiteName: suite)?.data(forKey: key) ?? UserDefaults.standard.data(forKey: key)
        guard let data, let board = try? JSONDecoder().decode(BoardSnapshot.self, from: data) else {
            return .empty
        }
        return board
    }
}
