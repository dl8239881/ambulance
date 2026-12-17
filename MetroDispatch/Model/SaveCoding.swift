import Foundation

enum SaveLog {
    static func note(_ message: String) {
        print("PSCore save field: \(message)")
    }
}

private extension KeyedDecodingContainer {
    func take<T: Decodable>(_ key: Key, _ fallback: T) -> T {
        do {
            if let value = try decodeIfPresent(T.self, forKey: key) { return value }
            return fallback
        } catch {
            SaveLog.note("\(key.stringValue) could not be read (\(error)). Using the default.")
            return fallback
        }
    }
}

extension Station: Codable {
    enum Key: String, CodingKey {
        case id, name, coordinate, bays, turnoutBonus, maintenanceCut
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        coordinate = try c.decode(Coordinate.self, forKey: .coordinate)
        bays = c.take(.bays, 2)
        turnoutBonus = c.take(.turnoutBonus, 0)
        maintenanceCut = c.take(.maintenanceCut, 0)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: Key.self)
        try c.encode(id, forKey: .id)
        try c.encode(name, forKey: .name)
        try c.encode(coordinate, forKey: .coordinate)
        try c.encode(bays, forKey: .bays)
        try c.encode(turnoutBonus, forKey: .turnoutBonus)
        try c.encode(maintenanceCut, forKey: .maintenanceCut)
    }
}

extension Hospital: Codable {
    enum Key: String, CodingKey {
        case id, name, coordinate, beds, occupied, diversion
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        coordinate = try c.decode(Coordinate.self, forKey: .coordinate)
        beds = c.take(.beds, 10)
        occupied = c.take(.occupied, 2)
        diversion = c.take(.diversion, false)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: Key.self)
        try c.encode(id, forKey: .id)
        try c.encode(name, forKey: .name)
        try c.encode(coordinate, forKey: .coordinate)
        try c.encode(beds, forKey: .beds)
        try c.encode(occupied, forKey: .occupied)
        try c.encode(diversion, forKey: .diversion)
    }
}

extension CrewMember: Codable {
    enum Key: String, CodingKey {
        case id, name, role, hourly, fatigue, hired, onDuty, overtime, unitId, shiftEndsAt, fedAt
        case sick, onLeave, leaveAnnual, leaveSick, leaveCarer, leaveStudy, skill, offUntil
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        role = try c.decode(CrewRole.self, forKey: .role)
        hourly = try c.decode(Double.self, forKey: .hourly)
        fatigue = try c.decode(Double.self, forKey: .fatigue)
        hired = try c.decode(Bool.self, forKey: .hired)
        onDuty = try c.decode(Bool.self, forKey: .onDuty)
        overtime = try c.decode(Bool.self, forKey: .overtime)
        unitId = try c.decodeIfPresent(String.self, forKey: .unitId)
        shiftEndsAt = try c.decode(Double.self, forKey: .shiftEndsAt)
        fedAt = try c.decode(Double.self, forKey: .fedAt)
        sick = c.take(.sick, false)
        onLeave = c.take(.onLeave, false)
        leaveAnnual = c.take(.leaveAnnual, 8)
        leaveSick = c.take(.leaveSick, 5)
        leaveCarer = c.take(.leaveCarer, 2)
        leaveStudy = c.take(.leaveStudy, 2)
        skill = c.take(.skill, 72)
        offUntil = c.take(.offUntil, 0)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: Key.self)
        try c.encode(id, forKey: .id)
        try c.encode(name, forKey: .name)
        try c.encode(role, forKey: .role)
        try c.encode(hourly, forKey: .hourly)
        try c.encode(fatigue, forKey: .fatigue)
        try c.encode(hired, forKey: .hired)
        try c.encode(onDuty, forKey: .onDuty)
        try c.encode(overtime, forKey: .overtime)
        try c.encodeIfPresent(unitId, forKey: .unitId)
        try c.encode(shiftEndsAt, forKey: .shiftEndsAt)
        try c.encode(fedAt, forKey: .fedAt)
        try c.encode(sick, forKey: .sick)
        try c.encode(onLeave, forKey: .onLeave)
        try c.encode(leaveAnnual, forKey: .leaveAnnual)
        try c.encode(leaveSick, forKey: .leaveSick)
        try c.encode(leaveCarer, forKey: .leaveCarer)
        try c.encode(leaveStudy, forKey: .leaveStudy)
        try c.encode(skill, forKey: .skill)
        try c.encode(offUntil, forKey: .offUntil)
    }
}

