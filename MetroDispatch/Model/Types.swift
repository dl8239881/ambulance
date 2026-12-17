import Foundation

struct Coordinate: Codable, Hashable {
    var latitude: Double
    var longitude: Double
}

struct Place: Codable, Hashable {
    var name: String
    var label: String
    var coordinate: Coordinate
}

struct PlaceHit: Identifiable, Hashable {
    var id: String
    var name: String
    var label: String
    var coordinate: Coordinate
}

struct Station: Identifiable, Hashable {
    var id: String
    var name: String
    var coordinate: Coordinate
    var bays: Int = 2
    var turnoutBonus: Double = 0
    var maintenanceCut: Double = 0
}

struct Hospital: Identifiable, Hashable {
    var id: String
    var name: String
    var coordinate: Coordinate
    var beds: Int = 10
    var occupied: Int = 2
    var diversion: Bool = false
}

struct POI: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var address: String
    var coordinate: Coordinate
    var kind: String
}

struct RoutePath: Codable, Hashable {
    var coordinates: [Coordinate]
    var cumulative: [Double]
    var distance: Double
    var expectedTravelTime: TimeInterval
    var fallback: Bool

    var total: Double { cumulative.last ?? 0 }
}

enum UnitKind: String, Codable, CaseIterable, Hashable {
    case ambulance
    case rrv
    case supervisor

    var label: String {
        switch self {
        case .ambulance: return "Ambulance"
        case .rrv: return "Rapid response"
        case .supervisor: return "Supervisor"
        }
    }

    var price: Int {
        switch self {
        case .ambulance: return 72_000
        case .rrv: return 38_000
        case .supervisor: return 48_000
        }
    }
}

enum UnitStatus: String, Codable, Hashable {
    case available
    case enroute
    case onscene
    case transporting
    case athospital
    case returning
    case meal
    case maintenance
    case offduty
    case outfuel

    var label: String {
        switch self {
        case .available: return "Available"
        case .enroute: return "En route"
        case .onscene: return "On scene"
        case .transporting: return "Transport"
        case .athospital: return "At hospital"
        case .returning: return "Returning"
        case .meal: return "Meal break"
        case .maintenance: return "Workshop"
        case .offduty: return "Off duty"
        case .outfuel: return "Out of fuel"
        }
    }

    var committed: Bool {
        switch self {
        case .enroute, .onscene, .transporting, .athospital: return true
        default: return false
        }
    }
}

enum CrewRole: String, Codable, Hashable {
    case paramedic
    case emt
    case supervisor

    var wage: Double {
        switch self {
        case .supervisor: return 58
        case .paramedic: return 46
        case .emt: return 34
        }
    }
}

enum CallStatus: String, Codable, Hashable {
    case pending
    case assigned
    case enroute
    case onscene
    case transporting
    case athospital
    case returning
    case closed
    case archived

    var label: String {
        switch self {
        case .pending: return "Active"
        case .assigned: return "Dispatched"
        case .enroute: return "En route"
        case .onscene: return "On scene"
        case .transporting: return "Transport"
        case .athospital: return "At hospital"
        case .returning: return "Returning"
        case .closed: return "Resolved"
        case .archived: return "Archived"
        }
    }

    var isOpen: Bool {
        switch self {
        case .closed, .archived: return false
        default: return true
        }
    }

    /// Order along the desk workflow. Pending sits before Dispatched.
    var rank: Int {
        switch self {
        case .pending: return 0
        case .assigned: return 1
        case .enroute: return 2
        case .onscene: return 3
        case .transporting, .athospital: return 4
        case .returning: return 5
        case .closed: return 6
        case .archived: return 7
        }
    }
}

enum BoardMapStyle: String, CaseIterable, Identifiable, Hashable {
    case muted
    case standard
    case satellite
    case hybrid

    var id: String { rawValue }

    var label: String {
        switch self {
        case .muted: return "Muted"
        case .standard: return "Standard"
        case .satellite: return "Satellite"
        case .hybrid: return "Hybrid"
        }
    }
}

