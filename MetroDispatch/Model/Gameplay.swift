import Foundation

enum FatalCalls {
    static func isFatal(_ type: String) -> Bool {
        let text = type.lowercased()
        return text.contains("fatal") || text.contains("deceased on arrival") || text.contains("non-survivable")
    }

    static func badge(priority: Priority, fatal: Bool) -> String {
        if fatal { return "FATAL" }
        switch priority {
        case .p1: return "P1"
        case .p2: return "P2"
        default: return "P3"
        }
    }

    static func symbol(priority: Priority, fatal: Bool) -> String {
        if fatal { return "cross.circle.fill" }
        if priority == .p1 { return "exclamationmark.triangle.fill" }
        return "cross.case.fill"
    }
}

extension GameStore {
    func advice(for incident: Incident) -> [UnitAdvice] {
        let rows = state.vehicles.map { unit in
            let meters = Geo.meters(from: unit.coordinate, to: incident.coordinate)
            return UnitAdvice(
                id: unit.id,
                callsign: unit.callsign,
                meters: meters,
                etaSeconds: UnitAdvisor.eta(meters: meters, code: incident.priority.rawValue <= 2 ? 1 : 2),
                staffed: unit.status == .available && canDrive(unit)
            )
        }
        return UnitAdvisor.rank(rows)
    }

    func answerCall(id: String, type: String, priority: Priority, emergency: Bool, address: String, present: Bool = true) {
        guard let index = state.queue.firstIndex(where: { $0.id == id }) else { return }
        let queued = state.queue.remove(at: index)
        let wait = max(0, (state.simSeconds - queued.arrivedAt) / 60)
        state.periodAnswered += 1
        var call = makeIncident(from: queued, type: type, priority: priority, emergency: emergency, address: address, wait: wait)
        call.patientCount = queued.patientCount
        call.suicidal = ClinicalRules.needsPolice(type: type) && type.lowercased().contains("suicid")
        call.violent = ClinicalRules.needsPolice(type: type) && !call.suicidal
        state.incidents.insert(call, at: 0)
        radio("DISPATCH \(call.number) answered. \(EMSCopy.priorityName(priority, emergency: emergency)). \(call.address).", kind: "tx")
        if present && soundOn && alertSounds { RadioAudio.shared.alert(priority: priority) }
        if present {
            selectCall(call.id)
            detailOpen = true
        }
        takingCallId = nil
        publishBoard(force: true)
    }

    func assignSupport(call callId: String, unit unitId: String) {
        guard let cIndex = state.incidents.firstIndex(where: { $0.id == callId }),
              let uIndex = vehicleIndex(unitId) else { return }
        let call = state.incidents[cIndex]
        guard call.status.isOpen, call.unitId != unitId, !state.incidents[cIndex].supportUnitIds.contains(unitId) else { return }
        guard state.vehicles[uIndex].status == .available, canDrive(state.vehicles[uIndex]) else {
            radio("DISPATCH \(state.vehicles[uIndex].callsign) is not available.", kind: "tx")
            poke()
            return
        }
        state.incidents[cIndex].supportUnitIds.append(unitId)
        state.vehicles[uIndex].supportIncidentId = call.id
        state.vehicles[uIndex].code = call.priority.rawValue <= 2 ? 1 : 2
        radio("DISPATCH \(state.vehicles[uIndex].callsign) assigned in support of \(call.number).", kind: "tx")
        radio("\(state.vehicles[uIndex].callsign) responding.", kind: "rx")
        sendUnit(unitId, to: call.coordinate, status: .enroute)
        poke()
    }

    func overrideStatus(unit id: String, to status: UnitStatus) {
        guard let index = vehicleIndex(id) else { return }
        if let incidentId = state.vehicles[index].incidentId,
           let call = state.incidents.first(where: { $0.id == incidentId }),
           call.deceased || call.reportableDeath == true {
            radio("DISPATCH \(state.vehicles[index].callsign) stays with the deceased patient.", kind: "sys")
            poke()
            return
        }
        let unit = state.vehicles[index]
        switch status {
        case .available:
            state.vehicles[index].incidentId = nil
            state.vehicles[index].route = nil
            state.vehicles[index].status = canDrive(state.vehicles[index]) ? .available : .offduty
            radio("\(unit.callsign) available.", kind: "rx")
        case .enroute, .transporting, .returning:
            let destination = status == .returning ? home(of: unit) : (state.incidents.first { $0.id == unit.incidentId }?.coordinate ?? unit.coordinate)
            sendUnit(id, to: destination, status: status)
            radio("DISPATCH \(unit.callsign) status set to \(status.label).", kind: "tx")
        case .onscene, .athospital:
            state.vehicles[index].status = status
            state.vehicles[index].route = nil
            state.vehicles[index].holdUntil = state.simSeconds + 60
            radio("\(unit.callsign) \(status.label).", kind: "rx")
        default:
            state.vehicles[index].status = status
            radio("\(unit.callsign) \(status.label).", kind: "rx")
        }
        poke()
    }

    func divert(unit id: String, hospitalId: String) {
        guard let index = vehicleIndex(id),
              let hospital = state.hospitals.first(where: { $0.id == hospitalId }) else { return }
        guard state.vehicles[index].status == .transporting || state.vehicles[index].status == .athospital else {
            radio("DISPATCH divert is only used during transport.", kind: "sys")
            poke()
            return
        }
        if hospital.diversion || hospital.occupied >= hospital.beds {
            radio("DISPATCH \(hospital.name) is not accepting.", kind: "sys")
            poke()
            return
        }
        if let incidentId = state.vehicles[index].incidentId,
           let call = state.incidents.first(where: { $0.id == incidentId }), call.deceased {
            radio("DISPATCH a deceased patient is not diverted to an emergency department.", kind: "sys")
            poke()
            return
        }
        if let incidentId = state.vehicles[index].incidentId,
           let cIndex = state.incidents.firstIndex(where: { $0.id == incidentId }) {
            state.incidents[cIndex].hospitalId = hospital.id
            state.incidents[cIndex].hospitalName = hospital.name
            state.incidents[cIndex].status = .transporting
            state.incidents[cIndex].transportChosen = true
        }
        radio("DISPATCH \(state.vehicles[index].callsign) diverted to \(hospital.name).", kind: "tx")
        sendUnit(id, to: hospital.coordinate, status: .transporting)
        poke()
    }

    func hireDispatcher(_ id: String) {
        guard state.dispatchers.filter(\.hired).count < state.consoleSeats else {
            radio("DISPATCH the centre has no free console.", kind: "sys")
            poke()
            return
        }
        guard let index = state.dispatcherApplicants.firstIndex(where: { $0.id == id }) else { return }
        let cost = BudgetRules.signOn(hourly: state.dispatcherApplicants[index].salary)
        guard managerMaySpend(cost, label: "Hire dispatcher", kind: "dispatcher", payload: id) else { return }
        guard state.money >= cost else {
            radio("DISPATCH not enough budget to hire.", kind: "sys")
            poke()
            return
        }
        postLedger("Hire \(state.dispatcherApplicants[index].name)", -cost)
        var person = state.dispatcherApplicants.remove(at: index)
        person.hired = true
        person.onDuty = true
        person.fatigue = 4
        state.dispatchers.append(person)
        radio("DISPATCH \(person.name) hired. \(person.trait).", kind: "tx")
        poke()
    }

    func releaseDispatcher(_ id: String) {
        guard let index = state.dispatchers.firstIndex(where: { $0.id == id }) else { return }
        let name = state.dispatchers[index].name
        state.dispatchers.remove(at: index)
        radio("DISPATCH \(name) released from the roster.", kind: "tx")
        poke()
    }

