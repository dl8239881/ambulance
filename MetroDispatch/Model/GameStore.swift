import Combine
import CoreLocation
import Foundation
import UIKit
import UserNotifications
import WidgetKit

@MainActor
final class GameStore: NSObject, ObservableObject {
    static let shared = GameStore()

    @Published private(set) var revision = 0
    var state = GameState.fresh()
    var searchHits: [PlaceHit] = []
    var searching = false
    var loadingPlace = false
    var loadError: String?
    var alert: LiveAlert?
    var selectedCallId: String?
    var selectedUnitId: String?
    var placingStation = false
    var movingStationId: String?
    var draftStation: Coordinate?
    var carMode = false
    var soundOn = true
    var hapticsOn = true
    var alertsOn = false
    var cameraToken = 0
    var cameraCenter: Coordinate?
    var cameraMeters = 4500.0
    var cameraFit: [Coordinate] = []
    var bootResume: ResumeHint?
    var announce = ""
    var mapStyle: BoardMapStyle = .muted
    var showUserLocation = false
    var feeds: [FeedChannel] = FeedChannel.defaults
    var pttHeld = false
    var mapFocus: MapFocus = .all
    var region: ServiceRegion = .geraldton
    var deskRole: DeskRole = .callTaker
    var takingCallId: String?
    var fundingOpen = false
    var latestReport: FundingReport?
    private var deskAccum = 0.0
    var generateSeconds: Double = 3
    var alertSounds = true
    var autoArchive = true
    var themeIndex = 0
    var detailOpen = false
    var createOpen = false
    var registry: [RegistryRecord] = []

    private let locator = CLLocationManager()
    private var nextFeedBeat = 0.0

    private let services = MapServices()
    private var link: CADisplayLink?
    private var lastTimestamp: CFTimeInterval = 0
    private var uiAccum = 0.0
    private var saveAccum = 0.0
    private var searchGeneration = 0
    private var placeGeneration = 0
    private var lastBoard = Date.distantPast
    private var lastWidgetReload = Date.distantPast