extension Vehicle: Codable {
    enum Key: String, CodingKey {
        case id, callsign, kind, stationId, coordinate, heading, status, code, fuel, condition, odometerKm, upgrade
        case incidentId, route, progress, speedKmh, holdUntil, mealQueued, routeToken
        case vehicleClass, chassis, fitTier, reliability, litresPer100, topKmh, outcomeBonus, supportIncidentId, usedVehicle
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        id = try c.decode(String.self, forKey: .id)
        callsign = try c.decode(String.self, forKey: .callsign)
        kind = try c.decode(UnitKind.self, forKey: .kind)
        stationId = try c.decode(String.self, forKey: .stationId)
        coordinate = try c.decode(Coordinate.self, forKey: .coordinate)
        heading = try c.decode(Double.self, forKey: .heading)
        status = try c.decode(UnitStatus.self, forKey: .status)
        code = try c.decode(Int.self, forKey: .code)
        fuel = try c.decode(Double.self, forKey: .fuel)
        condition = try c.decode(Double.self, forKey: .condition)
        odometerKm = try c.decode(Double.self, forKey: .odometerKm)
        upgrade = try c.decode(Int.self, forKey: .upgrade)
        incidentId = try c.decodeIfPresent(String.self, forKey: .incidentId)
        route = try c.decodeIfPresent(RoutePath.self, forKey: .route)
        progress = try c.decode(Double.self, forKey: .progress)
        speedKmh = try c.decode(Double.self, forKey: .speedKmh)
        holdUntil = try c.decode(Double.self, forKey: .holdUntil)
        mealQueued = try c.decode(Bool.self, forKey: .mealQueued)
        routeToken = try c.decode(Int.self, forKey: .routeToken)
        vehicleClass = c.take(.vehicleClass, "bls")
        chassis = c.take(.chassis, "sprinter")
        fitTier = c.take(.fitTier, "standard")
        reliability = c.take(.reliability, 0.9)
        litresPer100 = c.take(.litresPer100, 11)
        topKmh = c.take(.topKmh, 140)
        outcomeBonus = c.take(.outcomeBonus, 4)
        supportIncidentId = try c.decodeIfPresent(String.self, forKey: .supportIncidentId)
        usedVehicle = c.take(.usedVehicle, false)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: Key.self)
        try c.encode(id, forKey: .id)
        try c.encode(callsign, forKey: .callsign)
        try c.encode(kind, forKey: .kind)
        try c.encode(stationId, forKey: .stationId)
        try c.encode(coordinate, forKey: .coordinate)
        try c.encode(heading, forKey: .heading)
        try c.encode(status, forKey: .status)
        try c.encode(code, forKey: .code)
        try c.encode(fuel, forKey: .fuel)
        try c.encode(condition, forKey: .condition)
        try c.encode(odometerKm, forKey: .odometerKm)
        try c.encode(upgrade, forKey: .upgrade)
        try c.encodeIfPresent(incidentId, forKey: .incidentId)
        try c.encodeIfPresent(route, forKey: .route)
        try c.encode(progress, forKey: .progress)
        try c.encode(speedKmh, forKey: .speedKmh)
        try c.encode(holdUntil, forKey: .holdUntil)
        try c.encode(mealQueued, forKey: .mealQueued)
        try c.encode(routeToken, forKey: .routeToken)
        try c.encode(vehicleClass, forKey: .vehicleClass)
        try c.encode(chassis, forKey: .chassis)
        try c.encode(fitTier, forKey: .fitTier)
        try c.encode(reliability, forKey: .reliability)
        try c.encode(litresPer100, forKey: .litresPer100)
        try c.encode(topKmh, forKey: .topKmh)
        try c.encode(outcomeBonus, forKey: .outcomeBonus)
        try c.encodeIfPresent(supportIncidentId, forKey: .supportIncidentId)
        try c.encode(usedVehicle, forKey: .usedVehicle)
    }
}