    func trainDispatcher(_ id: String) {
        guard let index = state.dispatchers.firstIndex(where: { $0.id == id }) else { return }
        let cost = StaffingRules.trainCost(level: state.dispatchers[index].training)
        guard state.money >= cost else {
            radio("DISPATCH training is not funded.", kind: "sys")
            poke()
            return
        }
        postLedger("Training \(state.dispatchers[index].name)", -cost)
        state.dispatchers[index].training += 1
        state.dispatchers[index].skill = min(99, state.dispatchers[index].skill + StaffingRules.trainGain(level: state.dispatchers[index].training))
        state.dispatchers[index].fatigue = min(100, state.dispatchers[index].fatigue + 12)
        radio("DISPATCH \(state.dispatchers[index].name) completed training. Skill \(Int(state.dispatchers[index].skill)).", kind: "tx")
        poke()
    }

    func promoteDispatcher(_ id: String) {
        guard let index = state.dispatchers.firstIndex(where: { $0.id == id }) else { return }
        guard state.money >= 400 else { return }
        postLedger("Promote \(state.dispatchers[index].name)", -400)
        state.dispatchers[index].salary *= 1.12
        state.dispatchers[index].skill = min(99, state.dispatchers[index].skill + 4)
        radio("DISPATCH \(state.dispatchers[index].name) promoted.", kind: "tx")
        poke()
    }

    func buyStationSite(_ name: String) {
        guard let site = StationCatalog.sites.first(where: { $0.name == name }) else { return }
        guard !state.stations.contains(where: { $0.name == site.name }) else { return }
        if site.midwest && !state.midwestOpen {
            radio("DISPATCH the Mid West grant is not open yet.", kind: "sys")
            poke()
            return
        }
        guard state.money >= Double(site.cost) else {
            radio("DISPATCH not enough budget for \(site.name).", kind: "sys")
            poke()
            return
        }
        if site.cost > 0 { postLedger("Station \(site.name)", -Double(site.cost)) }
        let station = Station(id: uid("stn"), name: site.name, coordinate: Coordinate(latitude: site.latitude, longitude: site.longitude))
        state.stations.append(station)
        radio("DISPATCH \(site.name) ambulance station is open.", kind: "tx")
        poke()
    }

    func upgradeConsole() {
        guard managerMaySpend(BudgetRules.console, label: "Dispatch console", kind: "console", payload: "console") else { return }
        guard state.money >= BudgetRules.console else {
            radio("DISPATCH the console upgrade is not funded.", kind: "sys")
            poke()
            return
        }
        postLedger("Dispatch console", -BudgetRules.console)
        state.consoleSeats += 1
        radio("DISPATCH console seats are now \(state.consoleSeats).", kind: "tx")
        poke()
    }

    func upgradeEquipment() {
        guard state.equipmentLevel < 3 else { return }
        guard managerMaySpend(BudgetRules.equipment, label: "Clinical equipment", kind: "equipment", payload: "equipment") else { return }
        guard state.money >= BudgetRules.equipment else {
            radio("DISPATCH the equipment fit-out is not funded.", kind: "sys")
            poke()
            return
        }
        postLedger("Clinical equipment", -BudgetRules.equipment)
        state.equipmentLevel += 1
        radio("DISPATCH equipment level \(state.equipmentLevel).", kind: "tx")
        poke()
    }

    func newGame() {
        try? FileManager.default.removeItem(at: Self.fileURL)
        bootResume = nil
        state = GameState.fresh()
        state.money = BudgetRules.startCash
        takingCallId = nil
        fundingOpen = false
        detailOpen = false
        createOpen = false
        quick("Geraldton, Western Australia")
    }

    func postLedger(_ label: String, _ amount: Double) {
        state.money += amount
        state.seq += 1
        state.ledger.insert(LedgerLine(id: "led-\(state.seq)", time: state.simSeconds, label: label, amount: amount), at: 0)
        if state.ledger.count > 80 { state.ledger.removeLast(state.ledger.count - 80) }
    }

    func enqueueIncoming() {
        guard let station = state.stations.first else { return }
        guard let template = Catalog.calls.randomElement() else { return }
        let poi = state.pois.randomElement()
        let coordinate = poi?.coordinate ?? Coordinate(
            latitude: station.coordinate.latitude + Double.random(in: -0.02...0.02),
            longitude: station.coordinate.longitude + Double.random(in: -0.02...0.02)
        )
        let address = poi?.address ?? "Near \(station.name), Geraldton"
        let count = Int.random(in: 1...3)
        let call = QueuedCall(
            id: uid("q"),
            type: template.type,
            priority: template.priority,
            address: address,
            transcript: "\(Catalog.personName()) is calling. \(template.line)",
            caller: Catalog.personName(),
            coordinate: coordinate,
            needsTransport: Double.random(in: 0...1) < template.transport,
            arrivedAt: state.simSeconds,
            poiId: poi?.id ?? "area",
            patientCount: count
        )
        state.queue.insert(call, at: 0)
        radio("DISPATCH 000 waiting. \(call.type). \(call.address).", kind: "rx")
        if template.type == "MVA casualty" && Int.random(in: 0...4) == 0 {
            radio("DISPATCH joint advice noted. Ambulance remains the transporting service.", kind: "sys")
        }
        if soundOn && alertSounds { RadioAudio.shared.alert(priority: call.priority) }
        publishBoard(force: true)
    }

    func stepDesk() {
        let hour = Int(state.simSeconds / 3600) % 24
        for index in state.dispatchers.indices where state.dispatchers[index].hired {
            let working = StaffingRules.onShift(nightShift: state.dispatchers[index].nightShift, hour: hour)
            state.dispatchers[index].onDuty = working && state.dispatchers[index].fatigue < 92
            if state.dispatchers[index].onDuty {
                state.dispatchers[index].fatigue = min(100, state.dispatchers[index].fatigue + 0.03)
            } else {
                state.dispatchers[index].fatigue = max(0, state.dispatchers[index].fatigue - 0.5)
            }
        }
        let duty = state.dispatchers.filter { $0.hired && $0.onDuty }
        for person in duty where !state.queue.isEmpty {
            let share = StaffingRules.autoShare(skill: person.skill, fatigue: person.fatigue, accuracy: person.accuracy)
            guard Double.random(in: 0...1) < share * 0.55 else { continue }
            guard let queued = state.queue.last else { continue }
            var priority = queued.priority
            if Double.random(in: 0...1) < StaffingRules.mistakeChance(accuracy: person.accuracy, fatigue: person.fatigue),
               let shifted = Priority(rawValue: min(4, priority.rawValue + 1)) {
                priority = shifted
            }
            answerCall(id: queued.id, type: queued.type, priority: priority, emergency: priority == .p1 && queued.patientCount > 1, address: queued.address, present: false)
            radio("\(person.name) took \(state.incidents.first?.number ?? "the call").", kind: "sys")
            break
        }
        var kept: [QueuedCall] = []
        for call in state.queue {
            let wait = state.simSeconds - call.arrivedAt
            if QueueRules.shouldDrop(wait: wait) {
                state.periodDropped += 1
                radio("DISPATCH \(call.type) at \(call.address) dropped after a long wait.", kind: "sys")
            } else {
                kept.append(call)
            }
        }
        state.queue = kept
        if state.nextApplicantAt > 0, state.simSeconds >= state.nextApplicantAt {
            state.dispatcherApplicants.append(DispatcherDrafts.make(id: uid("desk"), name: Catalog.personName(), index: state.dispatcherApplicants.count + 1, hired: false))
            if state.dispatcherApplicants.count > 6 { state.dispatcherApplicants.removeFirst(state.dispatcherApplicants.count - 6) }
            state.coronerApplicants.append(CoronerDrafts.make(id: uid("cor"), name: Catalog.personName(), index: state.coronerApplicants.count + 1, hired: false))
            if state.coronerApplicants.count > 5 { state.coronerApplicants.removeFirst(state.coronerApplicants.count - 5) }
            state.nextApplicantAt = state.simSeconds + 2 * 3600
        }
        stepCoroner()
        stepRoster()
        stepTravel()
    }

