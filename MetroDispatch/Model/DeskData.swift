import SwiftUI

enum EMSCopy {
    static func priorityName(_ priority: Priority, emergency: Bool) -> String {
        if emergency { return "Emergency" }
        switch priority {
        case .p1: return "Critical"
        case .p2: return "Priority 1"
        case .p3: return "Priority 2"
        case .p4: return "Non-critical"
        }
    }

    static func priorityTint(_ priority: Priority, emergency: Bool) -> Color {
        if emergency || priority == .p1 { return ConsoleColor.danger }
        if priority == .p4 { return ConsoleColor.ok }
        return ConsoleColor.readableAccent
    }

    static func category(_ type: String) -> String {
        let key = type.lowercased()
        if key.contains("chest") || key.contains("cardiac") { return "Cardiac" }
        if key.contains("breath") || key.contains("airway") { return "Respiratory" }
        if key.contains("stroke") || key.contains("seizure") || key.contains("diabetic") { return "Medical" }
        if key.contains("crash") || key.contains("fall") || key.contains("bleed") || key.contains("injur") { return "Trauma" }
        if key.contains("labour") || key.contains("obstetric") { return "Obstetric" }
        if key.contains("behaviour") { return "Mental health" }
        return "General care"
    }

    static func pathway(_ type: String) -> String {
        "\(category(type)) pathway"
    }

    static func symbol(for priority: Priority, emergency: Bool) -> String {
        if emergency || priority == .p1 { return "exclamationmark.triangle.fill" }
        if priority == .p4 { return "checkmark.circle.fill" }
        return "exclamationmark.circle.fill"
    }

    static let themes: [String] = {
        var names = ["Night City"]
        let extra = ["Amber Watch", "Harbour", "Range", "Station", "Night Shift", "Blackwater", "Gold Mile", "Signal", "West End", "Champion Bay", "Mullewa", "Dongara", "Northampton", "Kalbarri", "Greenough", "Abrolhos", "Chapman", "Irwin", "Yuna", "Nabawa"]
        var index = 0
        while names.count < 115 {
            names.append("\(extra[index % extra.count]) \(names.count)")
            index += 1
        }
        return names
    }()
}

struct RegistryRecord: Identifiable, Hashable {
    var id: String
    var name: String
    var kind: String
    var detail: String
    var tint: Int

    static func build() -> [RegistryRecord] {
        var rng = SplitMix(state: 0xC0FFEE)
        var rows: [RegistryRecord] = []
        for index in 0..<320 {
            let name = "\(Catalog.firstNames[Int(rng.next() % UInt64(Catalog.firstNames.count))]) \(Catalog.lastNames[Int(rng.next() % UInt64(Catalog.lastNames.count))])"
            let day = Int(rng.next() % 27) + 1
            let month = Int(rng.next() % 12) + 1
            let year = 1958 + Int(rng.next() % 45)
            let phone = String(format: "04%02d %03d %03d", Int(rng.next() % 90), Int(rng.next() % 900), Int(rng.next() % 900))
            rows.append(RegistryRecord(
                id: "p-\(index)",
                name: name,
                kind: "Person",
                detail: String(format: "DOB %02d/%02d/%d • %@", day, month, year, phone),
                tint: Int(rng.next() % 5)
            ))
        }
        let streets = ["Marine Terrace", "Cathedral Avenue", "Brand Highway", "George Road", "Durlacher Street", "Shenton Street", "North West Coastal Highway", "Place Road"]
        for index in 0..<100 {
            let plate = "1\(letter(rng.next()))\(letter(rng.next()))\(letter(rng.next()))\(String(format: "%03d", Int(rng.next() % 900)))"
            rows.append(RegistryRecord(
                id: "v-\(index)",
                name: plate,
                kind: "Vehicle",
                detail: "Geraldton • \(streets[Int(rng.next() % UInt64(streets.count))])",
                tint: Int(rng.next() % 5)
            ))
        }
        for index in 0..<80 {
            let street = streets[Int(rng.next() % UInt64(streets.count))]
            rows.append(RegistryRecord(
                id: "l-\(index)",
                name: "\(Int(rng.next() % 180) + 1) \(street)",
                kind: "Location",
                detail: "Geraldton WA",
                tint: Int(rng.next() % 5)
            ))
        }
        return rows
    }

    private static func letter(_ value: UInt64) -> String {
        String(UnicodeScalar(65 + UInt32(value % 26))!)
    }
}

struct CareProtocol: Identifiable, Hashable {
    var id: String
    var name: String
    var summary: String
    var category: String
    var symbol: String
    var tint: Color
    var pathway: Bool
    var target: String = "Priority 2"
}

