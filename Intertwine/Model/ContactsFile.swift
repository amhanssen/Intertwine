import Foundation

/// Reads names from a contacts file: a vCard (.vcf), a CSV, or a plain list of names.
enum ContactsFile {
    static func people(in url: URL) -> [PastedGuest] {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else { return [] }
        let text = (String(data: data, encoding: .utf8) ?? String(decoding: data, as: UTF8.self))
            .replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        return people(in: text, isCSV: url.pathExtension.lowercased() == "csv")
    }

    static func people(in text: String, isCSV: Bool) -> [PastedGuest] {
        let names: [String]
        if text.range(of: "BEGIN:VCARD", options: .caseInsensitive) != nil {
            names = vcard(text)
        } else if isCSV {
            names = csv(text)
        } else {
            return PastedGuest.list(from: text)
        }
        return names.map { PastedGuest(name: $0, party: 1) }
    }

    private static func vcard(_ text: String) -> [String] {
        // Long lines are wrapped onto the next line, starting with a space.
        let lines = text.replacingOccurrences(of: "\n[ \t]", with: "", options: .regularExpression).components(separatedBy: "\n")
        var names: [String] = [], full = "", parts = ""
        for line in lines {
            guard let colon = line.firstIndex(of: ":") else { continue }
            let value = String(line[line.index(after: colon)...])
            let key = String(line[..<colon]).components(separatedBy: ";")[0].uppercased()
                .replacingOccurrences(of: #"^ITEM\d+\."#, with: "", options: .regularExpression)
            switch key {
            case "BEGIN":
                full = ""
                parts = ""
            case "FN":
                full = plain(value)
            case "N":
                // Last;First, with any ; inside a name written as \;
                let cells = value.replacingOccurrences(of: #"\;"#, with: "\u{1}").components(separatedBy: ";")
                    .map { plain($0.replacingOccurrences(of: "\u{1}", with: #"\;"#)) }
                parts = [cells.count > 1 ? cells[1] : "", cells[0]].filter { !$0.isEmpty }.joined(separator: " ")
            case "END":
                if !full.isEmpty { names.append(full) } else if !parts.isEmpty { names.append(parts) }
            default:
                break
            }
        }
        return names
    }

    private static func plain(_ value: String) -> String {
        value.replacingOccurrences(of: #"\\[nN]"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"\\([,;\\])"#, with: "$1", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
    }

    private static func csv(_ text: String) -> [String] {
        let rows = cells(text).filter { row in row.contains { !$0.isEmpty } }
        guard let header = rows.first?.map({ $0.lowercased() }) else { return [] }
        func column(_ names: String...) -> Int? { header.firstIndex { names.contains($0) } }
        let full = column("name", "full name", "display name")
        let first = column("first name", "given name"), last = column("last name", "family name")
        if full == nil && first == nil { return rows.map { $0[0] }.filter { !$0.isEmpty } }
        return rows.dropFirst().map { row in
            func cell(_ index: Int?) -> String { index.flatMap { $0 < row.count ? row[$0] : nil } ?? "" }
            return cell(full).isEmpty ? [cell(first), cell(last)].filter { !$0.isEmpty }.joined(separator: " ") : cell(full)
        }.filter { !$0.isEmpty }
    }

    /// Splits CSV into rows of cells, allowing quoted cells with commas and line breaks.
    private static func cells(_ text: String) -> [[String]] {
        var rows: [[String]] = [[]], cell = "", quoted = false
        let chars = Array(text.hasPrefix("\u{FEFF}") ? String(text.dropFirst()) : text)
        func clean(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }
        var i = 0
        while i < chars.count {
            let c = chars[i]
            if quoted {
                if c == "\"", i + 1 < chars.count, chars[i + 1] == "\"" {
                    cell.append("\"")
                    i += 1
                } else if c == "\"" { quoted = false } else { cell.append(c) }
            } else if c == "\"" { quoted = true
            } else if c == "," {
                rows[rows.count - 1].append(clean(cell))
                cell = ""
            } else if c == "\n" {
                rows[rows.count - 1].append(clean(cell))
                cell = ""
                rows.append([])
            } else { cell.append(c) }
            i += 1
        }
        rows[rows.count - 1].append(clean(cell))
        return rows
    }
}
