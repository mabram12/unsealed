import Foundation
import CoreLocation
import UserNotifications

@MainActor
final class CapsuleStore: ObservableObject {
    @Published private(set) var capsules: [TimeCapsule] = []
    @Published private(set) var checkIns: [MoodCheckIn] = []

    static let freeSealedLimit = 3

    private let fm = FileManager.default
    private let docs: URL
    let mediaDir: URL

    init() {
        docs = fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
        mediaDir = docs.appendingPathComponent("Media", isDirectory: true)
        try? fm.createDirectory(at: mediaDir, withIntermediateDirectories: true)
        load()
    }

    // MARK: - Derived

    var ready: [TimeCapsule] {
        capsules.filter { $0.status == .ready }.sorted { ($0.unlockedAt ?? .distantPast) > ($1.unlockedAt ?? .distantPast) }
    }

    var sealed: [TimeCapsule] {
        capsules.filter { $0.status == .sealed }.sorted { sortKey($0) < sortKey($1) }
    }

    var opened: [TimeCapsule] {
        capsules.filter { $0.status == .opened }.sorted { ($0.openedAt ?? .distantPast) > ($1.openedAt ?? .distantPast) }
    }

    var unopenedCount: Int { capsules.filter { $0.openedAt == nil }.count }

    private func sortKey(_ c: TimeCapsule) -> Date {
        c.lock.unlockDate ?? Date.distantFuture
    }

    func capsule(id: UUID) -> TimeCapsule? { capsules.first { $0.id == id } }

    func mediaURL(_ name: String) -> URL { mediaDir.appendingPathComponent(name) }

    // MARK: - Mutations

    func add(_ capsule: TimeCapsule) {
        capsules.append(capsule)
        save()
        if let date = capsule.lock.unlockDate {
            NotificationScheduler.schedule(id: capsule.id, title: capsule.title, createdAt: capsule.createdAt, at: date)
        }
        evaluate(location: nil)
    }

    func markOpened(_ id: UUID) {
        guard let i = capsules.firstIndex(where: { $0.id == id }) else { return }
        if capsules[i].unlockedAt == nil { capsules[i].unlockedAt = Date() }
        capsules[i].openedAt = Date()
        save()
    }

    func delete(_ id: UUID) {
        guard let i = capsules.firstIndex(where: { $0.id == id }) else { return }
        let c = capsules[i]
        if let p = c.photoFile { try? fm.removeItem(at: mediaURL(p)) }
        if let v = c.voiceFile { try? fm.removeItem(at: mediaURL(v)) }
        NotificationScheduler.cancel(id: c.id)
        capsules.remove(at: i)
        save()
    }

    func savePhoto(_ data: Data) -> String? {
        let name = "photo-\(UUID().uuidString).jpg"
        do {
            try data.write(to: mediaURL(name), options: .atomic)
            return name
        } catch {
            return nil
        }
    }

    func removeMedia(_ name: String) {
        try? fm.removeItem(at: mediaURL(name))
    }

    // MARK: - Mood check-ins

    var todaysCheckIn: MoodCheckIn? {
        let today = Calendar.current.startOfDay(for: Date())
        return checkIns.first { $0.day == today }
    }

    func checkIn(_ mood: Mood) {
        let today = Calendar.current.startOfDay(for: Date())
        if let i = checkIns.firstIndex(where: { $0.day == today }) {
            checkIns[i].mood = mood
        } else {
            checkIns.append(MoodCheckIn(day: today, mood: mood))
        }
        save()
        evaluate(location: nil)
    }

    /// Consecutive rough days ending today (or yesterday if today isn't logged yet),
    /// only counting days on or after `since`.
    func roughStreak(since: Date = .distantPast) -> Int {
        let cal = Calendar.current
        let floor = cal.startOfDay(for: since)
        let byDay = Dictionary(checkIns.map { ($0.day, $0.mood) }, uniquingKeysWith: { _, b in b })
        var day = cal.startOfDay(for: Date())
        if byDay[day] == nil, let y = cal.date(byAdding: .day, value: -1, to: day) { day = y }
        var count = 0
        while day >= floor, byDay[day] == .rough {
            count += 1
            guard let prev = cal.date(byAdding: .day, value: -1, to: day) else { break }
            day = prev
        }
        return count
    }

