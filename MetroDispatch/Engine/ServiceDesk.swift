import Foundation

struct ServiceItem: Identifiable, Equatable {
    var id: String
    var title: String
    var detail: String
    var group: String
    var cost: Double
    var kind: String
    var key: String
    var amount: Int
    var magnitude: Double
    var latitude: Double
    var longitude: Double
}

enum ServiceCatalog {
    static var orders: [ServiceItem] { all.filter { $0.kind != "treatment" } }

    private static func item(_ id: String, _ title: String, _ detail: String, _ group: String, _ cost: Double, _ kind: String, _ key: String, _ amount: Int, _ magnitude: Double, _ latitude: Double = 0, _ longitude: Double = 0) -> ServiceItem {
        ServiceItem(id: id, title: title, detail: detail, group: group, cost: cost, kind: kind, key: key, amount: amount, magnitude: magnitude, latitude: latitude, longitude: longitude)
    }

    private static let pairs: [(String, String, Double, Int, Double)] = [
        ("aspirin", "Aspirin", 180, 12, 2.0),
        ("gtn", "GTN", 160, 8, 2.2),
        ("oxygen", "Oxygen", 420, 6, 3.0),
        ("salbutamol", "Salbutamol", 240, 10, 2.4),
        ("ipratropium", "Ipratropium", 260, 8, 2.1),
        ("glucose-gel", "Glucose gel", 90, 16, 1.8),
        ("glucagon", "Glucagon", 310, 4, 3.2),
        ("naloxone", "Naloxone", 280, 6, 3.4),
        ("adrenaline", "Adrenaline", 640, 4, 4.0),
        ("midazolam", "Midazolam", 520, 4, 3.6),
        ("ondansetron", "Ondansetron", 210, 8, 1.6),
        ("paracetamol", "Paracetamol", 70, 20, 1.2),
        ("ibuprofen", "Ibuprofen", 70, 16, 1.1),
        ("methoxyflurane", "Methoxyflurane", 480, 6, 2.8),
        ("morphine", "Morphine", 700, 4, 3.8),
        ("fentanyl", "Fentanyl", 760, 4, 4.2),
        ("saline", "Normal saline", 140, 8, 1.5),
        ("hartmanns", "Hartmann's", 160, 6, 1.7),
        ("glucose-10", "Glucose 10%", 220, 4, 2.6),
        ("dexamethasone", "Dexamethasone", 190, 6, 2.0),
        ("hydrocortisone", "Hydrocortisone", 200, 4, 2.3),
        ("nebuliser", "Nebuliser mask", 40, 12, 0.8),
        ("nrb", "Non-rebreather mask", 30, 12, 0.6),
        ("opa", "Oropharyngeal airway", 25, 10, 0.5),
        ("npa", "Nasopharyngeal airway", 25, 10, 0.5),
        ("igel", "i-gel", 180, 4, 2.9),
        ("bvm", "Bag-valve-mask", 90, 2, 1.4),
        ("tourniquet", "Tourniquet", 110, 4, 3.1),
        ("pelvic-binder", "Pelvic binder", 260, 2, 3.3),
        ("traction", "Traction splint", 340, 1, 2.7),
        ("collar", "Cervical collar", 80, 4, 1.3),
        ("burns", "Burns sheet", 150, 4, 2.2),
        ("maternity", "Maternity pack", 220, 2, 2.5),
        ("paediatric", "Paediatric kit", 300, 1, 3.0),
        ("suction", "Suction", 130, 2, 1.9),
        ("electrodes", "ECG electrodes", 55, 30, 0.9),
        ("pads", "Defibrillator pads", 190, 4, 2.4),
        ("cpap", "CPAP circuit", 280, 2, 3.5),
        ("strips", "Glucose strips", 45, 20, 0.7),
        ("splint", "SAM splint", 40, 6, 1.0),
        ("bandage", "Bandage pack", 35, 10, 0.6),
        ("gauze", "Haemostatic gauze", 95, 6, 2.0),
        ("eyewash", "Eyewash", 20, 8, 0.4),
        ("spacer", "Spacer", 35, 6, 0.8),
        ("blanket", "Thermal blanket", 25, 8, 0.3),
        ("ketamine", "Ketamine", 680, 2, 3.9),
        ("atropine", "Atropine", 240, 4, 2.5),
        ("amiodarone", "Amiodarone", 360, 2, 3.7)
    ]

