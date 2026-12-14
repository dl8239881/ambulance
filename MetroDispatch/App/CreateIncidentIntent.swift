import AppIntents

struct CreateIncidentIntent: AppIntent {
    static var title: LocalizedStringResource = "Create Incident"
    static var description = IntentDescription("Create a fictional incident on the PSCore EMS board.")
    static var openAppWhenRun = true

    func perform() async throws -> some IntentResult {
        await MainActor.run {
            GameStore.shared.createManualIncident()
        }
        return .result()
    }
}

struct PSCoreEMSShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: CreateIncidentIntent(),
            phrases: ["Create an incident in \(.applicationName)"]
        )
    }
}
