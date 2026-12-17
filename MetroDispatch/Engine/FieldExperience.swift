import Foundation

struct FieldState: Codable, Hashable {
    var weather: String = "Clear"
    var weatherUntil: Double = 0
    var roadNote: String = ""
    var roadUntil: Double = 0
    var nextPassAt: Double = 0
    var nextRadioAt: Double = 0
    var nextHospitalAt: Double = 0
    var briefedHour: Int = -1
    var standby: Bool = false
    var standbyUsed: Bool = false
    var community: Int = 0
    var dfes: Int = 0
    var dfesCalls: [String] = []
    var updates: [String] = []
    var fuelWarnings: [String] = []
    var restWarnings: [String] = []
    var badges: [String] = []
    var heatAdvisory: Bool = false
}

enum FieldRules {
    static let communityCost = 2_000.0

    static let badgeCatalog: [(id: String, title: String, detail: String)] = [
        ("first-job", "First job", "A crew cleared a call."),
        ("ten-jobs", "Ten jobs", "Ten patients through the watch."),
        ("on-time", "On time", "Three responses, all inside the target."),
        ("full-tanks", "Full tanks", "Every ambulance is above a quarter tank after a response."),
        ("coroner", "Coroner", "A coronial case was opened."),
        ("answered", "Call taker", "Five calls answered and none dropped."),
        ("community", "Community post", "A St John WA first-aid post was funded."),
        ("dfes", "DFES", "DFES was requested to a crash or fire."),
        ("standby", "Standby", "Volunteer standby was turned on."),
        ("storm", "Storm watch", "The desk worked through a storm.")
    ]

    static func nextWeather(hour: Int, roll: Int) -> (name: String, seconds: Double, note: String) {
        let pick = (abs(hour) * 3 + abs(roll)) % 10
        switch pick {
        case 0, 1:
            return ("Heat", 3 * 3600, "Hot day over Geraldton. Crews tire faster.")
        case 2:
            return ("Wind", 2 * 3600, "Coastal wind. Travel is slower on the open roads.")
        case 3:
            return ("Storm", 90 * 60, "Storm over Geraldton. Crews are travelling carefully.")
        case 4:
            return ("Fog", 2 * 3600, "Fog on the flats.")
        default:
            return ("Clear", 4 * 3600, "Clear over Champion Bay.")
        }
    }

    static func travelFactor(weather: String, hour: Int, roadworks: Bool, standby: Bool) -> Double {
        var factor = 1.0
        switch weather {
        case "Storm": factor *= 0.72
        case "Fog": factor *= 0.80
        case "Wind": factor *= 0.86
        case "Heat": factor *= 0.90
        default: break
        }
        let clock = ((hour % 24) + 24) % 24
        if clock >= 22 || clock < 5 { factor *= 0.88 }
        if roadworks { factor *= 0.90 }
        if standby { factor *= 1.05 }
        return min(1.15, max(0.45, factor))
    }

    static func fatigueMultiplier(weather: String, hour: Int) -> Double {
        var multiplier = 1.0
        if weather == "Heat" { multiplier *= 1.45 }
        if weather == "Storm" { multiplier *= 1.15 }
        let clock = ((hour % 24) + 24) % 24
        if clock >= 22 || clock < 5 { multiplier *= 1.25 }
        return multiplier
    }

    static func nextOccupancy(occupied: Int, beds: Int, roll: Int) -> Int {
        let capacity = max(1, beds)
        let target = max(1, Int(Double(capacity) * (abs(roll) % 2 == 0 ? 0.55 : 0.70)))
        if occupied < target { return min(capacity, occupied + 1) }
        if occupied > target { return max(0, occupied - 1) }
        return occupied
    }

    static func diverting(occupied: Int, beds: Int) -> Bool {
        occupied >= max(1, beds)
    }

    static func clearDiversion(occupied: Int, beds: Int) -> Bool {
        occupied <= max(0, beds - 2)
    }

    static func offloadExtra(weather: String) -> Double {
        switch weather {
        case "Storm": return 120
        case "Heat": return 60
        default: return 0
        }
    }

    static func upgraded(priority: Priority, waitedSeconds: Double) -> Priority? {
        if priority == .p4 && waitedSeconds >= 8 * 60 { return .p3 }
        if priority == .p3 && waitedSeconds >= 10 * 60 { return .p2 }
        if priority == .p2 && waitedSeconds >= 12 * 60 { return .p1 }
        return nil
    }

    static func needsFuelWarning(fuel: Double) -> Bool {
        fuel <= 25 && fuel > 0
    }

    static func needsRest(fatigue: Double) -> Bool {
        fatigue >= 80
    }