    func stepWatch() {
        guard state.nextFundingAt > 0, state.simSeconds >= state.nextFundingAt else { return }
        let input = FundingInput(
            responses: state.periodResponses,
            onTarget: state.periodOnTarget,
            goodOutcomes: state.periodGood,
            jobs: state.periodJobs,
            answered: state.periodAnswered,
            dropped: state.periodDropped,
            overspent: state.money < 0,
            strikes: state.overspendStrikes,
            streak: state.performanceStreak,
            coronerGood: state.periodCoronerGood,
            coronerMissed: state.periodCoronerMiss
        )
        let result = FundingCycle.settle(input)
        state.overspendStrikes = result.strikes
        state.performanceStreak = result.streak
        if result.unlockMidwest { state.midwestOpen = true }
        postLedger("WA Health grant", result.total)
        let profile = ServiceProfile(
            crews: state.crew.filter(\.hired).count,
            dispatchers: state.dispatchers.filter(\.hired).count,
            nurses: state.nurses.filter(\.hired).count,
            ambulances: state.vehicles.count,
            stations: state.stations.count
        )
        let coroners = state.coronerStaff.filter { $0.hired }.count
        let overtime = state.crew.filter { $0.hired && $0.overtime }.count
        let payroll = EconomyRules.payroll(profile, coroners: coroners, manager: state.manager?.hired == true, overtimeCrews: overtime)
        let running = EconomyRules.runningCosts(profile, rent: state.fortnightRent)
        if payroll > 0 {
            postLedger("Fortnight salaries", -payroll)
            state.kpis.payroll += payroll
        }
        if running > 0 {
            postLedger("Fortnight running costs", -running)
            state.kpis.maintenance += running
        }
        var still: [FinanceContract] = []
        for var loan in state.loans {
            postLedger(loan.label, -loan.payment)
            loan.remaining -= 1
            if loan.remaining > 0 { still.append(loan) }
        }
        state.loans = still
        let report = FundingReport(id: uid("fund"), time: state.simSeconds, lines: result.lines, total: result.total, note: result.note)
        state.fundingReports.insert(report, at: 0)
        if state.fundingReports.count > 12 { state.fundingReports.removeLast() }
        latestReport = report
        fundingOpen = true
        state.periodResponses = 0
        state.periodOnTarget = 0
        state.periodGood = 0
        state.periodJobs = 0
        state.periodAnswered = 0
        state.periodDropped = 0
        state.periodCoronerGood = 0
        state.periodCoronerMiss = 0
        state.spendThisFortnight = 0
        state.nextFundingAt = state.simSeconds + FundingCycle.watch
        radio("DISPATCH WA Health grant \(GameClock.money(result.total)). \(result.note)", kind: "tx")
        publishBoard(force: true)
    }

    func stepUpkeep() {
        guard state.nextUpkeepAt > 0, state.simSeconds >= state.nextUpkeepAt else { return }
        state.nextUpkeepAt = state.simSeconds + 3600
    }

    func seedDesk() {
        let hired = DispatcherDrafts.make(id: uid("desk"), name: "Avery Cho", index: 0, hired: true)
        state.dispatchers = [hired]
        state.dispatcherApplicants = (1...4).map { index in
            DispatcherDrafts.make(id: uid("desk"), name: Catalog.personName(), index: index, hired: false)
        }
        state.consoleSeats = 2
        state.equipmentLevel = 1
        state.money = EconomyRules.openingBalance
        state.nextFundingAt = state.simSeconds + FundingCycle.firstWatch
        state.nextApplicantAt = state.simSeconds + 2 * 3600
        state.nextUpkeepAt = state.simSeconds + 3600
        state.midwestOpen = false
        var coroners = (0..<3).map { index in
            CoronerDrafts.make(id: uid("cor"), name: Catalog.personName(), index: index, hired: false)
        }
        coroners[0].hired = true
        coroners[0].onDuty = true
        state.coronerStaff = [coroners.removeFirst()]
        state.coronerApplicants = coroners
        state.nurseApplicants = (0..<3).map { index in
            Nurse(
                id: uid("nurse"),
                name: Catalog.personName(),
                role: index == 0 ? "ED" : "Triage",
                skill: 60 + Double(index * 8),
                salary: 42,
                fatigue: 0,
                hired: false,
                onDuty: false,
                nightShift: false,
                hospitalId: nil,
                sick: false
            )
        }
    }

    var fundingCountdown: String {
        guard state.nextFundingAt > state.simSeconds else { return "due" }
        let left = Int(state.nextFundingAt - state.simSeconds)
        return String(format: "%dh %02dm", left / 3600, (left % 3600) / 60)
    }

    func recordOutcome(at index: Int) {
        if state.incidents[index].deceased {
            state.incidents[index].outcome = "deceased"
            return
        }
        let skill = averageSkill(for: state.incidents[index].unitId) + state.incidents[index].sedationBonus + state.incidents[index].careBonus + state.careGear
        let response = state.incidents[index].responseMinutes ?? state.incidents[index].priority.targetMinutes + 10
        let grade = OutcomeScorer.grade(
            responseMinutes: response,
            targetMinutes: state.incidents[index].priority.targetMinutes,
            skill: skill,
            equipment: state.equipmentLevel,
            waitMinutes: state.incidents[index].waitMinutes ?? 0
        )
        state.incidents[index].outcome = grade.rawValue
        state.periodJobs += 1
        if grade == .good { state.periodGood += 1 }
        radio("DISPATCH \(state.incidents[index].number) outcome \(grade.label).", kind: "sys")
    }

    private func averageSkill(for unitId: String?) -> Double {
        let crew = state.crew.filter { $0.unitId == unitId && $0.onDuty }
        let desk = state.dispatchers.filter(\.onDuty).map(\.skill)
        let crewScore = crew.isEmpty ? 55.0 : crew.map(\.skill).reduce(0, +) / Double(crew.count)
        let deskScore = desk.isEmpty ? 50.0 : desk.reduce(0, +) / Double(desk.count)
        return (crewScore + deskScore) / 2
    }

    private func makeIncident(from queued: QueuedCall, type: String, priority: Priority, emergency: Bool, address: String, wait: Double) -> Incident {
        state.incidentCounter += 1
        return Incident(
            id: uid("call"),
            number: String(format: "STJ-2026-%04d", state.incidentCounter),
            priority: priority,
            type: type,
            coordinate: queued.coordinate,
            address: address.isEmpty ? queued.address : address,
            poiId: queued.poiId,
            patientName: queued.caller,
            patientAge: Int.random(in: 8...88),
            patientSex: Bool.random() ? "female" : "male",
            transcript: queued.transcript,
            caller: queued.caller,
            needsTransport: queued.needsTransport,
            transportChosen: nil,
            hospitalId: nil,
            hospitalName: nil,
            status: .pending,
            unitId: nil,
            openedAt: state.simSeconds,
            assignedAt: nil,
            responseMinutes: nil,
            sceneSeconds: 70,
            revenue: 0,
            linkedId: nil,
            closedAt: nil,
            transported: false,
            emergency: emergency ? true : nil,
            prank: nil,
            outcome: nil,
            waitMinutes: wait,
            supportUnitIds: [],
            patientCount: queued.patientCount,
            complaint: queued.transcript
        )
    }