    func recentCheckIns(days: Int) -> [(Date, Mood?)] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let byDay = Dictionary(checkIns.map { ($0.day, $0.mood) }, uniquingKeysWith: { _, b in b })
        return (0..<days).reversed().compactMap { offset in
            guard let d = cal.date(byAdding: .day, value: -offset, to: today) else { return nil }
            return (d, byDay[d])
        }
    }

    // MARK: - Trigger evaluation

    /// Returns the capsules that just became ready.
    @discardableResult
    func evaluate(location: CLLocation?) -> [TimeCapsule] {
        let now = Date()
        var changed: [TimeCapsule] = []
        for i in capsules.indices where capsules[i].unlockedAt == nil {
            let c = capsules[i]
            var met = false
            switch c.lock.kind {
            case .date, .birthday:
                if let d = c.lock.unlockDate, now >= d { met = true }
            case .place:
                if let location, let coord = c.lock.coordinate {
                    let target = CLLocation(latitude: coord.latitude, longitude: coord.longitude)
                    let radius = c.lock.radiusMeters ?? 150
                    // Don't open while you're still standing where you sealed it.
                    let settled = now.timeIntervalSince(c.createdAt) > 60 * 60
                    if settled && location.distance(from: target) <= radius + location.horizontalAccuracy { met = true }
                }
            case .roughDays:
                let needed = c.lock.roughDaysNeeded ?? 3
                if roughStreak(since: c.createdAt) >= needed { met = true }
            }
            if met {
                capsules[i].unlockedAt = now
                changed.append(capsules[i])
            }
        }
        if !changed.isEmpty { save() }
        return changed
    }

    var needsLocation: Bool {
        capsules.contains { $0.unlockedAt == nil && $0.lock.kind == .place }
    }

    // MARK: - Persistence

    private var capsulesURL: URL { docs.appendingPathComponent("capsules.json") }
    private var checkInsURL: URL { docs.appendingPathComponent("checkins.json") }

    private func load() {
        let dec = JSONDecoder()
        if let d = try? Data(contentsOf: capsulesURL), let v = try? dec.decode([TimeCapsule].self, from: d) {
            capsules = v
        }
        if let d = try? Data(contentsOf: checkInsURL), let v = try? dec.decode([MoodCheckIn].self, from: d) {
            checkIns = v
        }
    }

    private func save() {
        let enc = JSONEncoder()
        if let d = try? enc.encode(capsules) {
            try? d.write(to: capsulesURL, options: [.atomic, .completeFileProtection])
        }
        if let d = try? enc.encode(checkIns) {
            try? d.write(to: checkInsURL, options: [.atomic, .completeFileProtection])
        }
    }
}

enum NotificationScheduler {
    static func requestAuthorization() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    static func schedule(id: UUID, title: String, createdAt: Date, at date: Date) {
        guard date > Date() else { return }
        let content = UNMutableNotificationContent()
        content.title = "A time capsule just unsealed"
        content.body = "\"\(title)\" from \(DateText.day.string(from: createdAt)) is ready to open."
        content.sound = .default
        let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        let req = UNNotificationRequest(identifier: id.uuidString, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(req)
    }

    static func notifyReady(_ capsule: TimeCapsule) {
        let content = UNMutableNotificationContent()
        content.title = "A time capsule just unsealed"
        content.body = "\"\(capsule.title)\" is ready to open."
        content.sound = .default
        let req = UNNotificationRequest(identifier: "ready-\(capsule.id.uuidString)", content: content, trigger: nil)
        UNUserNotificationCenter.current().add(req)
    }

    static func cancel(id: UUID) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id.uuidString])
    }
}
