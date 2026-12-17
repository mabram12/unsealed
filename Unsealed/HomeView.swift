import SwiftUI
import Combine
import UIKit

struct HomeView: View {
    @EnvironmentObject private var store: CapsuleStore
    @EnvironmentObject private var premium: PremiumManager
    @EnvironmentObject private var location: LocationService
    @Environment(\.scenePhase) private var scenePhase

    @State private var showCreate = false
    @State private var showCheckIn = false
    @State private var showSettings = false
    @State private var showPaywall = false
    @State private var path: [UUID] = []
    @State private var now = Date()

    private let tick = Timer.publish(every: 20, on: .main, in: .common).autoconnect()

    var body: some View {
        NavigationStack(path: $path) {
            ZStack {
                NightBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        header
                        if store.todaysCheckIn == nil { checkInBanner }
                        if store.capsules.isEmpty { emptyState }
                        if !store.ready.isEmpty {
                            section("Ready to open", store.ready, highlight: true)
                        }
                        if !store.sealed.isEmpty {
                            section("Sealed", store.sealed, highlight: false)
                        }
                        if !store.opened.isEmpty {
                            section("Opened", store.opened, highlight: false)
                        }
                        Spacer(minLength: 90)
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                }
                VStack {
                    Spacer()
                    sealButton
                }
            }
            .navigationDestination(for: UUID.self) { id in
                CapsuleDetailView(capsuleID: id)
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showCheckIn = true } label: {
                        Image(systemName: "cloud.sun")
                    }
                    .accessibilityLabel("Daily check-in")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showSettings = true } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("Settings")
                }
            }
            .toolbarBackground(.hidden, for: .navigationBar)
        }
        .sheet(isPresented: $showCreate) { CreateCapsuleView() }
        .sheet(isPresented: $showCheckIn) { CheckInView() }
        .sheet(isPresented: $showSettings) { SettingsView() }
        .sheet(isPresented: $showPaywall) { PaywallView() }
        .onAppear { refresh() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { refresh() }
        }
        .onChange(of: location.lastLocation) { _, loc in
            notify(store.evaluate(location: loc))
        }
        .onReceive(tick) { date in
            now = date
            notify(store.evaluate(location: nil))
        }
    }

    private func refresh() {
        now = Date()
        notify(store.evaluate(location: location.lastLocation))
        if store.needsLocation { location.request() }
    }

    private func notify(_ newlyReady: [TimeCapsule]) {
        guard !newlyReady.isEmpty else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        for c in newlyReady where c.lock.kind == .place || c.lock.kind == .roughDays {
            NotificationScheduler.notifyReady(c)
        }
    }

    // MARK: - Pieces

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Unsealed")
                .font(.system(size: 40, weight: .bold, design: .serif))
                .foregroundStyle(Theme.paper)
            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.65))
        }
        .padding(.top, 4)
    }

    private var subtitle: String {
        let r = store.ready.count
        let s = store.sealed.count
        if r > 0 { return "\(r) capsule\(r == 1 ? " is" : "s are") waiting for you." }
        if s > 0 { return "\(s) message\(s == 1 ? "" : "s") travelling forward in time." }
        return "Write to the person you'll be."
    }

    private var checkInBanner: some View {
        Button { showCheckIn = true } label: {
            HStack(spacing: 12) {
                Text("🌤️").font(.title2)
                VStack(alignment: .leading, spacing: 2) {
                    Text("How was today?")
                        .font(.headline)
                        .foregroundStyle(Theme.paper)
                    Text("A 2-second check-in powers rough-day capsules.")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.6))
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(.white.opacity(0.4))
            }
            .padding(14)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            WaxSeal(color: Theme.seal(0), symbol: "hourglass", size: 110)
                .padding(.top, 30)
            Text("Nothing sealed yet")
                .font(.title3.weight(.semibold))
                .foregroundStyle(Theme.paper)
            Text("Write a note, add a photo or your voice, then lock it until a date, your birthday, a place, or the next time you're having a rough week.")
                .multilineTextAlignment(.center)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.65))
                .padding(.horizontal, 12)
        }
        .frame(maxWidth: .infinity)
    }

    private func section(_ title: String, _ items: [TimeCapsule], highlight: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title.uppercased())
                .font(.caption.weight(.semibold))
                .tracking(1.2)
                .foregroundStyle(highlight ? Theme.glow : .white.opacity(0.5))
            ForEach(items) { c in
                Button { path.append(c.id) } label: {
                    CapsuleRow(capsule: c, now: now, highlight: highlight)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var sealButton: some View {
        Button {
            if !premium.isPremium && store.unopenedCount >= CapsuleStore.freeSealedLimit {
                showPaywall = true
            } else {
                showCreate = true
            }
        } label: {
            Label("Seal a new capsule", systemImage: "envelope.badge.fill")
                .font(.headline)
                .foregroundStyle(Theme.ink)
                .padding(.vertical, 16)
                .frame(maxWidth: .infinity)
                .background(Theme.paper, in: Capsule())
                .shadow(color: Theme.glow.opacity(0.45), radius: 16)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 12)
    }
}

struct CapsuleRow: View {
    @EnvironmentObject private var store: CapsuleStore
    let capsule: TimeCapsule
    let now: Date
    let highlight: Bool
    @State private var pulse = false

    var body: some View {
        HStack(spacing: 14) {
            WaxSeal(color: Theme.seal(capsule.sealColorIndex),
                    symbol: capsule.status == .opened ? "envelope.open.fill" : capsule.lock.kind.icon,
                    size: 52)
                .scaleEffect(highlight && pulse ? 1.08 : 1)
                .opacity(capsule.status == .opened ? 0.6 : 1)
            VStack(alignment: .leading, spacing: 4) {
                Text(capsule.title)
                    .font(.headline)
                    .foregroundStyle(Theme.paper)
                    .lineLimit(1)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(highlight ? Theme.glow : .white.opacity(0.6))
                    .lineLimit(2)
                if capsule.status == .sealed, let p = capsule.progress(store: store, now: now) {
                    ProgressView(value: p)
                        .tint(Theme.seal(capsule.sealColorIndex).opacity(0.9))
                        .padding(.top, 2)
                }
            }
            Spacer(minLength: 0)
            HStack(spacing: 6) {
                if capsule.voiceFile != nil { Image(systemName: "waveform") }
                if capsule.photoFile != nil { Image(systemName: "photo") }
            }
            .font(.caption)
            .foregroundStyle(.white.opacity(0.4))
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 18)
                .fill(Theme.card)
                .overlay(RoundedRectangle(cornerRadius: 18)
                    .stroke(highlight ? Theme.glow.opacity(0.7) : .clear, lineWidth: 1.5))
        )
        .onAppear {
            guard highlight else { return }
            withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { pulse = true }
        }
    }

    private var detail: String {
        switch capsule.status {
        case .ready:
            return "Unsealed! Written \(DateText.relative(capsule.createdAt, to: now))."
        case .opened:
            return "Written \(DateText.day.string(from: capsule.createdAt)) · opened \(DateText.relative(capsule.openedAt ?? now, to: now))"
        case .sealed:
            return capsule.lockSummary(store: store, now: now)
        }
    }
}
