import SwiftUI

struct PTTButton: View {
    @EnvironmentObject private var game: GameStore

    var body: some View {
        Text(game.pttHeld ? "ON" : "PTT")
            .font(.system(size: 16, weight: .heavy, design: .rounded))
            .foregroundColor(game.pttHeld ? .black : .primary)
            .frame(width: 72, height: 72)
            .background(Circle().fill(game.pttHeld ? ConsoleColor.amber : Color(.secondarySystemFill)))
            .overlay(Circle().stroke(ConsoleColor.amber, lineWidth: 2))
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in game.pttDown() }
                    .onEnded { _ in game.pttUp(nil) }
            )
            .accessibilityLabel(game.pttHeld ? "Push to talk, transmitting" : "Push to talk")
    }
}

struct PanicButton: View {
    @EnvironmentObject private var game: GameStore

    var body: some View {
        Button { game.panic() } label: {
            Text("PANIC")
                .font(.system(size: 13, weight: .heavy))
                .foregroundColor(.white)
                .padding(.horizontal, 14)
                .frame(minHeight: 40)
                .background(Capsule().fill(ConsoleColor.danger))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Panic tone")
    }
}
