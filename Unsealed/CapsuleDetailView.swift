import SwiftUI
import UIKit

struct CapsuleDetailView: View {
    @EnvironmentObject private var store: CapsuleStore
    @Environment(\.dismiss) private var dismiss
    let capsuleID: UUID

    @State private var confirmDelete = false

    var body: some View {
        ZStack {
            NightBackground()
            if let capsule = store.capsule(id: capsuleID) {
                switch capsule.status {
                case .sealed: LockedView(capsule: capsule)
                case .ready: RevealView(capsule: capsule)
                case .opened: OpenedView(capsule: capsule)
                }
            } else {
                Text("This capsule is gone.").foregroundStyle(.secondary)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button(role: .destructive) { confirmDelete = true } label: {
                        Label("Delete capsule", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .confirmationDialog("Delete this capsule?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete forever", role: .destructive) {
                store.delete(capsuleID)
                dismiss()
            }
        } message: {
            Text("Its message, photo and voice note will be gone for good, unread or not.")
        }
    }
}

// MARK: - Locked

struct LockedView: View {
    @EnvironmentObject private var store: CapsuleStore
    let capsule: TimeCapsule
    @State private var wiggle = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            VStack(spacing: 22) {
                Spacer()
                ZStack {
                    RoundedRectangle(cornerRadius: 22)
                        .fill(Theme.paper)
                        .frame(width: 260, height: 170)
                        .shadow(color: .black.opacity(0.4), radius: 20, y: 10)
                    EnvelopeFlap()
                        .stroke(Theme.ink.opacity(0.25), lineWidth: 2)
                        .frame(width: 260, height: 170)
                    WaxSeal(color: Theme.seal(capsule.sealColorIndex), symbol: capsule.lock.kind.icon, size: 92)
                        .offset(y: 10)
                }
                .rotationEffect(.degrees(wiggle ? 2.5 : 0))
                .onTapGesture {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    withAnimation(.interpolatingSpring(stiffness: 600, damping: 6)) { wiggle.toggle() }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                        withAnimation(.interpolatingSpring(stiffness: 600, damping: 8)) { wiggle = false }
                    }
                }

                Text(capsule.title)
                    .font(.system(.title2, design: .serif).weight(.semibold))
                    .foregroundStyle(Theme.paper)
                    .multilineTextAlignment(.center)

                countdown(now: context.date)

                Text("Sealed \(DateText.dayTime.string(from: capsule.createdAt)). No peeking. Not even you.")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.5))
                    .multilineTextAlignment(.center)
                Spacer()
                Spacer()
            }
            .padding(24)
        }
    }

    @ViewBuilder private func countdown(now: Date) -> some View {
        switch capsule.lock.kind {
        case .date, .birthday:
            if let d = capsule.lock.unlockDate {
                VStack(spacing: 6) {
                    Text(countdownText(to: d, now: now))
                        .font(.system(.title3, design: .monospaced).weight(.semibold))
                        .foregroundStyle(Theme.glow)
                        .contentTransition(.numericText())
                    Text(capsule.lock.kind == .birthday ? "until your birthday on \(DateText.day.string(from: d))" : "until \(DateText.dayTime.string(from: d))")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.65))
                    if let p = capsule.progress(store: store, now: now) {
                        ProgressView(value: p).tint(Theme.glow).frame(maxWidth: 240)
                    }
                }
            }
        case .place:
            VStack(spacing: 6) {
                Image(systemName: "mappin.and.ellipse").font(.title).foregroundStyle(Theme.glow)
                Text("Go back to \(capsule.lock.placeName?.isEmpty == false ? capsule.lock.placeName! : "the place you sealed it") and open Unsealed.")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.75))
                    .multilineTextAlignment(.center)
            }
        case .roughDays:
            let need = capsule.lock.roughDaysNeeded ?? 3
            let have = min(store.roughStreak(since: capsule.createdAt), need)
            VStack(spacing: 10) {
                HStack(spacing: 8) {
                    ForEach(0..<need, id: \.self) { i in
                        Image(systemName: i < have ? "cloud.rain.fill" : "cloud")
                            .font(.title3)
                            .foregroundStyle(i < have ? Theme.glow : .white.opacity(0.35))
                    }
                }
                Text("This one's waiting for a rough patch. It opens after \(need) rough day\(need == 1 ? "" : "s") in a row.")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.7))
                    .multilineTextAlignment(.center)
            }
        }
    }

    private func countdownText(to date: Date, now: Date) -> String {
        let comps = Calendar.current.dateComponents([.day, .hour, .minute, .second], from: now, to: date)
        let d = max(0, comps.day ?? 0), h = max(0, comps.hour ?? 0), m = max(0, comps.minute ?? 0), s = max(0, comps.second ?? 0)
        if d > 0 { return "\(d)d \(h)h \(m)m \(s)s" }
        return String(format: "%02d:%02d:%02d", h, m, s)
    }
}