    static let restocks: [ServiceItem] = pairs.map {
        item("stock-\($0.0)", $0.1, "Restock \($0.3) for the cupboard.", "Cupboard", $0.2, "restock", $0.0, $0.3, $0.4)
    }

    static let treatments: [ServiceItem] = pairs.map {
        item("care-\($0.0)", $0.1, "Give \($0.1.lowercased()) on scene.", "Care", 0, "treatment", $0.0, 1, $0.4)
    }

    static let posts: [ServiceItem] = [
        item("post-rangeway", "Rangeway", "A standby point in Rangeway.", "Posts", 80_000, "post", "post", 1, 1, -28.789, 114.640),
        item("post-bluff", "Bluff Point", "A standby point at Bluff Point.", "Posts", 80_000, "post", "post", 1, 1, -28.737, 114.622),
        item("post-beresford", "Beresford", "A standby point in Beresford.", "Posts", 75_000, "post", "post", 1, 1, -28.755, 114.625),
        item("post-spalding", "Spalding", "A standby point in Spalding.", "Posts", 75_000, "post", "post", 1, 1, -28.752, 114.635),
        item("post-wonthella", "Wonthella", "A standby point in Wonthella.", "Posts", 70_000, "post", "post", 1, 1, -28.775, 114.635),
        item("post-utakarra", "Utakarra", "A standby point in Utakarra.", "Posts", 70_000, "post", "post", 1, 1, -28.778, 114.645),
        item("post-strathalbyn", "Strathalbyn", "A standby point in Strathalbyn.", "Posts", 85_000, "post", "post", 1, 1, -28.802, 114.625),
        item("post-tarcoola", "Tarcoola Beach", "A standby point at Tarcoola Beach.", "Posts", 90_000, "post", "post", 1, 1, -28.800, 114.610),
        item("post-drummond", "Drummond Cove", "A standby point at Drummond Cove.", "Posts", 95_000, "post", "post", 1, 1, -28.700, 114.615),
        item("post-cape", "Cape Burney", "A standby point at Cape Burney.", "Posts", 95_000, "post", "post", 1, 1, -28.845, 114.640),
        item("post-beachlands", "Beachlands", "A standby point in Beachlands.", "Posts", 70_000, "post", "post", 1, 1, -28.792, 114.605),
        item("post-mahomets", "Mahomets Flats", "A standby point at Mahomets Flats.", "Posts", 80_000, "post", "post", 1, 1, -28.790, 114.615),
        item("post-webberton", "Webberton", "A standby point in Webberton.", "Posts", 75_000, "post", "post", 1, 1, -28.748, 114.642),
        item("post-woorree", "Woorree", "A standby point in Woorree.", "Posts", 85_000, "post", "post", 1, 1, -28.770, 114.665),
        item("post-walkaway", "Walkaway", "A rural standby point at Walkaway.", "Posts", 110_000, "post", "post", 1, 1, -28.940, 114.802),
        item("post-mullewa", "Mullewa", "A rural standby point at Mullewa.", "Posts", 140_000, "post", "post", 1, 1, -28.537, 115.513)
    ]

    static let courses: [ServiceItem] = [
        item("course-driving", "Emergency driving", "Raises driving skill for hired crew.", "Training", 4_000, "course", "skill", 1, 2),
        item("course-trauma", "Trauma care", "Raises trauma skill for hired crew.", "Training", 6_000, "course", "skill", 1, 3),
        item("course-cardiac", "Cardiac care", "Raises cardiac skill for hired crew.", "Training", 6_500, "course", "skill", 1, 3.2),
        item("course-paediatric", "Paediatric care", "Raises paediatric skill for hired crew.", "Training", 5_500, "course", "skill", 1, 2.8),
        item("course-obstetric", "Obstetric care", "Raises obstetric skill for hired crew.", "Training", 5_500, "course", "skill", 1, 2.6),
        item("course-mental", "Mental health", "Raises mental-health skill for hired crew.", "Training", 4_800, "course", "skill", 1, 2.4),
        item("course-mci", "Major incident", "Raises major-incident skill for hired crew.", "Training", 7_000, "course", "skill", 1, 3.5),
        item("course-rural", "Rural driving", "Raises rural-driving skill for hired crew.", "Training", 4_200, "course", "skill", 1, 2.1),
        item("course-lead", "Clinical leadership", "Raises leadership skill for hired crew.", "Training", 8_000, "course", "skill", 1, 4),
        item("course-vent", "Ventilation", "Raises ventilation skill for hired crew.", "Training", 5_000, "course", "skill", 1, 2.7),
        item("course-sepsis", "Sepsis recognition", "Raises sepsis skill for hired crew.", "Training", 4_600, "course", "skill", 1, 2.3),
        item("course-burns", "Burns care", "Raises burns skill for hired crew.", "Training", 4_400, "course", "skill", 1, 2.2)
    ]