    init(testing: Bool = false) {
        super.init()
        if testing { return }
        bootResume = Self.peek()
        if let raw = UserDefaults.standard.string(forKey: Self.mapStyleKey), let style = BoardMapStyle(rawValue: raw) {
            mapStyle = style
        }
        NotificationCenter.default.addObserver(self, selector: #selector(onCommand(_:)), name: .metroCommand, object: nil)
        let display = CADisplayLink(target: self, selector: #selector(onFrame(_:)))
        display.add(to: .main, forMode: .common)
        link = display
        if CommandLine.arguments.contains("-ui-preview") {
            seedPreview()
        }
        DispatchQueue.main.async { [weak self] in
            self?.openRegion()
        }
    }

    func openRegion() {
        if cameraCenter == nil {
            cameraCenter = state.place?.coordinate ?? Geraldton.coordinate
            cameraMeters = 9000
            cameraFit = []
            cameraToken += 1
            poke()
        }
        if CommandLine.arguments.contains("-ui-preview"), state.started { return }
        cameraCenter = state.place?.coordinate ?? Geraldton.coordinate
        cameraMeters = 9000
        cameraFit = []
        cameraToken += 1
        poke()
        if bootResume != nil, load() { return }
        guard !state.started else { return }
        quick("Geraldton, Western Australia")
    }

    private func seedPreview() {
        let place = Coordinate(latitude: -28.7786, longitude: 114.6146)
        state.place = Place(name: "Geraldton", label: "Geraldton, Western Australia", coordinate: place)
        cameraCenter = place
        cameraMeters = 9000
        cameraFit = []
        cameraToken += 1
        state.started = true
        state.money = EconomyRules.openingBalance
        state.simSeconds = 8 * 3600
        state.stations = [Station(id: "st", name: "Geraldton", coordinate: place)]
        state.hospitals = [Hospital(id: "gh", name: "Geraldton Hospital", coordinate: Coordinate(latitude: -28.77, longitude: 114.62))]
        state.vehicles = [Vehicle(
            id: "u1", callsign: "STJ 31", kind: .ambulance, stationId: "st", coordinate: place,
            heading: 0, status: .available, code: 2, fuel: 90, condition: 95, odometerKm: 1200,
            upgrade: 1, incidentId: nil, route: nil, progress: 0, speedKmh: 0, holdUntil: 0,
            mealQueued: false, routeToken: 0
        )]
        state.incidents = [Incident(
            id: "job", number: "STJ-2026-8401", priority: .p1, type: "Chest pain", coordinate: place,
            address: "Marine Terrace, Geraldton", poiId: "p", patientName: "Avery Brooks", patientAge: 54,
            patientSex: "female", transcript: "Central chest pain.", caller: "Casey", needsTransport: true,
            transportChosen: nil, hospitalId: nil, hospitalName: nil, status: .pending, unitId: nil,
            openedAt: state.simSeconds, assignedAt: nil, responseMinutes: nil, sceneSeconds: 60, revenue: 0,
            linkedId: nil, closedAt: nil,             transported: false, patientId: "pat-preview"
        )]
        state.incidents.insert(Incident(
            id: "fatal", number: "STJ-2026-8402", priority: .p1, type: "Fatal road crash", coordinate: place,
            address: "North West Coastal Highway, Geraldton", poiId: "fatal", patientName: "Riley Chen", patientAge: 34,
            patientSex: "male", transcript: "Not breathing after a high-speed crash.", caller: "Jordan", needsTransport: false,
            transportChosen: false, hospitalId: nil, hospitalName: nil, status: .onscene, unitId: "u1",
            openedAt: state.simSeconds, assignedAt: state.simSeconds, responseMinutes: 6, sceneSeconds: 180, revenue: 0,
            linkedId: nil, closedAt: nil, transported: false, deceased: true, lifeExtinctAt: state.simSeconds,
            reportableDeath: true, coronerCaseId: "cc-preview", patientId: "pat-fatal", fatal: true
        ), at: 0)
        state.coronerCases = [CoronerCase(
            id: "cc-preview", number: "COR-8402", incidentId: "fatal", name: "Riley Chen",
            circumstances: "Fatal road crash", location: "North West Coastal Highway, Geraldton",
            openedAt: state.simSeconds, status: "notified", manual: true, handlerId: nil, handlerName: nil,
            liaison: false, timeline: [CoronerEvent(id: "ev1", step: "notified", at: state.simSeconds, actor: "Dispatch")],
            nextStepAt: state.simSeconds + 600, skippedNotify: false, crewReleased: false
        )]
        state.radio = [RadioLine(id: 1, time: state.simSeconds, text: "DISPATCH FATAL STJ-2026-8402. Fatal road crash. North West Coastal Highway.", kind: "tx")]
        themeIndex = state.themeIndex
        ThemeStore.index = themeIndex
    }

    func poke() {
        revision += 1
    }

    @objc private func onFrame(_ link: CADisplayLink) {
        let now = link.timestamp
        if lastTimestamp == 0 {
            lastTimestamp = now
            return
        }
        let dt = min(0.25, max(0, now - lastTimestamp))
        lastTimestamp = now
        guard state.started, state.speed > 0 else {
            if let alert, Date() > alert.until {
                self.alert = nil
                poke()
            }
            return
        }
        let simDelta = dt * GameClock.simPerReal * Double(state.speed)
        state.simSeconds += simDelta
        stepVehicles(realDt: dt)
        stepCrew(simDelta)
        stepField()
        stepSpawn()
        deskAccum += simDelta
        if deskAccum >= 20 {
            deskAccum = 0
            stepDesk()
        }
        stepWatch()
        stepUpkeep()
        stepArchive()
        stepFeeds()
        if let alert, Date() > alert.until { self.alert = nil }
        NotificationCenter.default.post(name: .metroMotion, object: nil)
        uiAccum += dt
        saveAccum += dt
        if uiAccum >= 0.25 {
            uiAccum = 0
            poke()
            publishBoard(force: false)
        }
        if saveAccum >= 15 {
            saveAccum = 0
            saveSilent()
        }
    }

    func setSpeed(_ speed: Int) {
        state.speed = speed
        Haptics.selection()
        poke()
    }

    func toggleSound() {
        soundOn.toggle()
        poke()
    }

    func toggleHaptics() {
        hapticsOn.toggle()
        Haptics.enabled = hapticsOn
        if hapticsOn { Haptics.tap(.medium) }
        poke()
    }

    func toggleCar() {
        carMode.toggle()
        Haptics.tap(.medium)
        poke()
    }

    func search(_ query: String) {
        searchGeneration += 1
        let generation = searchGeneration
        searching = true
        loadError = nil
        poke()
        Task { @MainActor in
            let hits = await self.services.cities(matching: query)
            guard generation == self.searchGeneration else { return }
            self.searchHits = hits
            self.searching = false
            if hits.isEmpty { self.loadError = "No places matched that search." }
            self.poke()
        }
    }

    func quick(_ query: String) {
        searchGeneration += 1
        let generation = searchGeneration
        searching = true
        loadingPlace = true
        loadError = nil
        poke()
        Task { @MainActor in
            let hits = await self.services.cities(matching: query)
            guard generation == self.searchGeneration else { return }
            self.searching = false
            guard let hit = hits.first else {
                self.loadingPlace = false
                self.loadError = "Could not find \(query)."
                self.poke()
                return
            }
            self.choose(hit)
        }
    }

    func choose(_ hit: PlaceHit) {
        placeGeneration += 1
        let generation = placeGeneration
        loadingPlace = true
        loadError = nil
        searchHits = []
        poke()
        Task { @MainActor in
            let hospitals = await self.services.hospitals(near: hit.coordinate)
            guard generation == self.placeGeneration else { return }
            self.install(hit, hospitals: hospitals, generation: generation)
        }
    }

    func selectCall(_ id: String?) {
        selectedCallId = id
        if let id, let call = state.incidents.first(where: { $0.id == id }) {
            cameraFit = [call.coordinate]
            cameraCenter = call.coordinate
            cameraMeters = 2500
            cameraToken += 1
            if let unit = recommendUnit(for: id) { selectedUnitId = unit.id }
        }
        Haptics.tap(.light)
        poke()
    }

    func selectUnit(_ id: String?) {
        selectedUnitId = id
        if let id, selectedCallId == nil, let unit = state.vehicles.first(where: { $0.id == id }) {
            cameraCenter = unit.coordinate
            cameraFit = []
            cameraMeters = 1800
            cameraToken += 1
        }
        Haptics.tap(.light)
        poke()
    }

    func clearSelection() {
        selectedCallId = nil
        selectedUnitId = nil
        poke()
    }

    func setPriority(_ id: String, _ priority: Priority) {
        guard let index = state.incidents.firstIndex(where: { $0.id == id }), state.incidents[index].status == .pending else { return }
        state.incidents[index].priority = priority
        let critical = priority == .p1 ? " Critical." : ""
        radio("\(state.incidents[index].number) re-triaged to priority \(priority.rawValue).\(critical)", kind: "tx")
        Haptics.selection()
        publishBoard(force: true)
        poke()
    }

    func assign(call callId: String, unit unitId: String, code: Int) {
        guard let cIndex = state.incidents.firstIndex(where: { $0.id == callId }),
              let uIndex = state.vehicles.firstIndex(where: { $0.id == unitId }) else { return }
        let call = state.incidents[cIndex]
        let unit = state.vehicles[uIndex]
        if call.status.isOpen, call.status != .pending, call.unitId != unit.id {
            assignSupport(call: callId, unit: unitId)
            return
        }
        if call.staged && !call.policeOnScene {
            if !call.policeRequested { requestPoliceAssist(call.id) }
            poke()
            return
        }
        if ClinicalRules.needsPolice(type: call.type), !call.policeOnScene {
            if !call.policeRequested { requestPoliceAssist(call.id) }
            poke()
            return
        }
        guard call.status == .pending, unit.status == .available, canDrive(unit) else {
            radio("That unit cannot take the call.", kind: "sys")
            Haptics.notify(.warning)
            poke()
            return
        }
        state.incidents[cIndex].status = .assigned
        state.incidents[cIndex].unitId = unit.id
        state.incidents[cIndex].assignedAt = state.simSeconds
        state.vehicles[uIndex].supportIncidentId = nil
        state.vehicles[uIndex].incidentId = call.id
        state.vehicles[uIndex].code = code
        state.vehicles[uIndex].mealQueued = false
        radio("Dispatch to \(unit.callsign), respond code \(code), \(call.type), \(call.address).", kind: "tx")
        radio("\(unit.callsign) responding, code \(code).", kind: "rx")
        Haptics.notify(.success)
        cameraFit = [unit.coordinate, call.coordinate]
        cameraToken += 1
        sendUnit(unit.id, to: call.coordinate, status: .enroute)
        publishBoard(force: true)
        poke()
    }

    func setCode(unit id: String, code: Int) {
        guard let index = vehicleIndex(id), state.vehicles[index].status.committed, state.vehicles[index].code != code else { return }
        state.vehicles[index].code = code
        radio("\(state.vehicles[index].callsign) now code \(code).", kind: "tx")
        Haptics.selection()
        poke()
    }

    func standDown(call id: String) {
        guard let cIndex = state.incidents.firstIndex(where: { $0.id == id }) else { return }
        let status = state.incidents[cIndex].status
        guard status.isOpen, status != .pending, status != .returning else { return }
        if state.incidents[cIndex].reportableDeath == true {
            let conveyed = state.coronerCases.first { $0.incidentId == id }?.crewReleased == true
                || state.coronerCases.first { $0.incidentId == id }?.status == "conveyed"
                || state.coronerCases.first { $0.incidentId == id }?.status == "closed"
            if !conveyed {
                state.periodCoronerMiss += 1
                postLedger("Left a reportable death", -600)
                radio("DISPATCH crew left before the coroner handover.", kind: "sys")
            }
        }
        let unitId = state.incidents[cIndex].unitId
        if let unitId, let uIndex = vehicleIndex(unitId), state.vehicles[uIndex].incidentId == id {
            radio("\(state.vehicles[uIndex].callsign) stood down.", kind: "tx")
            beginReturn(cIndex, uIndex, transported: false)
        } else {
            closeCall(cIndex, transported: false)
        }
        Haptics.notify(.warning)
        publishBoard(force: true)
        poke()
    }

    func chooseTransport(call id: String, yes: Bool) {
        guard let cIndex = state.incidents.firstIndex(where: { $0.id == id }),
              state.incidents[cIndex].status == .onscene,
              let unitId = state.incidents[cIndex].unitId,
              vehicleIndex(unitId) != nil else { return }
        state.incidents[cIndex].transportChosen = yes
        state.incidents[cIndex].sceneSeconds = 0
        if let uIndex = vehicleIndex(unitId) { state.vehicles[uIndex].holdUntil = state.simSeconds }
        Haptics.tap(.medium)
        if let uIndex = vehicleIndex(unitId) { decideTransport(uIndex, cIndex) }
        poke()
    }

    func ptt(_ phrase: String) {
        radio("Dispatch: \(phrase)", kind: "tx")
        Haptics.tap(.medium)
        poke()
    }

    func pttDown() {
        guard !pttHeld else { return }
        pttHeld = true
        radio("PTT open.", kind: "ptt")
        if soundOn { RadioAudio.shared.keyDown() }
        Haptics.tap(.heavy)
        poke()
    }

    func pttUp(_ phrase: String?) {
        guard pttHeld else { return }
        pttHeld = false
        if let phrase, !phrase.isEmpty {
            radio("Dispatch: \(phrase)", kind: "tx")
        } else {
            radio("PTT closed.", kind: "ptt")
        }
        if soundOn { RadioAudio.shared.keyUp() }
        Haptics.tap(.medium)
        poke()
    }

    func panic() {
        if pttHeld {
            pttHeld = false
            if soundOn { RadioAudio.shared.keyUp() }
        }
        radio("DISPATCH PANIC tone. All units hold the air.", kind: "panic")
        alert = LiveAlert(
            id: state.seq,
            title: "PANIC",
            body: "Emergency tone from dispatch.",
            priority: .p1,
            until: Date().addingTimeInterval(6)
        )
        if soundOn { RadioAudio.shared.panic() }
        Haptics.notify(.error)
        publishBoard(force: true)
        poke()
    }

    func setTheme(_ index: Int) {
        let count = EMSCopy.themes.count
        let wrapped = ((index % count) + count) % count
        themeIndex = wrapped
        state.themeIndex = wrapped
        ThemeStore.index = wrapped
        poke()
    }

    var spendBypass = false
    private var pausedByOverlay = false
    private var heldSpeed = 1
    func pauseForOverlay(_ on: Bool) {
        if on {
            guard !pausedByOverlay, state.speed > 0 else { return }
            heldSpeed = state.speed
            state.speed = 0
            pausedByOverlay = true
        } else if pausedByOverlay {
            state.speed = max(1, heldSpeed)
            pausedByOverlay = false
        }
    }

    func setMapStyle(_ style: BoardMapStyle) {
        mapStyle = style
        UserDefaults.standard.set(style.rawValue, forKey: Self.mapStyleKey)
        poke()
    }

    func cycleMapStyle() {
        let all = BoardMapStyle.allCases
        let index = all.firstIndex(of: mapStyle) ?? 0
        let next = all[(index + 1) % all.count]
        setMapStyle(next)
        radio("Map style \(next.label).", kind: "sys")
        poke()
    }

    func toggleUserLocation() {
        showUserLocation.toggle()
        if showUserLocation {
            locator.requestWhenInUseAuthorization()
        }
        poke()
    }

    func archiveCall(_ id: String) {
        guard let index = state.incidents.firstIndex(where: { $0.id == id }), state.incidents[index].status == .closed else { return }
        state.incidents[index].status = .archived
        radio("\(state.incidents[index].number) archived.", kind: "sys")
        if selectedCallId == id { selectedCallId = nil }
        Haptics.selection()
        poke()
    }

    func linkCalls(_ id: String, _ other: String) {
        guard id != other,
              let left = state.incidents.firstIndex(where: { $0.id == id }),
              let right = state.incidents.firstIndex(where: { $0.id == other }) else { return }
        state.incidents[left].linkedId = other
        state.incidents[right].linkedId = id
        radio("\(state.incidents[left].number) linked to \(state.incidents[right].number).", kind: "sys")
        Haptics.selection()
        poke()
    }

    func createManualIncident() {
        createDeskIncident(title: "", address: "", type: "Chest pain", priority: .p2, emergency: false, details: "")
    }

    func createDeskIncident(title: String, address: String, type: String, priority: Priority, emergency: Bool, details: String) {
        guard state.started, state.place != nil || state.stations.first != nil else {
            loadError = "Service area is still loading."
            poke()
            return
        }
        let openDesk = state.incidents.filter { $0.status.isOpen && $0.poiId == "desk" }.count
        guard openDesk < 8 else {
            radio("DISPATCH the desk queue is full.", kind: "sys")
            poke()
            return
        }
        let anchor = state.stations.first?.coordinate ?? state.place?.coordinate ?? Geraldton.coordinate
        let spot = state.pois.randomElement()?.coordinate ?? Coordinate(latitude: anchor.latitude + 0.006, longitude: anchor.longitude - 0.004)
        let resolvedType = title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? type : title
        let resolvedAddress = address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Geraldton WA" : address
        state.incidentCounter += 1
        let number = String(format: "STJ-2026-%04d", state.incidentCounter)
        let note = details.trimmingCharacters(in: .whitespacesAndNewlines)
        let incident = Incident(
            id: uid("call"),
            number: number,
            priority: priority,
            type: resolvedType,
            coordinate: spot,
            address: resolvedAddress,
            poiId: "desk",
            patientName: Catalog.personName(),
            patientAge: Int.random(in: 18...88),
            patientSex: Bool.random() ? "female" : "male",
            transcript: note.isEmpty ? resolvedType : note,
            caller: "DISPATCH",
            needsTransport: priority.rawValue <= 2,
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
            prank: false
        )
        state.incidents.insert(incident, at: 0)
        radio("DISPATCH \(number), \(EMSCopy.priorityName(priority, emergency: emergency)), \(resolvedType), \(resolvedAddress).", kind: "tx")
        if soundOn && alertSounds { RadioAudio.shared.alert(priority: priority) }
        Haptics.notify(priority == .p1 || emergency ? .error : .success)
        selectCall(incident.id)
        detailOpen = true
        publishBoard(force: true)
    }

    func setRegion(_ next: ServiceRegion) {
        region = next
        cameraCenter = state.place?.coordinate ?? Geraldton.coordinate
        cameraMeters = 9000
        cameraFit = []
        cameraToken += 1
        if next == .midwest && !state.midwestOpen {
            radio("DISPATCH the Mid West grant is not open yet.", kind: "sys")
            poke()
            return
        }
        let center = next == .midwest
            ? Coordinate(latitude: -28.351, longitude: 114.635)
            : (state.place?.coordinate ?? Geraldton.coordinate)
        cameraCenter = center
        cameraMeters = next == .midwest ? 28000 : 9000
        cameraToken += 1
        Task { @MainActor in
            let hospitals = await self.services.hospitals(near: center)
            if !hospitals.isEmpty { self.state.hospitals = hospitals }
            self.radio("DISPATCH service area set to \(next.label).", kind: "tx")
            self.poke()
        }
        poke()
    }

    func zoom(by factor: Double) {
        cameraMeters = min(80_000, max(350, cameraMeters * factor))
        if cameraCenter == nil {
            cameraCenter = state.place?.coordinate ?? Geraldton.coordinate
        }
        cameraFit = []
        cameraToken += 1
        poke()
    }

    func loadRegistryIfNeeded() {
        if registry.isEmpty { registry = RegistryRecord.build() }
    }

    func contacts() -> [DeskContact] {
        var rows = [
            DeskContact(id: "watch", name: "Watch Supervisor", role: "Control", line: "EXT 100"),
            DeskContact(id: "medic", name: "Medical Director", role: "Clinical advice", line: "EXT 220"),
            DeskContact(id: "fleet", name: "Fleet Desk", role: "Workshops", line: "EXT 310")
        ]
        for hospital in state.hospitals.prefix(6) {
            rows.append(DeskContact(id: "h-\(hospital.id)", name: hospital.name, role: "Hospital board", line: "Board"))
        }
        return rows
    }

    func beginStation() {
        guard state.money >= Double(Prices.station) else {
            radio("Not enough budget for another station.", kind: "sys")
            Haptics.notify(.warning)
            poke()
            return
        }
        placingStation = true
        movingStationId = nil
        draftStation = nil
        radio("Tap the map to site a new station.", kind: "sys")
        poke()
    }

    func beginMove(station id: String) {
        guard let station = state.stations.first(where: { $0.id == id }) else { return }
        if state.vehicles.contains(where: { $0.stationId == id && $0.status.committed }) {
            radio("\(station.name) still has a crew committed. Move it when they are home.", kind: "sys")
            Haptics.notify(.warning)
            poke()
            return
        }
        movingStationId = id
        placingStation = false
        radio("Tap the map to move \(station.name).", kind: "sys")
        poke()
    }

    func mapTapped(_ coordinate: Coordinate) {
        if let moving = movingStationId, let index = state.stations.firstIndex(where: { $0.id == moving }) {
            state.stations[index].coordinate = coordinate
            for vIndex in state.vehicles.indices where state.vehicles[vIndex].stationId == moving && !state.vehicles[vIndex].status.committed && state.vehicles[vIndex].status != .meal {
                state.vehicles[vIndex].coordinate = coordinate
            }
            movingStationId = nil
            radio("\(state.stations[index].name) relocated.", kind: "sys")
            Haptics.notify(.success)
            poke()
            return
        }
        if placingStation {
            draftStation = coordinate
            Haptics.selection()
            poke()
        }
    }

    func confirmStation() {
        guard let draft = draftStation else { return }
        guard state.money >= Double(Prices.station) else {
            radio("Not enough budget for another station.", kind: "sys")
            poke()
            return
        }
        state.money -= Double(Prices.station)
        let station = Station(id: uid("stn"), name: "Station \(state.stations.count + 1)", coordinate: draft)
        state.stations.append(station)
        draftStation = nil
        placingStation = false
        radio("\(station.name) is open.", kind: "sys")
        Haptics.notify(.success)
        poke()
    }

    func cancelPlace() {
        placingStation = false
        movingStationId = nil
        draftStation = nil
        poke()
    }

    func buy(_ kind: UnitKind) {
        guard state.money >= Double(kind.price), let station = state.stations.first else {
            radio("Need \(GameClock.money(Double(kind.price))) for a \(kind.label.lowercased()).", kind: "sys")
            Haptics.notify(.warning)
            poke()
            return
        }
        state.money -= Double(kind.price)
        let count = state.vehicles.filter { $0.kind == kind }.count + 1
        let callsign: String
        switch kind {
        case .ambulance: callsign = "MEDIC \(count)"
        case .rrv: callsign = "RAPID \(count)"
        case .supervisor: callsign = "SUP \(count)"
        }
        var unit = Vehicle(
            id: uid("unit"),
            callsign: callsign,
            kind: kind,
            stationId: station.id,
            coordinate: station.coordinate,
            heading: 0,
            status: .offduty,
            code: 2,
            fuel: 100,
            condition: 100,
            odometerKm: 0,
            upgrade: 0,
            incidentId: nil,
            route: nil,
            progress: 0,
            speedKmh: 0,
            holdUntil: 0,
            mealQueued: false,
            routeToken: 0
        )
        state.vehicles.append(unit)
        staff(&unit)
        if let index = vehicleIndex(unit.id) { state.vehicles[index] = unit }
        radio("\(callsign) added to \(station.name).", kind: "sys")
        Haptics.notify(.success)
        poke()
    }

    func toggleStaff(unit unitId: String, crew crewId: String) {
        guard let uIndex = vehicleIndex(unitId), let cIndex = state.crew.firstIndex(where: { $0.id == crewId }) else { return }
        guard !state.vehicles[uIndex].status.committed else { return }
        if state.crew[cIndex].unitId == unitId {
            state.crew[cIndex].unitId = nil
        } else if state.crew[cIndex].unitId == nil && state.crew[cIndex].onDuty {
            state.crew[cIndex].unitId = unitId
        }
        let drive = canDrive(state.vehicles[uIndex])
        if !drive && state.vehicles[uIndex].status == .available { state.vehicles[uIndex].status = .offduty }
        if drive && state.vehicles[uIndex].status == .offduty { state.vehicles[uIndex].status = .available }
        Haptics.selection()
        poke()
    }

    func hire(_ id: String) {
        guard let index = state.applicants.firstIndex(where: { $0.id == id }) else { return }
        guard state.money >= Double(Prices.hire) else {
            radio("Not enough budget to hire.", kind: "sys")
            Haptics.notify(.warning)
            poke()
            return
        }
        state.money -= Double(Prices.hire)
        var crew = state.applicants[index]
        let role = crew.role
        crew.hired = true
        crew.onDuty = true
        crew.shiftEndsAt = state.simSeconds + GameClock.shift
        crew.fedAt = state.simSeconds
        state.crew.append(crew)
        state.applicants.remove(at: index)
        state.applicants.append(makeCrew(role: role, hired: false))
        if let idle = state.vehicles.first(where: { $0.status == .offduty && !canDrive($0) }) {
            var copy = idle
            staff(&copy)
            if let uIndex = vehicleIndex(copy.id) { state.vehicles[uIndex] = copy }
        }
        radio("\(crew.name) hired as \(crew.role.rawValue).", kind: "sys")
        Haptics.notify(.success)
        poke()
    }

    func fire(_ id: String) {
        guard let index = state.crew.firstIndex(where: { $0.id == id }) else { return }
        let crew = state.crew[index]
        if let unitId = crew.unitId, let unit = state.vehicles.first(where: { $0.id == unitId }), unit.status.committed {
            radio("\(crew.name) is on a job and cannot be released.", kind: "sys")
            Haptics.notify(.warning)
            poke()
            return
        }
        state.crew.remove(at: index)
        if let unitId = crew.unitId, let uIndex = vehicleIndex(unitId), state.vehicles[uIndex].status == .available, !canDrive(state.vehicles[uIndex]) {
            state.vehicles[uIndex].status = .offduty
        }
        radio("\(crew.name) released from the roster.", kind: "sys")
        Haptics.notify(.warning)
        poke()
    }

    func toggleOvertime(_ id: String) {
        guard let index = state.crew.firstIndex(where: { $0.id == id }) else { return }
        state.crew[index].overtime.toggle()
        if state.crew[index].overtime {
            state.crew[index].onDuty = true
            state.crew[index].shiftEndsAt = max(state.crew[index].shiftEndsAt, state.simSeconds + 2 * 3600)
            radio("\(state.crew[index].name) authorised for overtime.", kind: "tx")
        }
        Haptics.selection()
        poke()
    }

    func startShift(_ id: String) {
        guard let index = state.crew.firstIndex(where: { $0.id == id }) else { return }
        state.crew[index].onDuty = true
        state.crew[index].fatigue = max(0, state.crew[index].fatigue - 18)
        state.crew[index].shiftEndsAt = state.simSeconds + GameClock.shift
        state.crew[index].fedAt = state.simSeconds
        if let unitId = state.crew[index].unitId, let uIndex = vehicleIndex(unitId), state.vehicles[uIndex].status == .offduty, canDrive(state.vehicles[uIndex]) {
            state.vehicles[uIndex].status = .available
        }
        radio("\(state.crew[index].name) started a shift.", kind: "sys")
        Haptics.notify(.success)
        poke()
    }

    func sendMeal(_ id: String) {
        guard let index = vehicleIndex(id) else { return }
        if state.vehicles[index].status.committed {
            state.vehicles[index].mealQueued = true
            radio("\(state.vehicles[index].callsign) will take a meal after this job.", kind: "sys")
            poke()
            return
        }
        guard state.vehicles[index].status == .available || state.vehicles[index].status == .offduty else { return }
        startMeal(index)
        poke()
    }

    func refuel(_ id: String) {
        guard let index = vehicleIndex(id) else { return }
        let cost = 40 + (100 - state.vehicles[index].fuel) * 0.9
        guard state.money >= cost else {
            radio("Not enough budget to refuel.", kind: "sys")
            Haptics.notify(.warning)
            poke()
            return
        }
        state.money -= cost
        state.kpis.fuelCost += cost
        let wasDry = state.vehicles[index].status == .outfuel
        state.vehicles[index].fuel = 100
        if wasDry {
            state.vehicles[index].status = canDrive(state.vehicles[index]) ? .available : .offduty
            if let incidentId = state.vehicles[index].incidentId, let dest = destination(for: state.vehicles[index], incidentId: incidentId) {
                sendUnit(id, to: dest, status: .enroute)
            }
        }
        radio("\(state.vehicles[index].callsign) refuelled (\(GameClock.money(cost))).", kind: "sys")
        Haptics.notify(.success)
        poke()
    }

    func repair(_ id: String) {
        guard let index = vehicleIndex(id), !state.vehicles[index].status.committed else { return }
        guard state.money >= Double(Prices.repair) else {
            radio("Not enough budget for the workshop.", kind: "sys")
            Haptics.notify(.warning)
            poke()
            return
        }
        state.money -= Double(Prices.repair)
        state.kpis.maintenance += Double(Prices.repair)
        state.vehicles[index].condition = 100
        state.vehicles[index].holdUntil = state.simSeconds + 8 * 60
        state.vehicles[index].status = .maintenance
        state.vehicles[index].coordinate = home(of: state.vehicles[index])
        state.vehicles[index].route = nil
        radio("\(state.vehicles[index].callsign) in the workshop.", kind: "sys")
        Haptics.tap(.medium)
        poke()
    }

    func upgrade(_ id: String) {
        guard let index = vehicleIndex(id), state.vehicles[index].upgrade < 3, !state.vehicles[index].status.committed else { return }
        let cost = Prices.upgrade[state.vehicles[index].upgrade + 1]
        guard state.money >= Double(cost) else {
            radio("Not enough budget for that fit-out.", kind: "sys")
            Haptics.notify(.warning)
            poke()
            return
        }
        state.money -= Double(cost)
        state.vehicles[index].upgrade += 1
        radio("\(state.vehicles[index].callsign) fit-out is now level \(state.vehicles[index].upgrade). Code 1 is a little quicker.", kind: "sys")
        Haptics.notify(.success)
        poke()
    }

    func enableAlerts() {
        Haptics.tap(.light)
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            DispatchQueue.main.async {
                self.alertsOn = granted
                if granted {
                    self.radio("Background alerts enabled.", kind: "sys")
                } else {
                    self.loadError = "Alerts were not allowed."
                }
                self.poke()
            }
        }
    }

    func save() {
        saveSilent()
        radio("Shift saved on this device.", kind: "sys")
        bootResume = Self.peek()
        Haptics.notify(.success)
        poke()
    }

    func load() -> Bool {
        do {
            let data = try Data(contentsOf: Self.fileURL)
            let file = try JSONDecoder().decode(SaveFile.self, from: data)
            guard file.version == 1 || file.version == 2 else { return false }
            state = file.state
            if file.version == 1 && state.nextFundingAt == 0 {
                let cash = state.money
                seedDesk()
                state.money = cash
            }
            themeIndex = state.themeIndex
            ThemeStore.index = themeIndex
            restoreRoutes()
            searchHits = []
            searching = false
            loadingPlace = false
            alert = nil
            if let place = state.place {
                cameraCenter = place.coordinate
                cameraMeters = 4500
                cameraFit = []
                cameraToken += 1
            }
            radio("Saved shift restored.", kind: "sys")
            Haptics.notify(.success)
            poke()
            continuePOIs(generation: placeGeneration)
            return true
        } catch {
            loadError = "That save could not be read."
            poke()
            return false
        }
    }

    func enteredBackground() {
        saveSilent()
        let top = summary()
        notify(title: top.title, body: top.body)
        publishBoard(force: true)
    }

    func recommendUnit(for callId: String) -> Vehicle? {
        guard let call = state.incidents.first(where: { $0.id == callId }) else { return nil }
        let options = state.vehicles.filter { $0.status == .available && canDrive($0) }
        return options.min { lhs, rhs in
            etaScore(lhs, to: call.coordinate) < etaScore(rhs, to: call.coordinate)
        }
    }

    func etaLabel(_ unit: Vehicle) -> String {
        guard unit.route != nil else {
            return (unit.status == .enroute || unit.status == .transporting) ? "routing…" : ""
        }
        let seconds = etaSeconds(unit)
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    func summary() -> (title: String, body: String, priority: String, eta: Int) {
        let pending = state.incidents.filter { $0.status == .pending }.count
        let free = state.vehicles.filter { $0.status == .available }.count
        guard let open = state.incidents.first(where: { $0.status.isOpen }) else {
            return ("Board clear", "\(free) units available", "—", 0)
        }
        let unit = state.vehicles.first { $0.id == open.unitId }
        let eta = unit.map(etaSeconds) ?? 0
        let who = unit.map { "\($0.callsign) · \($0.status.label)" } ?? "\(pending) waiting"
        return ("\(open.priority.short) \(open.type)", "\(who) · \(open.address)", open.priority.short, eta)
    }

    private func install(_ hit: PlaceHit, hospitals: [Hospital], generation: Int) {
        state = GameState.fresh()
        state.place = Place(name: hit.name, label: hit.label, coordinate: hit.coordinate)
        state.hospitals = hospitals
        state.started = true
        state.money = BudgetRules.startCash
        state.simSeconds = 7 * 3600
        state.speed = 1
        state.nextIncidentAt = state.simSeconds + 8
        let station = Station(id: uid("stn"), name: "Geraldton", coordinate: hit.coordinate)
        state.stations = [station]
        if state.hospitals.isEmpty {
            state.hospitals = [Hospital(id: "geraldton-hospital", name: "Geraldton Hospital", coordinate: Coordinate(latitude: hit.coordinate.latitude + 0.01, longitude: hit.coordinate.longitude + 0.004))]
        }
        var crew = (0..<4).map { _ in makeCrew(role: .paramedic, hired: true) }
        let first = uid("unit")
        let second = uid("unit")
        crew[0].unitId = first
        crew[1].unitId = first
        crew[2].unitId = second
        crew[3].unitId = second
        state.crew = crew
        state.applicants = [CrewRole.paramedic, .emt, .supervisor].map { makeCrew(role: $0, hired: false) }
        state.vehicles = [first, second].enumerated().map { offset, id in
            Vehicle(
                id: id,
                callsign: "STJ \(offset + 31)",
                kind: .ambulance,
                stationId: station.id,
                coordinate: station.coordinate,
                heading: 0,
                status: .available,
                code: 2,
                fuel: 100,
                condition: 100,
                odometerKm: 0,
                upgrade: 0,
                incidentId: nil,
                route: nil,
                progress: 0,
                speedKmh: 0,
                holdUntil: 0,
                mealQueued: false,
                routeToken: 0
            )
        }
        seedDesk()
        loadingPlace = false
        feeds = FeedChannel.defaults
        nextFeedBeat = state.simSeconds + 20
        selectedCallId = nil
        selectedUnitId = nil
        placingStation = false
        movingStationId = nil
        draftStation = nil
        cameraCenter = hit.coordinate
        cameraFit = []
        cameraMeters = 4500
        cameraToken += 1
        let hospitalLine = hospitals.isEmpty
            ? "\(hit.name) loaded. No hospital came back from the map search. Transport will divert if none appear."
            : "\(hit.name) loaded. \(hospitals.count) hospitals on the map. Station 1 and MEDIC 1 are up."
        radio(hospitalLine, kind: "sys")
        Haptics.notify(.success)
        poke()
        publishBoard(force: true)
        continuePOIs(generation: generation)
    }

    private func continuePOIs(generation: Int) {
        guard state.place != nil else { return }
        guard state.poiCursor < Catalog.poiQueries.count else {
            if state.pois.isEmpty {
                loadError = "No street places came back yet. Calls need map places — try the search again."
                poke()
            }
            return
        }
        let spec = Catalog.poiQueries[state.poiCursor]
        let center = state.place?.coordinate ?? Coordinate(latitude: 0, longitude: 0)
        Task { @MainActor in
            let batch = await self.services.places(near: center, query: spec.query, kind: spec.kind)
            guard generation == self.placeGeneration, self.state.place != nil else { return }
            var known = Set(self.state.pois.map(\.id))
            for poi in batch where known.insert(poi.id).inserted {
                self.state.pois.append(poi)
            }
            self.state.poiCursor += 1
            self.poke()
            self.continuePOIs(generation: generation)
        }
    }

    private func stepVehicles(realDt: Double) {
        for index in state.vehicles.indices {
            if state.vehicles[index].status == .outfuel {
                if state.vehicles[index].holdUntil == 0 { state.vehicles[index].holdUntil = state.simSeconds + 180 }
                if state.simSeconds >= state.vehicles[index].holdUntil {
                    postLedger("Recovery \(state.vehicles[index].callsign)", -220)
                    state.vehicles[index].fuel = 100
                    state.vehicles[index].coordinate = home(of: state.vehicles[index])
                    state.vehicles[index].status = canDrive(state.vehicles[index]) ? .available : .offduty
                    radio("\(state.vehicles[index].callsign) recovered to station.", kind: "sys")
                }
                continue
            }
            if finishHoldIfNeeded(index) { continue }
            guard state.vehicles[index].route != nil else { continue }
            let route = state.vehicles[index].route!
            let average = route.distance / max(route.expectedTravelTime, 1)
            let lights = state.vehicles[index].code == 1 && (state.vehicles[index].status == .enroute || state.vehicles[index].status == .transporting)
            let boost = lights ? (1.42 + Double(state.vehicles[index].upgrade) * 0.04) : 1
            let tiredness = fatigue(of: state.vehicles[index])
            let tired = tiredness > 80 ? 0.82 : (tiredness > 60 ? 0.9 : 1)
            let worn = state.vehicles[index].condition < 25 ? 0.85 : 1
            let pace = max(0.7, state.vehicles[index].topKmh / 140)
            let hour = Int(state.simSeconds / 3600) % 24
            let conditions = FieldRules.travelFactor(
                weather: state.field.weather,
                hour: hour,
                roadworks: state.field.roadUntil > state.simSeconds,
                standby: state.field.standby
            )
            let aid = 1 + min(0.12, state.travelAid)
            let mps = min(state.vehicles[index].topKmh / 3.6, average * boost * tired * worn * pace) * conditions * aid * max(0.7, state.statusSpeed)
            if state.vehicles[index].fuel <= 0 {
                let incidentId = state.vehicles[index].incidentId
                state.vehicles[index].status = .outfuel
                state.vehicles[index].speedKmh = 0
                state.vehicles[index].route = nil
                state.vehicles[index].holdUntil = state.simSeconds + 180
                if let incidentId, let callIndex = state.incidents.firstIndex(where: { $0.id == incidentId }) {
                    let phase = state.incidents[callIndex].status
                    state.vehicles[index].incidentId = nil
                    state.incidents[callIndex].unitId = nil
                    if phase == .returning || phase == .athospital {
                        closeCall(callIndex, transported: state.incidents[callIndex].transported || phase == .athospital)
                    } else {
                        state.incidents[callIndex].status = .pending
                    }
                }
                radio("\(state.vehicles[index].callsign) is out of fuel. Recovery is on the way.", kind: "rx")
                continue
            }
            let moved = mps * GameClock.simPerReal * Double(state.speed) * realDt
            state.vehicles[index].progress += moved
            state.vehicles[index].odometerKm += moved / 1000
            let burn = (state.vehicles[index].litresPer100 / 11) * (state.vehicles[index].usedVehicle ? 1.25 : 1)
            let wearCut = state.stations.map(\.maintenanceCut).max() ?? 0
            state.vehicles[index].fuel = max(0, state.vehicles[index].fuel - (moved / 1000) * 0.8 * burn)
            state.vehicles[index].condition = max(0, state.vehicles[index].condition - (moved / 1000) * 0.35 * (1 - wearCut) * (1.4 - state.vehicles[index].reliability))
            state.vehicles[index].speedKmh = mps * 3.6
            if state.vehicles[index].progress >= route.total - 1 {
                if let end = route.coordinates.last { state.vehicles[index].coordinate = end }
                arrived(index)
            } else {
                let sample = Geo.sample(route: route, distance: state.vehicles[index].progress)
                state.vehicles[index].coordinate = sample.coordinate
                state.vehicles[index].heading = sample.heading
            }
        }
    }

    private func finishHoldIfNeeded(_ index: Int) -> Bool {
        if state.vehicles[index].status == .enroute,
           state.vehicles[index].route == nil,
           let incidentId = state.vehicles[index].incidentId,
           let call = state.incidents.first(where: { $0.id == incidentId }),
           call.staged {
            if call.policeOnScene {
                sendUnit(state.vehicles[index].id, to: call.coordinate, status: .enroute)
            } else if state.vehicles[index].holdUntil > 0, state.simSeconds >= state.vehicles[index].holdUntil {
                state.vehicles[index].holdUntil = state.simSeconds + 120
            }
            return true
        }
        let status = state.vehicles[index].status
        let holding = status == .onscene || status == .athospital || status == .maintenance || status == .meal
        guard holding, state.vehicles[index].holdUntil > 0, state.simSeconds >= state.vehicles[index].holdUntil else { return false }
        let callId = state.vehicles[index].incidentId
        let callIndex = state.incidents.firstIndex { $0.id == callId }
        if status == .onscene, state.vehicles[index].supportIncidentId != nil {
            let id = state.vehicles[index].id
            state.vehicles[index].supportIncidentId = nil
            sendUnit(id, to: home(of: state.vehicles[index]), status: .returning)
            return true
        }
        if status == .onscene, let callIndex {
            if state.incidents[callIndex].deceased {
                state.vehicles[index].holdUntil = state.simSeconds + 600
                return true
            }
            decideTransport(index, callIndex)
            return true
        }
        if status == .athospital, let callIndex {
            beginReturn(callIndex, index, transported: true)
            return true
        }
        if status == .maintenance {
            state.vehicles[index].status = canDrive(state.vehicles[index]) ? .available : .offduty
            radio("\(state.vehicles[index].callsign) back from the workshop.", kind: "sys")
            return true
        }
        if status == .meal {
            for cIndex in state.crew.indices where state.crew[cIndex].unitId == state.vehicles[index].id {
                state.crew[cIndex].fatigue = max(0, state.crew[cIndex].fatigue - 42)
            }
            resolveReturningIfNeeded(index)
            state.vehicles[index].status = canDrive(state.vehicles[index]) ? .available : .offduty
            radio("\(state.vehicles[index].callsign) meal complete, available.", kind: "rx")
            publishBoard(force: true)
            return true
        }
        return false
    }

    private func arrived(_ index: Int) {
        let status = state.vehicles[index].status
        state.vehicles[index].route = nil
        state.vehicles[index].progress = 0
        state.vehicles[index].speedKmh = 0
        if status == .enroute, state.vehicles[index].supportIncidentId != nil {
            state.vehicles[index].status = .onscene
            state.vehicles[index].holdUntil = state.simSeconds + 240
            radio("\(state.vehicles[index].callsign) on scene in support.", kind: "rx")
            return
        }
        let callId = state.vehicles[index].incidentId
        let callIndex = state.incidents.firstIndex { $0.id == callId }
        if status == .enroute, let callIndex {
            let callStatus = state.incidents[callIndex].status
            if callStatus == .returning {
                state.vehicles[index].coordinate = home(of: state.vehicles[index])
                resolveReturningIfNeeded(index)
                state.vehicles[index].status = canDrive(state.vehicles[index]) ? .available : .offduty
                radio("\(state.vehicles[index].callsign) available at station.", kind: "rx")
                publishBoard(force: true)
                return
            }
            if callStatus == .transporting || callStatus == .athospital {
                state.vehicles[index].status = .athospital
                state.incidents[callIndex].status = .athospital
                occupyBed(callIndex)
                state.vehicles[index].holdUntil = state.simSeconds + self.rampHold(for: state.incidents[callIndex].hospitalId)
                radio("\(state.vehicles[index].callsign) at \(state.incidents[callIndex].hospitalName ?? "hospital").", kind: "rx")
                Haptics.tap(.medium)
                publishBoard(force: true, widget: true)
                return
            }
            if state.incidents[callIndex].staged && !state.incidents[callIndex].policeOnScene {
                state.vehicles[index].status = .enroute
                state.vehicles[index].holdUntil = state.simSeconds + 120
                radio("\(state.vehicles[index].callsign) holding. The scene is still staged.", kind: "rx")
                return
            }
            state.vehicles[index].status = .onscene
            state.incidents[callIndex].status = .onscene
            let bonus = state.stations.map(\.turnoutBonus).max() ?? 0
            state.vehicles[index].holdUntil = state.simSeconds + state.incidents[callIndex].sceneSeconds * max(0.7, 1 - bonus / 40)
            noteResponse(callIndex)
            notePossibleDeath(callIndex)
            radio("\(state.vehicles[index].callsign) on scene at \(state.incidents[callIndex].address).", kind: "rx")
            Haptics.tap(.medium)
            publishBoard(force: true)
            return
        }
        if status == .transporting, let callIndex {
            state.vehicles[index].status = .athospital
            state.incidents[callIndex].status = .athospital
            occupyBed(callIndex)
            state.vehicles[index].holdUntil = state.simSeconds + self.rampHold(for: state.incidents[callIndex].hospitalId)
            radio("\(state.vehicles[index].callsign) at \(state.incidents[callIndex].hospitalName ?? "hospital").", kind: "rx")
            Haptics.tap(.medium)
            publishBoard(force: true)
            return
        }
        if status == .meal {
            state.vehicles[index].coordinate = home(of: state.vehicles[index])
            state.vehicles[index].holdUntil = state.simSeconds + 8 * 60
            return
        }
        if status == .returning {
            state.vehicles[index].coordinate = home(of: state.vehicles[index])
            resolveReturningIfNeeded(index)
            state.vehicles[index].status = canDrive(state.vehicles[index]) ? .available : .offduty
            radio("\(state.vehicles[index].callsign) available at station.", kind: "rx")
            publishBoard(force: true)
            return
        }
        state.vehicles[index].status = canDrive(state.vehicles[index]) ? .available : .offduty
    }

    private func decideTransport(_ uIndex: Int, _ cIndex: Int) {
        if state.incidents[cIndex].deceased {
            state.vehicles[uIndex].holdUntil = state.simSeconds + 600
            radio("\(state.vehicles[uIndex].callsign) holding with the deceased patient.", kind: "sys")
            return
        }
        let take = state.incidents[cIndex].transportChosen ?? state.incidents[cIndex].needsTransport
        if !take {
            beginReturn(cIndex, uIndex, transported: false)
            return
        }
        guard let hospital = nearestHospital(to: state.vehicles[uIndex].coordinate) else {
            radio("No hospital on the map. \(state.vehicles[uIndex].callsign) treating and clearing.", kind: "sys")
            beginReturn(cIndex, uIndex, transported: false)
            return
        }
        state.incidents[cIndex].hospitalId = hospital.id
        state.incidents[cIndex].hospitalName = hospital.name
        state.incidents[cIndex].status = .transporting
        if state.incidents[cIndex].priority.rawValue <= 2 { state.vehicles[uIndex].code = 1 }
        radio("\(state.vehicles[uIndex].callsign) transporting to \(hospital.name), code \(state.vehicles[uIndex].code).", kind: "rx")
        cameraFit = [state.vehicles[uIndex].coordinate, hospital.coordinate]
        cameraToken += 1
        sendUnit(state.vehicles[uIndex].id, to: hospital.coordinate, status: .transporting)
        publishBoard(force: true)
    }

    func stepCrew(_ simDelta: Double) {
        for index in state.crew.indices {
            guard state.crew[index].hired, state.crew[index].onDuty else { continue }
            let unit = state.vehicles.first { $0.id == state.crew[index].unitId }
            let hard = (unit?.code == 1 && (unit?.status.committed ?? false)) ? 1.35 : 1
            let hour = Int(state.simSeconds / 3600) % 24
            let conditions = FieldRules.fatigueMultiplier(weather: state.field.weather, hour: hour)
            if simDelta > 0 {
                let relief = max(0.75, 1 - state.fatigueCut)
                state.crew[index].fatigue = min(100, state.crew[index].fatigue + 0.03 * hard * conditions * relief * min(1, simDelta / 20))
            }
            guard state.simSeconds >= state.crew[index].shiftEndsAt else { continue }
            if let unit, unit.status.committed {
                if !state.crew[index].overtime {
                    state.crew[index].overtime = true
                    radio("\(state.crew[index].name) held on overtime to finish the job.", kind: "sys")
                }
                state.crew[index].shiftEndsAt = state.simSeconds + 30 * 60
            } else {
                let unitId = state.crew[index].unitId
                state.crew[index].onDuty = false
                state.crew[index].overtime = false
                state.crew[index].unitId = nil
                state.crew[index].shiftEndsAt = state.simSeconds + GameClock.shift
                if let unitId { ensureCrew(for: unitId) }
                radio("\(state.crew[index].name) shift ended.", kind: "sys")
            }
        }
    }

    private func stepSpawn() {
        guard state.started, state.simSeconds >= state.nextIncidentAt else { return }
        enqueueIncoming()
        let hour = Int(state.simSeconds / 3600) % 24
        let pace = max(0.4, generateSeconds / 8)
        state.nextIncidentAt = state.simSeconds + DemandCurve.interval(hour: hour, midwest: region == .midwest) * pace
    }

    private func stepArchive() {
        for index in state.incidents.indices {
            guard state.incidents[index].status == .closed, let closedAt = state.incidents[index].closedAt else { continue }
            guard autoArchive, state.simSeconds - closedAt > 15 * 60 else { continue }
            let number = state.incidents[index].number
            state.incidents[index].status = .archived
            radio("\(number) archived.", kind: "sys")
        }
    }

    private func stepFeeds() {
        guard state.simSeconds >= nextFeedBeat else { return }
        nextFeedBeat = state.simSeconds + 25
        touchFeed("info", detail: "Idle · desk clock \(GameClock.text(state.simSeconds))")
    }

    private func spawnIncident(manual: Bool) {
        guard let station = state.stations.first else {
            if manual {
                loadError = "Choose a city before creating an incident."
            }
            return
        }
        let open = state.incidents.filter { $0.status.isOpen }
        let limit = manual ? 8 : 4
        guard open.count < limit else {
            if manual {
                radio("The board is full. Resolve an incident before adding another.", kind: "sys")
            }
            return
        }
        let used = Set(open.map(\.poiId))
        let pool = state.pois.filter { poi in
            guard !used.contains(poi.id) else { return false }
            let distance = Geo.meters(from: poi.coordinate, to: station.coordinate)
            return distance > 600 && distance < 6500
        }
        let wider = pool.isEmpty ? state.pois.filter { !used.contains($0.id) } : pool
        let poi: POI
        if let found = wider.randomElement() {
            poi = found
        } else if manual {
            poi = POI(
                id: uid("poi"),
                name: "Desk location",
                address: "Near \(station.name)",
                coordinate: Coordinate(latitude: station.coordinate.latitude + 0.008, longitude: station.coordinate.longitude - 0.006),
                kind: "desk"
            )
        } else {
            return
        }
        guard let template = Catalog.calls.randomElement() else { return }
        var priority = template.priority
        if Double.random(in: 0...1) < 0.22, let nudged = Priority(rawValue: template.priority.rawValue + (Bool.random() ? -1 : 1)) {
            priority = nudged
        }
        let age = Double.random(in: 0...1) < 0.12 ? Int.random(in: 2...15) : Int.random(in: 18...89)
        let sex = Bool.random() ? "female" : "male"
        let patient = Catalog.personName()
        let caller = Catalog.personName()
        let needsTransport = Double.random(in: 0...1) < template.transport
        let who = age < 16 ? "a \(age)-year-old child" : "a \(age)-year-old \(sex)"
        let transcript = "\(caller) is at \(poi.name). They report \(who), \(patient). \(template.line) \(needsTransport ? "They are asking for transport." : "They are not sure transport will be needed.")"
        state.incidentCounter += 1
        let incident = Incident(
            id: uid("call"),
            number: String(format: "STJ-2026-%04d", state.incidentCounter),
            priority: priority,
            type: template.type,
            coordinate: poi.coordinate,
            address: poi.address,
            poiId: poi.id,
            patientName: patient,
            patientAge: age,
            patientSex: age < 16 ? "child" : sex,
            transcript: transcript,
            caller: caller,
            needsTransport: needsTransport,
            transportChosen: nil,
            hospitalId: nil,
            hospitalName: nil,
            status: .pending,
            unitId: nil,
            openedAt: state.simSeconds,
            assignedAt: nil,
            responseMinutes: nil,
            sceneSeconds: template.sceneSeconds,
            revenue: 0,
            linkedId: nil,
            closedAt: nil,
            transported: false
        )
        state.incidents.insert(incident, at: 0)
        if FatalCalls.isFatal(incident.type) {
            recordFatal(at: 0)
        }
        announce = "New priority \(priority.rawValue) \(template.type) at \(poi.address)"
        alert = LiveAlert(id: state.seq, title: "\(priority.short) · \(template.type)", body: poi.address, priority: priority, until: Date().addingTimeInterval(7))
        if manual {
            radio("DISPATCH \(incident.number), \(EMSCopy.priorityName(priority, emergency: false)), \(template.type), \(poi.address).", kind: "tx")
        } else {
            radio("DISPATCH \(incident.number), \(EMSCopy.priorityName(priority, emergency: false)), \(template.type), \(poi.address).", kind: "rx")
        }
        if soundOn && alertSounds { RadioAudio.shared.alert(priority: priority) }
        let badge = FatalCalls.badge(priority: priority, fatal: state.incidents[0].fatal)
        announceLive(title: "\(badge) · \(template.type)", body: poi.address)
        Haptics.notify(priority == .p1 || state.incidents[0].fatal ? .error : .warning)
        UIAccessibility.post(notification: .announcement, argument: announce)
        updateBadge()
        publishBoard(force: true)
    }

    func closeCall(_ index: Int, transported: Bool) {
        let status = state.incidents[index].status
        guard status != .closed, status != .archived else { return }
        releaseBed(index)
        let deceased = state.incidents[index].deceased
        let attended = state.incidents[index].responseMinutes != nil || transported
        let prank = state.incidents[index].prank == true
        let followUp = state.incidents[index].poiId == "follow"
        if !deceased && attended && !prank && !followUp {
            let patientId = state.incidents[index].patientId.isEmpty ? state.incidents[index].id : state.incidents[index].patientId
            let watched = state.monitors.contains { $0.active && $0.patientId == patientId }
            state.returns.append(ReturnRisk(id: uid("ret"), patientName: state.incidents[index].patientName, patientId: patientId, dueAt: state.simSeconds + 8 * 3600, monitored: watched))
        }
        let pay = deceased || !attended ? 0 : Catalog.revenue(priority: state.incidents[index].priority, transported: transported)
        state.incidents[index].revenue = pay
        state.incidents[index].transported = transported
        state.incidents[index].status = .closed
        state.incidents[index].closedAt = state.simSeconds
        state.kpis.revenue += pay
        state.kpis.jobs += 1
        recordOutcome(at: index)
        postLedger(transported ? "Transport fee" : "Attendance fee", pay)
        radio("DISPATCH \(state.incidents[index].number) resolved. \(transported ? "Transported" : "Treated on scene").", kind: "sys")
        updateBadge()
    }

    func beginReturn(_ cIndex: Int, _ uIndex: Int, transported: Bool) {
        let status = state.incidents[cIndex].status
        guard status != .closed, status != .archived else { return }
        state.incidents[cIndex].transported = transported
        state.incidents[cIndex].status = .returning
        releaseSupport(cIndex)
        let unitId = state.vehicles[uIndex].id
        radio("\(state.vehicles[uIndex].callsign) returning. \(state.incidents[cIndex].number) stays open until the crew is back.", kind: "rx")
        if state.vehicles[uIndex].mealQueued {
            startMeal(uIndex)
        } else {
            sendUnit(unitId, to: home(of: state.vehicles[uIndex]), status: .returning)
        }
    }

    private func resolveReturningIfNeeded(_ index: Int) {
        guard let incidentId = state.vehicles[index].incidentId,
              let cIndex = state.incidents.firstIndex(where: { $0.id == incidentId }),
              state.incidents[cIndex].status == .returning else { return }
        let transported = state.incidents[cIndex].transported
        state.vehicles[index].incidentId = nil
        closeCall(cIndex, transported: transported)
    }

    private func noteResponse(_ index: Int) {
        guard state.incidents[index].responseMinutes == nil, state.incidents[index].assignedAt != nil else { return }
        let minutes = (state.simSeconds - state.incidents[index].openedAt) / 60
        state.incidents[index].responseMinutes = minutes
        state.kpis.responses += 1
        state.periodResponses += 1
        if minutes <= state.incidents[index].priority.targetMinutes {
            state.kpis.onTarget += 1
            state.periodOnTarget += 1
        }
        let label = String(format: "%d:%02d", Int(minutes), Int((minutes - Double(Int(minutes))) * 60))
        radio("\(state.incidents[index].number) on scene in \(label). Target \(Int(state.incidents[index].priority.targetMinutes)):00.", kind: "sys")
    }

    private func startMeal(_ index: Int) {
        state.vehicles[index].mealQueued = false
        state.vehicles[index].holdUntil = 0
        let id = state.vehicles[index].id
        for cIndex in state.crew.indices where state.crew[cIndex].unitId == id {
            state.crew[cIndex].fedAt = state.simSeconds
        }
        radio("\(state.vehicles[index].callsign) off the air for a meal break.", kind: "rx")
        sendUnit(id, to: home(of: state.vehicles[index]), status: .meal)
    }

    func sendUnit(_ id: String, to dest: Coordinate, status: UnitStatus) {
        guard let index = vehicleIndex(id) else { return }
        state.vehicles[index].routeToken += 1
        let token = state.vehicles[index].routeToken
        let origin = state.vehicles[index].coordinate
        state.vehicles[index].status = status
        state.vehicles[index].route = nil
        state.vehicles[index].progress = 0
        state.vehicles[index].speedKmh = 0
        if status == .enroute, let incidentId = state.vehicles[index].incidentId,
           let cIndex = state.incidents.firstIndex(where: { $0.id == incidentId }) {
            let current = state.incidents[cIndex].status
            if current == .assigned || current == .pending {
                state.incidents[cIndex].status = .enroute
            }
        }
        Task { @MainActor in
            let path = await self.services.route(from: origin, to: dest)
            guard let index = self.vehicleIndex(id),
                  self.state.vehicles[index].routeToken == token,
                  self.state.vehicles[index].status == status else { return }
            self.state.vehicles[index].route = path
            self.state.vehicles[index].progress = 0
            if path.fallback {
                self.radio("\(self.state.vehicles[index].callsign) has no road route. Using a slow direct estimate.", kind: "sys")
            }
            self.poke()
        }
    }

    func ensureCrew(for unitId: String) {
        guard let index = vehicleIndex(unitId) else { return }
        let need = state.vehicles[index].kind == .ambulance ? 2 : 1
        var assigned = state.crew.filter { $0.unitId == unitId && $0.hired && $0.onDuty && !$0.sick && !$0.onLeave }.count
        while assigned < need {
            if let pool = state.crew.firstIndex(where: { $0.hired && $0.onDuty && !$0.sick && !$0.onLeave && $0.unitId == nil }) {
                state.crew[pool].unitId = unitId
            } else if let applicant = state.applicants.firstIndex(where: { !$0.hired }) {
                var person = state.applicants.remove(at: applicant)
                person.hired = true
                person.onDuty = true
                person.unitId = unitId
                person.shiftEndsAt = state.simSeconds + GameClock.shift
                state.crew.append(person)
            } else if state.crew.filter(\.hired).count < state.guardHeadcount {
                let signOn = BudgetRules.signOn(hourly: CrewRole.paramedic.wage)
                guard state.money >= signOn else { break }
                postLedger("Relief crew", -signOn)
                var person = makeCrew(role: .paramedic, hired: true)
                person.unitId = unitId
                state.crew.append(person)
            } else {
                break
            }
            assigned += 1
        }
        var unit = state.vehicles[index]
        staff(&unit)
        state.vehicles[index] = unit
    }

    func coverIdleUnits() {
        for unit in state.vehicles where unit.status == .offduty && unit.incidentId == nil && unit.supportIncidentId == nil {
            ensureCrew(for: unit.id)
        }
    }

    func staff(_ unit: inout Vehicle) {
        let need = unit.kind == .ambulance ? 2 : 1
        let pool = state.crew.indices.filter { index in
            let crew = state.crew[index]
            guard crew.hired, crew.onDuty, crew.unitId == nil else { return false }
            if unit.kind == .supervisor { return crew.role == .supervisor }
            return true
        }
        for index in pool.prefix(need) {
            state.crew[index].unitId = unit.id
        }
        unit.status = canDrive(unit) ? .available : .offduty
    }

    func canDrive(_ unit: Vehicle) -> Bool {
        if unit.fuel <= 0 || unit.condition <= 0 { return false }
        let crew = state.crew.filter { $0.unitId == unit.id && $0.hired && $0.onDuty }
        if crew.isEmpty { return false }
        if unit.kind == .supervisor && !crew.contains(where: { $0.role == .supervisor }) { return false }
        return true
    }

    private func fatigue(of unit: Vehicle) -> Double {
        let crew = state.crew.filter { $0.unitId == unit.id && $0.onDuty }
        guard !crew.isEmpty else { return 0 }
        return crew.reduce(0) { $0 + $1.fatigue } / Double(crew.count)
    }

    func home(of unit: Vehicle) -> Coordinate {
        state.stations.first { $0.id == unit.stationId }?.coordinate ?? unit.coordinate
    }

    func vehicleIndex(_ id: String) -> Int? {
        state.vehicles.firstIndex { $0.id == id }
    }

    private func nearestHospital(to coordinate: Coordinate) -> Hospital? {
        let open = state.hospitals.filter { !$0.diversion && $0.occupied < $0.beds }
        let pool = open.isEmpty ? state.hospitals.filter { !$0.diversion } : open
        return (pool.isEmpty ? state.hospitals : pool).min { Geo.meters(from: coordinate, to: $0.coordinate) < Geo.meters(from: coordinate, to: $1.coordinate) }
    }

    private func occupyBed(_ callIndex: Int) {
        guard !state.incidents[callIndex].countedBed, let hospitalId = state.incidents[callIndex].hospitalId,
              let hIndex = state.hospitals.firstIndex(where: { $0.id == hospitalId }) else { return }
        state.hospitals[hIndex].occupied += 1
        state.incidents[callIndex].countedBed = true
        if state.hospitals[hIndex].occupied >= state.hospitals[hIndex].beds {
            state.hospitals[hIndex].diversion = true
        }
    }

    private func releaseBed(_ callIndex: Int) {
        guard state.incidents[callIndex].countedBed, let hospitalId = state.incidents[callIndex].hospitalId,
              let hIndex = state.hospitals.firstIndex(where: { $0.id == hospitalId }) else { return }
        state.hospitals[hIndex].occupied = max(0, state.hospitals[hIndex].occupied - 1)
        state.incidents[callIndex].countedBed = false
        if state.hospitals[hIndex].occupied < state.hospitals[hIndex].beds {
            state.hospitals[hIndex].diversion = false
        }
    }

    private func etaScore(_ unit: Vehicle, to coordinate: Coordinate) -> Double {
        if let route = unit.route, !route.fallback {
            return route.expectedTravelTime
        }
        let meters = Geo.meters(from: unit.coordinate, to: coordinate)
        return Double(UnitAdvisor.eta(meters: meters, code: unit.code == 1 ? 1 : 2))
    }

    private func restoreRoutes() {
        for unit in state.vehicles where unit.status == .enroute || unit.status == .transporting || unit.status == .returning {
            let dest = unit.incidentId.flatMap { destination(for: unit, incidentId: $0) } ?? home(of: unit)
            sendUnit(unit.id, to: dest, status: unit.status)
        }
    }

    private func destination(for unit: Vehicle, incidentId: String) -> Coordinate? {
        guard let call = state.incidents.first(where: { $0.id == incidentId }) else { return nil }
        switch call.status {
        case .pending, .assigned, .enroute, .onscene:
            return call.coordinate
        case .transporting, .athospital:
            if let hospitalId = call.hospitalId, let hospital = state.hospitals.first(where: { $0.id == hospitalId }) {
                return hospital.coordinate
            }
            return call.coordinate
        case .returning:
            return home(of: unit)
        case .closed, .archived:
            return nil
        }
    }

    private func etaSeconds(_ unit: Vehicle) -> Int {
        guard let route = unit.route, route.total > 1, route.expectedTravelTime > 0 else { return 0 }
        let left = max(0, route.total - unit.progress) / route.total
        return max(1, Int((route.expectedTravelTime * left).rounded()))
    }

    func radio(_ text: String, kind: String) {
        state.seq += 1
        state.radio.insert(RadioLine(id: state.seq, time: state.simSeconds, text: text, kind: kind), at: 0)
        if state.radio.count > 80 { state.radio.removeLast(state.radio.count - 80) }
        let clipped = text.count > 90 ? String(text.prefix(90)) : text
        switch kind {
        case "panic":
            touchFeed("ems", detail: clipped)
            touchFeed("tac", detail: "Hold the air")
            touchFeed("hub", detail: "Panic tone on the clinical net")
        case "ptt", "tx":
            touchFeed("ems", detail: clipped)
        case "rx":
            touchFeed("tac", detail: clipped)
        default:
            touchFeed("info", detail: clipped)
        }
        if (kind == "tx" || kind == "rx"), soundOn { RadioAudio.shared.chirp() }
    }

    private func touchFeed(_ id: String, detail: String) {
        guard let index = feeds.firstIndex(where: { $0.id == id }) else { return }
        feeds[index].detail = detail
        feeds[index].reported = Date()
    }

    func uid(_ prefix: String) -> String {
        state.seq += 1
        return "\(prefix)-\(state.seq)"
    }

    func makeCrew(role: CrewRole, hired: Bool) -> CrewMember {
        CrewMember(
            id: uid("crew"),
            name: Catalog.personName(),
            role: role,
            hourly: role.wage,
            fatigue: hired ? 4 : 0,
            hired: hired,
            onDuty: hired,
            overtime: false,
            unitId: nil,
            shiftEndsAt: hired ? state.simSeconds + GameClock.shift : 0,
            fedAt: hired ? state.simSeconds : 0,
            sick: false,
            onLeave: false,
            leaveAnnual: 8,
            leaveSick: 5,
            leaveCarer: 2,
            leaveStudy: 2,
            skill: role == .emt ? 52 : (role == .supervisor ? 84 : 78),
            offUntil: 0
        )
    }

    private func updateBadge() {
        let pending = state.incidents.filter { $0.status == .pending }.count
        UIApplication.shared.applicationIconBadgeNumber = pending
    }

    func announceLive(title: String, body: String) {
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            switch settings.authorizationStatus {
            case .notDetermined:
                center.requestAuthorization(options: [.alert, .badge]) { granted, _ in
                    guard granted else { return }
                    DispatchQueue.main.async {
                        self.alertsOn = true
                        self.postLive(title: title, body: body)
                    }
                }
            case .authorized, .provisional, .ephemeral:
                DispatchQueue.main.async {
                    guard self.alertsOn else { return }
                    self.postLive(title: title, body: body)
                }
            default:
                break
            }
        }
    }

    private func postLive(title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = nil
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false))
        UNUserNotificationCenter.current().add(request)
    }

    private func notify(title: String, body: String) {
        announceLive(title: title, body: body)
    }

    func publishBoard(force: Bool, widget: Bool = false) {
        let now = Date()
        if !force && now.timeIntervalSince(lastBoard) < 2 { return }
        lastBoard = now
        let top = summary()
        let snapshot = BoardSnapshot(
            place: state.place?.name ?? "",
            pending: state.incidents.filter { $0.status == .pending }.map {
                BoardCall(id: $0.id, number: $0.number, priority: $0.priority.rawValue, type: $0.type, address: $0.address)
            },
            units: state.vehicles.map {
                BoardUnit(id: $0.id, callsign: $0.callsign, status: $0.status.rawValue, fuel: Int($0.fuel.rounded()))
            },
            top: BoardTop(title: top.title, detail: top.body, priority: top.priority, etaSeconds: top.eta)
        )
        BoardStore.write(snapshot)
        if widget || now.timeIntervalSince(lastWidgetReload) >= 15 * 60 {
            lastWidgetReload = now
            WidgetCenter.shared.reloadAllTimelines()
        }
        LiveBoard.sync(livePayload())
        NotificationCenter.default.post(name: .metroSnapshot, object: nil)
    }

    private func livePayload() -> LivePayload? {
        let open = state.incidents.filter { $0.status.isOpen }
        guard let call = open.max(by: { lhs, rhs in
            if lhs.fatal != rhs.fatal { return rhs.fatal }
            return lhs.priority.rawValue > rhs.priority.rawValue
        }) else { return nil }
        let unit = state.vehicles.first { $0.id == call.unitId }
        let who = unit.map { "\($0.callsign) · \($0.status.label)" } ?? call.status.label
        return LivePayload(
            incidentId: call.id,
            incidentType: call.type,
            address: call.address,
            unit: who,
            badge: FatalCalls.badge(priority: call.priority, fatal: call.fatal),
            symbol: FatalCalls.symbol(priority: call.priority, fatal: call.fatal),
            fatal: call.fatal,
            startedAt: Date()
        )
    }

    private func saveSilent() {
        guard state.started else { return }
        guard let data = try? JSONEncoder().encode(SaveFile(version: 2, state: state)) else { return }
        let url = Self.fileURL
        DispatchQueue.global(qos: .utility).async {
            try? data.write(to: url, options: .atomic)
        }
    }

    private static func peek() -> ResumeHint? {
        guard let data = try? Data(contentsOf: fileURL),
              let file = try? JSONDecoder().decode(SaveFile.self, from: data),
              file.version == 1 || file.version == 2,
              let place = file.state.place else { return nil }
        return ResumeHint(place: place.name, clock: GameClock.text(file.state.simSeconds))
    }

    static var fileURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base.appendingPathComponent("pscore-ems-save.json")
    }

    private static let mapStyleKey = "pscore.mapStyle"

    @objc private func onCommand(_ note: Notification) {
        guard let info = note.userInfo, let action = info["action"] as? String else { return }
        let codeNumber = info["code"] as? Int ?? (info["code"] as? NSNumber)?.intValue ?? 1
        let code = codeNumber == 2 ? 2 : 1
        if action == "assign", let callId = info["incidentId"] as? String {
            var unitId = info["unitId"] as? String ?? ""
            if unitId.isEmpty, let recommended = recommendUnit(for: callId) { unitId = recommended.id }
            guard !unitId.isEmpty else {
                radio("No unit is available for that call.", kind: "sys")
                poke()
                return
            }
            assign(call: callId, unit: unitId, code: code)
        } else if action == "ptt" {
            ptt("Status check. All units, confirm.")
        }
    }
}

private struct SaveFile: Codable {
    var version: Int
    var state: GameState
}
