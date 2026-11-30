import Foundation

/// Lists and wording for the couple's Planning tab. Same as the website (`couple.js`).
enum Planning {
    static let vendorTypes = ["Venue", "Photographer", "Videographer", "Caterer", "Florist", "Music / DJ", "Officiant",
                              "Hair & makeup", "Cake & desserts", "Planner", "Rentals", "Transportation", "Attire",
                              "Stationery", "Other"]

    /// What to do, and how many months before the wedding.
    private static let starter: [(String, Double)] = [
        ("Set your budget", 12), ("Book the venue", 12), ("Book a photographer", 10), ("Book the caterer", 9),
        ("Choose an officiant", 9), ("Book the florist", 6), ("Find your wedding outfits", 6), ("Send save-the-dates", 6),
        ("Book hair & makeup", 4), ("Order the cake", 3), ("Send invite links to guests", 2),
        ("Get your marriage license", 1), ("Make the seating plan", 0.5), ("Confirm times with every vendor", 0.25),
    ]

    /// The starter checklist, counted back from the wedding. Dates already past are left out.
    static func starterTasks(wedding: Date) -> [PlanTask] {
        let calendar = Calendar.current
        return starter.map { title, months in
            let due = months >= 1
                ? calendar.date(byAdding: .month, value: -Int(months), to: wedding)
                : calendar.date(byAdding: .day, value: -Int((months * 30).rounded()), to: wedding)
            return PlanTask(title: title, due: due.flatMap { daysUntil($0) < 0 ? nil : $0 })
        }
    }

    static func daysUntil(_ date: Date) -> Int {
        let calendar = Calendar.current
        return calendar.dateComponents([.day], from: calendar.startOfDay(for: Date()),
                                       to: calendar.startOfDay(for: date)).day ?? 0
    }

    static func dueText(_ date: Date) -> String {
        switch daysUntil(date) {
        case ..<0: "Overdue · was due \(Format.dayShort(date))"
        case 0: "Due today"
        case 1: "Due tomorrow"
        default: "Due \(Format.dayShort(date))"
        }
    }

    static func trim(_ text: String, to limit: Int) -> String {
        String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(limit))
    }
}

extension Vendor {
    private var dialable: String { phone.filter { ("0"..."9").contains($0) || $0 == "+" } }
    var callURL: URL? { dialable.isEmpty ? nil : URL(string: "tel:\(dialable)") }
    var textURL: URL? { dialable.isEmpty ? nil : URL(string: "sms:\(dialable)") }
    var emailURL: URL? {
        let address = email.trimmingCharacters(in: .whitespaces)
        return address.isEmpty ? nil : URL(string: "mailto:\(address)")
    }
    var websiteURL: URL? { Mood.webURL(website) }
}

/// Mood boards for "What to wear". Same styles, quiz and link rules as the website.
enum Mood {
    static let maxPhotos = 9

    struct Style: Identifiable, Hashable {
        let id: String
        let name: String
        /// Ready-made photos, served by the guest website.
        var photos: [String] { (1...6).map { "\(Supabase.guestSite.absoluteString)images/moods/\(id)-\($0).jpg" } }
    }

    static let styles = [Style(id: "garden", name: "Garden party"), Style(id: "blacktie", name: "Black tie"),
                         Style(id: "beach", name: "Beach"), Style(id: "rustic", name: "Rustic barn"),
                         Style(id: "cocktail", name: "Cocktail")]

    /// A ready-made board replaces any earlier one; the couple's own photos stay first.
    static func photos(_ current: [String], using style: Style) -> [String] {
        Array((current.filter { !$0.contains("/images/moods/") } + style.photos).prefix(maxPhotos))
    }

    struct Choice: Hashable {
        let label: String
        let points: [String: Int]
    }