    static let workshop: [ServiceItem] = [
        item("work-fuel", "Fuel bowser", "Adds fuel to every ambulance.", "Workshop", 1_200, "workshop", "fuel", 15, 15),
        item("work-tyres", "Tyres", "Raises vehicle condition.", "Workshop", 2_400, "workshop", "condition", 4, 4),
        item("work-brakes", "Brakes", "Raises vehicle condition.", "Workshop", 3_100, "workshop", "condition", 6, 6),
        item("work-stretcher", "Stretcher service", "Raises vehicle condition.", "Workshop", 900, "workshop", "condition", 3, 3),
        item("work-defib", "Defibrillator service", "Adds a small care bonus for the service.", "Workshop", 1_600, "workshop", "care", 2, 1.5),
        item("work-oxygen", "Oxygen service", "Adds a small care bonus for the service.", "Workshop", 1_100, "workshop", "care", 1, 1.2),
        item("work-aircon", "Air conditioning", "Raises vehicle condition.", "Workshop", 2_200, "workshop", "condition", 5, 5),
        item("work-radio", "Radio fit", "Adds a small travel aid.", "Workshop", 1_800, "workshop", "travel", 1, 0.01),
        item("work-body", "Bodywork", "Raises vehicle condition.", "Workshop", 2_800, "workshop", "condition", 7, 7),
        item("work-lights", "Emergency lights", "Adds a small travel aid.", "Workshop", 1_400, "workshop", "travel", 1, 0.008)
    ]

    static let hospital: [ServiceItem] = [
        item("hosp-beds", "Two extra beds", "Adds beds at every hospital on the board.", "Hospital", 25_000, "hospital", "beds", 2, 2),
        item("hosp-clerk", "ED clerk", "Adds one bed at every hospital.", "Hospital", 12_000, "hospital", "beds", 1, 1),
        item("hosp-clear", "Diversion liaison", "Takes hospitals off diversion.", "Hospital", 3_000, "hospital", "clear", 1, 1),
        item("hosp-imaging", "Imaging hour", "Adds one bed while imaging is staffed.", "Hospital", 8_000, "hospital", "beds", 1, 1),
        item("hosp-path", "Pathology runner", "Adds one bed for faster turnaround.", "Hospital", 6_000, "hospital", "beds", 1, 1),
        item("hosp-short", "Short-stay beds", "Adds three short-stay beds.", "Hospital", 30_000, "hospital", "beds", 3, 3)
    ]

    static let community: [ServiceItem] = [
        item("com-beach", "Beach tent", "A St John WA tent on the foreshore. Slightly faster travel.", "Community", 3_500, "community", "travel", 1, 0.01),
        item("com-school", "School first aid", "First aid cover for Geraldton schools.", "Community", 2_800, "community", "care", 1, 1),
        item("com-aged", "Aged-care liaison", "A link with local aged-care homes.", "Community", 3_200, "community", "care", 1, 1.2),
        item("com-farm", "Farm response", "Farm-gate markers for rural calls.", "Community", 4_000, "community", "travel", 1, 0.012),
        item("com-highway", "Highway markers", "Markers on the North West Coastal Highway.", "Community", 4_500, "community", "travel", 1, 0.012),
        item("com-night", "Night lighting", "Yard lighting so night turnout is easier.", "Community", 2_200, "community", "fatigue", 1, 0.02),
        item("com-hydration", "Hydration plan", "Crews fatigue more slowly in the heat.", "Community", 1_600, "community", "fatigue", 1, 0.015),
        item("com-heat", "Heat plan", "A heat plan for the foreshore.", "Community", 1_800, "community", "fatigue", 1, 0.015),
        item("com-storm", "Storm plan", "A storm plan for the depot.", "Community", 2_000, "community", "care", 1, 0.8),
        item("com-driver", "Volunteer drivers", "Extra drivers for non-urgent moves.", "Community", 5_000, "community", "travel", 1, 0.015),
        item("com-aed", "Public AED", "An AED cabinet on Marine Terrace.", "Community", 2_400, "community", "care", 1, 1.4),
        item("com-event", "Event standby", "A booked standby for town events.", "Community", 3_000, "community", "travel", 1, 0.01)
    ]

