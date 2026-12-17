import SwiftUI

struct PaywallView: View {
    @EnvironmentObject private var premium: PremiumManager
    @Environment(\.dismiss) private var dismiss
    @State private var working = false
    @State private var error: String?

    private struct Feature: Identifiable {
        let icon: String
        let title: String
        let sub: String
        var id: String { title }
    }

    private let features: [Feature] = [
        Feature(icon: "infinity", title: "Unlimited capsules", sub: "Free keeps 3 unopened at a time."),
        Feature(icon: "waveform", title: "Voice notes", sub: "Let future you hear your actual voice."),
        Feature(icon: "mappin.and.ellipse", title: "Place locks", sub: "Opens when you return to a spot."),
        Feature(icon: "cloud.rain.fill", title: "Rough-day locks", sub: "Opens after a streak of hard days."),
        Feature(icon: "heart.fill", title: "Support an indie app", sub: "One purchase, yours forever.")
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                NightBackground()
                ScrollView {
                    VStack(spacing: 22) {
                        WaxSeal(color: Theme.seal(4), symbol: "sparkles", size: 100)
                            .padding(.top, 20)
                        Text("Unsealed Plus")
                            .font(.system(size: 32, weight: .bold, design: .serif))
                            .foregroundStyle(Theme.paper)
                        VStack(alignment: .leading, spacing: 16) {
                            ForEach(features) { f in
                                HStack(spacing: 14) {
                                    Image(systemName: f.icon)
                                        .font(.title3)
                                        .foregroundStyle(Theme.glow)
                                        .frame(width: 30)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(f.title).font(.headline).foregroundStyle(Theme.paper)
                                        Text(f.sub).font(.caption).foregroundStyle(.white.opacity(0.6))
                                    }
                                }
                            }
                        }
                        .padding(18)
                        .background(Theme.card, in: RoundedRectangle(cornerRadius: 18))

                        if premium.isPremium {
                            Label("You have Plus. Thank you!", systemImage: "checkmark.seal.fill")
                                .font(.headline)
                                .foregroundStyle(Theme.glow)
                        } else {
                            Button {
                                Task {
                                    working = true
                                    error = await premium.purchase()
                                    working = false
                                    if premium.isPremium { dismiss() }
                                }
                            } label: {
                                Group {
                                    if working { ProgressView().tint(Theme.ink) }
                                    else { Text("Unlock for \(premium.priceText)") }
                                }
                                .font(.headline)
                                .foregroundStyle(Theme.ink)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(Theme.paper, in: Capsule())
                            }
                            .disabled(working)

                            Button("Restore purchase") {
                                Task { await premium.restore() }
                            }
                            .font(.footnote)
                        }
                        if let error {
                            Text(error).font(.footnote).foregroundStyle(.red.opacity(0.85))
                        }
                    }
                    .padding(22)
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }
}
