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
            LiveBanner(state: context.state)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: context.state.symbol)
                        .foregroundStyle(Self.tint(context.state))
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(context.state.badge)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(Self.tint(context.state))
                }
                DynamicIslandExpandedRegion(.bottom) {
                    LiveBanner(state: context.state)
                }
            } compactLeading: {
                Image(systemName: context.state.symbol)
                    .foregroundStyle(Self.tint(context.state))
            } compactTrailing: {
                Text(context.state.badge)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Self.tint(context.state))
            } minimal: {
                HStack(spacing: 2) {
                    Image(systemName: context.state.symbol)
                    Text(context.state.badge).font(.caption2.weight(.bold))
                }
                .foregroundStyle(Self.tint(context.state))
            }
        }
    }

    private static func tint(_ state: DispatchAttributes.ContentState) -> Color {
        if state.fatal || state.badge == "FATAL" || state.badge == "P1" { return .red }
        if state.badge == "P2" { return .orange }
        return Color(red: 0.86, green: 0.62, blue: 0.12)
    }
}

private struct LiveBanner: View {
    var state: DispatchAttributes.ContentState

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: state.symbol)
                .font(.title3)
                .foregroundStyle(state.fatal ? Color.red : Color.orange)
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(state.badge).font(.headline.weight(.bold))
                    Text(state.incidentType).font(.headline).lineLimit(1)
                }
                Text(state.address).font(.subheadline).lineLimit(1)
                Text(state.unit).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                Text(timerInterval: state.startedAt...Date.distantFuture, countsDown: false)
                    .font(.caption.monospacedDigit())
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
    }
}
