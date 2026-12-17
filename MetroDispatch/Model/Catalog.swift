import Foundation

enum Catalog {
    static let firstNames = [
        "Avery", "Blair", "Casey", "Drew", "Eden", "Frankie", "Gray", "Harper",
        "Indigo", "Jules", "Kai", "Logan", "Marlow", "Nico", "Oakley", "Parker",
        "Quinn", "Reese", "Sage", "Taylor", "Uma", "Val", "Winter", "Yuri"
    ]
    static let lastNames = [
        "Adler", "Brooks", "Cho", "Daley", "Ellis", "Farooq", "Garcia", "Hassan",
        "Ibarra", "Jensen", "Khan", "Lange", "Moreau", "Nguyen", "Okada", "Patel",
        "Rahman", "Silva", "Tran", "Ueda", "Voss", "Walsh", "Yilmaz", "Zhou"
    ]

    static func personName() -> String {
        let first = firstNames.randomElement() ?? "Avery"
        let last = lastNames.randomElement() ?? "Brooks"
        return "\(first) \(last)"
    }

    struct CallTemplate {
        var type: String
        var priority: Priority
        var transport: Double
        var sceneSeconds: Double
        var line: String
    }

    static let calls: [CallTemplate] = [
        CallTemplate(type: "Suicidal patient", priority: .p1, transport: 0.7, sceneSeconds: 90, line: "The caller is talking about ending their life. They are conscious."),
        CallTemplate(type: "Violent patient", priority: .p1, transport: 0.6, sceneSeconds: 80, line: "A person is threatening people on scene. The caller is at a safe distance."),
        CallTemplate(type: "Cardiac arrest", priority: .p1, transport: 0.7, sceneSeconds: 80, line: "Not responding. A person nearby has started chest compressions."),
        CallTemplate(type: "Palliative care", priority: .p3, transport: 0.2, sceneSeconds: 50, line: "Expected decline at home. The family doctor can certify if needed."),
        CallTemplate(type: "Breathing problem", priority: .p1, transport: 0.88, sceneSeconds: 65, line: "Working hard to breathe, able to speak in short phrases."),
        CallTemplate(type: "Collapse", priority: .p1, transport: 0.9, sceneSeconds: 60, line: "Collapsed, now breathing, not fully awake."),
        CallTemplate(type: "Suspected stroke", priority: .p1, transport: 0.95, sceneSeconds: 55, line: "Face droop and slurred speech, started suddenly."),
        CallTemplate(type: "Seizure", priority: .p2, transport: 0.7, sceneSeconds: 80, line: "A seizure has stopped. The person is breathing and drowsy."),
        CallTemplate(type: "MVA casualty", priority: .p1, transport: 0.85, sceneSeconds: 90, line: "Two vehicles, one person still in a car, conscious and talking."),
        CallTemplate(type: "Overdose", priority: .p1, transport: 0.8, sceneSeconds: 60, line: "Drowsy after taking tablets. Breathing, and a packet is nearby."),
        CallTemplate(type: "Inter-hospital transfer", priority: .p2, transport: 0.98, sceneSeconds: 40, line: "The ward is ready to send a patient to a higher emergency department."),
        CallTemplate(type: "Allergic reaction", priority: .p2, transport: 0.75, sceneSeconds: 60, line: "Swelling and a rash after eating. Breathing is noisy but present."),
        CallTemplate(type: "Diabetic problem", priority: .p2, transport: 0.6, sceneSeconds: 70, line: "Known diabetes, confused, a sweet drink is being tried."),
        CallTemplate(type: "Fall with injury", priority: .p2, transport: 0.66, sceneSeconds: 85, line: "Fell from standing, hip pain, unable to get up."),
        CallTemplate(type: "Bleeding", priority: .p2, transport: 0.72, sceneSeconds: 70, line: "A cut is bleeding. The caller has firm pressure on it."),
        CallTemplate(type: "Abdominal pain", priority: .p3, transport: 0.55, sceneSeconds: 75, line: "Strong stomach pain since this morning, no collapse."),
        CallTemplate(type: "Labour", priority: .p1, transport: 0.96, sceneSeconds: 50, line: "Contractions are close. This is not a planned home birth."),
        CallTemplate(type: "Poisoning concern", priority: .p1, transport: 0.8, sceneSeconds: 60, line: "Drowsy after taking tablets. Breathing, and a packet is nearby."),
        CallTemplate(type: "Behavioural crisis", priority: .p3, transport: 0.4, sceneSeconds: 90, line: "Very distressed, talking, and not injured. A friend is with them."),
        CallTemplate(type: "Minor injury", priority: .p4, transport: 0.25, sceneSeconds: 60, line: "A twisted ankle after a stumble. They can speak normally."),
        CallTemplate(type: "Unwell, non-urgent", priority: .p4, transport: 0.35, sceneSeconds: 70, line: "Fever and weakness for two days. They are awake and drinking."),
        CallTemplate(type: "Lift assist", priority: .p4, transport: 0.15, sceneSeconds: 50, line: "A person has slipped to the floor, unhurt, and needs help up."),
        CallTemplate(type: "Fatal road crash", priority: .p1, transport: 0, sceneSeconds: 180, line: "A driver is not breathing after a high-speed crash. Bystanders cannot find a pulse."),
        CallTemplate(type: "Fatal drowning", priority: .p1, transport: 0, sceneSeconds: 160, line: "Pulled from the water at the foreshore. Not breathing."),
        CallTemplate(type: "Non-survivable cardiac arrest", priority: .p1, transport: 0, sceneSeconds: 150, line: "Unresponsive for a long time. No signs of life."),
        CallTemplate(type: "Deceased on arrival", priority: .p1, transport: 0, sceneSeconds: 140, line: "The caller found the person cold and not breathing."),
        CallTemplate(type: "Fatal industrial incident", priority: .p1, transport: 0, sceneSeconds: 170, line: "A worker is trapped and not breathing after machinery failed."),
        CallTemplate(type: "Fatal farm incident", priority: .p1, transport: 0, sceneSeconds: 170, line: "A person is not breathing after a farm vehicle rollover.")
    ]

    static func revenue(priority: Priority, transported: Bool) -> Double {
        switch priority {
        case .p1: return transported ? 2400 : 900
        case .p2: return transported ? 1600 : 620
        case .p3: return transported ? 980 : 380
        case .p4: return transported ? 420 : 180
        }
    }

    static let poiQueries: [(query: String, kind: String)] = [
        ("cafe", "cafe"),
        ("school", "school"),
        ("pharmacy", "pharmacy"),
        ("restaurant", "restaurant"),
        ("clinic", "clinic"),
        ("library", "library")
    ]
}
