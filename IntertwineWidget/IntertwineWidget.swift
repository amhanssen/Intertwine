import SwiftUI
import WidgetKit

// Intertwine's home and lock screen widgets: the countdown to the wedding, the next event,
// RSVP replies and to-dos. The app writes what to show (WidgetSnapshot, in WidgetShared/)
// whenever the wedding changes; the widget redraws at midnight so the countdown stays right.

@main
struct IntertwineWidgets: WidgetBundle {
    var body: some Widget {
        WeddingWidget()
    }
}

struct WeddingWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "WeddingWidget", provider: Provider()) { entry in
            WidgetView(entry: entry)
        }
        .configurationDisplayName("Your wedding")
        .description("The countdown, your next event, RSVPs and to-dos.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge,
                            .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

// MARK: - Timeline

struct Entry: TimelineEntry {
    let date: Date
    /// Nil before the app has been opened.
    let snapshot: WidgetSnapshot?
    let photo: UIImage?
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry {
        Entry(date: .now, snapshot: .sample, photo: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        let saved = WidgetSnapshot.load()
        completion(Entry(date: .now, snapshot: saved ?? .sample, photo: saved == nil ? nil : photo(saved)))
    }

    /// One entry now and one each midnight for the next week; the app asks for a fresh
    /// timeline whenever something changes.
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        let snapshot = WidgetSnapshot.load()
        let image = photo(snapshot)
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        var entries = [Entry(date: .now, snapshot: snapshot, photo: image)]
        for day in 1...7 {
            if let date = calendar.date(byAdding: .day, value: day, to: today) {
                entries.append(Entry(date: date, snapshot: snapshot, photo: image))
            }
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }

    private func photo(_ snapshot: WidgetSnapshot?) -> UIImage? {
        guard snapshot?.hasPhoto == true, let url = WidgetSnapshot.photoURL else { return nil }
        return UIImage(contentsOfFile: url.path)
    }
}

// MARK: - Views

struct WidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: Entry

    var body: some View {
        if let snapshot = entry.snapshot {
            content(snapshot)
        } else {
            empty
        }
    }

    @ViewBuilder private func content(_ s: WidgetSnapshot) -> some View {
        let style = s.look ?? InviteLook(style: s.style, custom: nil)
        let days = s.daysLeft(from: entry.date)
        switch family {
        case .accessoryCircular:
            VStack(spacing: -2) {
                Text("\(abs(days))").font(.system(size: 22, weight: .bold, design: .rounded)).minimumScaleFactor(0.5)
                Text(days == 1 ? "day" : "days").font(.system(size: 10))
            }
            .containerBackground(for: .widget) { AccessoryWidgetBackground() }
            .accessibilityLabel(countdownLine(days, s))
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 0) {
                Text(s.coupleNames).font(.headline).widgetAccentable().lineLimit(1)
                Text(countdownShort(days)).font(.system(size: 15, weight: .semibold))
                if let next = s.nextEvent { Text(next.name).font(.caption).lineLimit(1) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .containerBackground(for: .widget) { Color.clear }
        case .accessoryInline:
            Text(countdownLine(days, s))
                .containerBackground(for: .widget) { Color.clear }
        case .systemMedium:
            HStack(spacing: 12) {
                CountdownTile(snapshot: s, days: days, photo: entry.photo, style: style)
                VStack(alignment: .leading, spacing: 10) {
                    NextEventBlock(event: s.nextEvent, style: style)
                    if let rsvp = s.rsvp { RepliesLine(rsvp: rsvp, style: style) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .containerBackground(for: .widget) { style.background }
        case .systemLarge:
            VStack(alignment: .leading, spacing: 12) {
                CountdownTile(snapshot: s, days: days, photo: entry.photo, style: style, wide: true)
                NextEventBlock(event: s.nextEvent, style: style)
                if let rsvp = s.rsvp { RepliesBlock(rsvp: rsvp, style: style) }
                TodosBlock(todos: s.todos, today: entry.date, style: style)
                Spacer(minLength: 0)
            }
            .containerBackground(for: .widget) { style.background }
        default:
            CountdownTile(snapshot: s, days: days, photo: entry.photo, style: style, fill: true)
                .containerBackground(for: .widget) {
                    if let photo = entry.photo { PhotoBackground(photo: photo, x: s.photoX, y: s.photoY) } else { style.background }
                }
        }
    }

    private var empty: some View {
        VStack(spacing: 6) {
            Image("Monogram").resizable().renderingMode(.template).scaledToFit().frame(width: 70)
                .foregroundStyle(InviteStyle.classic.look.accentColor)
            Text("Open Intertwine to set up your wedding")
                .font(.caption)
                .multilineTextAlignment(.center)
                .foregroundStyle(InviteStyle.classic.look.textColor)
        }
        .containerBackground(for: .widget) { InviteStyle.classic.look.background }
    }
}

private func countdownShort(_ days: Int) -> String {
    switch days {
    case 0: "Today’s the day!"
    case 1: "1 day to go"
    case 2...: "\(days) days to go"
    default: "\(-days) days married"
    }
}

private func countdownLine(_ days: Int, _ s: WidgetSnapshot) -> String {
    days == 0 ? "\(s.coupleNames): today!" : days > 0 ? "\(days) days until \(s.coupleNames)" : countdownShort(days)
}

/// The big number, over the couple photo when there is one.
struct CountdownTile: View {
    let snapshot: WidgetSnapshot
    let days: Int
    let photo: UIImage?
    let style: InviteLook
    var wide = false
    /// Small widget: fill the whole widget, edge to edge.
    var fill = false

    var body: some View {
        let onPhoto = photo != nil
        VStack(alignment: .leading, spacing: 0) {
            Text(snapshot.coupleNames)
                .font(style.heading(fill ? 15 : 16))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Spacer(minLength: 0)
            Text(days == 0 ? "Today" : "\(abs(days))")
                .font(style.heading(wide ? 44 : 40))
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .contentTransition(.numericText())
            Text(days == 0 ? "is the day!" : days > 0 ? (days == 1 ? "day until “I do”" : "days until “I do”")
                 : (days == -1 ? "day married" : "days married"))
                .font(.system(size: 12, weight: .medium))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .foregroundStyle(onPhoto ? Color.white : style.textColor)
        .padding(fill ? 0 : 12)
        .frame(maxWidth: fill || wide ? .infinity : 130, maxHeight: .infinity, alignment: .leading)
        .frame(width: fill || wide ? nil : 130, height: wide ? 120 : nil)
        .background {
            if !fill {
                if let photo { PhotoBackground(photo: photo, x: snapshot.photoX, y: snapshot.photoY) }
                else { style.accentColor.opacity(0.10) }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: fill ? 0 : 14, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// The couple photo, cropped at their chosen spot, darkened at the bottom so white text reads.
struct PhotoBackground: View {
    let photo: UIImage
    let x: Double, y: Double

    var body: some View {
        GeometryReader { box in
            Color.clear.overlay(alignment: .topLeading) {
                Image(uiImage: photo)
                    .resizable()
                    .scaledToFill()
                    .alignmentGuide(.leading) { ($0.width - box.size.width) * x / 100 }
                    .alignmentGuide(.top) { ($0.height - box.size.height) * y / 100 }
            }
            .clipped()
        }
        .overlay {
            LinearGradient(colors: [.black.opacity(0.35), .clear, .black.opacity(0.55)],
                           startPoint: .top, endPoint: .bottom)
        }
    }
}

struct NextEventBlock: View {
    let event: WidgetSnapshot.Event?
    let style: InviteLook

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("NEXT EVENT")
                .font(.system(size: 10, weight: .semibold))
                .tracking(0.8)
                .foregroundStyle(style.accentColor)
            if let event {
                Text(event.name)
                    .font(style.heading(18))
                    .foregroundStyle(style.textColor)
                    .lineLimit(1)
                if let start = event.start {
                    Text(event.hasTime ? start.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day().hour().minute())
                                       : start.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))
                        .font(.system(size: 12))
                        .foregroundStyle(style.textColor)
                        .lineLimit(1)
                }
                if !event.venue.isEmpty {
                    Text(event.venue).font(.system(size: 12)).foregroundStyle(style.mutedColor).lineLimit(1)
                }
            } else {
                Text("Publish an event to see it here")
                    .font(.system(size: 12))
                    .foregroundStyle(style.mutedColor)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// One line of replies, for the medium widget.
struct RepliesLine: View {
    let rsvp: WidgetSnapshot.Replies
    let style: InviteLook

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("RSVPS")
                .font(.system(size: 10, weight: .semibold))
                .tracking(0.8)
                .foregroundStyle(style.accentColor)
            Text("\(rsvp.attending) coming · \(rsvp.waiting) waiting")
                .font(.system(size: 12))
                .foregroundStyle(style.textColor)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Three numbers for the large widget.
struct RepliesBlock: View {
    let rsvp: WidgetSnapshot.Replies
    let style: InviteLook

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("RSVPS · \(rsvp.eventName.uppercased())")
                .font(.system(size: 10, weight: .semibold))
                .tracking(0.8)
                .foregroundStyle(style.accentColor)
                .lineLimit(1)
            HStack(spacing: 8) {
                number(rsvp.attending, "coming")
                number(rsvp.declined, "can’t go")
                number(rsvp.waiting, "waiting")
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func number(_ value: Int, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("\(value)").font(style.heading(22)).foregroundStyle(style.textColor)
            Text(label).font(.system(size: 11)).foregroundStyle(style.mutedColor)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(style.accentColor.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

struct TodosBlock: View {
    let todos: [WidgetSnapshot.Todo]
    let today: Date
    let style: InviteLook

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("TO-DOS")
                .font(.system(size: 10, weight: .semibold))
                .tracking(0.8)
                .foregroundStyle(style.accentColor)
            if todos.isEmpty {
                Text("Nothing on your list").font(.system(size: 12)).foregroundStyle(style.mutedColor)
            }
            ForEach(Array(todos.prefix(3).enumerated()), id: \.offset) { _, todo in
                HStack(spacing: 6) {
                    Image(systemName: "circle").font(.system(size: 11)).foregroundStyle(style.mutedColor)
                    Text(todo.title).font(.system(size: 12)).foregroundStyle(style.textColor).lineLimit(1)
                    Spacer(minLength: 4)
                    if let due = todo.due {
                        Text(dueText(due))
                            .font(.system(size: 11))
                            .foregroundStyle(isLate(due) ? Color(hex: 0x9E3A3A) : style.mutedColor)
                    }
                }
            }
        }
    }

    private func isLate(_ due: Date) -> Bool {
        Calendar.current.startOfDay(for: due) < Calendar.current.startOfDay(for: today)
    }

    private func dueText(_ due: Date) -> String {
        let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: today),
                                                   to: Calendar.current.startOfDay(for: due)).day ?? 0
        switch days {
        case ..<0: return "Overdue"
        case 0: return "Today"
        case 1: return "Tomorrow"
        default: return due.formatted(.dateTime.month(.abbreviated).day())
        }
    }
}

// MARK: - Previews

#Preview("Small", as: .systemSmall) { WeddingWidget() } timeline: { Entry(date: .now, snapshot: .sample, photo: nil) }
#Preview("Medium", as: .systemMedium) { WeddingWidget() } timeline: { Entry(date: .now, snapshot: .sample, photo: nil) }
#Preview("Large", as: .systemLarge) { WeddingWidget() } timeline: { Entry(date: .now, snapshot: .sample, photo: nil) }
