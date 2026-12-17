import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var premium: PremiumManager
    @EnvironmentObject private var store: CapsuleStore
    @Environment(\.dismiss) private var dismiss
    @State private var showPaywall = false
    @State private var versionTaps = 0
    @State private var showTester = false

    private var isSideloadBuild: Bool {
        #if SIDELOAD_BUILD
        return true
        #else
        return false
        #endif
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Label("Unsealed Plus", systemImage: "sparkles")
                        Spacer()
                        Text(premium.isPremium ? "Active" : "Not active")
                            .foregroundStyle(premium.isPremium ? Theme.glow : .secondary)
                    }
                    if !premium.isPremium {
                        Button("See what's included") { showPaywall = true }
                    }
                    Button("Restore purchase") { Task { await premium.restore() } }
                }

                Section {
                    LabeledContent("Sealed", value: "\(store.sealed.count)")
                    LabeledContent("Waiting to open", value: "\(store.ready.count)")
                    LabeledContent("Opened", value: "\(store.opened.count)")
                    LabeledContent("Check-ins logged", value: "\(store.checkIns.count)")
                } header: { Text("Your capsules") }

                Section {
                    Button("Turn on unlock notifications") { NotificationScheduler.requestAuthorization() }
                } footer: {
                    Text("Date and birthday capsules notify you even when the app is closed. Place and rough-day capsules are checked whenever you open Unsealed.")
                }

                Section {
                    Text("Everything stays on this device, encrypted by iOS when your phone is locked. There are no accounts and nothing is uploaded.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } header: { Text("Privacy") }

                if isSideloadBuild || showTester {
                    Section {
                        Toggle("Tester unlock (Plus)", isOn: $premium.devUnlocked)
                    } header: { Text("Developer") } footer: {
                        Text("Sideloaded builds can't buy from the App Store, so this unlocks Plus for testing.")
                    }
                }

                Section {
                    LabeledContent("Version", value: version)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            versionTaps += 1
                            if versionTaps >= 7 { withAnimation { showTester = true } }
                        }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .sheet(isPresented: $showPaywall) { PaywallView() }
        }
    }

    private var version: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(v) (\(b))"
    }
}
