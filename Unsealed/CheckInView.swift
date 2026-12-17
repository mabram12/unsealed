import SwiftUI
import UIKit

struct CheckInView: View {
    @EnvironmentObject private var store: CapsuleStore
    @Environment(\.dismiss) private var dismiss
    @State private var picked: Mood?

    var body: some View {
        NavigationStack {
            ZStack {
                NightBackground()
                VStack(spacing: 26) {
                    Text("How was today?")
                        .font(.system(size: 30, weight: .bold, design: .serif))
                        .foregroundStyle(Theme.paper)
                        .padding(.top, 20)

                    HStack(spacing: 14) {
                        ForEach(Mood.allCases) { mood in
                            Button { choose(mood) } label: {
                                VStack(spacing: 8) {
                                    Text(mood.emoji).font(.system(size: 44))
                                    Text(mood.title).font(.headline).foregroundStyle(Theme.paper)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 20)
                                .background(
                                    RoundedRectangle(cornerRadius: 18)
                                        .fill(current == mood ? Theme.glow.opacity(0.25) : Theme.card)
                                        .overlay(RoundedRectangle(cornerRadius: 18)
                                            .stroke(current == mood ? Theme.glow : .clear, lineWidth: 2))
                                )
                                .scaleEffect(picked == mood ? 1.06 : 1)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    if let message = responseText {
                        Text(message)
                            .font(.subheadline)
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.white.opacity(0.75))
                            .transition(.opacity)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("LAST 14 DAYS")
                            .font(.caption.weight(.semibold))
                            .tracking(1.2)
                            .foregroundStyle(.white.opacity(0.5))
                        HStack(spacing: 6) {
                            let recent = store.recentCheckIns(days: 14)
                            ForEach(recent.indices, id: \.self) { i in
                                let day = recent[i].0
                                let mood = recent[i].1
                                VStack(spacing: 4) {
                                    Text(mood?.emoji ?? "·")
                                        .font(.system(size: 16))
                                        .frame(height: 22)
                                    Text(Self.weekday.string(from: day).prefix(1))
                                        .font(.system(size: 9))
                                        .foregroundStyle(.white.opacity(0.4))
                                }
                                .frame(maxWidth: .infinity)
                            }
                        }
                        HStack {
                            Image(systemName: "cloud.rain")
                            Text("Current rough streak: \(store.roughStreak())")
                        }
                        .font(.footnote)
                        .foregroundStyle(.white.opacity(0.6))
                    }
                    .padding(14)
                    .background(Theme.card, in: RoundedRectangle(cornerRadius: 16))

                    Text("Rough-day capsules are notes from good-day you. Log a streak of rough days and they unseal on their own.")
                        .font(.caption)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.white.opacity(0.45))
                    Spacer()
                }
                .padding(20)
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private static let weekday: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "EEE"
        return f
    }()

    private var current: Mood? { picked ?? store.todaysCheckIn?.mood }

    private var responseText: String? {
        switch current {
        case .good: return "Love that. Maybe seal a note for a rainier day?"
        case .meh: return "Logged. Tomorrow's a fresh page."
        case .rough: return "Sorry today was hard. Thanks for being honest with future you."
        case .none: return nil
        }
    }

    private func choose(_ mood: Mood) {
        UISelectionFeedbackGenerator().selectionChanged()
        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { picked = mood }
        store.checkIn(mood)
    }
}