    func releaseSupport(_ cIndex: Int) {
        let incidentId = state.incidents[cIndex].id
        let ids = state.incidents[cIndex].supportUnitIds
        state.incidents[cIndex].supportUnitIds = []
        for id in ids {
            guard let index = vehicleIndex(id), state.vehicles[index].supportIncidentId == incidentId else { continue }
            state.vehicles[index].supportIncidentId = nil
            state.vehicles[index].incidentId = nil
            sendUnit(id, to: home(of: state.vehicles[index]), status: .returning)
        }
    }

    func notePossibleDeath(_ index: Int) {
        let type = state.incidents[index].type
        guard CoronerRules.mayBeDeceased(callType: type, roll: Double.random(in: 0...1)) else { return }
        state.incidents[index].deathSuspected = true
        radio("DISPATCH \(state.incidents[index].number). Crew assessment required before the scene is left.", kind: "rx")
    }

    func recordFatal(at index: Int) {
        guard state.incidents.indices.contains(index) else { return }
        state.incidents[index].fatal = true
        state.incidents[index].priority = .p1
        state.incidents[index].deceased = true
        state.incidents[index].deathSuspected = false
        state.incidents[index].lifeExtinctAt = state.simSeconds
        state.incidents[index].reportableDeath = true
        state.incidents[index].outcome = "deceased"
        let call = state.incidents[index]
        radio("DISPATCH FATAL \(call.number). \(call.type). \(call.address).", kind: "tx")
        if call.coronerCaseId == nil {
            openCoronerCase(index, officer: state.coronerStaff.first { $0.hired && $0.onDuty }, manual: false)
        }
    }

    func confirmLifeExtinct(_ id: String) {
        guard let index = state.incidents.firstIndex(where: { $0.id == id }) else { return }
        if state.incidents[index].lifeExtinctAt != nil { return }
        guard state.incidents[index].deathSuspected || state.incidents[index].type.lowercased().contains("cardiac") || state.incidents[index].type.lowercased().contains("palliative") else { return }
        let failed = state.incidents[index].type.lowercased().contains("cardiac")
        let facts = CoronerRules.facts(callType: state.incidents[index].type, resuscitationFailed: failed)
        let reportable = CoronerRules.isReportable(facts)
        state.incidents[index].deceased = true
        state.incidents[index].deathSuspected = false
        state.incidents[index].lifeExtinctAt = state.simSeconds
        state.incidents[index].outcome = "deceased"
        state.incidents[index].reportableDeath = reportable
        let clock = GameClock.text(state.simSeconds)
        radio("DISPATCH \(state.incidents[index].number). Life extinct confirmed at \(clock).", kind: "rx")
        if reportable {
            radio("DISPATCH reportable death. Notify the coroner before the crew leaves.", kind: "tx")
            if let officer = state.coronerStaff.first(where: { $0.hired && $0.onDuty }) {
                openCoronerCase(index, officer: officer, manual: false)
            }
        } else {
            state.periodCoronerGood += 1
            radio("DISPATCH not reportable. Handed to the family's doctor.", kind: "tx")
            releaseCrew(from: index)
        }
        poke()
    }

    func notifyCoroner(_ id: String) {
        guard let index = state.incidents.firstIndex(where: { $0.id == id }) else { return }
        guard state.incidents[index].deceased, state.incidents[index].reportableDeath == true else { return }
        if state.incidents[index].coronerCaseId != nil {
            if let caseIndex = state.coronerCases.firstIndex(where: { $0.incidentId == id && $0.skippedNotify }) {
                state.coronerCases[caseIndex].skippedNotify = false
                state.coronerCases[caseIndex].manual = true
                appendStoredCoroner(at: caseIndex, step: "notified", actor: "Dispatch")
                radio("DISPATCH coroner notified for \(state.coronerCases[caseIndex].number).", kind: "tx")
            }
            poke()
            return
        }
        openCoronerCase(index, officer: nil, manual: true)
        poke()
    }

    func takeOverCoronerCase(_ id: String) {
        guard let index = state.coronerCases.firstIndex(where: { $0.id == id }) else { return }
        state.coronerCases[index].manual = true
        appendStoredCoroner(at: index, step: state.coronerCases[index].status, actor: "Dispatch")
        radio("DISPATCH has the coroner case \(state.coronerCases[index].number).", kind: "tx")
        poke()
    }

    func hireCoroner(_ id: String) {
        guard let index = state.coronerApplicants.firstIndex(where: { $0.id == id }) else { return }
        let cost = BudgetRules.signOn(hourly: state.coronerApplicants[index].salary)
        guard managerMaySpend(cost, label: "Hire coroner", kind: "coroner", payload: id) else { return }
        guard state.money >= cost else {
            radio("DISPATCH coroner staff are not funded.", kind: "sys")
            poke()
            return
        }
        postLedger("Hire \(state.coronerApplicants[index].name)", -cost)
        var person = state.coronerApplicants.remove(at: index)
        person.hired = true
        person.onDuty = true
        state.coronerStaff.append(person)
        radio("DISPATCH \(person.name) hired as \(person.role).", kind: "tx")
        poke()
    }

    func releaseCoroner(_ id: String) {
        guard let index = state.coronerStaff.firstIndex(where: { $0.id == id }) else { return }
        let name = state.coronerStaff[index].name
        state.coronerStaff.remove(at: index)
        radio("DISPATCH \(name) released from coroner staff.", kind: "tx")
        poke()
    }

    func trainCoroner(_ id: String) {
        guard let index = state.coronerStaff.firstIndex(where: { $0.id == id }) else { return }
        let cost = StaffingRules.trainCost(level: state.coronerStaff[index].training)
        guard state.money >= cost else { return }
        postLedger("Train \(state.coronerStaff[index].name)", -cost)
        state.coronerStaff[index].training += 1
        state.coronerStaff[index].skill = min(99, state.coronerStaff[index].skill + StaffingRules.trainGain(level: state.coronerStaff[index].training))
        state.coronerStaff[index].accuracy = min(99, state.coronerStaff[index].accuracy + 4)
        radio("DISPATCH \(state.coronerStaff[index].name) trained.", kind: "tx")
        poke()
    }

    func stepCoroner() {
        let hour = Int(state.simSeconds / 3600) % 24
        for index in state.coronerStaff.indices where state.coronerStaff[index].hired {
            let working = StaffingRules.onShift(nightShift: state.coronerStaff[index].nightShift, hour: hour)
            state.coronerStaff[index].onDuty = working && state.coronerStaff[index].fatigue < 90
            if state.coronerStaff[index].onDuty {
                state.coronerStaff[index].fatigue = min(100, state.coronerStaff[index].fatigue + 0.03)
            } else {
                state.coronerStaff[index].fatigue = max(0, state.coronerStaff[index].fatigue - 0.4)
            }
        }
        for index in state.coronerCases.indices {
            guard state.coronerCases[index].status != "closed" else { continue }
            guard !state.coronerCases[index].manual else { continue }
            guard state.simSeconds >= state.coronerCases[index].nextStepAt else { continue }
            let staff = state.coronerStaff.first { $0.id == state.coronerCases[index].handlerId && $0.onDuty }
            let profile = CoronerStaffProfile(
                skill: staff?.skill ?? 60,
                speed: staff?.speed ?? 55,
                accuracy: staff?.accuracy ?? 70,
                liaison: staff?.liaison ?? false
            )
            let result = CoronerAutomation.advance(status: state.coronerCases[index].status, roll: Double.random(in: 0...1), staff: profile)
            state.coronerCases[index].status = result.status
            if result.skippedNotify { state.coronerCases[index].skippedNotify = true }
            if result.erred {
                state.periodCoronerMiss += 1
                postLedger("Coronial compliance", -400)
            }
            appendStoredCoroner(at: index, step: result.status, actor: staff?.name ?? "Dispatch")
            radio("DISPATCH \(state.coronerCases[index].number). \(CoronerStep.title(result.status)). \(staff?.name ?? "Dispatch").", kind: "tx")
            state.coronerCases[index].nextStepAt = state.simSeconds + CoronerAutomation.delay(for: result.status, speed: staff?.speed ?? 55)
            if result.releaseCrew || result.status == "conveyed" {
                releaseCrew(fromIncident: state.coronerCases[index].incidentId)
                state.coronerCases[index].crewReleased = true
            }
            if result.status == "closed" {
                if state.coronerCases[index].skippedNotify {
                    state.periodCoronerMiss += 1
                } else {
                    state.periodCoronerGood += 1
                    postLedger("Coronial compliance", 250)
                }
            }
        }
    }

