import ActivityKit
import SwiftUI
import WidgetKit

@main
struct MetroWidgets: WidgetBundle {
    var body: some Widget {
        StatusWidget()
        DispatchLiveActivity()
    }
}

struct StatusEntry: TimelineEntry {
    let date: Date
    let board: BoardSnapshot
}

struct StatusProvider: TimelineProvider {
    func placeholder(in context: Context) -> StatusEntry {
        StatusEntry(date: Date(), board: .empty)
    }

    func getSnapshot(in context: Context, completion: @escaping (StatusEntry) -> Void) {
        completion(StatusEntry(date: Date(), board: BoardStore.load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<StatusEntry>) -> Void) {
        let entry = StatusEntry(date: Date(), board: BoardStore.load())
        let next = Calendar.current.date(byAdding: .minute, value: 15, to: Date()) ?? Date().addingTimeInterval(900)
        completion(Timeline(entries: [entry], policy: .after(next)))
    }
}

struct StatusWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "PSCoreStatus", provider: StatusProvider()) { entry in
            StatusView(entry: entry)
        }
        .configurationDisplayName("PSCore EMS")
        .description("Waiting calls and the unit on the highest priority job.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}

struct StatusView: View {
    var entry: StatusEntry

    var body: some View {
        ZStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("PSCORE")
                    .font(.caption2.weight(.heavy))
                    .foregroundColor(Color(red: 1, green: 0.22, blue: 0.32))
                Text(entry.board.top.priority)
                    .font(.headline)
                    .foregroundColor(Color(red: 1, green: 0.22, blue: 0.32))
                Text(entry.board.top.title)
                    .font(.subheadline)
                    .lineLimit(1)
                Text(entry.board.top.detail)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(2)
                Text("\(entry.board.pending.count) waiting")
                    .font(.caption2)
                    .foregroundColor(Color(red: 0.86, green: 0.78, blue: 0.96))
            }
            .padding(8)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
        .modifier(WidgetChrome())
    }
}

private struct WidgetChrome: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 17.0, *) {
            content.containerBackground(Color(red: 0.02, green: 0.01, blue: 0.02), for: .widget)
        } else {
            content.background(Color(red: 0.02, green: 0.01, blue: 0.02))
        }
    }
}

struct DispatchLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: DispatchAttributes.self) { context in
            HStack {
                Text(context.state.priority)
                    .font(.headline)
                    .foregroundColor(Color(red: 1, green: 0.22, blue: 0.32))
                VStack(alignment: .leading) {
                    Text(context.state.title).font(.headline).lineLimit(1)
                    Text(context.state.detail).font(.caption).lineLimit(2)
                }
                Spacer()
                Text(Self.eta(context.state.etaSeconds)).font(.headline.monospacedDigit())
            }
            .padding()
            .activityBackgroundTint(Color(red: 0.02, green: 0.01, blue: 0.02))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { Text(context.state.priority) }
                DynamicIslandExpandedRegion(.trailing) { Text(Self.eta(context.state.etaSeconds)) }
                DynamicIslandExpandedRegion(.bottom) {
                    Text(context.state.title)
                    Text(context.state.detail).font(.caption).lineLimit(2)
                }
            } compactLeading: {
                Text(context.state.priority)
            } compactTrailing: {
                Text(Self.eta(context.state.etaSeconds))
            } minimal: {
                Text(context.state.priority)
            }
        }
    }

    private static func eta(_ seconds: Int) -> String {
        guard seconds > 0 else { return "—" }
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}