    static var all: [ServiceItem] {
        restocks + treatments + posts + courses + workshop + hospital + community
    }
}

extension GameStore {
    func performService(_ id: String) {
        guard let item = ServiceCatalog.orders.first(where: { $0.id == id }) else { return }
        if item.kind != "restock" && item.kind != "workshop" && item.kind != "hospital" && state.serviceDone.contains(item.id) {
            state.serviceNote = "\(item.title) is already in place."
            poke()
            return
        }
        guard state.money >= item.cost else {
            state.serviceNote = "Not enough budget for \(item.title)."
            radio("DISPATCH \(state.serviceNote)", kind: "sys")
            poke()
            return
        }
        postLedger(item.title, -item.cost)
        switch item.kind {
        case "restock":
            state.cupboard[item.key, default: 0] += item.amount
            state.serviceNote = "\(item.title): \(state.cupboard[item.key] ?? 0) in the cupboard."
        case "post":
            state.stations.append(Station(id: uid("stn"), name: item.title, coordinate: Coordinate(latitude: item.latitude, longitude: item.longitude)))
            state.serviceDone.append(item.id)
            state.serviceNote = "\(item.title) standby point is open."
        case "course":
            for index in state.crew.indices where state.crew[index].hired {
                state.crew[index].skill = min(99, state.crew[index].skill + item.magnitude)
            }
            state.serviceDone.append(item.id)
            state.serviceNote = "\(item.title) is complete."
        case "workshop":
            applyWorkshop(item)
            state.serviceNote = "\(item.title) is done."
        case "hospital":
            applyHospital(item)
            state.serviceNote = "\(item.title) is in place."
        case "community":
            applyCommunity(item)
            state.serviceDone.append(item.id)
            state.serviceNote = "\(item.title) is running."
        default:
            state.serviceNote = "\(item.title) was not recognised."
        }
        radio("DISPATCH \(state.serviceNote)", kind: "tx")
        poke()
    }

    func giveCare(_ callId: String, _ itemId: String) {
        guard let item = ServiceCatalog.treatments.first(where: { $0.id == itemId }),
              let index = state.incidents.firstIndex(where: { $0.id == callId }) else { return }
        if state.incidents[index].careGiven.contains(item.id) {
            state.serviceNote = "\(item.title) has already been given."
            poke()
            return
        }
        let held = state.cupboard[item.key, default: 0]
        guard held > 0 else {
            state.serviceNote = "No \(item.title.lowercased()) in the cupboard."
            radio("DISPATCH \(state.serviceNote)", kind: "sys")
            poke()
            return
        }
        state.cupboard[item.key] = held - 1
        state.incidents[index].careGiven.append(item.id)
        state.incidents[index].careBonus += item.magnitude
        state.serviceNote = "\(item.title) given on \(state.incidents[index].number)."
        radio("\(state.incidents[index].number) \(item.title.lowercased()) given.", kind: "rx")
        poke()
    }

    private func applyWorkshop(_ item: ServiceItem) {
        switch item.key {
        case "fuel":
            for index in state.vehicles.indices {
                state.vehicles[index].fuel = min(100, state.vehicles[index].fuel + item.magnitude)
            }
        case "condition":
            for index in state.vehicles.indices {
                state.vehicles[index].condition = min(100, state.vehicles[index].condition + item.magnitude)
            }
        case "care":
            state.careGear += item.magnitude
        case "travel":
            state.travelAid += item.magnitude
        default:
            break
        }
    }

    private func applyHospital(_ item: ServiceItem) {
        if item.key == "clear" {
            for index in state.hospitals.indices {
                state.hospitals[index].diversion = false
            }
            return
        }
        for index in state.hospitals.indices {
            state.hospitals[index].beds += item.amount
        }
    }

    private func applyCommunity(_ item: ServiceItem) {
        switch item.key {
        case "travel": state.travelAid += item.magnitude
        case "fatigue": state.fatigueCut += item.magnitude
        default: state.careGear += item.magnitude
        }
    }
}
