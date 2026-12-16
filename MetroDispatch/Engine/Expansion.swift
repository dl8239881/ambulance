import Foundation

struct ExpansionItem: Identifiable, Equatable {
    var id: String
    var title: String
    var detail: String
    var group: String
    var kind: String
    var cost: Double
    var magnitude: Double
    var key: String
    var requires: String
    var latitude: Double
    var longitude: Double
}

enum ExpansionCatalog {
    static let channels: [ExpansionItem] = [
        row("ch-dispatch", "St John WA dispatch", "The main Geraldton dispatch talkgroup.", "Channels", "channel", 0, 1.00, "dispatch"),
        row("ch-ops", "Geraldton ops", "Local operations around the city.", "Channels", "channel", 0, 0.96, "geraldton"),
        row("ch-regional", "Mid West regional", "The wider Mid West net.", "Channels", "channel", 0, 0.82, "regional"),
        row("ch-dfes", "DFES liaison", "Backup liaison with DFES. Ambulance stays the treating service.", "Channels", "channel", 0, 0.74, "dfes"),
        row("ch-police", "Police liaison", "Backup liaison with police. Ambulance stays the treating service.", "Channels", "channel", 0, 0.74, "police"),
        row("ch-hospital", "Hospital link", "Direct link with Geraldton Hospital.", "Channels", "channel", 0, 0.88, "hospital"),
        row("ch-tac", "Tactical", "A short-range tactical talkgroup.", "Channels", "channel", 0, 0.91, "tac"),
        row("ch-priority", "Priority", "The priority talkgroup for urgent traffic.", "Channels", "channel", 0, 1.00, "priority")
    ]

    static let scans: [ExpansionItem] = (0..<10).map { index in
        let names = ["City", "Coast", "Highway", "Hospital", "Night", "Storm", "Rural", "Event", "Backup", "Full"]
        return row("scan-\(index)", "\(names[index]) scan", "Scan plan \(index + 1) across the talkgroups.", "Scan", "scan", 0, Double(index + 1), "scan-\(index)")
    }

    static let canned: [ExpansionItem] = (0..<100).map { index in
        let phrases = [
            "Available", "En route", "On scene", "Transporting", "At hospital",
            "Returning", "Need backup", "Patient critical", "Scene safe", "Channel clear"
        ]
        let phrase = phrases[index % phrases.count]
        return row(
            "msg-\(index)",
            "\(phrase) \(index + 1)",
            "Canned traffic on the current talkgroup.",
            "Messages",
            "canned",
            0,
            Double(index + 1) / 10,
            phrase
        )
    }

    static let places: [(String, Double, Double)] = [
        ("Geraldton port", -28.774, 114.602), ("Marina", -28.771, 114.608), ("Marine Terrace", -28.779, 114.614),
        ("Foreshore", -28.783, 114.606), ("Batavia Coast", -28.768, 114.616), ("Point Moore", -28.782, 114.590),
        ("Pages Beach", -28.786, 114.598), ("Separation Point", -28.760, 114.620), ("Bluff Point north", -28.730, 114.618),
        ("Drummond Cove", -28.698, 114.614), ("Glenfield", -28.690, 114.620), ("Waggrakine", -28.735, 114.640),
        ("Spalding", -28.752, 114.636), ("Utakarra east", -28.780, 114.655), ("Woorree", -28.768, 114.668),
        ("Deepdale", -28.790, 114.660), ("Moonyoonooka", -28.780, 114.720), ("Walkaway", -28.939, 114.802),
        ("Greenough", -28.940, 114.740), ("Cape Burney", -28.850, 114.640), ("Tarcoola", -28.805, 114.608),
        ("Mahomets", -28.792, 114.612), ("Beachlands", -28.793, 114.600), ("Rangeway", -28.790, 114.642),
        ("Karloo", -28.800, 114.635), ("Mount Tarcoola", -28.798, 114.625), ("Beresford", -28.754, 114.624),
        ("Webberton", -28.746, 114.644), ("Wonthella", -28.774, 114.638), ("NWCH 10", -28.820, 114.630),
        ("NWCH 20", -28.900, 114.680), ("NWCH 40", -29.050, 114.780), ("Dongara", -29.250, 114.930),
        ("Northampton", -28.350, 114.630), ("Nabawa", -28.490, 114.790), ("Yuna", -28.330, 115.000),
        ("Mullewa", -28.540, 115.510), ("Pindar", -28.480, 115.790), ("Tenindewa", -28.620, 115.360),
        ("Ellendale", -28.760, 114.700)
    ]