    private func openCoronerCase(_ index: Int, officer: CoronerOfficer?, manual: Bool) {
        state.incidentCounter += 1
        let number = String(format: "COR-%04d", state.incidentCounter)
        let actor = officer?.name ?? "Dispatch"
        var item = CoronerCase(
            id: uid("corcase"),
            number: number,
            incidentId: state.incidents[index].id,
            name: state.incidents[index].patientName,
            circumstances: state.incidents[index].type,
            location: state.incidents[index].address,
            openedAt: state.simSeconds,
            status: "notified",
            manual: manual,
            handlerId: officer?.id,
            handlerName: officer?.name,
            liaison: officer?.liaison ?? false,
            timeline: [],
            nextStepAt: state.simSeconds + 70,
            skippedNotify: false,
            crewReleased: false
        )
        appendCoroner(&item, step: "lifeExtinct", actor: "Crew")
        appendCoroner(&item, step: "assessed", actor: actor)
        appendCoroner(&item, step: "notified", actor: actor)
        state.incidents[index].coronerCaseId = item.id
        state.coronerCases.insert(item, at: 0)
        radio("DISPATCH coroner notified. Case \(number).", kind: "tx")
        radio("DISPATCH police attending \(number) as backup.", kind: "rx")
        if let unitId = state.incidents[index].unitId, let uIndex = vehicleIndex(unitId) {
            state.vehicles[uIndex].holdUntil = state.simSeconds + (officer?.liaison == true ? 40 : 220)
            state.vehicles[uIndex].status = .onscene
        }
    }

    private func appendCoroner(_ item: inout CoronerCase, step: String, actor: String) {
        state.seq += 1
        item.timeline.append(CoronerEvent(id: "ev-\(state.seq)", step: step, at: state.simSeconds, actor: actor))
    }

    private func appendStoredCoroner(at index: Int, step: String, actor: String) {
        var item = state.coronerCases[index]
        appendCoroner(&item, step: step, actor: actor)
        state.coronerCases[index] = item
    }

    private func releaseCrew(from index: Int) {
        releaseCrew(fromIncident: state.incidents[index].id)
    }

    private func releaseCrew(fromIncident id: String) {
        guard let index = state.incidents.firstIndex(where: { $0.id == id }),
              let unitId = state.incidents[index].unitId,
              let uIndex = vehicleIndex(unitId) else { return }
        guard state.vehicles[uIndex].status != .returning && state.vehicles[uIndex].status != .available else { return }
        beginReturn(index, uIndex, transported: false)
    }

    func stepRoster() {
        let hour = Int(state.simSeconds / 3600) % 24
        let boundary = ShiftClock.crossedBoundary(from: state.lastShiftHour, to: hour)
        state.lastShiftHour = hour
        if boundary { state.handoverDue = true }
        let winter = (6...8).contains(((Int(state.simSeconds / 86400) % 12) + 1))
        for index in state.crew.indices where state.crew[index].hired {
            if state.crew[index].offUntil > 0, state.simSeconds >= state.crew[index].offUntil {
                state.crew[index].sick = false
                state.crew[index].onLeave = false
                state.crew[index].onDuty = true
                state.crew[index].offUntil = 0
                state.crew[index].fatigue = max(0, state.crew[index].fatigue - 20)
                state.crew[index].shiftEndsAt = state.simSeconds + GameClock.shift
                radio("DISPATCH \(state.crew[index].name) is back on duty.", kind: "sys")
            }
            if !state.crew[index].onDuty {
                state.crew[index].fatigue = max(0, state.crew[index].fatigue - 1)
            }
            if !state.crew[index].onDuty && !state.crew[index].sick && !state.crew[index].onLeave && state.crew[index].fatigue < 35 && state.simSeconds >= state.crew[index].shiftEndsAt {
                state.crew[index].onDuty = true
                state.crew[index].fatigue = max(0, state.crew[index].fatigue - 10)
                state.crew[index].shiftEndsAt = state.simSeconds + GameClock.shift
            }
            if !state.crew[index].sick, !state.crew[index].onLeave, Double.random(in: 0...1) < RosterRules.sickChance(fatigue: state.crew[index].fatigue, winter: winter) * 0.02 {
                callInSick(state.crew[index].id)
            }
            if boundary { state.crew[index].leaveAnnual += 0.15 }
        }
        for index in state.incidents.indices where state.incidents[index].status == .pending {
            let wait = state.simSeconds - state.incidents[index].openedAt
            guard wait > 8 * 60, state.incidents[index].priority != .p1,
                  let higher = Priority(rawValue: state.incidents[index].priority.rawValue - 1) else { continue }
            state.incidents[index].priority = higher
            radio("DISPATCH \(state.incidents[index].number) escalated to \(higher.short).", kind: "tx")
        }
        coverIdleUnits()
        stepManager()
        stepClinical()
    }

    func stepTravel() {
        var remove: [Int] = []
        for index in state.secondments.indices {
            let phase = TravelPhase(rawValue: state.secondments[index].phase) ?? .departed
            if phase == .complete {
                remove.append(index)
                continue
            }
            guard state.simSeconds >= state.secondments[index].nextAt else { continue }
            switch phase {
            case .departed, .enRoute:
                state.secondments[index].phase = TravelPhase.onSite.rawValue
                state.secondments[index].nextAt = state.simSeconds + 6 * 3600
            case .onSite:
                state.secondments[index].phase = TravelPhase.returning.rawValue
                state.secondments[index].nextAt = state.simSeconds + 3600
            case .returning:
                restoreFromSecondment(state.secondments[index].personId)
                remove.append(index)
            case .complete:
                break
            }
        }
        for index in remove.sorted(by: >) {
            state.secondments.remove(at: index)
        }
    }

    private func restoreFromSecondment(_ personId: String) {
        if let crew = state.crew.firstIndex(where: { $0.id == personId }) {
            guard !state.crew[crew].sick, !state.crew[crew].onLeave else { return }
            state.crew[crew].onDuty = true
            state.crew[crew].offUntil = 0
            state.crew[crew].shiftEndsAt = state.simSeconds + GameClock.shift
        }
        if let nurse = state.nurses.firstIndex(where: { $0.id == personId }) {
            state.nurses[nurse].onDuty = true
        }
    }

