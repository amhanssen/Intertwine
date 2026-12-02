import Foundation
import UIKit
import WidgetKit

/// Keeps the home and lock screen widgets up to date: after changes, writes a small summary
/// of the wedding (`WidgetSnapshot`) and the couple photo to the App Group folder, then asks
/// iOS to redraw the widgets. The widget itself is in IntertwineWidget/.
@MainActor
enum WidgetData {
    private static var lastSnapshot: WidgetSnapshot?
    private static var lastPhotoKey: String? = "not checked yet"

    static func update(from store: AppStore) {
        guard let fileURL = WidgetSnapshot.fileURL, let photoURL = WidgetSnapshot.photoURL else { return }
        let w = store.wedding
        let photoKey = [w.couplePhotoFileName, w.remotePhotoURL, w.couplePhoto].compactMap { $0 }.first
        if photoKey != lastPhotoKey {
            if let image = photo(w), let jpeg = shrink(image, maxSide: 900).jpegData(compressionQuality: 0.8) {
                try? jpeg.write(to: photoURL, options: .atomic)
                lastPhotoKey = photoKey
            } else {
                try? FileManager.default.removeItem(at: photoURL)
                // A photo from the other phone may still be downloading: try again next time.
                if photoKey == nil { lastPhotoKey = nil }
            }
        }
        let snapshot = makeSnapshot(store, hasPhoto: FileManager.default.fileExists(atPath: photoURL.path))
        guard snapshot != lastSnapshot else { return }
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        try? data.write(to: fileURL, options: .atomic)
        lastSnapshot = snapshot
        WidgetCenter.shared.reloadAllTimelines()
    }

    private static func makeSnapshot(_ store: AppStore, hasPhoto: Bool) -> WidgetSnapshot {
        let w = store.wedding
        let now = Date()
        let upcoming = store.publishedEvents.filter { ($0.startDate ?? .distantPast) >= Calendar.current.startOfDay(for: now) }
        let next = upcoming.first
        let replyEvent = upcoming.first(where: \.rsvpRequired) ?? store.publishedEvents.last(where: \.rsvpRequired)
        let replies = replyEvent.map { event in
            let counts = store.rsvpCounts(for: event)
            return WidgetSnapshot.Replies(eventName: event.name, attending: counts.attending,
                                          declined: counts.declined, waiting: counts.pending)
        }
        return WidgetSnapshot(
            coupleNames: w.coupleNames, weddingDate: w.date, style: w.inviteStyle, look: w.inviteLook, isDemo: store.isDemo,
            hasPhoto: hasPhoto, photoX: w.photoPosition.x, photoY: w.photoPosition.y,
            nextEvent: next.map { .init(name: $0.name, start: $0.startDate, hasTime: $0.startTime != nil, venue: $0.venue) },
            rsvp: replies,
            todos: store.openTasks.prefix(4).map { .init(title: $0.title, due: $0.due) })
    }

    private static func photo(_ w: Wedding) -> UIImage? {
        if let file = w.couplePhotoFileName, let image = PhotoStore.image(named: file) { return image }
        if let url = w.remotePhotoURL, let image = PhotoStore.remoteImage(url) { return image }
        return w.couplePhoto.flatMap { UIImage(named: $0) }
    }

    private static func shrink(_ image: UIImage, maxSide: CGFloat) -> UIImage {
        let scale = min(1, maxSide / max(image.size.width, image.size.height))
        guard scale < 1 else { return image }
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
    }
}
