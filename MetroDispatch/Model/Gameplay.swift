import Foundation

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
            crews: state.crew.filter { $0.hired && $0.onDuty }.count,
            dispatchers: state.dispatchers.filter { $0.hired && $0.onDuty }.count,
            nurses: state.nurses.filter { $0.hired && $0.onDuty }.count,
            ambulances: state.vehicles.count,
            stations: state.stations.count
        )
        let recurring = EconomyRules.fortnightRecurring(profile, rent: state.fortnightRent)
        if recurring > 0 { postLedger("Fortnight salaries and running", -recurring) }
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
        let skill = averageSkill(for: state.incidents[index].unitId)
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
        let crewScore = crew.isEmpty ? 55.0 : 70.0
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
        let ids = state.incidents[cIndex].supportUnitIds
        state.incidents[cIndex].supportUnitIds = []
        for id in ids {
            guard let index = vehicleIndex(id) else { continue }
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
                appendCoroner(&state.coronerCases[caseIndex], step: "notified", actor: "Dispatch")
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
        appendCoroner(&state.coronerCases[index], step: state.coronerCases[index].status, actor: "Dispatch")
        radio("DISPATCH has the coroner case \(state.coronerCases[index].number).", kind: "tx")
        poke()
    }

    func hireCoroner(_ id: String) {
        guard let index = state.coronerApplicants.firstIndex(where: { $0.id == id }) else { return }
        let cost = BudgetRules.signOn(hourly: state.coronerApplicants[index].salary)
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
            appendCoroner(&state.coronerCases[index], step: result.status, actor: staff?.name ?? "Dispatch")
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
        let winter = (11...12).contains(hour) == false && ((hour + Int(state.simSeconds / 86400)) % 4 == 0)
        for index in state.crew.indices where state.crew[index].hired && !state.crew[index].onLeave {
            if !state.crew[index].sick, Double.random(in: 0...1) < RosterRules.sickChance(fatigue: state.crew[index].fatigue, winter: winter) * 0.02 {
                state.crew[index].sick = true
                state.crew[index].onDuty = false
                state.crew[index].leaveSick = max(0, state.crew[index].leaveSick - 1)
                if let unitId = state.crew[index].unitId {
                    state.crew[index].unitId = nil
                    ensureCrew(for: unitId)
                }
                radio("DISPATCH \(state.crew[index].name) called in sick. Cover: \(RosterRules.coverOrder().joined(separator: ", ")).", kind: "sys")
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
        stepManager()
        stepClinical()
    }

    func stepTravel() {
        for index in state.secondments.indices {
            guard state.simSeconds >= state.secondments[index].nextAt else { continue }
            let phase = TravelPhase(rawValue: state.secondments[index].phase) ?? .departed
            switch phase {
            case .departed, .enRoute:
                state.secondments[index].phase = TravelPhase.onSite.rawValue
                state.secondments[index].nextAt = state.simSeconds + 6 * 3600
            case .onSite:
                state.secondments[index].phase = TravelPhase.returning.rawValue
                state.secondments[index].nextAt = state.simSeconds + 3600
            case .returning, .complete:
                state.secondments[index].phase = TravelPhase.complete.rawValue
            }
        }
    }

    func buyQuotedVehicle(kind: VehicleClass, chassis: ChassisMake, fit: FitTier, used: Bool, finance: Bool) -> String? {
        let quote = EconomyRules.quote(kind: kind, chassis: chassis, fit: fit, used: used)
        let owed = EconomyRules.outstanding(payments: state.loans.map { (payment: $0.payment, remaining: $0.remaining) })
        guard EconomyRules.affordable(cash: state.money, upfront: quote.price, finance: finance, financedOutstanding: owed) else {
            return finance ? "Finance is capped at twice the fortnightly grant." : "Not enough in the operating budget."
        }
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
        return hold
    }

    func requestPoliceAssist(_ id: String) {
        guard let index = state.incidents.firstIndex(where: { $0.id == id }) else { return }
        state.incidents[index].policeRequested = true
        radio("DISPATCH police assist requested for \(state.incidents[index].number).", kind: "tx")
        poke()
    }

    func authoriseSedation(_ id: String) {
        guard let index = state.incidents.firstIndex(where: { $0.id == id }) else { return }
        let crew = state.crew.filter { $0.unitId == state.incidents[index].unitId && $0.onDuty }
        let allowed = crew.contains { ClinicalRules.maySedate(skill: min(99, 70 + $0.hourly), role: $0.role.rawValue) }
        guard allowed else {
            radio("DISPATCH sedation needs an endorsed paramedic on the crew.", kind: "sys")
            poke()
            return
        }
        state.incidents[index].sedationAuthorised = true
        radio("DISPATCH sedation authorised on \(state.incidents[index].number).", kind: "tx")
        poke()
    }

    func stageNearby(_ id: String) {
        guard let index = state.incidents.firstIndex(where: { $0.id == id }),
              let unitId = state.incidents[index].unitId,
              let uIndex = vehicleIndex(unitId) else { return }
        state.incidents[index].staged = true
        let spot = state.incidents[index].coordinate
        let nearby = Coordinate(latitude: spot.latitude + 0.004, longitude: spot.longitude - 0.003)
        state.vehicles[uIndex].holdUntil = state.simSeconds + 240
        radio("DISPATCH \(state.vehicles[uIndex].callsign) staged nearby until the scene is safe.", kind: "tx")
        sendUnit(unitId, to: nearby, status: .enroute)
        poke()
    }

    func startMonitor(name: String, consent: Bool, legalOrder: Bool) -> String? {
        guard ClinicalRules.mayMonitor(consent: consent, legalOrder: legalOrder) else {
            return "Monitoring needs consent or a legal order."
        }
        state.monitors.insert(MonitorCase(id: uid("mon"), patientName: name, consent: consent, legalOrder: legalOrder, active: true, startedAt: state.simSeconds, note: legalOrder ? "Legal order" : "Consent"), at: 0)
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
        var nurse = state.nurseApplicants.remove(at: index)
        nurse.hired = true
        nurse.onDuty = true
        nurse.hospitalId = state.hospitals.first?.id
        state.nurses.append(nurse)
        radio("DISPATCH \(nurse.name) joined \(nurse.role).", kind: "tx")
        poke()
    }

    func startSecondment(personId: String, destination: String) {
        let name = state.crew.first { $0.id == personId }?.name ?? state.nurses.first { $0.id == personId }?.name ?? "Staff"
        let origin = state.place?.coordinate ?? Coordinate(latitude: -28.7786, longitude: 114.6146)
        let dest = Coordinate(latitude: origin.latitude + 0.2, longitude: origin.longitude + 0.2)
        let km = Geo.meters(from: origin, to: dest) / 1000
        state.secondments.insert(Secondment(
            id: uid("trip"),
            personId: personId,
            personName: name,
            kind: "Secondment",
            destination: destination,
            destinationCoordinate: dest,
            origin: origin,
            phase: TravelPhase.departed.rawValue,
            mode: TravelRules.mode(kilometers: km),
            startedAt: state.simSeconds,
            nextAt: state.simSeconds + 30 * 60,
            kilometers: km
        ), at: 0)
        radio("DISPATCH \(name) departed for \(destination).", kind: "tx")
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
        if allow && item.kind == "hire-manager" { acceptManager(style: item.detail) }
        noteManager(allow ? "Approved \(item.title)." : "Declined \(item.title).")
        poke()
    }

    func setLeave(_ id: String, approve: Bool) {
        guard let index = state.crew.firstIndex(where: { $0.id == id }) else { return }
        if approve {
            guard state.crew[index].leaveAnnual >= 1 else { return }
            state.crew[index].onLeave = true
            state.crew[index].onDuty = false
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

    func completeHandover() {
        let items = HandoverRules.checklist(
            openIncidents: state.incidents.filter { $0.status.isOpen }.count,
            monitored: state.monitors.filter(\.active).count,
            coronerOpen: state.coronerCases.filter { $0.status != "closed" }.count,
            unitsCommitted: state.vehicles.filter { $0.status.committed }.count
        )
        state.handoverChecked = items.count
        state.handoverDue = false
        radio("DISPATCH shift handover complete.", kind: "tx")
        poke()
    }

    func advanceCoroner(_ id: String) {
        guard let index = state.coronerCases.firstIndex(where: { $0.id == id }) else { return }
        state.coronerCases[index].nextStepAt = state.simSeconds
        stepCoroner()
        poke()
    }

    private func stepClinical() {
        for index in state.incidents.indices where state.incidents[index].policeRequested && !state.incidents[index].policeOnScene {
            if state.simSeconds - state.incidents[index].openedAt > 90 {
                state.incidents[index].policeOnScene = true
                state.incidents[index].staged = false
                radio("DISPATCH police on scene for \(state.incidents[index].number).", kind: "rx")
            }
        }
    }

    private func stepManager() {
        guard state.managerMode, state.manager?.hired == true, state.manager?.onLeave != true else { return }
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