    func buyQuotedVehicle(kind: VehicleClass, chassis: ChassisMake, fit: FitTier, used: Bool, finance: Bool) -> String? {
        let quote = EconomyRules.quote(kind: kind, chassis: chassis, fit: fit, used: used)
        let owed = EconomyRules.outstanding(payments: state.loans.map { (payment: $0.payment, remaining: $0.remaining) })
        guard EconomyRules.affordable(cash: state.money, upfront: quote.price, finance: finance, financedOutstanding: owed) else {
            return finance ? "Finance is capped at twice the fortnightly grant." : "Not enough in the operating budget."
        }
        guard managerMaySpend(quote.price, label: kind.title, kind: "vehicle", payload: "\(kind.rawValue)|\(chassis.rawValue)|\(fit.rawValue)|\(used ? 1 : 0)|\(finance ? 1 : 0)") else { return "Waiting in Approvals." }
        if finance {
            state.loans.append(FinanceContract(id: uid("loan"), label: "\(kind.title) finance", payment: EconomyRules.repayment(principal: quote.price), remaining: 8))
        } else {
            postLedger(kind.title, -quote.price)
        }
        let home = state.stations.first
        state.seq += 1
        let number = state.vehicles.count + 31
        state.vehicles.append(Vehicle(
            id: uid("veh"),
            callsign: "STJ \(number)",
            kind: kind == .rapid ? .rrv : kind == .supervisor ? .supervisor : .ambulance,
            stationId: home?.id ?? "",
            coordinate: home?.coordinate ?? state.place?.coordinate ?? .init(latitude: -28.7786, longitude: 114.6146),
            heading: 0,
            status: .available,
            code: 2,
            fuel: 100,
            condition: used ? 72 : min(100, quote.reliability * 100),
            odometerKm: used ? 80_000 : 0,
            upgrade: fit == .latest ? 3 : fit == .advanced ? 2 : fit == .standard ? 1 : 0,
            incidentId: nil,
            route: nil,
            progress: 0,
            speedKmh: 0,
            holdUntil: 0,
            mealQueued: false,
            routeToken: 0,
            vehicleClass: kind.rawValue,
            chassis: chassis.rawValue,
            fitTier: fit.rawValue,
            reliability: quote.reliability,
            litresPer100: quote.litresPer100,
            topKmh: quote.topKmh,
            outcomeBonus: quote.outcomeBonus,
            supportIncidentId: nil,
            usedVehicle: used
        ))
        if let id = state.vehicles.last?.id { ensureCrew(for: id) }
        return nil
    }

    func buyQuotedBuilding(kind: BuildingKind, fit: FitTier, remote: Bool, lease: Bool) -> String? {
        let quote = EconomyRules.building(kind: kind, fit: fit, remote: remote, lease: lease)
        guard EconomyRules.affordable(cash: state.money, upfront: quote.upfront, finance: false) else { return "Not enough in the operating budget." }
        guard managerMaySpend(quote.upfront, label: kind.title, kind: "building", payload: "\(kind.rawValue)|\(fit.rawValue)|\(remote ? 1 : 0)|\(lease ? 1 : 0)") else { return "Waiting in Approvals." }
        postLedger(kind.title, -quote.upfront)
        state.fortnightRent += quote.fortnightRent
        let base = state.place?.coordinate ?? .init(latitude: -28.7786, longitude: 114.6146)
        let shift = 0.01 * Double(state.stations.count + 1)
        state.stations.append(Station(
            id: uid("st"),
            name: kind.title,
            coordinate: .init(latitude: base.latitude + shift, longitude: base.longitude + (remote ? 0.4 : 0.01)),
            bays: max(1, quote.bays),
            turnoutBonus: quote.turnoutBonus,
            maintenanceCut: quote.maintenanceCut
        ))
        return nil
    }

    func rampHold(for hospitalId: String?) -> Double {
        let nursesOn = state.nurses.filter { $0.hired && $0.onDuty && ($0.hospitalId == hospitalId || hospitalId == nil || $0.hospitalId == nil) }.count
        var hold = nursesOn == 0 ? 180.0 : (nursesOn == 1 ? 90.0 : 40.0)
        if let hospital = state.hospitals.first(where: { $0.id == hospitalId }) {
            if hospital.diversion { hold += 240 }
            if hospital.occupied >= hospital.beds { hold += 300 }
            else if hospital.beds - hospital.occupied < 3 { hold += 80 }
        }
        hold += FieldRules.offloadExtra(weather: state.field.weather)
        return hold
    }

    func requestPoliceAssist(_ id: String) {
        guard let index = state.incidents.firstIndex(where: { $0.id == id }) else { return }
        guard !state.incidents[index].policeRequested else { return }
        state.incidents[index].policeRequested = true
        state.incidents[index].policeRequestedAt = state.simSeconds
        let variance = Double.random(in: 90...280)
        state.incidents[index].policeEta = state.incidents[index].sedationAuthorised ? variance * 0.65 : variance
        radio("DISPATCH police assist requested for \(state.incidents[index].number).", kind: "tx")
        poke()
    }

    func authoriseSedation(_ id: String, roll: Double? = nil) {
        guard let index = state.incidents.firstIndex(where: { $0.id == id }) else { return }
        let call = state.incidents[index]
        guard !call.sedationAuthorised, !call.sedationFailed, call.unitId != nil else {
            poke()
            return
        }
        let crew = state.crew.filter { $0.unitId == call.unitId && $0.onDuty }
        guard let best = crew.max(by: { $0.skill < $1.skill }),
              ClinicalRules.maySedate(skill: best.skill, role: best.role.rawValue) else {
            radio("DISPATCH sedation needs a paramedic skilled enough to carry it.", kind: "sys")
            poke()
            return
        }
        let drawn = roll ?? Double.random(in: 0...1)
        let success = ClinicalRules.sedationSucceeds(skill: best.skill, roll: drawn)
        if success {
            state.incidents[index].sedationAuthorised = true
            state.incidents[index].sedationFailed = false
            state.incidents[index].sedationBonus = 8
            state.incidents[index].sceneSeconds *= 0.75
            if state.incidents[index].policeRequested { state.incidents[index].policeEta *= 0.65 }
            radio("DISPATCH sedation held on \(state.incidents[index].number). Scene time is shorter.", kind: "tx")
        } else {
            state.incidents[index].sedationAuthorised = false
            state.incidents[index].sedationFailed = true
            state.incidents[index].sedationBonus = -12
            state.incidents[index].sceneSeconds *= 1.35
            state.periodDropped += 1
            radio("DISPATCH sedation did not hold. The crew needs more time, and police if the scene is unsafe.", kind: "sys")
        }
        poke()
    }

    func stageNearby(_ id: String) {
        guard let index = state.incidents.firstIndex(where: { $0.id == id }) else { return }
        state.incidents[index].staged = true
        if let unitId = state.incidents[index].unitId, let uIndex = vehicleIndex(unitId) {
            let spot = state.incidents[index].coordinate
            let nearby = Coordinate(latitude: spot.latitude + 0.004, longitude: spot.longitude - 0.003)
            state.vehicles[uIndex].holdUntil = state.simSeconds + 240
            radio("DISPATCH \(state.vehicles[uIndex].callsign) staged nearby until the scene is safe.", kind: "tx")
            sendUnit(unitId, to: nearby, status: .enroute)
        } else {
            radio("DISPATCH \(state.incidents[index].number) staged. Crew will hold short of the scene.", kind: "tx")
        }
        poke()
    }

    func startMonitor(patientId: String, name: String, consent: Bool, legalOrder: Bool) -> String? {
        guard ClinicalRules.mayMonitor(consent: consent, legalOrder: legalOrder) else {
            return "Monitoring needs consent or a legal order."
        }
        let review = state.simSeconds + 6 * 3600
        let expires = legalOrder ? state.simSeconds + 36 * 3600 : 0
        state.monitors.insert(MonitorCase(id: uid("mon"), patientName: name, consent: consent, legalOrder: legalOrder, active: true, startedAt: state.simSeconds, note: legalOrder ? "Legal order" : "Consent", reviewAt: review, legalExpiresAt: expires, patientId: patientId), at: 0)
        radio("DISPATCH monitoring started for \(name).", kind: "tx")
        poke()
        return nil
    }

    func withdrawMonitor(_ id: String) {
        guard let index = state.monitors.firstIndex(where: { $0.id == id }) else { return }
        state.monitors[index].active = false
        state.monitors[index].consent = false
        radio("DISPATCH \(state.monitors[index].patientName) withdrew consent. Monitoring ended.", kind: "tx")
        poke()
    }