    static let blackspots: [ExpansionItem] = places.enumerated().map { index, place in
        row("spot-\(index)", place.0, "Coverage hole near \(place.0).", "Blackspots", "blackspot", 0, Double(800 + index * 40), "zone-\(index % 12)", place.1, place.2)
    }

    static let repeaters: [ExpansionItem] = (0..<12).map { index in
        row("repeater-\(index)", "Repeater \(index + 1)", "Restores talkgroup coverage for zone \(index + 1).", "Repeaters", "repeater", 4_000, Double(index + 1), "zone-\(index)")
    }

    static let statuses: [ExpansionItem] = [
        "Available", "Responding", "On scene", "Transporting", "At hospital", "Returning",
        "Staging", "Rendezvous", "Escort", "Refuelling", "Meal", "Workshop",
        "Crew change", "Off stretcher", "Ramping", "Delayed", "Need directions", "Supervisor on board",
        "Extra crew", "Bariatric", "Paediatric", "Obstetric", "Mental health", "Stand down"
    ].enumerated().map { index, name in
        row("status-\(index)", name, "Sets the selected unit's radio status.", "Status", "status", 0, 0.82 + Double(index) * 0.012, name)
    }

    static let selcalls: [ExpansionItem] = (0..<20).map { index in
        row("sel-\(index)", "Selcall \(2100 + index)", "Identity \(2100 + index) on the Geraldton net.", "Selcall", "selcall", 0, Double(2100 + index), "sel-\(2100 + index)")
    }

    static let research: [ExpansionItem] = {
        let branches = ["airway", "trauma", "cardiac", "paediatric", "fleet", "stations", "radio", "community"]
        var items: [ExpansionItem] = []
        for (branchIndex, branch) in branches.enumerated() {
            var previous = ""
            for step in 0..<15 {
                let id = "research-\(branch)-\(step)"
                items.append(row(id, "\(branch.capitalized) \(step + 1)", "Unlocks the next \(branch) advancement.", "Research", "research", Double(800 * (step + 1)), Double(branchIndex * 20 + step + 1), branch, requires: previous))
                previous = id
            }
        }
        return items
    }()

    static let presentations: [ExpansionItem] = [
        "Chest pain", "Collapse", "Short of breath", "Stroke", "Seizure", "Anaphylaxis", "Overdose", "Hypoglycaemia",
        "Fall", "Fracture", "Laceration", "Burn", "Road crash", "Motorbike crash", "Pedestrian", "Cyclist",
        "Child fever", "Child breathing", "Labour", "Miscarriage", "Mental health", "Self harm", "Assault", "Drowning",
        "Near drowning", "Heat illness", "Hypothermia", "Snake bite", "Spider bite", "Asthma", "COPD", "Heart failure",
        "GI bleed", "Abdominal pain", "Back pain", "Headache", "Eye injury", "Dental", "Epistaxis", "Allergic rash",
        "Diabetic", "Dialysis", "Cancer pain", "Palliative", "Aged fall", "Nursing home", "Schoolyard", "Sports injury",
        "Farm injury", "Industrial", "Chemical", "Smoke inhalation", "Electrocution", "Crush", "Amputation", "Obstetric bleed",
        "Newborn", "Choking", "Unconscious", "Not alert"
    ].enumerated().map { index, name in
        row("present-\(index)", name, "A patient presentation the desk can open.", "Presentations", "presentation", 0, Double(20 + index), name)
    }

    static let scenarios: [ExpansionItem] = (0..<20).map { index in
        let names = ["Heatwave", "Storm watch", "Friday night", "School run", "Harvest", "Race weekend", "Fog morning", "Holiday Monday", "Mine changeover", "Fleet day", "Hospital divert", "Highway closure", "Beach carnival", "Show day", "New Year", "Anzac", "Market day", "Power outage", "Flood watch", "Blue sky"]
        let weather = ["Heat", "Storm", "Clear", "Clear", "Heat", "Clear", "Fog", "Clear", "Wind", "Clear", "Clear", "Wind", "Heat", "Clear", "Clear", "Clear", "Clear", "Storm", "Storm", "Clear"][index]
        return row("scenario-\(index)", names[index], "Sets the watch to \(names[index]).", "Scenarios", "scenario", 0, Double(index + 1), weather)
    }

