import Foundation

/// Marks significant phrases in regulatory text for display. It only
/// splits the text into runs and labels them; joining the runs gives back
/// the source text character for character (a test checks this for every
/// bundled passage).
public enum Highlighter {
    public enum Mark: String, Sendable {
        /// must, shall, may not, not required, is excepted ...
        case obligation
        /// except, unless, only, provided, notwithstanding ...
        case condition
        /// A number with a unit: 454 kg (1,001 pounds), 100 Wh, 30 percent ...
        case quantity
        /// by vessel, by highway, aircraft ...
        case mode
        /// § 173.185(c)(3), paragraph (b)(3)(ii), part 172 ...
        case reference
    }

    public struct Run: Hashable, Sendable {
        public let text: String
        public let mark: Mark?
    }

    private static let patterns: [(Mark, NSRegularExpression)] = {
        func re(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: [.caseInsensitive]) }
        let unit = #"(?:kg|g|L|mL|lb|lbs|pounds?|gallons?|liters?|litres?|Wh|psig|psia|kPa|bar|mm|cm|m|meters?|inches|°C|°F|percent|%|passengers)"#
        return [
            (.reference, re(#"§§?\s?\d+\.\d+[a-z]?(?:\([A-Za-z0-9]+\))*(?:\s?(?:and|or|through|,)\s?(?:§\s?)?\d+\.\d+[a-z]?(?:\([A-Za-z0-9]+\))*)*|\bparagraphs?\s\([a-z0-9]+\)(?:\([A-Za-z0-9]+\))*(?:\s(?:and|or|through)\s\([a-z0-9]+\)(?:\([A-Za-z0-9]+\))*)?|\b(?:sub)?parts?\s\d{3}\b|\bsubparts?\s[A-Z](?:\s(?:through|and)\s[A-Z])?\b|\bspecial provision\s[A-Z]{0,2}\d+"#)),
            (.quantity, re(#"\b\d[\d,]*(?:\.\d+)?\s?"# + unit + #"(?:\s?\(\d[\d,]*(?:\.\d+)?\s?"# + unit + #"\))?(?![A-Za-z])"#)),
            (.obligation, re(#"\b(?:must not|must|shall not|shall|may not|is not required|are not required|not required|is prohibited|are prohibited|prohibited|forbidden|is excepted|are excepted|excepted|not subject to|not authorized)\b"#)),
            (.condition, re(#"\b(?:except|unless|only|provided|notwithstanding|irrespective of|other than|in addition to|regardless of|when|if)\b"#)),
            (.mode, re(#"\b(?:by vessel|by water|by highway|by rail|by aircraft|by motor vehicle|passenger aircraft|cargo aircraft|cargo vessel|passenger vessel|aircraft|vessel|highway|rail)\b"#)),
        ]
    }()

    /// Runs covering the whole text, in order. Earlier patterns win overlaps.
    public static func runs(_ text: String) -> [Run] {
        let ns = text as NSString
        var marks = [Mark?](repeating: nil, count: ns.length)
        for (mark, regex) in patterns {
            for m in regex.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
                let r = m.range
                if (r.location..<(r.location + r.length)).allSatisfy({ marks[$0] == nil }) {
                    for i in r.location..<(r.location + r.length) { marks[i] = mark }
                }
            }
        }
        var runs: [Run] = []
        var start = 0
        while start < ns.length {
            var end = start + 1
            while end < ns.length && marks[end] == marks[start] { end += 1 }
            runs.append(Run(text: ns.substring(with: NSRange(location: start, length: end - start)), mark: marks[start]))
            start = end
        }
        return runs
    }
}