    func hireNurse(_ id: String) {
        guard let index = state.nurseApplicants.firstIndex(where: { $0.id == id }) else { return }
        let cost = BudgetRules.signOn(hourly: state.nurseApplicants[index].salary)
        guard managerMaySpend(cost, label: "Hire nurse", kind: "nurse", payload: id) else { return }
        guard state.money >= cost else {
            radio("DISPATCH the nurse is not funded.", kind: "sys")
            poke()
            return
        }
        postLedger("Hire \(state.nurseApplicants[index].name)", -cost)
        var nurse = state.nurseApplicants.remove(at: index)
        nurse.hired = true
        nurse.onDuty = true
        nurse.hospitalId = state.hospitals.first?.id
        state.nurses.append(nurse)
        radio("DISPATCH \(nurse.name) joined \(nurse.role).", kind: "tx")
        poke()
    }

    func startSecondment(personId: String, destination: String) {
        guard !state.secondments.contains(where: { $0.personId == personId }) else {
            radio("DISPATCH that person is already on a secondment.", kind: "sys")
            poke()
            return
        }
        let hospital = state.hospitals.first { $0.name == destination }
        let origin = state.place?.coordinate ?? state.stations.first?.coordinate ?? Coordinate(latitude: -28.7786, longitude: 114.6146)
        let dest = hospital?.coordinate ?? Coordinate(latitude: origin.latitude + 0.2, longitude: origin.longitude + 0.2)
        let km = max(1, Geo.meters(from: origin, to: dest) / 1000)
        let mode = TravelRules.mode(kilometers: km)
        let cost = TravelRules.cost(kilometers: km, mode: mode)
        guard managerMaySpend(cost, label: "Secondment \(destination)", kind: "secondment", payload: personId, detail: destination) else { return }
        let away = TravelRules.legDuration(kilometers: km, mode: mode) * 2
        if let index = state.crew.firstIndex(where: { $0.id == personId }) {
            state.crew[index].onDuty = false
            state.crew[index].offUntil = state.simSeconds + away
            if let unitId = state.crew[index].unitId {
                state.crew[index].unitId = nil
                ensureCrew(for: unitId)
            }
        } else if let index = state.nurses.firstIndex(where: { $0.id == personId }) {
            state.nurses[index].onDuty = false
        }
        let name = state.crew.first { $0.id == personId }?.name ?? state.nurses.first { $0.id == personId }?.name ?? "Staff"
        postLedger("Secondment \(name)", -cost)
        state.kpis.payroll += cost
        state.secondments.insert(Secondment(
            id: uid("trip"),
            personId: personId,
            personName: name,
            kind: "Secondment",
            destination: destination,
            destinationCoordinate: dest,
            origin: origin,
            phase: TravelPhase.departed.rawValue,
            mode: mode,
            startedAt: state.simSeconds,
            nextAt: state.simSeconds + TravelRules.legDuration(kilometers: km, mode: mode),
            kilometers: km
        ), at: 0)
        radio("DISPATCH \(name) is off duty travelling to \(destination). \(GameClock.money(cost)).", kind: "tx")
        poke()
    }

    func hireManager(style: String) {
        guard state.manager?.hired != true else {
            radio("DISPATCH one operations manager at a time.", kind: "sys")
            poke()
            return
        }
        let headcount = state.crew.filter(\.hired).count + state.dispatchers.filter(\.hired).count
        if state.guardAskHire || headcount >= state.guardHeadcount {
            state.approvals.insert(DeskApproval(id: uid("apr"), title: "Hire operations manager", detail: style, kind: "hire-manager", amount: 4_200, createdAt: state.simSeconds), at: 0)
            radio("DISPATCH manager hire is waiting in Approvals.", kind: "sys")
            poke()
            return
        }
        acceptManager(style: style)
    }

    func acceptManager(style: String) {
        state.manager = OpsManager(id: uid("mgr"), name: Catalog.personName(), style: style, skill: style == "Aggressive" ? 62 : 78, salary: 4_200, fatigue: 4, hired: true, onLeave: false)
        state.managerMode = true
        state.playerControl = false
        noteManager("Manager mode on. Style \(style).")
        poke()
    }

    func takeControl() {
        state.playerControl = true
        state.managerMode = false
        noteManager("Dispatch took control.")
        poke()
    }

    func enableManagerMode() {
        guard state.manager?.hired == true else { return }
        state.managerMode = true
        state.playerControl = false
        noteManager("Manager mode resumed.")
        poke()
    }

    func decideApproval(_ id: String, allow: Bool) {
        guard let index = state.approvals.firstIndex(where: { $0.id == id }) else { return }
        let item = state.approvals.remove(at: index)
        if allow {
            spendBypass = true
            performApproval(item)
            spendBypass = false
            state.spendThisFortnight += item.amount
        }
        noteManager(allow ? "Approved \(item.title)." : "Declined \(item.title).")
        poke()
    }

    private func performApproval(_ item: DeskApproval) {
        switch item.kind {
        case "hire-manager":
            acceptManager(style: item.detail)
        case "vehicle":
            let parts = item.payload.split(separator: "|").map(String.init)
            guard parts.count == 5,
                  let kind = VehicleClass(rawValue: parts[0]),
                  let chassis = ChassisMake(rawValue: parts[1]),
                  let fit = FitTier(rawValue: parts[2]) else { return }
            _ = buyQuotedVehicle(kind: kind, chassis: chassis, fit: fit, used: parts[3] == "1", finance: parts[4] == "1")
        case "building":
            let parts = item.payload.split(separator: "|").map(String.init)
            guard parts.count == 4,
                  let kind = BuildingKind(rawValue: parts[0]),
                  let fit = FitTier(rawValue: parts[1]) else { return }
            _ = buyQuotedBuilding(kind: kind, fit: fit, remote: parts[2] == "1", lease: parts[3] == "1")
        case "secondment":
            startSecondment(personId: item.payload, destination: item.detail)
        case "nurse":
            hireNurse(item.payload)
        case "dispatcher":
            hireDispatcher(item.payload)
        case "coroner":
            hireCoroner(item.payload)
        case "console":
            upgradeConsole()
        case "equipment":
            upgradeEquipment()
        default:
            break
        }
    }

    func setLeave(_ id: String, approve: Bool) {
        guard let index = state.crew.firstIndex(where: { $0.id == id }) else { return }
        if approve {
            guard state.crew[index].leaveAnnual >= 1 else { return }
            state.crew[index].onLeave = true
            state.crew[index].onDuty = false
            state.crew[index].offUntil = state.simSeconds + 12 * 3600
            state.crew[index].leaveAnnual -= 1
            if let unitId = state.crew[index].unitId {
                state.crew[index].unitId = nil
                ensureCrew(for: unitId)
            }
        } else {
            state.crew[index].fatigue = min(100, state.crew[index].fatigue + 8)
            radio("DISPATCH leave denied for \(state.crew[index].name).", kind: "sys")
        }
        poke()
    }

    func handoverItems() -> [HandoverItem] {
        var items = HandoverRules.checklist(
            openIncidents: state.incidents.filter { $0.status.isOpen }.count,
            monitored: state.monitors.filter(\.active).count,
            coronerOpen: state.coronerCases.filter { $0.status != "closed" }.count,
            unitsCommitted: state.vehicles.filter { $0.status.committed }.count
        )
        let pending = state.incidents.filter { $0.status == .pending }.count
        if pending > 0 { items.append(HandoverItem(kind: "queue", title: "\(pending) calls still pending")) }
        let sick = state.crew.filter { $0.sick || $0.onLeave }.count
        if sick > 0 { items.append(HandoverItem(kind: "staff", title: "\(sick) staff sick or on leave")) }
        return items
    }