    static func briefing(hour: Int) -> String? {
        switch ((hour % 24) + 24) % 24 {
        case 7: return "Day shift. St John WA Geraldton. Check fuel, fatigue, and the hospital board."
        case 19: return "Night shift. St John WA Geraldton. Travel is slower after 22:00."
        default: return nil
        }
    }

    static func roadworks(roll: Int) -> String? {
        abs(roll) % 5 == 0 ? "Roadworks on the North West Coastal Highway. Crews are using the back streets." : nil
    }

    static func dfesEligible(_ type: String) -> Bool {
        let text = type.lowercased()
        return text.contains("crash") || text.contains("fire") || text.contains("burn") || text.contains("explosion") || text.contains("smoke")
    }

    static func beachNote() -> String {
        "Heat advisory. Extra calls are likely around the foreshore."
    }

    static func statusLine(callsign: String, status: String) -> String {
        "\(callsign) status \(status). Channel clear."
    }

    static func callerUpdate(number: String, type: String) -> String {
        "Caller update on \(number). \(type) is unchanged."
    }

    static func earned(jobs: Int, responses: Int, onTarget: Int, answered: Int, dropped: Int, coroner: Int, community: Int, dfes: Int, standby: Bool, storm: Bool, tanksFull: Bool, already: Set<String>) -> [String] {
        var fresh: [String] = []
        func grant(_ id: String, _ when: Bool) {
            if when && !already.contains(id) { fresh.append(id) }
        }
        grant("first-job", jobs >= 1)
        grant("ten-jobs", jobs >= 10)
        grant("on-time", responses >= 3 && onTarget == responses)
        grant("full-tanks", tanksFull && responses >= 1)
        grant("coroner", coroner >= 1)
        grant("answered", answered >= 5 && dropped == 0)
        grant("community", community >= 1)
        grant("dfes", dfes >= 1)
        grant("standby", standby)
        grant("storm", storm)
        return fresh
    }

    static func title(for id: String) -> String {
        badgeCatalog.first { $0.id == id }?.title ?? id
    }
}

extension GameStore {
    func stepField() {
        guard state.started else { return }
        let hour = Int(state.simSeconds / 3600) % 24
        if state.field.weatherUntil <= state.simSeconds {
            let roll = Int(state.simSeconds) % 97
            let next = FieldRules.nextWeather(hour: hour, roll: roll)
            let changed = next.name != state.field.weather || state.field.weatherUntil == 0
            state.field.weather = next.name
            state.field.weatherUntil = state.simSeconds + next.seconds
            if changed {
                radio("DISPATCH \(next.note)", kind: "sys")
            }
            if next.name == "Heat" && (12..<17).contains(hour) && !state.field.heatAdvisory {
                state.field.heatAdvisory = true
                radio("DISPATCH \(FieldRules.beachNote())", kind: "sys")
            }
            if state.field.roadUntil <= state.simSeconds, let works = FieldRules.roadworks(roll: roll) {
                state.field.roadNote = works
                state.field.roadUntil = state.simSeconds + 2 * 3600
                radio("DISPATCH \(works)", kind: "sys")
            }
        }
        if state.field.briefedHour != hour, let line = FieldRules.briefing(hour: hour) {
            state.field.briefedHour = hour
            radio("DISPATCH \(line)", kind: "sys")
        }
        guard state.simSeconds >= state.field.nextPassAt else { return }
        state.field.nextPassAt = state.simSeconds + 45
        refreshHospitals()
        upgradeWaitingCalls()
        warnFuelAndFatigue()
        speakRadio()
        grantBadges()
    }

    func requestDFES(_ id: String) {
        guard let index = state.incidents.firstIndex(where: { $0.id == id }) else { return }
        let call = state.incidents[index]
        guard FieldRules.dfesEligible(call.type) || call.fatal else {
            radio("DISPATCH DFES is not required for this call.", kind: "sys")
            poke()
            return
        }
        guard !state.field.dfesCalls.contains(id) else { return }
        state.field.dfesCalls.append(id)
        state.field.dfes += 1
        radio("DISPATCH DFES requested for \(call.number). Ambulance remains the treating service.", kind: "tx")
        grantBadges()
        poke()
    }

    func fundCommunityPost() {
        guard state.money >= FieldRules.communityCost else {
            radio("DISPATCH the community post is not funded.", kind: "sys")
            poke()
            return
        }
        postLedger("Community first-aid post", -FieldRules.communityCost)
        state.field.community += 1
        radio("DISPATCH St John WA community post is open on Marine Terrace.", kind: "tx")
        grantBadges()
        poke()
    }

    func setStandby(_ on: Bool) {
        state.field.standby = on
        if on { state.field.standbyUsed = true }
        radio(on ? "DISPATCH volunteer standby is on." : "DISPATCH volunteer standby stood down.", kind: "tx")
        grantBadges()
        poke()
    }