    static let themes: [ExpansionItem] = (0..<40).map { index in
        row("theme-\(index)", EMSCopy.themes[min(75 + index, EMSCopy.themes.count - 1)], "Accent \(75 + index).", "Themes", "theme", 0, Double(75 + index), "theme")
    }

    static let textSizes: [ExpansionItem] = ["Extra small", "Small", "Medium", "Large", "Extra large", "Largest"].enumerated().map { index, name in
        row("text-\(index)", name, "Sets the text size for the desk.", "Text", "text", 0, Double(index), "text")
    }

    static let haptics: [ExpansionItem] = ["Soft", "Normal", "Firm", "Strong"].enumerated().map { index, name in
        row("haptic-\(index)", name, "Sets haptic strength.", "Haptics", "haptic", 0, Double(index + 1), "haptic")
    }

    static let volumes: [ExpansionItem] = (1...8).map { step in
        row("vol-\(step)", "Volume \(step)", "Radio volume step \(step).", "Volume", "volume", 0, Double(step) / 8, "volume")
    }

    static let squelchSteps: [ExpansionItem] = (0..<8).map { step in
        row("sql-\(step)", "Squelch \(step)", "Opens or closes the squelch.", "Squelch", "squelch", 0, Double(step) / 10, "squelch")
    }

    static let transfers: [ExpansionItem] = [
        "Geraldton Hospital", "St John base", "Rangeway clinic", "Bluff Point clinic", "Mullewa Hospital",
        "Dongara Health", "Northampton Health", "Kalbarri Health", "Carnarvon (liaison)", "Meekatharra (liaison)",
        "Perth metro (liaison)", "Royal Perth (liaison)", "Fiona Stanley (liaison)", "King Edward (liaison)", "Perth Children's (liaison)",
        "Sir Charles Gairdner (liaison)", "Joondalup (liaison)", "Bunbury (liaison)", "Albany (liaison)", "Broome (liaison)"
    ].enumerated().map { index, name in
        row("xfer-\(index)", name, "Adds \(name) as a transfer destination.", "Transfers", "transfer", 15_000, Double(index + 1), name, -28.77 - Double(index) * 0.01, 114.62 + Double(index) * 0.01)
    }

    static let drills: [ExpansionItem] = [
        "Driving drill", "Stair chair", "Extrication", "Triage sieve", "Radio voice", "Map reading",
        "Paediatric drill", "Obstetric drill", "Cardiac arrest", "Airway drill", "Burns drill", "Mental health drill",
        "Night driving", "Rural driving", "Hospital handover", "Crew resource"
    ].enumerated().map { index, name in
        row("drill-\(index)", name, "A crew drill.", "Drills", "drill", 1_500, Double(index + 1), name)
    }

    static let gear: [ExpansionItem] = (0..<30).map { index in
        let names = ["Torch", "Cone", "Tape", "Triage tag", "Gloves", "Gown", "Mask", "Shield", "Blanket roll", "Pillow", "Clipboard", "Pen set", "Map book", "Charger", "Spare battery", "Hand gel", "Wipes", "Shears", "Ring cutter", "Seatbelt cutter", "Warning triangle", "Hi-vis", "Rain coat", "Sun hat", "Water case", "Ice pack", "Heat pack", "Pillowcase", "Sheet", "Pillow"]
        return row("gear-\(index)", names[index], "Adds \(names[index].lowercased()) to the cupboard.", "Gear", "gear", 120 + Double(index * 15), Double(4 + index), "gear-\(index)")
    }

    static let events: [ExpansionItem] = (0..<16).map { index in
        let names = ["Foreshore market", "Fishing comp", "Speedway", "Field day", "Marathon", "School fair", "Night markets", "Air show", "Rodeo", "Concert", "Fireworks", "Parade", "Surf carnival", "Cycle tour", "Charity walk", "Twilight meet"]
        return row("event-\(index)", names[index], "A town event the desk can cover.", "Events", "event", 500, Double(200 + index * 25), names[index])
    }

