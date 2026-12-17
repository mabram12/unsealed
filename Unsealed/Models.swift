import Foundation
import CoreLocation

enum LockKind: String, Codable, CaseIterable, Identifiable {
    case date
    case birthday
    case place
    case roughDays

    var id: String { rawValue }

    var title: String {
        switch self {
        case .date: return "A date"
        case .birthday: return "My birthday"
        case .place: return "A place"
        case .roughDays: return "Rough days"
        }
    }

    var icon: String {
        switch self {
        case .date: return "calendar"
        case .birthday: return "gift.fill"
        case .place: return "mappin.and.ellipse"
        case .roughDays: return "cloud.rain.fill"
        }
    }

    var blurb: String {
        switch self {
        case .date: return "Opens on a day you choose."
        case .birthday: return "Opens on a future birthday."
        case .place: return "Opens when you're back at a spot."
        case .roughDays: return "Opens after a streak of days you mark as rough."
        }
    }

    var isPremium: Bool { self == .place || self == .roughDays }
}

struct CapsuleLock: Codable, Hashable {
    var kind: LockKind
    var unlockDate: Date?
    var latitude: Double?
    var longitude: Double?
    var radiusMeters: Double?
    var placeName: String?
    var roughDaysNeeded: Int?

    var coordinate: CLLocationCoordinate2D? {
        guard let latitude, let longitude else { return nil }
        return CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}

struct TimeCapsule: Codable, Identifiable, Hashable {
    var id = UUID()
    var title: String
    var message: String
    var photoFile: String?
    var voiceFile: String?
    var createdAt = Date()
    var lock: CapsuleLock
    var unlockedAt: Date?
    var openedAt: Date?
    var sealColorIndex: Int = 0

    var status: CapsuleStatus {
        if openedAt != nil { return .opened }
        if unlockedAt != nil { return .ready }
        return .sealed
    }
}

enum CapsuleStatus { case sealed, ready, opened }

enum Mood: String, Codable, CaseIterable, Identifiable {
    case good, meh, rough
    var id: String { rawValue }

    var title: String {
        switch self {
        case .good: return "Good"
        case .meh: return "Meh"
        case .rough: return "Rough"
        }
    }

    var emoji: String {
        switch self {
        case .good: return "☀️"
        case .meh: return "⛅️"
        case .rough: return "🌧️"
        }
    }
}

struct MoodCheckIn: Codable, Identifiable, Hashable {
    var id = UUID()
    var day: Date
    var mood: Mood
}

enum DateText {
    static let day: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .none
        return f
    }()

    static let dayTime: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        return f
    }()

    static func relative(_ date: Date, to now: Date = Date()) -> String {
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .full
        return f.localizedString(for: date, relativeTo: now)
    }

    /// "2 years, 3 months" style span between two dates.
    static func span(from: Date, to: Date) -> String {
        let f = DateComponentsFormatter()
        f.allowedUnits = [.year, .month, .day, .hour, .minute]
        f.maximumUnitCount = 2
        f.unitsStyle = .full
        return f.string(from: from, to: to) ?? ""
    }
}
