import SwiftUI

struct ExpansionBrowser: View {
    @EnvironmentObject private var game: GameStore
    var title: String
    var groups: [String]
    @State private var query = ""

    var body: some View {
        let items = ExpansionCatalog.all.filter { groups.contains($0.group) && (query.isEmpty || $0.title.localizedCaseInsensitiveContains(query)) }
        List {
            if !game.state.serviceNote.isEmpty {
                Section { Text(game.state.serviceNote) }
            }
            ForEach(groups, id: \.self) { group in
                let rows = items.filter { $0.group == group }
                if !rows.isEmpty {
                    Section(group) {
                        ForEach(rows) { item in
                            Button {
                                game.performExpansion(item.id)
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.title).font(.headline).foregroundStyle(.primary)
                                    Text(item.detail).font(.subheadline).foregroundStyle(.secondary)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
        .searchable(text: $query, prompt: "Search")
        .navigationTitle(title)
    }
}

struct RadioDeskScreen: View {
    @EnvironmentObject private var game: GameStore

    var body: some View {
        ExpansionBrowser(
            title: "Channels",
            groups: ["Channels", "Scan", "Messages", "Status", "Selcall", "Volume", "Squelch", "Priority", "Blackspots", "Repeaters"]
        )
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Radio check") { _ = game.radioCheck() }
            }
        }
        .safeAreaInset(edge: .bottom) {
            VStack(alignment: .leading, spacing: 4) {
                Text(game.state.radioChannel).font(.headline)
                Text("Volume \(Int(game.state.radioVolume * 100))% · squelch \(Int(game.state.radioSquelch * 100))%")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .background(.ultraThinMaterial)
        }
    }
}

struct AdvancementScreen: View {
    var body: some View {
        ExpansionBrowser(
            title: "Advancements",
            groups: ["Research", "Presentations", "Scenarios", "Protocols", "Drills", "Gear", "Events", "Transfers"]
        )
    }
}

struct ThemeScreen: View {
    var body: some View {
        ExpansionBrowser(title: "Themes", groups: ["Themes", "Text", "Haptics"])
    }
}