extension Incident: Codable {
    enum Key: String, CodingKey {
        case id, number, priority, type, coordinate, address, poiId, patientName, patientAge, patientSex
        case transcript, caller, needsTransport, transportChosen, hospitalId, hospitalName, status, unitId
        case openedAt, assignedAt, responseMinutes, sceneSeconds, revenue, linkedId, closedAt, transported
        case emergency, prank, outcome, waitMinutes, supportUnitIds, patientCount, complaint
        case deceased, deathSuspected, lifeExtinctAt, reportableDeath, coronerCaseId
        case suicidal, violent, policeRequested, policeOnScene, sedationAuthorised, staged, countedBed
        case policeRequestedAt, policeEta, sedationFailed, sedationBonus, patientId, careGiven, careBonus, fatal
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        id = try c.decode(String.self, forKey: .id)
        number = try c.decode(String.self, forKey: .number)
        priority = try c.decode(Priority.self, forKey: .priority)
        type = try c.decode(String.self, forKey: .type)
        coordinate = try c.decode(Coordinate.self, forKey: .coordinate)
        address = try c.decode(String.self, forKey: .address)
        poiId = try c.decode(String.self, forKey: .poiId)
        patientName = try c.decode(String.self, forKey: .patientName)
        patientAge = try c.decode(Int.self, forKey: .patientAge)
        patientSex = try c.decode(String.self, forKey: .patientSex)
        transcript = try c.decode(String.self, forKey: .transcript)
        caller = try c.decode(String.self, forKey: .caller)
        needsTransport = try c.decode(Bool.self, forKey: .needsTransport)
        transportChosen = try c.decodeIfPresent(Bool.self, forKey: .transportChosen)
        hospitalId = try c.decodeIfPresent(String.self, forKey: .hospitalId)
        hospitalName = try c.decodeIfPresent(String.self, forKey: .hospitalName)
        status = try c.decode(CallStatus.self, forKey: .status)
        unitId = try c.decodeIfPresent(String.self, forKey: .unitId)
        openedAt = try c.decode(Double.self, forKey: .openedAt)
        assignedAt = try c.decodeIfPresent(Double.self, forKey: .assignedAt)
        responseMinutes = try c.decodeIfPresent(Double.self, forKey: .responseMinutes)
        sceneSeconds = try c.decode(Double.self, forKey: .sceneSeconds)
        revenue = try c.decode(Double.self, forKey: .revenue)
        linkedId = try c.decodeIfPresent(String.self, forKey: .linkedId)
        closedAt = try c.decodeIfPresent(Double.self, forKey: .closedAt)
        transported = try c.decode(Bool.self, forKey: .transported)
        emergency = try c.decodeIfPresent(Bool.self, forKey: .emergency)
        prank = try c.decodeIfPresent(Bool.self, forKey: .prank)
        outcome = try c.decodeIfPresent(String.self, forKey: .outcome)
        waitMinutes = try c.decodeIfPresent(Double.self, forKey: .waitMinutes)
        supportUnitIds = c.take(.supportUnitIds, [])
        patientCount = c.take(.patientCount, 1)
        complaint = try c.decodeIfPresent(String.self, forKey: .complaint)
        deceased = c.take(.deceased, false)
        deathSuspected = c.take(.deathSuspected, false)
        lifeExtinctAt = try c.decodeIfPresent(Double.self, forKey: .lifeExtinctAt)
        reportableDeath = try c.decodeIfPresent(Bool.self, forKey: .reportableDeath)
        coronerCaseId = try c.decodeIfPresent(String.self, forKey: .coronerCaseId)
        suicidal = c.take(.suicidal, ClinicalRules.needsPolice(type: type) && type.lowercased().contains("suicid"))
        violent = c.take(.violent, ClinicalRules.needsPolice(type: type) && !type.lowercased().contains("suicid"))
        policeRequested = c.take(.policeRequested, false)
        policeOnScene = c.take(.policeOnScene, false)
        sedationAuthorised = c.take(.sedationAuthorised, false)
        staged = c.take(.staged, false)
        countedBed = c.take(.countedBed, false)
        policeRequestedAt = try c.decodeIfPresent(Double.self, forKey: .policeRequestedAt)
        policeEta = c.take(.policeEta, 0)
        sedationFailed = c.take(.sedationFailed, false)
        sedationBonus = c.take(.sedationBonus, 0)
        patientId = c.take(.patientId, "")
        careGiven = c.take(.careGiven, [])
        careBonus = c.take(.careBonus, 0)
        fatal = c.take(.fatal, false)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: Key.self)
        try c.encode(id, forKey: .id)
        try c.encode(number, forKey: .number)
        try c.encode(priority, forKey: .priority)
        try c.encode(type, forKey: .type)
        try c.encode(coordinate, forKey: .coordinate)
        try c.encode(address, forKey: .address)
        try c.encode(poiId, forKey: .poiId)
        try c.encode(patientName, forKey: .patientName)
        try c.encode(patientAge, forKey: .patientAge)
        try c.encode(patientSex, forKey: .patientSex)
        try c.encode(transcript, forKey: .transcript)
        try c.encode(caller, forKey: .caller)
        try c.encode(needsTransport, forKey: .needsTransport)
        try c.encodeIfPresent(transportChosen, forKey: .transportChosen)
        try c.encodeIfPresent(hospitalId, forKey: .hospitalId)
        try c.encodeIfPresent(hospitalName, forKey: .hospitalName)
        try c.encode(status, forKey: .status)
        try c.encodeIfPresent(unitId, forKey: .unitId)
        try c.encode(openedAt, forKey: .openedAt)
        try c.encodeIfPresent(assignedAt, forKey: .assignedAt)
        try c.encodeIfPresent(responseMinutes, forKey: .responseMinutes)
        try c.encode(sceneSeconds, forKey: .sceneSeconds)
        try c.encode(revenue, forKey: .revenue)
        try c.encodeIfPresent(linkedId, forKey: .linkedId)
        try c.encodeIfPresent(closedAt, forKey: .closedAt)
        try c.encode(transported, forKey: .transported)
        try c.encodeIfPresent(emergency, forKey: .emergency)
        try c.encodeIfPresent(prank, forKey: .prank)
        try c.encodeIfPresent(outcome, forKey: .outcome)
        try c.encodeIfPresent(waitMinutes, forKey: .waitMinutes)
        try c.encode(supportUnitIds, forKey: .supportUnitIds)
        try c.encode(patientCount, forKey: .patientCount)
        try c.encodeIfPresent(complaint, forKey: .complaint)
        try c.encode(deceased, forKey: .deceased)
        try c.encode(deathSuspected, forKey: .deathSuspected)
        try c.encodeIfPresent(lifeExtinctAt, forKey: .lifeExtinctAt)
        try c.encodeIfPresent(reportableDeath, forKey: .reportableDeath)
        try c.encodeIfPresent(coronerCaseId, forKey: .coronerCaseId)
        try c.encode(suicidal, forKey: .suicidal)
        try c.encode(violent, forKey: .violent)
        try c.encode(policeRequested, forKey: .policeRequested)
        try c.encode(policeOnScene, forKey: .policeOnScene)
        try c.encode(sedationAuthorised, forKey: .sedationAuthorised)
        try c.encode(staged, forKey: .staged)
        try c.encode(countedBed, forKey: .countedBed)
        try c.encodeIfPresent(policeRequestedAt, forKey: .policeRequestedAt)
        try c.encode(policeEta, forKey: .policeEta)
        try c.encode(sedationFailed, forKey: .sedationFailed)
        try c.encode(sedationBonus, forKey: .sedationBonus)
        try c.encode(patientId, forKey: .patientId)
        try c.encode(careGiven, forKey: .careGiven)
        try c.encode(careBonus, forKey: .careBonus)
        try c.encode(fatal, forKey: .fatal)
    }
}