    static let quiz: [(question: String, choices: [Choice])] = [
        ("Where is it?", [Choice(label: "Garden or park", points: ["garden": 2]),
                          Choice(label: "Ballroom or hotel", points: ["blacktie": 2]),
                          Choice(label: "Beach or by the water", points: ["beach": 2]),
                          Choice(label: "Barn or farm", points: ["rustic": 2]),
                          Choice(label: "Rooftop, bar or restaurant", points: ["cocktail": 2])]),
        ("When is it?", [Choice(label: "Daytime", points: ["garden": 1, "beach": 1, "rustic": 1]),
                         Choice(label: "Evening", points: ["blacktie": 1, "cocktail": 1])]),
        ("How dressed up?", [Choice(label: "Relaxed", points: ["beach": 1, "rustic": 1]),
                             Choice(label: "Dressy", points: ["garden": 1, "cocktail": 1]),
                             Choice(label: "Very formal", points: ["blacktie": 2])]),
    ]

    /// The style with the most points. The place (first answer) settles ties.
    static func result(_ answers: [Choice]) -> Style {
        func score(_ style: Style) -> Int { answers.reduce(0) { $0 + ($1.points[style.id] ?? 0) } }
        let best = styles.map(score).max() ?? 0
        let top = styles.filter { score($0) == best }
        return top.first { answers.first?.points[$0.id] != nil } ?? top.first ?? styles[0]
    }

    // MARK: Links

    static func isWeb(_ photo: String) -> Bool { photo.hasPrefix("http://") || photo.hasPrefix("https://") }

    /// The web address in pasted text ("Check out my board https://…"), tidied up.
    static func boardLink(_ text: String) -> String {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return "" }
        func match(_ pattern: String) -> String? {
            value.range(of: pattern, options: [.regularExpression, .caseInsensitive]).map { String(value[$0]) }
        }
        let found = match(#"https?://\S+"#) ?? match(#"(?:[\w-]+\.)?(?:pinterest\.[a-z.]+|pin\.it)/\S+"#) ?? value
        let url = found.range(of: "^https?://", options: [.regularExpression, .caseInsensitive]) != nil ? found : "https://\(found)"
        guard url.localizedCaseInsensitiveContains("pinterest.") else { return url }
        return url.replacingOccurrences(of: "[?#].*$", with: "", options: .regularExpression)
    }

    /// A full board address from a Pinterest username and board name ("Our Wedding" → our-wedding).
    static func boardFromName(user: String, board: String) -> String {
        let u = user.trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: "^@", with: "", options: .regularExpression)
            .replacingOccurrences(of: #"^.*pinterest\.[a-z.]+/"#, with: "", options: [.regularExpression, .caseInsensitive])
            .replacingOccurrences(of: "/.*$", with: "", options: .regularExpression)
        let b = board.trimmingCharacters(in: .whitespaces).lowercased()
            .replacingOccurrences(of: "['’]", with: "", options: .regularExpression)
            .replacingOccurrences(of: "[^a-z0-9]+", with: "-", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: "-"))
        return u.isEmpty || b.isEmpty ? "" : "https://www.pinterest.com/\(u)/\(b)/"
    }

    static func webURL(_ text: String) -> URL? {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty, let url = URL(string: isWeb(value.lowercased()) ? value : "https://\(value)"),
              let host = url.host, host.contains(".") else { return nil }
        return url
    }

    static func buttonTitle(_ link: String) -> String {
        link.range(of: #"pinterest\.|pin\.it"#, options: [.regularExpression, .caseInsensitive]) != nil
            ? "See the Pinterest board" : "See more ideas"
    }
}

/// Ready-made events to start from.
struct EventSuggestion: Identifiable {
    let type: String
    let name: String
    let welcome: String
    let dress: String
    var rsvp = true
    var id: String { name }

