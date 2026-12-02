import Foundation

/// What the home and lock screen widgets show, written by the app (`WidgetData` in the app)
/// to the App Group folder both can read. Shared by the app and the widget.
struct WidgetSnapshot: Codable, Equatable {
    var coupleNames: String
    var weddingDate: Date
    var style: String?
    /// The invite design's colors, font and photo shape (nil from version 1.1 build 5, which only had `style`).
    var look: InviteLook? = nil
    var isDemo: Bool
    /// Whether `photoURL` has the couple photo, and which part shows when cropped (percent).
    var hasPhoto: Bool = false
    var photoX: Double = 50
    var photoY: Double = 30
    var nextEvent: Event?
    /// Replies for the next event that asks for them.
    var rsvp: Replies?
    /// Open to-dos, overdue or due soonest first.
    var todos: [Todo]

    struct Event: Codable, Equatable {
        var name: String
        var start: Date?
        var hasTime: Bool
        var venue: String
    }

    struct Replies: Codable, Equatable {
        var eventName: String
        /// People coming (party sizes added up).
        var attending: Int
        var declined: Int
        var waiting: Int
    }

    struct Todo: Codable, Equatable {
        var title: String
        var due: Date?
    }

    /// The App Group both targets belong to (see Config/*.entitlements).
    static let appGroup = "group.com.amandahanssen.intertwine"

    static var folder: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)
    }

    static var fileURL: URL? { folder?.appendingPathComponent("widget.json") }
    /// The couple photo, already cropped small, so the widget stays within its memory limit.
    static var photoURL: URL? { folder?.appendingPathComponent("widget-photo.jpg") }

    static func load() -> WidgetSnapshot? {
        guard let url = fileURL, let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }

    /// Whole days from `now` until the wedding (negative once it has passed).
    func daysLeft(from now: Date) -> Int {
        let calendar = Calendar.current
        return calendar.dateComponents([.day], from: calendar.startOfDay(for: now),
                                       to: calendar.startOfDay(for: weddingDate)).day ?? 0
    }

    /// Mia & Ryan, for the widget gallery and before the app has written anything.
    static let sample = WidgetSnapshot(
        coupleNames: "Mia & Ryan",
        weddingDate: Calendar.current.date(byAdding: .day, value: 128, to: .now) ?? .now,
        style: nil, isDemo: true,
        nextEvent: Event(name: "Welcome Party", start: Calendar.current.date(byAdding: .day, value: 127, to: .now),
                         hasTime: true, venue: "Seaport Hotel"),
        rsvp: Replies(eventName: "Welcome Party", attending: 18, declined: 2, waiting: 6),
        todos: [Todo(title: "Book the florist", due: .now), Todo(title: "Send save-the-dates", due: nil)])
}
