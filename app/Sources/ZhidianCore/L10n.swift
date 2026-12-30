import Foundation

/// UI copy only. Never apply this to a model identifier, command, or encoded event.
public enum L10n {
    private static let catalog: [String: String] = {
        guard let dir = Bundle.main.resourceURL,
              let data = try? Data(contentsOf: dir.appendingPathComponent("zh-Hans.lproj/Localizable.strings")),
              let values = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: String]
        else { return [:] }
        return values
    }()

    // Single pass so data like "@1" in an app name is never re-interpreted.
    public static func tr(_ key: String, _ args: String...) -> String {
        let text = catalog[key] ?? key
        guard !args.isEmpty else { return text }
        var out = ""
        var i = text.startIndex
        while i < text.endIndex {
            let next = text.index(after: i)
            if text[i] == "@", next < text.endIndex,
               let n = text[next].wholeNumberValue, n > 0, n <= args.count {
                out += args[n - 1]
                i = text.index(after: next)
            } else {
                out.append(text[i])
                i = next
            }
        }
        return out
    }
}

extension L10n {
    public static var isChinese: Bool { !catalog.isEmpty }

    // Keep the stored task and its replay command intact.
    public static func sample(_ title: String) -> String {
        switch title {
        case "open Calculator", "scroll down", "show me a dry run",
             "Search for Jev", "Rename the Q4 deck in Finder", "Find the Kitehouse invoice in Mail",
             "Book Thursday 3 pm with Sam": return tr(title)
        default: return title
        }
    }

    public static func message(_ text: String) -> String {
        guard isChinese else { return text }
        if text.hasSuffix(" already has that note") { return tr("This note already exists") }
        if text.hasSuffix(" already has 5 notes; remove some first") { return tr("Note limit reached") }
        if text.hasPrefix("Live needs a "), let end = text.range(of: " API key:"), end.lowerBound >= text.dropFirst(13).startIndex {
            return tr("Live requires @1", String(text.dropFirst(13).prefix(upTo: end.lowerBound)))
        }
        return tr(text)
    }

    public static func step(_ text: String) -> String {
        guard isChinese else { return text }
        let words = text.split(separator: " ")
        if words.count == 3, words[0] == "Typed", Int(words[1]) != nil, ["char", "chars"].contains(words[2]) {
            return tr("Typed @1 characters", String(words[1]))
        }
        let direct = message(text)
        if direct != text { return direct }
        for (prefix, key) in [("Typed \"", "Typed \"@1\""), ("Said \"", "Said \"@1\""), ("Pointed at \"", "Pointed at \"@1\"")] {
            if text.hasPrefix(prefix), text.hasSuffix("\"") {
                return tr(key, message(String(text.dropFirst(prefix.count).dropLast())))
            }
        }
        for prefix in ["Opened ", "Pressed ", "Waited ", "Not sent: ", "Failed: "] where text.hasPrefix(prefix) {
            return tr(prefix) + message(String(text.dropFirst(prefix.count)))
        }
        if text.hasSuffix(" (not confirmed)") { return tr("@1 (not confirmed)", step(String(text.dropLast(16)))) }
        return text
    }

    /// Translate command names for display only. Arguments keep their original spelling.
    public static func command(_ line: String) -> String {
        guard isChinese else { return line }
        if let exact = catalog[line] { return exact }
        let verb = String(line.prefix(while: { !$0.isWhitespace }))
        guard let label = catalog["action." + verb] else { return line }
        return label + line.dropFirst(verb.count)
    }
}