enum ProtocolLibrary {
    static let entries: [CareProtocol] = [
        CareProtocol(id: "vod", name: "Verification of death", summary: "Confirm life extinct, record the time, and decide if the death is reportable.", category: "Coronial", symbol: "clock.fill", tint: ConsoleColor.muted, pathway: true, target: "Priority 2"),
        CareProtocol(id: "cor", name: "Coronial reporting", summary: "Notify the coroner for sudden, accidental, or uncertified deaths. Stay until handover.", category: "Coronial", symbol: "doc.text.fill", tint: ConsoleColor.amber, pathway: true, target: "Priority 2"),
        CareProtocol(id: "br", name: "Breathing problem", summary: "Posture, oxygen if hypoxic, and a calm count of the rate.", category: "Respiratory", symbol: "lungs.fill", tint: ConsoleColor.unitBlue, pathway: true),
        CareProtocol(id: "st", name: "Suspected stroke", summary: "Face, arm, speech, and time. Transport without delay.", category: "Medical", symbol: "brain.head.profile", tint: Color(red: 0.72, green: 0.45, blue: 1), pathway: true),
        CareProtocol(id: "sz", name: "Seizure", summary: "Protect the head, time the event, and check the airway after.", category: "Medical", symbol: "bolt.fill", tint: ConsoleColor.amber, pathway: true),
        CareProtocol(id: "rc", name: "Road crash", summary: "Scene safety, c-spine care, and one patient per crew.", category: "Trauma", symbol: "car.fill", tint: ConsoleColor.amber, pathway: true),
        CareProtocol(id: "bl", name: "Bleeding", summary: "Direct pressure, then a dressing. Recheck the pulse.", category: "Trauma", symbol: "drop.fill", tint: ConsoleColor.danger, pathway: false),
        CareProtocol(id: "fa", name: "Fall with injury", summary: "Hip and spine check before any move.", category: "Trauma", symbol: "figure.fall", tint: ConsoleColor.amber, pathway: true),
        CareProtocol(id: "al", name: "Allergic reaction", summary: "Remove the trigger. Watch the airway. Prepare transport.", category: "Medical", symbol: "allergens", tint: ConsoleColor.ok, pathway: true),
        CareProtocol(id: "di", name: "Diabetic problem", summary: "Glucose check when safe, and a sweet drink only if awake.", category: "Medical", symbol: "cross.vial.fill", tint: ConsoleColor.unitBlue, pathway: false),
        CareProtocol(id: "lb", name: "Labour", summary: "Time contractions. Transport if birth is not immediate.", category: "Obstetric", symbol: "figure.and.child.holdinghands", tint: Color(red: 0.95, green: 0.45, blue: 0.7), pathway: true),
        CareProtocol(id: "po", name: "Poisoning concern", summary: "What, when, and how much. Keep the packet with the patient.", category: "Medical", symbol: "exclamationmark.triangle.fill", tint: ConsoleColor.danger, pathway: true),
        CareProtocol(id: "bh", name: "Behavioural crisis", summary: "Quiet space, one voice, and a safety check of the room.", category: "Mental health", symbol: "brain", tint: Color(red: 0.55, green: 0.7, blue: 1), pathway: true),
        CareProtocol(id: "ab", name: "Abdominal pain", summary: "Pain score, last meal, and tenderness before moving.", category: "Medical", symbol: "waveform.path.ecg", tint: ConsoleColor.amber, pathway: false),
        CareProtocol(id: "mi", name: "Minor injury", summary: "Wound care and a walking check. Transport if they cannot bear weight.", category: "Trauma", symbol: "bandage.fill", tint: ConsoleColor.ok, pathway: false),
        CareProtocol(id: "un", name: "Unwell, non-urgent", summary: "Vitals, fluids, and a plan if they stay at home.", category: "General care", symbol: "thermometer.medium", tint: ConsoleColor.muted, pathway: false),
        CareProtocol(id: "lf", name: "Lift assist", summary: "Check for injury before the lift. Two people minimum.", category: "General care", symbol: "figure.stand", tint: ConsoleColor.unitBlue, pathway: false),
        CareProtocol(id: "ht", name: "Heat illness", summary: "Shade, cooling, and fluids if they are fully awake.", category: "Environmental", symbol: "sun.max.fill", tint: ConsoleColor.amber, pathway: true),
        CareProtocol(id: "an", name: "Anaphylaxis watch", summary: "Repeat observations every few minutes on the way in.", category: "Respiratory", symbol: "allergens", tint: ConsoleColor.danger, pathway: true)
    ]

    static var categories: Int { Set(entries.map(\.category)).count }
    static var pathways: Int { entries.filter(\.pathway).count }
}

struct SplitMix {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}