struct FeedChannel: Identifiable, Hashable {
    var id: String
    var name: String
    var detail: String
    var reported: Date

    static let defaults: [FeedChannel] = [
        FeedChannel(id: "ems", name: "EMS Primary", detail: "Channel idle", reported: Date()),
        FeedChannel(id: "tac", name: "EMS Tactical", detail: "Channel idle", reported: Date()),
        FeedChannel(id: "hub", name: "Clinical Hub", detail: "Channel idle", reported: Date()),
        FeedChannel(id: "info", name: "City Info", detail: "Channel idle", reported: Date())
    ]
}

struct DeskContact: Identifiable, Hashable {
    var id: String
    var name: String
    var role: String
    var line: String
}

enum Priority: Int, Codable, CaseIterable, Hashable {
    case p1 = 1
    case p2 = 2
    case p3 = 3
    case p4 = 4

    var targetMinutes: Double {
        switch self {
        case .p1: return 8
        case .p2: return 15
        case .p3: return 25
        case .p4: return 45
        }
    }

    var short: String { "P\(rawValue)" }
}

struct CrewMember: Identifiable, Hashable {
    var id: String
    var name: String
    var role: CrewRole
    var hourly: Double
    var fatigue: Double
    var hired: Bool
    var onDuty: Bool
    var overtime: Bool
    var unitId: String?
    var shiftEndsAt: Double
    var fedAt: Double
    var sick: Bool = false
    var onLeave: Bool = false
    var leaveAnnual: Double = 8
    var leaveSick: Double = 5
    var leaveCarer: Double = 2
    var leaveStudy: Double = 2
    var skill: Double = 72
    var offUntil: Double = 0
}

struct Vehicle: Identifiable, Hashable {
    var id: String
    var callsign: String
    var kind: UnitKind
    var stationId: String
    var coordinate: Coordinate
    var heading: Double
    var status: UnitStatus
    var code: Int
    var fuel: Double
    var condition: Double
    var odometerKm: Double
    var upgrade: Int
    var incidentId: String?
    var route: RoutePath?
    var progress: Double
    var speedKmh: Double
    var holdUntil: Double
    var mealQueued: Bool
    var routeToken: Int
    var vehicleClass: String = "bls"
    var chassis: String = "sprinter"
    var fitTier: String = "standard"
    var reliability: Double = 0.9
    var litresPer100: Double = 11
    var topKmh: Double = 140
    var outcomeBonus: Double = 4
    var supportIncidentId: String? = nil
    var usedVehicle: Bool = false
}

struct Incident: Identifiable, Hashable {
    var id: String
    var number: String
    var priority: Priority
    var type: String
    var coordinate: Coordinate
    var address: String
    var poiId: String
    var patientName: String
    var patientAge: Int
    var patientSex: String
    var transcript: String
    var caller: String
    var needsTransport: Bool
    var transportChosen: Bool?
    var hospitalId: String?
    var hospitalName: String?
    var status: CallStatus
    var unitId: String?
    var openedAt: Double
    var assignedAt: Double?
    var responseMinutes: Double?
    var sceneSeconds: Double
    var revenue: Double
    var linkedId: String?
    var closedAt: Double?
    var transported: Bool
    var emergency: Bool? = nil
    var prank: Bool? = nil
    var outcome: String? = nil
    var waitMinutes: Double? = nil
    var supportUnitIds: [String] = []
    var patientCount: Int = 1
    var complaint: String? = nil
    var deceased: Bool = false
    var deathSuspected: Bool = false
    var lifeExtinctAt: Double? = nil
    var reportableDeath: Bool? = nil
    var coronerCaseId: String? = nil
    var suicidal: Bool = false
    var violent: Bool = false
    var policeRequested: Bool = false
    var policeOnScene: Bool = false
    var sedationAuthorised: Bool = false
    var staged: Bool = false
    var countedBed: Bool = false
    var policeRequestedAt: Double? = nil
    var policeEta: Double = 0
    var sedationFailed: Bool = false
    var sedationBonus: Double = 0
    var patientId: String = ""
    var careGiven: [String] = []
    var careBonus: Double = 0
    var fatal: Bool = false
}

