import SwiftUI

struct ServiceScreen: View {
    @EnvironmentObject private var game: GameStore
    @State private var query = ""

    private let groups = ["Cupboard", "Posts", "Training", "Workshop", "Hospital", "Community"]

    var body: some View {
        let items = ServiceCatalog.orders.filter { item in
            query.isEmpty
                || item.title.localizedCaseInsensitiveContains(query)
                || item.detail.localizedCaseInsensitiveContains(query)
        }
        List {
            if !game.state.serviceNote.isEmpty {
                Section {
                    Text(game.state.serviceNote)
                }
            }
            Section {
                LabeledContent("Balance", value: GameClock.money(game.state.money))
                LabeledContent("Cupboard lines", value: "\(game.state.cupboard.count)")
            }
            ForEach(groups, id: \.self) { group in
                let rows = items.filter { $0.group == group }
                if !rows.isEmpty {
                    Section(group) {
                        ForEach(rows) { item in
                            serviceRow(item)
                        }
                    }
                }
            }
        }
        .searchable(text: $query, prompt: "Search the service")
        .navigationTitle("Service")
    }

    private func serviceRow(_ item: ServiceItem) -> some View {
        let once = item.kind == "post" || item.kind == "course" || item.kind == "community"
        let done = once && game.state.serviceDone.contains(item.id)
        return Button {
            game.performService(item.id)
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(done ? "\(item.title) · done" : item.title)
                    .font(.headline)
                    .foregroundStyle(.primary)
                Text("\(item.detail) \(GameClock.money(item.cost))")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .buttonStyle(.plain)
        .disabled(done)
    }
}