    static let priorities: [ExpansionItem] = (0..<8).map { index in
        let name = channels[index].title
        return row("lock-\(index)", "Lock \(name)", "Holds \(name) as the priority talkgroup.", "Priority", "priority", 0, Double(index + 1), channels[index].key)
    }

    static let protocols: [ExpansionItem] = [
        "Aspirin pathway", "Stroke pathway", "Sepsis pathway", "Trauma pathway", "Burns pathway",
        "Paediatric pathway", "Obstetric pathway", "Mental health pathway", "Anaphylaxis pathway", "Overdose pathway",
        "Chest pain pathway", "Asthma pathway", "Seizure pathway", "Hypoglycaemia pathway", "Major haemorrhage",
        "Spinal pathway", "Drowning pathway", "Heat pathway", "Farm pathway", "Highway pathway"
    ].enumerated().map { index, name in
        row("proto-\(index)", name, "Adds the \(name.lowercased()) to the desk.", "Protocols", "protocol", 2_000, Double(index + 1) * 0.4, name)
    }

    static var all: [ExpansionItem] {
        channels + scans + canned + blackspots + repeaters + statuses + selcalls + research
            + presentations + scenarios + themes + textSizes + haptics + volumes + squelchSteps
            + transfers + drills + gear + events + priorities + protocols
    }

    static func grouped(_ names: [String]) -> [[ExpansionItem]] {
        names.map { name in all.filter { $0.group == name } }
    }

    private static func row(_ id: String, _ title: String, _ detail: String, _ group: String, _ kind: String, _ cost: Double, _ magnitude: Double, _ key: String, _ latitude: Double = 0, _ longitude: Double = 0, requires: String = "") -> ExpansionItem {
        ExpansionItem(id: id, title: title, detail: detail, group: group, kind: kind, cost: cost, magnitude: magnitude, key: key, requires: requires, latitude: latitude, longitude: longitude)
    }
}

extension GameStore {
    func performExpansion(_ id: String) {
        guard let item = ExpansionCatalog.all.first(where: { $0.id == id }) else { return }
        if !item.requires.isEmpty && state.perks[item.requires] == nil {
            state.serviceNote = "\(item.title) needs the previous step."
            poke()
            return
        }
        if item.kind == "canned" && state.radioVolume <= state.radioSquelch {
            state.serviceNote = "Squelch is closed. \(item.title) was not heard."
            poke()
            return
        }
        guard state.money >= item.cost else {
            state.serviceNote = "Not enough budget for \(item.title)."
            poke()
            return
        }
        if item.cost > 0 { postLedger(item.title, -item.cost) }
        state.perks[item.id] = item.magnitude
        switch item.kind {
        case "channel":
            state.radioChannel = item.key
            state.serviceNote = "Talkgroup \(item.title)."
        case "scan":
            state.scanPlan = item.id
            state.serviceNote = item.title
        case "canned":
            radio("\(state.radioChannel.uppercased()) \(item.key) \(item.id).", kind: "tx")
            state.serviceNote = "Sent \(item.title)."
        case "blackspot":
            if !state.blackspotsDown.contains(item.key) { state.blackspotsDown.append(item.key) }
            state.serviceNote = "\(item.title) coverage hole is logged."
        case "repeater":
            state.repeatersUp.append(item.key)
            state.blackspotsDown.removeAll { $0 == item.key }
            state.serviceNote = "\(item.title) is on air."
        case "status":
            state.unitStatusCode = item.key
            state.statusSpeed = min(1.15, max(0.75, item.magnitude))
            state.serviceNote = "Status \(item.title)."
        case "selcall":
            state.serviceNote = "Selcall \(item.title) answered."
        case "research":
            applyResearch(item)
            state.serviceNote = "\(item.title) unlocked."
        case "presentation":
            state.extraCalls.append(item.id)
            openPresentation(item)
            state.serviceNote = "\(item.title) is on the board."
        case "scenario":
            state.field.weather = item.key
            state.field.weatherUntil = state.simSeconds + 3600
            state.serviceNote = "Watch set to \(item.title)."
        case "theme":
            setTheme(Int(item.magnitude))
            state.serviceNote = "Theme \(item.title)."
        case "text":
            state.textStep = Int(item.magnitude)
            state.serviceNote = "Text size \(item.title)."
        case "haptic":
            state.hapticLevel = Int(item.magnitude)
            Haptics.level = state.hapticLevel
            state.serviceNote = "Haptics \(item.title)."
        case "volume":
            state.radioVolume = item.magnitude
            state.serviceNote = item.title
        case "squelch":
            state.radioSquelch = item.magnitude
            state.serviceNote = item.title
        case "transfer":
            state.hospitals.append(Hospital(id: item.id, name: item.title, coordinate: Coordinate(latitude: item.latitude, longitude: item.longitude)))
            state.serviceNote = "\(item.title) added for transfers."
        case "drill":
            for index in state.crew.indices where state.crew[index].hired {
                state.crew[index].skill = min(99, state.crew[index].skill + item.magnitude * 0.15)
            }
            state.serviceNote = "\(item.title) complete."
        case "gear":
            state.cupboard[item.key, default: 0] += max(1, Int(item.magnitude))
            state.serviceNote = "\(item.title) is in the cupboard."
        case "event":
            state.money += item.magnitude
            state.serviceNote = "\(item.title) covered."
        case "priority":
            state.priorityChannel = item.key
            state.radioChannel = item.key
            state.serviceNote = "Priority talkgroup \(item.title)."
        case "protocol":
            state.careGear += item.magnitude
            state.extraCalls.append(item.id)
            state.serviceNote = "\(item.title) is on the desk."
        default:
            state.serviceNote = item.title
        }
        if item.kind != "canned" {
            radio("DISPATCH \(state.serviceNote)", kind: "sys")
        }
        poke()
    }