struct CoronerEvent: Codable, Hashable, Identifiable {
    var id: String
    var step: String
    var at: Double
    var actor: String
}

struct CoronerCase: Codable, Identifiable, Hashable {
    var id: String
    var number: String
    var incidentId: String
    var name: String
    var circumstances: String
    var location: String
    var openedAt: Double
    var status: String
    var manual: Bool
    var handlerId: String?
    var handlerName: String?
    var liaison: Bool
    var timeline: [CoronerEvent]
    var nextStepAt: Double
    var skippedNotify: Bool
    var crewReleased: Bool
}

struct CoronerOfficer: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var role: String
    var skill: Double
    var speed: Double
    var accuracy: Double
    var salary: Double
    var fatigue: Double
    var hired: Bool
    var onDuty: Bool
    var nightShift: Bool
    var training: Int

    var liaison: Bool { role == "Liaison" }
}

struct QueuedCall: Codable, Identifiable, Hashable {
    var id: String
    var type: String
    var priority: Priority
    var address: String
    var transcript: String
    var caller: String
    var coordinate: Coordinate
    var needsTransport: Bool
    var arrivedAt: Double
    var poiId: String
    var patientCount: Int
}

struct Dispatcher: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var skill: Double
    var speed: Double
    var accuracy: Double
    var trait: String
    var salary: Double
    var fatigue: Double
    var hired: Bool
    var onDuty: Bool
    var nightShift: Bool
    var training: Int
}

struct Nurse: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var role: String
    var skill: Double
    var salary: Double
    var fatigue: Double
    var hired: Bool
    var onDuty: Bool
    var nightShift: Bool
    var hospitalId: String?
    var sick: Bool
}

struct Secondment: Codable, Identifiable, Hashable {
    var id: String
    var personId: String
    var personName: String
    var kind: String
    var destination: String
    var destinationCoordinate: Coordinate
    var origin: Coordinate
    var phase: String
    var mode: String
    var startedAt: Double
    var nextAt: Double
    var kilometers: Double
}

struct FinanceContract: Codable, Identifiable, Hashable {
    var id: String
    var label: String
    var payment: Double
    var remaining: Int
}

struct LedgerLine: Codable, Identifiable, Hashable {
    var id: String
    var time: Double
    var label: String
    var amount: Double
}

struct FundingReport: Codable, Identifiable, Hashable {
    var id: String
    var time: Double
    var lines: [FundingLine]
    var total: Double
    var note: String
}

struct RadioLine: Codable, Identifiable, Hashable {
    var id: Int
    var time: Double
    var text: String
    var kind: String
}

struct KPIs: Codable, Hashable {
    var responses: Int = 0
    var onTarget: Int = 0
    var jobs: Int = 0
    var revenue: Double = 0
    var payroll: Double = 0
    var fuelCost: Double = 0
    var maintenance: Double = 0
}

