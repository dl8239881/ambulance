import SwiftUI

enum ConsoleColor {
    static let bg = Color(red: 0.015, green: 0.01, blue: 0.02)
    static let panel = Color(red: 0.07, green: 0.03, blue: 0.05)
    static let line = Color(white: 0.18)
    static let accent = Color(red: 1, green: 0.16, blue: 0.28)
    static let gold = accent
    static let gloss = Color(red: 0.86, green: 0.78, blue: 0.96)
    static let teal = gloss
    static let muted = Color(red: 0.64, green: 0.58, blue: 0.64)
    static let danger = Color(red: 1, green: 0.32, blue: 0.38)

    static func priority(_ priority: Priority) -> Color {
        switch priority {
        case .p1: return Color(red: 1, green: 0.22, blue: 0.3)
        case .p2: return Color(red: 1, green: 0.48, blue: 0.18)
        case .p3: return Color(red: 1, green: 0.78, blue: 0.42)
        case .p4: return Color(red: 0.72, green: 0.78, blue: 1)
        }
    }

    static func status(_ status: UnitStatus) -> Color {
        switch status {
        case .available: return Color(red: 0.28, green: 0.86, blue: 0.52)
        case .enroute: return Color(red: 0.45, green: 0.62, blue: 1)
        case .onscene: return Color(red: 1, green: 0.62, blue: 0.18)
        case .transporting: return Color(red: 0.78, green: 0.48, blue: 1)
        case .athospital: return Color(red: 0.45, green: 0.9, blue: 0.95)
        case .returning: return Color(red: 0.72, green: 0.66, blue: 0.78)
        case .meal: return Color(red: 0.96, green: 0.73, blue: 0.26)
        case .maintenance, .outfuel: return danger
        case .offduty: return Color(red: 0.42, green: 0.4, blue: 0.48)
        }
    }
}

extension View {
    func commandCard() -> some View {
        background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.16),
                            Color(red: 0.16, green: 0.05, blue: 0.08).opacity(0.95),
                            Color.black.opacity(0.72)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: [Color.white.opacity(0.55), ConsoleColor.accent.opacity(0.9), Color.white.opacity(0.08)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1
                )
        )
        .shadow(color: ConsoleColor.accent.opacity(0.22), radius: 10, y: 4)
    }
}

struct PSWordmark: View {
    var mark: CGFloat = 36
    var showsTitle = true

    var body: some View {
        HStack(spacing: 8) {
            Image("PSMark")
                .resizable()
                .scaledToFill()
                .frame(width: mark, height: mark)
                .clipShape(Circle())
                .overlay(Circle().stroke(Color.white.opacity(0.35), lineWidth: 1))
                .shadow(color: ConsoleColor.accent.opacity(0.85), radius: mark * 0.18)
            if showsTitle {
                VStack(alignment: .leading, spacing: 0) {
                    Text("PSCORE")
                        .font(.system(size: max(13, mark * 0.42), weight: .heavy, design: .rounded))
                        .tracking(1.4)
                    Text("EMS")
                        .font(.system(size: max(10, mark * 0.28), weight: .semibold, design: .rounded))
                        .foregroundColor(ConsoleColor.accent)
                        .tracking(3)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("PSCore EMS")
    }
}

struct WorkflowRail: View {
    var status: CallStatus

    private let steps: [(Int, String)] = [
        (1, "Dispatched"),
        (2, "En route"),
        (3, "On scene"),
        (4, "Transport"),
        (5, "Returning"),
        (6, "Resolved"),
        (7, "Archived")
    ]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(steps, id: \.1) { step in
                    let on = status.rank >= step.0
                    Text(step.1)
                        .font(.system(size: 11, weight: .semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .background(on ? ConsoleColor.accent : Color.white.opacity(0.06))
                        .foregroundColor(on ? .white : ConsoleColor.muted)
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(on ? Color.white.opacity(0.35) : Color.white.opacity(0.08)))
                }
            }
        }
    }
}

enum Desk: Hashable {
    case incidents, units, dispatch, map, alerts, settings
}