    func radioCheck() -> String {
        guard state.radioVolume > state.radioSquelch else {
            state.serviceNote = "Squelch is closed."
            poke()
            return state.serviceNote
        }
        let origin = state.vehicles.first?.coordinate ?? Geraldton.coordinate
        for spot in ExpansionCatalog.blackspots where state.blackspotsDown.contains(spot.key) {
            let meters = Geo.meters(from: origin, to: Coordinate(latitude: spot.latitude, longitude: spot.longitude))
            if meters < spot.magnitude {
                state.serviceNote = "No reply near \(spot.title)."
                poke()
                return state.serviceNote
            }
        }
        let who = state.vehicles.first?.callsign ?? "Desk"
        state.serviceNote = "\(who) loud and clear on \(state.radioChannel)."
        radio(state.serviceNote, kind: "rx")
        poke()
        return state.serviceNote
    }

    private func applyResearch(_ item: ExpansionItem) {
        switch item.key {
        case "airway", "trauma", "cardiac", "paediatric":
            state.careGear += 0.2
        case "fleet":
            state.travelAid += 0.004
        case "stations":
            for index in state.hospitals.indices { state.hospitals[index].beds += 1 }
        case "radio":
            state.radioVolume = min(1, state.radioVolume + 0.01)
        default:
            state.fatigueCut += 0.004
        }
    }

    private func openPresentation(_ item: ExpansionItem) {
        let open = state.incidents.filter { $0.status.isOpen }.count
        guard open < 8 else { return }
        state.incidentCounter += 1
        state.incidents.insert(Incident(
            id: uid("call"),
            number: String(format: "STJ-2026-%04d", state.incidentCounter),
            priority: item.magnitude > 50 ? .p2 : .p3,
            type: item.key,
            coordinate: Geraldton.coordinate,
            address: "Geraldton",
            poiId: item.id,
            patientName: "Patient",
            patientAge: 40,
            patientSex: "female",
            transcript: item.detail,
            caller: "Desk",
            needsTransport: true,
            transportChosen: nil,
            hospitalId: nil,
            hospitalName: nil,
            status: .pending,
            unitId: nil,
            openedAt: state.simSeconds,
            assignedAt: nil,
            responseMinutes: nil,
            sceneSeconds: 60 + item.magnitude,
            revenue: 0,
            linkedId: nil,
            closedAt: nil,
            transported: false
        ), at: 0)
    }
}