struct EnvelopeFlap: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX + 8, y: rect.minY + 8))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.midY + 10))
        p.addLine(to: CGPoint(x: rect.maxX - 8, y: rect.minY + 8))
        return p
    }
}

// MARK: - Reveal

struct RevealView: View {
    @EnvironmentObject private var store: CapsuleStore
    let capsule: TimeCapsule

    @State private var taps = 0
    @State private var shake: CGFloat = 0
    @State private var burst = false
    @State private var glow = false

    private let tapsNeeded = 3

    var body: some View {
        ZStack {
            RadialGradient(colors: [Theme.glow.opacity(glow ? 0.45 : 0.2), .clear], center: .center, startRadius: 10, endRadius: 320)
                .ignoresSafeArea()
            VStack(spacing: 26) {
                Spacer()
                Text("It's time.")
                    .font(.system(size: 34, weight: .bold, design: .serif))
                    .foregroundStyle(Theme.paper)
                Text("You sealed this \(DateText.span(from: capsule.createdAt, to: Date())) ago.")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.7))
                ZStack {
                    if burst { ParticleBurst(color: Theme.seal(capsule.sealColorIndex)) }
                    WaxSeal(color: Theme.seal(capsule.sealColorIndex),
                            symbol: capsule.lock.kind.icon,
                            size: 160,
                            cracked: CGFloat(taps) / CGFloat(tapsNeeded))
                        .scaleEffect(burst ? 1.8 : 1)
                        .opacity(burst ? 0 : 1)
                        .modifier(ShakeEffect(amount: shake))
                }
                .frame(height: 220)
                .contentShape(Rectangle())
                .onTapGesture { tap() }
                Text(taps == 0 ? "Tap the seal to break it" : "Keep going…")
                    .font(.headline)
                    .foregroundStyle(Theme.glow)
                    .opacity(burst ? 0 : 1)
                Spacer()
                Spacer()
            }
            .padding()
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true)) { glow = true }
        }
    }

    private func tap() {
        guard !burst else { return }
        taps += 1
        withAnimation(.linear(duration: 0.35)) { shake += 1 }
        if taps < tapsNeeded {
            UIImpactFeedbackGenerator(style: taps == 1 ? .medium : .heavy).impactOccurred()
            return
        }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        withAnimation(.easeOut(duration: 0.7)) { burst = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
            withAnimation(.easeInOut(duration: 0.6)) { store.markOpened(capsule.id) }
        }
    }
}

struct ShakeEffect: GeometryEffect {
    var amount: CGFloat
    var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }
    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 10 * sin(amount * .pi * 6), y: 0))
    }
}

struct ParticleBurst: View {
    let color: Color
    @State private var go = false
    private let pieces: [Piece] = ParticleBurst.makePieces()

    struct Piece {
        let angle: Double
        let dist: CGFloat
        let size: CGFloat
        let gold: Bool
    }

    static func makePieces() -> [Piece] {
        var rng = SeededRandom(seed: 42)
        var out: [Piece] = []
        for i in 0..<36 {
            let jitter = Double(rng.next()) * 0.3
            let angle = Double(i) / 36.0 * 2.0 * Double.pi + jitter
            let dist: CGFloat = 120 + rng.next() * 140
            let size: CGFloat = 6 + rng.next() * 10
            out.append(Piece(angle: angle, dist: dist, size: size, gold: i % 3 == 0))
        }
        return out
    }

