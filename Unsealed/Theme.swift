import SwiftUI

enum Theme {
    static let night = LinearGradient(
        colors: [Color(red: 0.07, green: 0.06, blue: 0.18), Color(red: 0.13, green: 0.09, blue: 0.24)],
        startPoint: .top, endPoint: .bottom)
    static let paper = Color(red: 0.96, green: 0.91, blue: 0.80)
    static let ink = Color(red: 0.20, green: 0.15, blue: 0.12)
    static let glow = Color(red: 0.98, green: 0.69, blue: 0.42)
    static let card = Color.white.opacity(0.07)

    static let sealColors: [Color] = [
        Color(red: 0.76, green: 0.16, blue: 0.21),
        Color(red: 0.16, green: 0.36, blue: 0.62),
        Color(red: 0.18, green: 0.50, blue: 0.36),
        Color(red: 0.48, green: 0.24, blue: 0.62),
        Color(red: 0.80, green: 0.52, blue: 0.14),
        Color(red: 0.15, green: 0.15, blue: 0.18)
    ]

    static func seal(_ index: Int) -> Color {
        sealColors[((index % sealColors.count) + sealColors.count) % sealColors.count]
    }
}

struct StarField: View {
    var count = 70
    var body: some View {
        GeometryReader { geo in
            Canvas { ctx, size in
                var rng = SeededRandom(seed: 7)
                for _ in 0..<count {
                    let x = rng.next() * size.width
                    let y = rng.next() * size.height
                    let r = 0.6 + rng.next() * 1.6
                    let a = 0.25 + rng.next() * 0.6
                    ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r, height: r)),
                             with: .color(.white.opacity(a)))
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .allowsHitTesting(false)
    }
}

struct SeededRandom {
    private var state: UInt64
    init(seed: UInt64) { state = seed &* 0x9E3779B97F4A7C15 | 1 }
    mutating func next() -> CGFloat {
        state ^= state << 13
        state ^= state >> 7
        state ^= state << 17
        return CGFloat(state % 10_000) / 10_000
    }
}

struct NightBackground: View {
    var body: some View {
        ZStack {
            Theme.night
            StarField()
        }
        .ignoresSafeArea()
    }
}

/// A wobbly-edged wax seal with an SF Symbol in the middle.
struct WaxSeal: View {
    var color: Color
    var symbol: String
    var size: CGFloat = 56
    var cracked: CGFloat = 0   // 0...1

    var body: some View {
        ZStack {
            SealShape(points: 22)
                .fill(color.gradient)
                .shadow(color: .black.opacity(0.35), radius: size * 0.06, y: size * 0.04)
            Circle()
                .fill(color.opacity(0.85))
                .overlay(Circle().stroke(.black.opacity(0.18), lineWidth: size * 0.05))
                .padding(size * 0.14)
            Image(systemName: symbol)
                .font(.system(size: size * 0.32, weight: .bold))
                .foregroundStyle(Theme.glow)
            if cracked > 0 {
                CrackShape()
                    .trim(from: 0, to: cracked)
                    .stroke(.black.opacity(0.55), style: StrokeStyle(lineWidth: max(1.5, size * 0.025), lineCap: .round, lineJoin: .round))
            }
        }
        .frame(width: size, height: size)
    }
}

struct SealShape: Shape {
    var points: Int
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2
        let n = points * 2
        for i in 0..<n {
            let a = Double(i) / Double(n) * 2 * .pi
            let rr = i.isMultiple(of: 2) ? r : r * 0.9
            let pt = CGPoint(x: c.x + CGFloat(cos(a)) * rr, y: c.y + CGFloat(sin(a)) * rr)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        return p
    }
}

struct CrackShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height
        var p = Path()
        p.move(to: CGPoint(x: w * 0.50, y: h * 0.04))
        p.addLine(to: CGPoint(x: w * 0.44, y: h * 0.26))
        p.addLine(to: CGPoint(x: w * 0.56, y: h * 0.42))
        p.addLine(to: CGPoint(x: w * 0.40, y: h * 0.60))
        p.addLine(to: CGPoint(x: w * 0.52, y: h * 0.78))
        p.addLine(to: CGPoint(x: w * 0.46, y: h * 0.96))
        p.move(to: CGPoint(x: w * 0.56, y: h * 0.42))
        p.addLine(to: CGPoint(x: w * 0.80, y: h * 0.36))
        p.addLine(to: CGPoint(x: w * 0.95, y: h * 0.48))
        p.move(to: CGPoint(x: w * 0.40, y: h * 0.60))
        p.addLine(to: CGPoint(x: w * 0.18, y: h * 0.66))
        p.addLine(to: CGPoint(x: w * 0.05, y: h * 0.58))
        return p
    }
}

extension TimeCapsule {
    @MainActor func lockSummary(store: CapsuleStore, now: Date = Date()) -> String {
        switch lock.kind {
        case .date, .birthday:
            guard let d = lock.unlockDate else { return "Sealed" }
            let prefix = lock.kind == .birthday ? "Opens on your birthday" : "Opens"
            if d <= now { return "Ready now" }
            return "\(prefix) · \(DateText.day.string(from: d)) (\(DateText.relative(d, to: now)))"
        case .place:
            return "Opens at \(lock.placeName?.isEmpty == false ? lock.placeName! : "a saved place")"
        case .roughDays:
            let need = lock.roughDaysNeeded ?? 3
            let have = min(store.roughStreak(since: createdAt), need)
            return "Opens after \(need) rough day\(need == 1 ? "" : "s") in a row (\(have)/\(need))"
        }
    }

    @MainActor func progress(store: CapsuleStore, now: Date = Date()) -> Double? {
        switch lock.kind {
        case .date, .birthday:
            guard let d = lock.unlockDate else { return nil }
            let total = d.timeIntervalSince(createdAt)
            guard total > 0 else { return 1 }
            return min(1, max(0, now.timeIntervalSince(createdAt) / total))
        case .roughDays:
            let need = Double(lock.roughDaysNeeded ?? 3)
            return min(1, Double(store.roughStreak(since: createdAt)) / need)
        case .place:
            return nil
        }
    }
}