    func completeHandover() {
        state.handoverChecked = handoverItems().count
        for index in state.crew.indices where state.crew[index].hired && !state.crew[index].sick && !state.crew[index].onLeave && state.crew[index].offUntil <= state.simSeconds {
            let unit = state.vehicles.first { $0.id == state.crew[index].unitId }
            if unit?.status.committed != true {
                state.crew[index].onDuty = true
                state.crew[index].fatigue = max(0, state.crew[index].fatigue - 15)
                state.crew[index].shiftEndsAt = state.simSeconds + GameClock.shift
                state.crew[index].overtime = false
            }
        }
        state.handoverDue = false
        radio("DISPATCH shift handover complete. The next watch has the board.", kind: "tx")
        poke()
    }

    func skipHandover() {
        guard state.handoverDue else { return }
        postLedger("Missed handover", -1_500)
        state.periodDropped += 1
        state.handoverDue = false
        radio("DISPATCH handover skipped. The watch started without a full brief.", kind: "sys")
        poke()
    }

    func advanceCoroner(_ id: String) {
        guard let index = state.coronerCases.firstIndex(where: { $0.id == id }) else { return }
        let manual = state.coronerCases[index].manual
        state.coronerCases[index].manual = false
        state.coronerCases[index].nextStepAt = state.simSeconds
        stepCoroner()
        if let index = state.coronerCases.firstIndex(where: { $0.id == id }), state.coronerCases[index].status != "closed" {
            state.coronerCases[index].manual = manual
        }
        poke()
    }

    func callInSick(_ id: String) {
        guard let index = state.crew.firstIndex(where: { $0.id == id }) else { return }
        state.crew[index].sick = true
        state.crew[index].onDuty = false
        state.crew[index].offUntil = state.simSeconds + 10 * 3600
        state.crew[index].leaveSick = max(0, state.crew[index].leaveSick - 1)
        if let unitId = state.crew[index].unitId {
            state.crew[index].unitId = nil
            ensureCrew(for: unitId)
        }
        radio("DISPATCH \(state.crew[index].name) called in sick. Cover: \(RosterRules.coverOrder().joined(separator: ", ")).", kind: "sys")
        poke()
    }

    func managerMaySpend(_ amount: Double, label: String, kind: String = "spend", payload: String = "", detail: String? = nil) -> Bool {
        if spendBypass { return true }
        guard state.managerMode, !state.playerControl else { return true }
        let overLimit = state.spendThisFortnight + amount > state.guardSpendLimit
        let needsAsk = ManagerRules.needsApproval(amount: amount, askAbove: state.guardAskPurchase)
        if overLimit || needsAsk {
            state.approvals.insert(DeskApproval(id: uid("apr"), title: label, detail: detail ?? label, kind: kind, amount: amount, createdAt: state.simSeconds, payload: payload), at: 0)
            noteManager("Held \(label). It is over the spend guard.")
            return false
        }
        state.spendThisFortnight += amount
        return true
    }

    private func stepClinical() {
        for index in state.incidents.indices where state.incidents[index].policeRequested && !state.incidents[index].policeOnScene {
            let started = state.incidents[index].policeRequestedAt ?? state.incidents[index].openedAt
            let need = state.incidents[index].policeEta > 0 ? state.incidents[index].policeEta : 180
            if state.simSeconds - started >= need {
                state.incidents[index].policeOnScene = true
                state.incidents[index].staged = false
                radio("DISPATCH police on scene for \(state.incidents[index].number).", kind: "rx")
            }
        }
        for index in state.monitors.indices where state.monitors[index].active {
            if state.monitors[index].legalOrder, state.monitors[index].legalExpiresAt > 0, state.simSeconds >= state.monitors[index].legalExpiresAt {
                state.monitors[index].active = false
                state.monitors[index].legalOrder = false
                radio("DISPATCH the legal order for \(state.monitors[index].patientName) has expired.", kind: "sys")
                continue
            }
            guard state.monitors[index].reviewAt > 0, state.simSeconds >= state.monitors[index].reviewAt else { continue }
            state.monitors[index].reviewAt = state.simSeconds + 10 * 3600
            if Double.random(in: 0...1) < 0.08 {
                openFollowUp(patientId: state.monitors[index].patientId, name: state.monitors[index].patientName, monitored: true)
            }
        }
        var waiting: [ReturnRisk] = []
        for item in state.returns {
            if state.simSeconds < item.dueAt { waiting.append(item); continue }
            let roll = Double.random(in: 0...1)
            if shouldRepresent(item, roll: roll) {
                openFollowUp(patientId: item.patientId, name: item.patientName, monitored: item.monitored)
            }
        }
        state.returns = waiting
    }

    func shouldRepresent(_ item: ReturnRisk, roll: Double) -> Bool {
        roll < (item.monitored ? 0.08 : 0.12)
    }

    private func openFollowUp(patientId: String, name: String, monitored: Bool) {
        let anchor = state.stations.first?.coordinate ?? Coordinate(latitude: -28.7786, longitude: 114.6146)
        state.incidentCounter += 1
        let priority: Priority = monitored ? .p3 : .p2
        let incident = Incident(
            id: uid("call"),
            number: String(format: "STJ-2026-%04d", state.incidentCounter),
            priority: priority,
            type: monitored ? "Monitored follow-up" : "Re-presentation",
            coordinate: anchor,
            address: "Follow-up \(name)",
            poiId: "follow",
            patientName: name,
            patientAge: 50,
            patientSex: "unknown",
            transcript: monitored ? "A monitored patient needs a review." : "An unmonitored patient has called 000 again.",
            caller: name,
            needsTransport: !monitored,
            transportChosen: nil,
            hospitalId: nil,
            hospitalName: nil,
            status: .pending,
            unitId: nil,
            openedAt: state.simSeconds,
            assignedAt: nil,
            responseMinutes: nil,
            sceneSeconds: 40,
            revenue: 0,
            linkedId: nil,
            closedAt: nil,
            transported: false,
            patientId: patientId
        )
        state.incidents.insert(incident, at: 0)
        if monitored {
            postLedger("Monitored review \(name)", -350)
            state.kpis.maintenance += 350
            state.periodGood += 1
        } else {
            state.periodDropped += 1
        }
        radio(monitored ? "DISPATCH follow-up for monitored patient \(name)." : "DISPATCH \(name) has re-presented on 000.", kind: "rx")
    }

    private func stepManager() {
        guard state.managerMode, !state.playerControl, state.manager?.hired == true, state.manager?.onLeave != true else { return }
        if let queued = state.queue.last {
            answerCall(id: queued.id, type: queued.type, priority: queued.priority, emergency: ClinicalRules.needsPolice(type: queued.type), address: queued.address, present: false)
            noteManager("Answered \(queued.type).")
        }
        if let call = state.incidents.first(where: { $0.status == .pending }),
           let unit = recommendUnit(for: call.id) {
            if ClinicalRules.needsPolice(type: call.type), !call.policeRequested {
                requestPoliceAssist(call.id)
                stageNearby(call.id)
                noteManager("Staged \(unit.callsign) and asked for police.")
            } else {
                assign(call: call.id, unit: unit.id, code: call.priority.rawValue <= 2 ? 1 : 2)
                noteManager("Assigned \(unit.callsign) to \(call.number).")
            }
        }
        if var manager = state.manager {
            manager.fatigue = min(100, manager.fatigue + 0.03)
            state.manager = manager
        }
    }

    private func noteManager(_ text: String) {
        state.managerFeed.insert(ManagerNote(id: uid("note"), text: text, at: state.simSeconds), at: 0)
        if state.managerFeed.count > 40 { state.managerFeed.removeLast() }
    }
}
