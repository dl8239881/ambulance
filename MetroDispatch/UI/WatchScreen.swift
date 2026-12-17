import SwiftUI

struct WatchScreen: View {
    @EnvironmentObject private var game: GameStore

    var body: some View {
        let hour = Int(game.state.simSeconds / 3600) % 24
        let factor = FieldRules.travelFactor(
            weather: game.state.field.weather,
            hour: hour,
            roadworks: game.state.field.roadUntil > game.state.simSeconds,
            standby: game.state.field.standby
        )
        List {
            Section("Conditions") {
                LabeledContent("Place", value: "Geraldton")
                LabeledContent("Time", value: GameClock.text(game.state.simSeconds))
                LabeledContent("Weather", value: game.state.field.weather)
                LabeledContent("Travel", value: String(format: "%.0f%%", factor * 100))
                if game.state.field.roadUntil > game.state.simSeconds {
                    Text(game.state.field.roadNote)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Toggle("Volunteer standby", isOn: Binding(
                    get: { game.state.field.standby },
                    set: { game.setStandby($0) }
                ))
            }
            Section("Hospitals") {
                ForEach(game.state.hospitals) { hospital in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(hospital.name).font(.headline)
                        Text("\(hospital.occupied) of \(hospital.beds) beds\(hospital.diversion ? " · diversion" : " · accepting")")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            Section("Crew") {
                ForEach(game.state.crew.filter { $0.hired && $0.onDuty }) { person in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(person.name).font(.headline)
                        Text("Fatigue \(Int(person.fatigue))\(FieldRules.needsRest(fatigue: person.fatigue) ? " · rest due" : "")")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        if let unitId = person.unitId {
                            Button("Meal break") { game.sendMeal(unitId) }
                        }
                    }
                }
            }
            Section("Recognition") {
                if game.state.field.badges.isEmpty {
                    Text("None yet. Clear a call to start.")
                        .foregroundStyle(.secondary)
                }
                ForEach(game.state.field.badges, id: \.self) { id in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(FieldRules.title(for: id)).font(.headline)
                        Text(FieldRules.badgeCatalog.first { $0.id == id }?.detail ?? "")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            Section {
                Button("Fund community post · \(GameClock.money(FieldRules.communityCost))") {
                    game.fundCommunityPost()
                }
            } footer: {
                Text("St John WA · Geraldton · MOTOSOL · AES-256")
            }
        }
        .navigationTitle("Watch")
    }
}