    static let all = [
        EventSuggestion(type: "Engagement Party", name: "Engagement Party", welcome: "Come celebrate with us! We can’t wait to toast to what’s ahead.", dress: "Cocktail attire"),
        EventSuggestion(type: "Bridal Shower", name: "Bridal Shower", welcome: "Join us for brunch, games and a little pampering.", dress: "Garden party"),
        EventSuggestion(type: "Bachelor/ette Party", name: "Bachelor/ette Party", welcome: "One last big night out before the wedding.", dress: "Casual"),
        EventSuggestion(type: "Rehearsal Dinner", name: "Rehearsal Dinner", welcome: "Thank you for being part of our day. Join us for dinner after the rehearsal.", dress: "Smart casual"),
        EventSuggestion(type: "Welcome Party", name: "Welcome Party", welcome: "Join us for drinks before the big day.", dress: "Cocktail attire"),
        EventSuggestion(type: "Ceremony & Reception", name: "Ceremony & Reception", welcome: "We can’t wait to celebrate with you.", dress: "Formal"),
        EventSuggestion(type: "Other", name: "After Party", welcome: "The night isn’t over yet! Keep dancing with us.", dress: "Cocktail attire", rsvp: false),
        EventSuggestion(type: "Farewell Brunch", name: "Farewell Brunch", welcome: "One more morning together before everyone heads home.", dress: "Casual", rsvp: false),
    ]
}

/// A guest read from a pasted list: one per line, with "+1", "& guest" or "(4)" for party size.
struct PastedGuest: Hashable {
    let name: String
    let party: Int

    static func list(from text: String) -> [PastedGuest] {
        var lines = text.components(separatedBy: .newlines)
        if lines.filter({ !$0.trimmingCharacters(in: .whitespaces).isEmpty }).count == 1, !text.contains("\t") {
            lines = text.components(separatedBy: CharacterSet(charactersIn: ",;"))
        }
        return lines.compactMap(read)
    }

    private static func read(_ raw: String) -> PastedGuest? {
        let cells = raw.components(separatedBy: "\t").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        guard var line = cells.first, groups(line, #"(?i)^((first|full|last)\s*)?name|^guests?\b|^given"#) == nil else { return nil }
        let nameish = #"^[\p{L}'’.-]+$"#
        if cells.count >= 2, groups(cells[0], nameish) != nil, groups(cells[1], nameish) != nil {
            // First and last name in two columns, then maybe a party size.
            let rest = cells.dropFirst(2).joined(separator: " ")
            line = "\(cells[0]) \(cells[1])"
            if groups(rest, #"^\d{1,2}$"#) != nil { line += " (\(rest))" } else if groups(rest, #"\+\s*\d"#) != nil { line += " \(rest)" }
        } else if cells.count >= 2, groups(cells[1], #"^\d{1,2}$"#) != nil {
            line = "\(cells[0]) (\(cells[1]))"
        }
        line = line.replacingOccurrences(of: #"<[^>]*>|\S+@\S+|\+?\(?\d[\d\s().-]{7,}\d"#, with: " ", options: .regularExpression)
        line = line.replacingOccurrences(of: #"(?i)^\s*(?:[-*•·◦▪☐☑✓✔]|\[[ x]?\]|\d+[.)])\s*"#, with: "", options: .regularExpression)
        var party = 1
        if let m = groups(line, #"(?i)\+\s*(\d+)|\s(?:and|&|\+)\s*(?:a\s+)?guest\b"#) {
            party += min(Int(m[1]) ?? 1, 10)
            line = line.replacingOccurrences(of: m[0], with: " ")
        }
        if let m = groups(line, #"(?i)\((\d{1,2})\)\s*$|\s[x×]\s?(\d{1,2})\s*$"#) {
            party = Int(m[1]) ?? Int(m[2]) ?? 1
            line = line.replacingOccurrences(of: m[0], with: " ")
        } else if party == 1, groups(line, #"(?i)\s(?:&|and)\s"#) != nil {
            party = 2
        }
        let name = line.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: " ,;:-"))
        guard groups(name, #"\p{L}"#) != nil else { return nil }
        return PastedGuest(name: name, party: min(max(party, 1), 10))
    }

    /// The whole match, then each group ("" when a group isn't there). Nil when nothing matches.
    private static func groups(_ text: String, _ pattern: String) -> [String]? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return nil }
        return (0..<match.numberOfRanges).map { Range(match.range(at: $0), in: text).map { String(text[$0]) } ?? "" }
    }
}