extension GameState: Codable {
    enum Key: String, CodingKey {
        case place, simSeconds, speed, money, stations, hospitals, pois, vehicles, crew, applicants, incidents, radio, kpis
        case nextIncidentAt, wageAcc, seq, started, poiCursor, incidentCounter
        case queue, dispatchers, dispatcherApplicants, ledger, fundingReports, nextFundingAt, nextApplicantAt, nextUpkeepAt
        case consoleSeats, equipmentLevel, overspendStrikes, performanceStreak, midwestOpen
        case periodResponses, periodOnTarget, periodGood, periodJobs, periodAnswered, periodDropped
        case coronerCases, coronerStaff, coronerApplicants, periodCoronerGood, periodCoronerMiss
        case nurses, nurseApplicants, secondments, lastShiftHour, handoverDue, handoverChecked, fortnightRent, loans
        case monitors, manager, managerMode, approvals, managerFeed, spendThisFortnight
        case guardSpendLimit, guardAskHire, guardAskPurchase, guardHeadcount, playerControl, themeIndex, returns, field
        case cupboard, serviceDone, careGear, travelAid, fatigueCut, serviceNote
        case perks, radioChannel, scanPlan, radioVolume, radioSquelch, textStep, hapticLevel
        case unitStatusCode, statusSpeed, extraCalls, repeatersUp, blackspotsDown, priorityChannel
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        place = try c.decodeIfPresent(Place.self, forKey: .place)
        simSeconds = try c.decode(Double.self, forKey: .simSeconds)
        speed = try c.decode(Int.self, forKey: .speed)
        money = try c.decode(Double.self, forKey: .money)
        stations = try c.decode([Station].self, forKey: .stations)
        hospitals = try c.decode([Hospital].self, forKey: .hospitals)
        pois = try c.decode([POI].self, forKey: .pois)
        vehicles = try c.decode([Vehicle].self, forKey: .vehicles)
        crew = try c.decode([CrewMember].self, forKey: .crew)
        applicants = try c.decode([CrewMember].self, forKey: .applicants)
        incidents = try c.decode([Incident].self, forKey: .incidents)
        radio = try c.decode([RadioLine].self, forKey: .radio)
        kpis = try c.decode(KPIs.self, forKey: .kpis)
        nextIncidentAt = try c.decode(Double.self, forKey: .nextIncidentAt)
        wageAcc = try c.decode(Double.self, forKey: .wageAcc)
        seq = try c.decode(Int.self, forKey: .seq)
        started = try c.decode(Bool.self, forKey: .started)
        poiCursor = try c.decode(Int.self, forKey: .poiCursor)
        incidentCounter = try c.decode(Int.self, forKey: .incidentCounter)
        queue = c.take(.queue, [])
        dispatchers = c.take(.dispatchers, [])
        dispatcherApplicants = c.take(.dispatcherApplicants, [])
        ledger = c.take(.ledger, [])
        fundingReports = c.take(.fundingReports, [])
        nextFundingAt = c.take(.nextFundingAt, 0)
        nextApplicantAt = c.take(.nextApplicantAt, 0)
        nextUpkeepAt = c.take(.nextUpkeepAt, 0)
        consoleSeats = c.take(.consoleSeats, 2)
        equipmentLevel = c.take(.equipmentLevel, 1)
        overspendStrikes = c.take(.overspendStrikes, 0)
        performanceStreak = c.take(.performanceStreak, 0)
        midwestOpen = c.take(.midwestOpen, false)
        periodResponses = c.take(.periodResponses, 0)
        periodOnTarget = c.take(.periodOnTarget, 0)
        periodGood = c.take(.periodGood, 0)
        periodJobs = c.take(.periodJobs, 0)
        periodAnswered = c.take(.periodAnswered, 0)
        periodDropped = c.take(.periodDropped, 0)
        coronerCases = c.take(.coronerCases, [])
        coronerStaff = c.take(.coronerStaff, [])
        coronerApplicants = c.take(.coronerApplicants, [])
        periodCoronerGood = c.take(.periodCoronerGood, 0)
        periodCoronerMiss = c.take(.periodCoronerMiss, 0)
        nurses = c.take(.nurses, [])
        nurseApplicants = c.take(.nurseApplicants, [])
        secondments = c.take(.secondments, [])
        lastShiftHour = c.take(.lastShiftHour, 7)
        handoverDue = c.take(.handoverDue, false)
        handoverChecked = c.take(.handoverChecked, 0)
        fortnightRent = c.take(.fortnightRent, 0)
        loans = c.take(.loans, [])
        monitors = c.take(.monitors, [])
        manager = try c.decodeIfPresent(OpsManager.self, forKey: .manager)
        managerMode = c.take(.managerMode, false)
        approvals = c.take(.approvals, [])
        managerFeed = c.take(.managerFeed, [])
        spendThisFortnight = c.take(.spendThisFortnight, 0)
        guardSpendLimit = c.take(.guardSpendLimit, 200_000)
        guardAskHire = c.take(.guardAskHire, true)
        guardAskPurchase = c.take(.guardAskPurchase, 80_000)
        guardHeadcount = c.take(.guardHeadcount, 24)
        playerControl = c.take(.playerControl, true)
        themeIndex = c.take(.themeIndex, 0)
        returns = c.take(.returns, [])
        field = c.take(.field, FieldState())
        cupboard = c.take(.cupboard, [:])
        serviceDone = c.take(.serviceDone, [])
        careGear = c.take(.careGear, 0)
        travelAid = c.take(.travelAid, 0)
        fatigueCut = c.take(.fatigueCut, 0)
        serviceNote = c.take(.serviceNote, "")
        perks = c.take(.perks, [:])
        radioChannel = c.take(.radioChannel, "dispatch")
        scanPlan = c.take(.scanPlan, "")
        radioVolume = c.take(.radioVolume, 1)
        radioSquelch = c.take(.radioSquelch, 0)
        textStep = c.take(.textStep, 3)
        hapticLevel = c.take(.hapticLevel, 1)
        unitStatusCode = c.take(.unitStatusCode, "")
        statusSpeed = c.take(.statusSpeed, 1)
        extraCalls = c.take(.extraCalls, [])
        repeatersUp = c.take(.repeatersUp, [])
        blackspotsDown = c.take(.blackspotsDown, [])
        priorityChannel = c.take(.priorityChannel, "dispatch")
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: Key.self)
        try c.encodeIfPresent(place, forKey: .place)
        try c.encode(simSeconds, forKey: .simSeconds)
        try c.encode(speed, forKey: .speed)
        try c.encode(money, forKey: .money)
        try c.encode(stations, forKey: .stations)
        try c.encode(hospitals, forKey: .hospitals)
        try c.encode(pois, forKey: .pois)
        try c.encode(vehicles, forKey: .vehicles)
        try c.encode(crew, forKey: .crew)
        try c.encode(applicants, forKey: .applicants)
        try c.encode(incidents, forKey: .incidents)
        try c.encode(radio, forKey: .radio)
        try c.encode(kpis, forKey: .kpis)
        try c.encode(nextIncidentAt, forKey: .nextIncidentAt)
        try c.encode(wageAcc, forKey: .wageAcc)
        try c.encode(seq, forKey: .seq)
        try c.encode(started, forKey: .started)
        try c.encode(poiCursor, forKey: .poiCursor)
        try c.encode(incidentCounter, forKey: .incidentCounter)
        try c.encode(queue, forKey: .queue)
        try c.encode(dispatchers, forKey: .dispatchers)
        try c.encode(dispatcherApplicants, forKey: .dispatcherApplicants)
        try c.encode(ledger, forKey: .ledger)
        try c.encode(fundingReports, forKey: .fundingReports)
        try c.encode(nextFundingAt, forKey: .nextFundingAt)
        try c.encode(nextApplicantAt, forKey: .nextApplicantAt)
        try c.encode(nextUpkeepAt, forKey: .nextUpkeepAt)
        try c.encode(consoleSeats, forKey: .consoleSeats)
        try c.encode(equipmentLevel, forKey: .equipmentLevel)
        try c.encode(overspendStrikes, forKey: .overspendStrikes)
        try c.encode(performanceStreak, forKey: .performanceStreak)
        try c.encode(midwestOpen, forKey: .midwestOpen)
        try c.encode(periodResponses, forKey: .periodResponses)
        try c.encode(periodOnTarget, forKey: .periodOnTarget)
        try c.encode(periodGood, forKey: .periodGood)
        try c.encode(periodJobs, forKey: .periodJobs)
        try c.encode(periodAnswered, forKey: .periodAnswered)
        try c.encode(periodDropped, forKey: .periodDropped)
        try c.encode(coronerCases, forKey: .coronerCases)
        try c.encode(coronerStaff, forKey: .coronerStaff)
        try c.encode(coronerApplicants, forKey: .coronerApplicants)
        try c.encode(periodCoronerGood, forKey: .periodCoronerGood)
        try c.encode(periodCoronerMiss, forKey: .periodCoronerMiss)
        try c.encode(nurses, forKey: .nurses)
        try c.encode(nurseApplicants, forKey: .nurseApplicants)
        try c.encode(secondments, forKey: .secondments)
        try c.encode(lastShiftHour, forKey: .lastShiftHour)
        try c.encode(handoverDue, forKey: .handoverDue)
        try c.encode(handoverChecked, forKey: .handoverChecked)
        try c.encode(fortnightRent, forKey: .fortnightRent)
        try c.encode(loans, forKey: .loans)
        try c.encode(monitors, forKey: .monitors)
        try c.encodeIfPresent(manager, forKey: .manager)
        try c.encode(managerMode, forKey: .managerMode)
        try c.encode(approvals, forKey: .approvals)
        try c.encode(managerFeed, forKey: .managerFeed)
        try c.encode(spendThisFortnight, forKey: .spendThisFortnight)
        try c.encode(guardSpendLimit, forKey: .guardSpendLimit)
        try c.encode(guardAskHire, forKey: .guardAskHire)
        try c.encode(guardAskPurchase, forKey: .guardAskPurchase)
        try c.encode(guardHeadcount, forKey: .guardHeadcount)
        try c.encode(playerControl, forKey: .playerControl)
        try c.encode(themeIndex, forKey: .themeIndex)
        try c.encode(returns, forKey: .returns)
        try c.encode(field, forKey: .field)
        try c.encode(cupboard, forKey: .cupboard)
        try c.encode(serviceDone, forKey: .serviceDone)
        try c.encode(careGear, forKey: .careGear)
        try c.encode(travelAid, forKey: .travelAid)
        try c.encode(fatigueCut, forKey: .fatigueCut)
        try c.encode(serviceNote, forKey: .serviceNote)
        try c.encode(perks, forKey: .perks)
        try c.encode(radioChannel, forKey: .radioChannel)
        try c.encode(scanPlan, forKey: .scanPlan)
        try c.encode(radioVolume, forKey: .radioVolume)
        try c.encode(radioSquelch, forKey: .radioSquelch)
        try c.encode(textStep, forKey: .textStep)
        try c.encode(hapticLevel, forKey: .hapticLevel)
        try c.encode(unitStatusCode, forKey: .unitStatusCode)
        try c.encode(statusSpeed, forKey: .statusSpeed)
        try c.encode(extraCalls, forKey: .extraCalls)
        try c.encode(repeatersUp, forKey: .repeatersUp)
        try c.encode(blackspotsDown, forKey: .blackspotsDown)
        try c.encode(priorityChannel, forKey: .priorityChannel)
    }
}