    var body: some View {
        ZStack {
            ForEach(pieces.indices, id: \.self) { i in
                let p = pieces[i]
                RoundedRectangle(cornerRadius: 2)
                    .fill(p.gold ? Theme.glow : color)
                    .frame(width: p.size, height: p.size * 0.6)
                    .rotationEffect(.degrees(go ? Double(i) * 40 : 0))
                    .offset(x: go ? CGFloat(cos(p.angle)) * p.dist : 0,
                            y: go ? CGFloat(sin(p.angle)) * p.dist : 0)
                    .opacity(go ? 0 : 1)
            }
        }
        .onAppear {
            withAnimation(.easeOut(duration: 1.0)) { go = true }
        }
    }
}

// MARK: - Opened

struct OpenedView: View {
    @EnvironmentObject private var store: CapsuleStore
    let capsule: TimeCapsule
    @StateObject private var player = VoiceRecorder()
    @State private var appear = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("FROM YOU, \(DateText.span(from: capsule.createdAt, to: capsule.openedAt ?? Date()).uppercased()) AGO")
                        .font(.caption.weight(.semibold))
                        .tracking(1)
                        .foregroundStyle(Theme.seal(capsule.sealColorIndex))
                    Text(capsule.title)
                        .font(.system(.title, design: .serif).weight(.bold))
                        .foregroundStyle(Theme.ink)
                }

                if let photo = capsule.photoFile, let img = UIImage(contentsOfFile: store.mediaURL(photo).path) {
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .shadow(color: .black.opacity(0.2), radius: 6, y: 3)
                }

                if let voice = capsule.voiceFile {
                    let url = store.mediaURL(voice)
                    Button {
                        player.isPlaying ? player.stopPlayback() : player.play(url)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: player.isPlaying ? "stop.circle.fill" : "play.circle.fill")
                                .font(.system(size: 38))
                            VStack(alignment: .leading) {
                                Text(player.isPlaying ? "Playing your voice…" : "Hear past you")
                                    .font(.headline)
                                Text(durationText(player.duration(of: url)))
                                    .font(.caption)
                                    .opacity(0.7)
                            }
                            Spacer()
                            Image(systemName: "waveform").font(.title2)
                        }
                        .foregroundStyle(Theme.ink)
                        .padding(14)
                        .background(Theme.ink.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))
                    }
                    .buttonStyle(.plain)
                }

                if !capsule.message.isEmpty {
                    Text(capsule.message)
                        .font(.system(.body, design: .serif))
                        .foregroundStyle(Theme.ink)
                        .lineSpacing(5)
                        .textSelection(.enabled)
                }

                Divider().overlay(Theme.ink.opacity(0.2))
                VStack(alignment: .leading, spacing: 4) {
                    Text("Written \(DateText.dayTime.string(from: capsule.createdAt))")
                    if let o = capsule.openedAt { Text("Opened \(DateText.dayTime.string(from: o))") }
                    Text(unlockReason)
                }
                .font(.caption)
                .foregroundStyle(Theme.ink.opacity(0.6))
            }
            .padding(22)
            .background(Theme.paper, in: RoundedRectangle(cornerRadius: 20))
            .padding(16)
            .opacity(appear ? 1 : 0)
            .offset(y: appear ? 0 : 40)
        }
        .onAppear { withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) { appear = true } }
        .onDisappear { player.stopPlayback() }
    }

    private var unlockReason: String {
        switch capsule.lock.kind {
        case .date: return "Unlocked by date"
        case .birthday: return "Unlocked on your birthday 🎂"
        case .place: return "Unlocked when you returned to \(capsule.lock.placeName ?? "the place")"
        case .roughDays: return "Unlocked after \(capsule.lock.roughDaysNeeded ?? 3) rough days. Past you saw this coming and wanted you to have it."
        }
    }

    private func durationText(_ t: TimeInterval) -> String {
        String(format: "%d:%02d", Int(t) / 60, Int(t) % 60)
    }
}