    private func refreshHospitals() {
        if state.field.nextHospitalAt <= 0 {
            state.field.nextHospitalAt = state.simSeconds + 600
            return
        }
        guard state.simSeconds >= state.field.nextHospitalAt else { return }
        state.field.nextHospitalAt = state.simSeconds + 600
        for index in state.hospitals.indices {
            let beds = state.hospitals[index].beds
            let roll = (Int(state.simSeconds) + index) % 9
            state.hospitals[index].occupied = FieldRules.nextOccupancy(occupied: state.hospitals[index].occupied, beds: beds, roll: roll)
            let name = state.hospitals[index].name
            if FieldRules.diverting(occupied: state.hospitals[index].occupied, beds: beds), !state.hospitals[index].diversion {
                state.hospitals[index].diversion = true
                radio("DISPATCH \(name) is on diversion.", kind: "sys")
            } else if state.hospitals[index].diversion, FieldRules.clearDiversion(occupied: state.hospitals[index].occupied, beds: beds) {
                state.hospitals[index].diversion = false
                radio("DISPATCH \(name) is accepting again.", kind: "sys")
            }
        }
    }

    private func upgradeWaitingCalls() {
        for index in state.queue.indices {
            let waited = state.simSeconds - state.queue[index].arrivedAt
            guard let next = FieldRules.upgraded(priority: state.queue[index].priority, waitedSeconds: waited) else { continue }
            state.queue[index].priority = next
            radio("DISPATCH waiting call upgraded to \(EMSCopy.priorityName(next, emergency: false)).", kind: "sys")
            announceLive(title: "\(FatalCalls.badge(priority: next, fatal: false)) upgrade", body: state.queue[index].address)
        }
        for index in state.incidents.indices where state.incidents[index].status == .pending {
            let waited = state.simSeconds - state.incidents[index].openedAt
            guard let next = FieldRules.upgraded(priority: state.incidents[index].priority, waitedSeconds: waited) else { continue }
            state.incidents[index].priority = next
            radio("DISPATCH \(state.incidents[index].number) upgraded to \(EMSCopy.priorityName(next, emergency: false)).", kind: "sys")
            announceLive(title: "\(FatalCalls.badge(priority: next, fatal: state.incidents[index].fatal)) \(state.incidents[index].number)", body: state.incidents[index].address)
        }
    }

    private func warnFuelAndFatigue() {
        var stillLow: [String] = []
        for unit in state.vehicles where FieldRules.needsFuelWarning(fuel: unit.fuel) {
            stillLow.append(unit.id)
            if !state.field.fuelWarnings.contains(unit.id) {
                radio("\(unit.callsign) fuel \(Int(unit.fuel)) percent.", kind: "rx")
            }
        }
        state.field.fuelWarnings = stillLow
        var stillTired: [String] = []
        for person in state.crew where person.hired && person.onDuty && FieldRules.needsRest(fatigue: person.fatigue) {
            stillTired.append(person.id)
            if !state.field.restWarnings.contains(person.id) {
                radio("\(person.name) fatigue \(Int(person.fatigue)). A meal break is due.", kind: "sys")
            }
        }
        state.field.restWarnings = stillTired
    }

    private func speakRadio() {
        if state.field.nextRadioAt <= 0 {
            state.field.nextRadioAt = state.simSeconds + 240
            return
        }
        guard state.simSeconds >= state.field.nextRadioAt else { return }
        state.field.nextRadioAt = state.simSeconds + 240
        if let unit = state.vehicles.first {
            radio(FieldRules.statusLine(callsign: unit.callsign, status: unit.status.label), kind: "rx")
        }
        if let call = state.incidents.first(where: { $0.status.isOpen && state.simSeconds - $0.openedAt > 4 * 60 && !state.field.updates.contains($0.id) }) {
            state.field.updates.append(call.id)
            if state.field.updates.count > 24 { state.field.updates.removeFirst(state.field.updates.count - 24) }
            radio(FieldRules.callerUpdate(number: call.number, type: call.type), kind: "rx")
        }
    }

    private func grantBadges() {
        let tanks = !state.vehicles.isEmpty && state.vehicles.allSatisfy { $0.fuel > 25 }
        let fresh = FieldRules.earned(
            jobs: state.kpis.jobs + state.periodJobs,
            responses: state.periodResponses,
            onTarget: state.periodOnTarget,
            answered: state.periodAnswered,
            dropped: state.periodDropped,
            coroner: state.coronerCases.count,
            community: state.field.community,
            dfes: state.field.dfes,
            standby: state.field.standbyUsed,
            storm: state.field.weather == "Storm" || state.field.badges.contains("storm"),
            tanksFull: tanks,
            already: Set(state.field.badges)
        )
        for id in fresh {
            state.field.badges.append(id)
            radio("DISPATCH recognition: \(FieldRules.title(for: id)).", kind: "sys")
        }
    }
}
