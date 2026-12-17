import SwiftUI
import UIKit

struct ThemePalette {
    var name: String
    var bg: Color
    var card: Color
    var accent: Color
    var danger: Color
    var ok: Color
    var glass: Color
}

enum ThemeStore {
    static var index = 0
    static var palette: ThemePalette { ThemeCatalog.palette(for: index) }
}

enum ThemeCatalog {
    static func palette(for index: Int) -> ThemePalette {
        let count = max(1, EMSCopy.themes.count)
        let wrapped = ((index % count) + count) % count
        let name = EMSCopy.themes[wrapped]
        if wrapped == 0 {
            return ThemePalette(
                name: name,
                bg: Color(red: 0.012, green: 0.012, blue: 0.014),
                card: Color(red: 0.09, green: 0.09, blue: 0.098),
                accent: Color(red: 0.96, green: 0.66, blue: 0.16),
                danger: Color(red: 0.96, green: 0.27, blue: 0.30),
                ok: Color(red: 0.18, green: 0.78, blue: 0.44),
                glass: Color(red: 0.96, green: 0.66, blue: 0.16)
            )
        }
        let hue = Double(wrapped) / Double(count)
        return ThemePalette(
            name: name,
            bg: Color(hue: hue, saturation: 0.45, brightness: 0.08),
            card: Color(hue: hue, saturation: 0.35, brightness: 0.16),
            accent: Color(hue: hue, saturation: 0.72, brightness: 0.95),
            danger: Color(hue: (hue + 0.08).truncatingRemainder(dividingBy: 1), saturation: 0.75, brightness: 0.9),
            ok: Color(hue: (hue + 0.35).truncatingRemainder(dividingBy: 1), saturation: 0.6, brightness: 0.8),
            glass: Color(hue: hue, saturation: 0.55, brightness: 0.9)
        )
    }
}

enum ConsoleColor {
    static var bg: Color { Color(.systemGroupedBackground) }
    static var panel: Color { Color(.secondarySystemGroupedBackground) }
    static var card: Color { Color(.secondarySystemGroupedBackground) }
    static var line: Color { Color(.separator) }
    static var amber: Color { ThemeStore.palette.accent }
    static var accent: Color { ThemeStore.palette.accent }
    static var gold: Color { ThemeStore.palette.accent }
    /// Accent darkened in light mode so it stays readable as text on white rows.
    static var readableAccent: Color {
        Color(uiColor: UIColor { traits in
            let base = UIColor(ThemeStore.palette.accent)
            guard traits.userInterfaceStyle == .light else { return base }
            var hue: CGFloat = 0, saturation: CGFloat = 0, brightness: CGFloat = 0, alpha: CGFloat = 0
            guard base.getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha) else { return base }
            return UIColor(hue: hue, saturation: min(1, max(saturation, 0.75)), brightness: min(brightness, 0.46), alpha: alpha)
        })
    }
    static var gloss: Color { Color.primary.opacity(0.8) }
    static var teal: Color { Color(.systemGreen) }
    static var muted: Color { Color.secondary }
    static var danger: Color { Color(.systemRed) }
    static var ok: Color { Color(.systemGreen) }
    static var unitBlue: Color { Color(.systemBlue) }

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

private struct SurfaceGlass: ViewModifier {
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        #if compiler(>=6.2)
        if #available(iOS 26, *) {
            content.glassEffect(.regular.tint(ThemeStore.palette.glass.opacity(0.4)), in: shape)
        } else {
            content.background(.ultraThinMaterial, in: shape)
        }
        #else
        content.background(.ultraThinMaterial, in: shape)
        #endif
    }
}

private struct GlassGroup: ViewModifier {
    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26, *) {
            GlassEffectContainer { content }
        } else {
            content
        }
        #else
        content
        #endif
    }
}

extension View {
    func commandCard() -> some View {
        background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    func keyGlass() -> some View {
        modifier(SurfaceGlass())
    }

    func glassGroup() -> some View {
        modifier(GlassGroup())
    }

    func goldRule() -> some View {
        overlay(alignment: .top) {
            Rectangle()
                .fill(ConsoleColor.amber)
                .frame(height: 2)
                .padding(.horizontal, 14)
        }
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
                .overlay(Circle().stroke(Color.secondary.opacity(0.35), lineWidth: 1))
                .shadow(color: ConsoleColor.accent.opacity(0.85), radius: mark * 0.18)
            if showsTitle {
                VStack(alignment: .leading, spacing: 0) {
                    Text("PSCORE")
                        .font(.system(size: max(13, mark * 0.42), weight: .heavy, design: .rounded))
                        .tracking(1.4)
                    Text("EMS")
                        .font(.system(size: max(10, mark * 0.28), weight: .semibold, design: .rounded))
                        .foregroundColor(ConsoleColor.readableAccent)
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
                        .background(on ? ConsoleColor.accent : Color(.tertiarySystemFill))
                        .foregroundColor(on ? .white : .primary)
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(on ? Color.white.opacity(0.35) : Color.secondary.opacity(0.25)))
                }
            }
        }
    }
}

enum Desk: Hashable {
    case dispatch, radio, search, reports, tools, fleet
}

enum MapFocus: String, CaseIterable, Identifiable {
    case all, incidents, units, stations
    var id: String { rawValue }
    var label: String {
        switch self {
        case .all: return "All"
        case .incidents: return "Incidents"
        case .units: return "Ambulances"
        case .stations: return "Stations"
        }
    }
}

enum ServiceRegion: String, CaseIterable, Identifiable {
    case geraldton, midwest
    var id: String { rawValue }
    var label: String {
        switch self {
        case .geraldton: return "Geraldton"
        case .midwest: return "Mid West"
        }
    }
    var symbol: String { "cross.case.fill" }
    var tint: Color { ConsoleColor.ok }
}

enum DeskRole: String, CaseIterable, Identifiable {
    case callTaker, dispatcher, clinical, fleet, command
    var id: String { rawValue }
    var title: String {
        switch self {
        case .callTaker: return "Call Taker"
        case .dispatcher: return "Dispatcher"
        case .clinical: return "Clinical Hub"
        case .fleet: return "Fleet & Logistics"
        case .command: return "Station Command"
        }
    }
    var detail: String {
        switch self {
        case .callTaker: return "Answer 000 calls and confirm the address."
        case .dispatcher: return "Task ambulances and watch the board."
        case .clinical: return "Care pathways and triage advice."
        case .fleet: return "Vehicles, stations, and supply."
        case .command: return "Watch command for the Geraldton desk."
        }
    }
    var symbol: String {
        switch self {
        case .callTaker: return "phone.fill"
        case .dispatcher: return "antenna.radiowaves.left.and.right"
        case .clinical: return "waveform.path.ecg"
        case .fleet: return "cross.case.fill"
        case .command: return "building.2.fill"
        }
    }
    var tint: Color {
        switch self {
        case .callTaker: return ConsoleColor.amber
        case .dispatcher: return ConsoleColor.danger
        case .clinical: return Color(red: 0.85, green: 0.35, blue: 0.55)
        case .fleet: return ConsoleColor.ok
        case .command: return ConsoleColor.unitBlue
        }
    }
}

enum Geraldton {
    static let coordinate = Coordinate(latitude: -28.7786, longitude: 114.6146)
}