struct GameState: Hashable {
    var place: Place?
    var simSeconds: Double
    var speed: Int
    var money: Double
    var stations: [Station]
    var hospitals: [Hospital]
    var pois: [POI]
    var vehicles: [Vehicle]
    var crew: [CrewMember]
    var applicants: [CrewMember]
    var incidents: [Incident]
    var radio: [RadioLine]
    var kpis: KPIs
    var nextIncidentAt: Double
    var wageAcc: Double
    var seq: Int
    var started: Bool
    var poiCursor: Int
    var incidentCounter: Int
    var queue: [QueuedCall] = []
    var dispatchers: [Dispatcher] = []
    var dispatcherApplicants: [Dispatcher] = []
    var ledger: [LedgerLine] = []
    var fundingReports: [FundingReport] = []
    var nextFundingAt: Double = 0
    var nextApplicantAt: Double = 0
    var nextUpkeepAt: Double = 0
    var consoleSeats: Int = 2
    var equipmentLevel: Int = 1
    var overspendStrikes: Int = 0
    var performanceStreak: Int = 0
    var midwestOpen: Bool = false
    var periodResponses: Int = 0
    var periodOnTarget: Int = 0
    var periodGood: Int = 0
    var periodJobs: Int = 0
    var periodAnswered: Int = 0
    var periodDropped: Int = 0
    var coronerCases: [CoronerCase] = []
    var coronerStaff: [CoronerOfficer] = []
    var coronerApplicants: [CoronerOfficer] = []
    var periodCoronerGood: Int = 0
    var periodCoronerMiss: Int = 0
    var nurses: [Nurse] = []
    var nurseApplicants: [Nurse] = []
    var secondments: [Secondment] = []
    var lastShiftHour: Int = 7
    var handoverDue: Bool = false
    var handoverChecked: Int = 0
    var fortnightRent: Double = 0
    var loans: [FinanceContract] = []
    var monitors: [MonitorCase] = []
    var manager: OpsManager? = nil
    var managerMode: Bool = false
    var approvals: [DeskApproval] = []
    var managerFeed: [ManagerNote] = []
    var spendThisFortnight: Double = 0
    var guardSpendLimit: Double = 200_000
    var guardAskHire: Bool = true
    var guardAskPurchase: Double = 80_000
    var guardHeadcount: Int = 24
    var playerControl: Bool = true
    var themeIndex: Int = 0
    var returns: [ReturnRisk] = []
    var field: FieldState = FieldState()
    var cupboard: [String: Int] = [:]
    var serviceDone: [String] = []
    var careGear: Double = 0
    var travelAid: Double = 0
    var fatigueCut: Double = 0
    var serviceNote: String = ""
    var perks: [String: Double] = [:]
    var radioChannel: String = "dispatch"
    var scanPlan: String = ""
    var radioVolume: Double = 1
    var radioSquelch: Double = 0
    var textStep: Int = 3
    var hapticLevel: Int = 1
    var unitStatusCode: String = ""
    var statusSpeed: Double = 1
    var extraCalls: [String] = []
    var repeatersUp: [String] = []
    var blackspotsDown: [String] = []
    var priorityChannel: String = "dispatch"

    static func fresh() -> GameState {
        let start = 7.0 * 3600
        return GameState(
            place: nil,
            simSeconds: start,
            speed: 1,
            money: 18500,
            stations: [],
            hospitals: [],
            pois: [],
            vehicles: [],
            crew: [],
            applicants: [],
            incidents: [],
            radio: [],
            kpis: KPIs(),
            nextIncidentAt: start + 8,
            wageAcc: 0,
            seq: 1,
            started: false,
            poiCursor: 0,
            incidentCounter: 8390
        )
    }
}

enum Prices {
    static let station = 110_000
    static let hire = 250
    static let repair = 480
    static let upgrade = [0, 1400, 2600, 4200]
}

enum GameClock {
    static let simPerReal = 8.0
    static let shift = 12.0 * 3600

    static func text(_ seconds: Double) -> String {
        var whole = Int(seconds.rounded(.down)) % 86400
        if whole < 0 { whole += 86400 }
        let hours = whole / 3600
        let minutes = (whole % 3600) / 60
        let secs = whole % 60
        return String(format: "%02d:%02d:%02d", hours, minutes, secs)
    }

    static func meridian(_ seconds: Double) -> String {
        var whole = Int(seconds.rounded(.down)) % 86400
        if whole < 0 { whole += 86400 }
        let hours24 = whole / 3600
        let minutes = (whole % 3600) / 60
        let suffix = hours24 >= 12 ? "pm" : "am"
        let hours12 = hours24 % 12 == 0 ? 12 : hours24 % 12
        return String(format: "%d:%02d %@", hours12, minutes, suffix)
    }

    static func money(_ value: Double) -> String {
        let rounded = Int(value.rounded())
        let sign = rounded < 0 ? "-" : ""
        let number = NumberFormatter.localizedString(from: NSNumber(value: abs(rounded)), number: .decimal)
        return "\(sign)$\(number)"
    }
}

struct LiveAlert: Identifiable {
    var id: Int
    var title: String
    var body: String
    var priority: Priority
    var until: Date
}

struct ResumeHint {
    var place: String
    var clock: String
}
