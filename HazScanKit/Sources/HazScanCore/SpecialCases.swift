import Foundation

/// A hand-reviewed exception, stored in `exceptions.json`. Every quoted
/// string in it is an exact fragment of the passage it names; a test checks
/// this. `input` labels are the app's own words and are shown as guidance.
public struct CuratedException: Codable, Identifiable, Hashable, Sendable {
    public struct ConditionRef: Codable, Hashable, Sendable {
        /// What the inspector needs to find out (guidance, not regulatory text).
        public let input: String
        public let passage: String
        /// Exact fragment of `passage` that states the condition.
        public let text: String
    }

    public struct ModeBasis: Codable, Hashable, Sendable {
        public let passage: String
        public let text: String
    }

    public let id: String
    public let title: String
    public let materials: [String]
    public let passage: String
    public let excerpt: [ExcerptFragment]
    /// Modes the cited text limits the exception to; nil when the text sets no mode limit.
    public let modes: [String]?
    /// The exact words that set the mode limit.
    public let modeBasis: ModeBasis?
    public let conditions: [ConditionRef]

    enum CodingKeys: String, CodingKey {
        case id, title, materials, passage, excerpt, modes, conditions
        case modeBasis = "mode_basis"
    }
}

/// What the app can say about whether an exception or special case applies.
/// The app never says "exempt": at most it reports that the cited text itself
/// rules out the declared mode.
public enum Applicability: Hashable, Sendable {
    /// The default. The inspector must check every condition.
    case notDetermined
    /// The cited text limits the provision to other modes. `basis` quotes it.
    case notForMode(TransportMode, basis: ExcerptFragment)
    /// Column 8A reads "None".
    case noneAuthorized

    public var label: String {
        switch self {
        case .notDetermined: return "Applicability not determined"
        case .notForMode(let mode, _): return "Not available by \(mode.label.lowercased()) under the cited text"
        case .noneAuthorized: return "Column 8A: None"
        }
    }

    /// Short form for badges on cards; `label` keeps the full wording.
    public var shortLabel: String {
        switch self {
        case .notDetermined: return "Not determined"
        case .notForMode(let mode, _): return "Not by \(mode.label.lowercased())"
        case .noneAuthorized: return "8A: None"
        }
    }
}

/// One entry of the "Exceptions & Special Cases" section.
public struct SpecialCase: Identifiable, Hashable, Sendable {
    public enum Kind: String, Sendable {
        case columnEightA = "Column 8A packaging exceptions"
        case exception = "Exception"
        case specialProvision = "Special provision"
    }

    public let id: String
    public let kind: Kind
    /// App label. Not regulatory text.
    public let title: String
    /// The passage the entry rests on; its complete provision is the detail view.
    public let passage: Passage
    public let citation: String
    /// Exact fragments shown in bold.
    public let excerpt: [ExcerptFragment]
    public let conditions: [CuratedException.ConditionRef]
    public let applicability: Applicability
    /// For special provisions: the paragraph of § 172.102(b) that states the
    /// scope of the code's letter, quoted exactly.
    public let scope: Passage?
    /// For column 8A: the paragraphs of the referenced section, as an index.
    public let index: [Passage]
    /// The table value the entry comes from, exactly as published.
    public let tableValue: String?
}

/// An entry of Appendix A or B to § 172.101 whose name relates to the material.
public struct AppendixEntry: Identifiable, Hashable, Sendable {
    public enum Match: Hashable, Sendable {
        /// Same name as the proper shipping name.
        case identical
        /// The proper shipping name followed by a comma and a qualifier
        /// ("Gasoline, leaded"). Not the same entry; shown so the inspector can judge.
        case related
    }

    public let appendix: String
    public let heading: Passage
    public let tableTitle: Passage?
    public let header: Passage?
    public let row: Passage
    public let match: Match
    public var id: String { row.id }

    /// "Appendix A to § 172.101". Appendices to § 172.101 are not appendices to Part 172.
    public var citation: String { "Appendix \(appendix) to § 172.101" }
    /// The entry's name cell.
    public var name: String { (appendix == "B" ? row.cells?[1] : row.cells?[0]) ?? "" }
}

extension DataStore {
    // MARK: Exceptions & special cases

    /// Every exception and special case to show for a declared item, in a
    /// fixed order: column 8A, curated exceptions, then each special
    /// provision of column 7. Curated exceptions already shown as checklist
    /// findings (same source passage) are left out to avoid a duplicate.
    public func specialCases(for item: ShipmentItem, excluding findings: [Finding] = []) -> [SpecialCase] {
        let m = item.material
        var out: [SpecialCase] = []

        // Column 8A.
        let eightA = m.exceptionsRef
        if let explain = passages["172.101(i)(1)"] {
            if eightA == "None" {
                out.append(SpecialCase(
                    id: "8A", kind: .columnEightA, title: "Column 8A: None", passage: explain,
                    citation: citation(for: explain),
                    excerpt: [ExcerptFragment(passage: nil, text: "A “None” in this column means no packaging exceptions are authorized, except as may be provided by special provisions in Column 7.")],
                    conditions: [], applicability: .noneAuthorized, scope: nil, index: [], tableValue: eightA))
            } else if !eightA.isEmpty {
                let sectionID = "173.\(eightA)"
                let index = sections[sectionID]?.passages.filter { $0.kind == .paragraph && $0.depth == 1 } ?? []
                out.append(SpecialCase(
                    id: "8A", kind: .columnEightA, title: "Column 8A: § \(sectionID)", passage: explain,
                    citation: citation(for: explain),
                    excerpt: [ExcerptFragment(passage: nil, text: "Column 8A contains exceptions from some of the requirements of this subchapter.")],
                    conditions: [], applicability: .notDetermined, scope: nil, index: index, tableValue: eightA))
            }
        }

        // Curated exceptions.
        let shown = Set(findings.compactMap { sourcePassage(for: $0.rule)?.id })
        for e in exceptions where e.materials.contains(m.id) && !shown.contains(e.passage) {
            guard let passage = passages[e.passage] else { continue }
            var applicability = Applicability.notDetermined
            if let modes = e.modes, !modes.contains(item.mode.rawValue), let basis = e.modeBasis {
                applicability = .notForMode(item.mode, basis: ExcerptFragment(passage: basis.passage, text: basis.text))
            }
            out.append(SpecialCase(
                id: e.id, kind: .exception, title: e.title, passage: passage, citation: citation(for: passage),
                excerpt: e.excerpt, conditions: e.conditions, applicability: applicability,
                scope: nil, index: [], tableValue: nil))
        }

        // Special provisions, column 7.
        for code in m.specialProvisions {
            guard let head = resolve(SourceRef(section: "172.102", code: code)) else {
                // Cited in Column 7 but not in § 172.102 of this edition: say so; show no substitute.
                if let general = passages["172.102(a)"] {
                    out.append(SpecialCase(
                        id: "sp-\(code)", kind: .specialProvision,
                        title: "Special provision \(code): no text in § 172.102 of this edition", passage: general,
                        citation: citation(for: general), excerpt: [], conditions: [], applicability: .notDetermined,
                        scope: scopePassage(for: code), index: [], tableValue: code))
                }
                continue
            }
            let scope = scopePassage(for: code)
            var applicability = Applicability.notDetermined
            if let scope, let mode = Self.scopeMode(of: code), mode != item.mode.rawValue,
               let words = Self.scopeWords(code: code, in: scope.text) {
                applicability = .notForMode(item.mode, basis: ExcerptFragment(passage: scope.id, text: words))
            }
            out.append(SpecialCase(
                id: "sp-\(code)", kind: .specialProvision, title: "Special provision \(code)", passage: head,
                citation: citation(for: head), excerpt: [ExcerptFragment(passage: nil, text: Excerpt.leading(head.text, droppingPrefix: code))],
                conditions: [], applicability: applicability, scope: scope, index: [], tableValue: code))
        }
        return out
    }

    /// The paragraph of § 172.102(b) that states the scope of a code's letters.
    public func scopePassage(for code: String) -> Passage? {
        let letters = code.prefix { $0.isLetter }
        let n: Int
        switch letters {
        case "": n = 1
        case "A": n = 2
        case "B": n = 3
        case "IB", "IP": n = 4
        case "N": n = 5
        case "R": n = 6
        case "T": n = 7
        case "TP": n = 8
        case "W": n = 9
        default: return nil
        }
        return passages["172.102(b)(\(n))"]
    }

    /// The mode a code's letter limits it to, when the letter is mode-based.
    static func scopeMode(of code: String) -> String? {
        switch code.prefix(while: \.isLetter) {
        case "A": return "air"
        case "R": return "rail"
        case "W": return "vessel"
        default: return nil
        }
    }

    /// The exact words of the scope paragraph that limit the mode.
    static func scopeWords(code: String, in text: String) -> String? {
        for phrase in ["applies only to transportation by aircraft", "applies only to transportation by rail", "applies only to transportation by water"]
        where text.contains(phrase) {
            return phrase
        }
        return nil
    }

    // MARK: Appendices to § 172.101

    public func appendixEntries(for material: Material) -> [AppendixEntry] {
        // One entry can match two names (identical to one, related to the
        // other); the identical match wins.
        let names = material.row?.names ?? [material.properShippingName]
        let all = names.flatMap { appendixEntries(properShippingName: $0) }
        var out: [AppendixEntry] = []
        for e in all where !out.contains(where: { $0.id == e.id }) {
            out.append(all.first { $0.id == e.id && $0.match == .identical } ?? e)
        }
        return out
    }

    public func appendixEntries(properShippingName: String) -> [AppendixEntry] {
        guard let section = sections["172.101"] else { return [] }
        let name = properShippingName.lowercased()
        var out: [AppendixEntry] = []
        var heading: Passage?
        var title: Passage?
        var header: Passage?
        for p in section.passages where p.region.hasPrefix("appendix-") {
            switch p.kind {
            case .heading where p.text.hasPrefix("Appendix "): heading = p; title = nil; header = nil
            case .tableTitle: title = p; header = nil
            case .tableHeader: header = p
            case .row:
                guard let heading, let cells = p.cells else { continue }
                let appendix = p.region == "appendix-a" ? "A" : "B"
                let entry = (appendix == "B" ? cells.dropFirst().first : cells.first)?.lowercased() ?? ""
                let match: AppendixEntry.Match? = entry == name ? .identical : (entry.hasPrefix(name + ",") ? .related : nil)
                if let match {
                    out.append(AppendixEntry(appendix: appendix, heading: heading, tableTitle: title, header: header, row: p, match: match))
                }
            default: break
            }
        }
        return out
    }

    /// The introductory paragraphs of Appendix A or B to § 172.101.
    public func appendixIntroduction(_ appendix: String) -> [Passage] {
        let region = "appendix-\(appendix.lowercased())"
        return sections["172.101"]?.passages.filter { $0.region == region && ($0.kind == .text || $0.kind == .heading) } ?? []
    }

    // MARK: HMT rows

    /// The table-row passage of a row.
    public func passage(for row: HMTRow) -> Passage? { passages[row.passage] }

    /// The paragraph of § 172.101(b) that explains a Column 1 symbol.
    public func symbolMeaning(_ symbol: String) -> Passage? {
        let n: Int
        switch symbol {
        case "+": n = 1
        case "A": n = 2
        case "D": n = 3
        case "G": n = 4
        case "I": n = 5
        case "W": n = 6
        default: return nil
        }
        return passages["172.101(b)(\(n))"]
    }
}

// MARK: Lookup: covered materials, reference rows, "see" entries, notices

public struct Lookup: Equatable, Sendable {
    public var match: MaterialMatch
    /// "see" entries whose name matches the query, with what they point to.
    public var seeEntries: [SeeEntry]
    /// A term the query names that does not occur anywhere in the searched
    /// parts of the edition (for example "ORM-D").
    public var absentTerm: String?
}

extension DataStore {
    public func lookup(_ query: String) -> Lookup {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        var result = Lookup(match: match(q), seeEntries: [], absentTerm: nil)
        guard !q.isEmpty else { return result }
        let typed = Self.lookupWords(q.lowercased())

        // "see" entries: the inspector typed the referring name.
        result.seeEntries = seeEntries.filter { e in
            let words = Self.lookupWords(e.name.lowercased())
            return !typed.isEmpty && typed.allSatisfy { t in words.contains { $0.hasPrefix(t) } }
        }
        // Follow a "see" reference when the query is that entry's name, or
        // when nothing else matches.
        let exactSee = result.seeEntries.first { $0.name.lowercased() == q.lowercased() }
        if let see = exactSee ?? (result.match == .none ? result.seeEntries.first : nil) {
            result.match = match(see.target)
        }

        // Terms that are not in the edition at all.
        func letters(_ s: String) -> String { String(s.lowercased().filter { $0.isLetter || $0.isNumber }) }
        for (term, count) in termCounts where count == 0 && letters(q).contains(letters(term)) {
            result.absentTerm = term
        }
        return result
    }

    private static func lookupWords(_ text: String) -> [String] {
        text.split { !$0.isLetter && !$0.isNumber }.map(String.init)
    }
}

/// Picking a short excerpt without changing a word: the leading sentence(s)
/// of a passage, cut only at a sentence end. The result is always a
/// contiguous substring of the source.
public enum Excerpt {
    public static func leading(_ text: String, droppingPrefix prefix: String? = nil, limit: Int = 280) -> String {
        var body = Substring(text)
        if let prefix, body.hasPrefix(prefix + " ") { body = body.dropFirst(prefix.count + 1) }
        if body.count <= limit { return String(body) }
        // Sentence ends: ". " followed by an upper-case letter or quote, not after a common abbreviation.
        var best: String.Index?
        var i = body.startIndex
        while let dot = body[i...].firstIndex(of: ".") {
            let after = body.index(after: dot)
            if after < body.endIndex, body[after] == " ", body.index(after: after) < body.endIndex {
                let next = body[body.index(after: after)]
                let before = body[body.startIndex..<dot].split(separator: " ").last.map(String.init) ?? ""
                let abbreviation = ["e.g", "i.e", "No", "Nos", "U.S", "etc", "§", "§§"].contains(before) || before.count == 1
                if (next.isUppercase || next == "“") && !abbreviation {
                    if body.distance(from: body.startIndex, to: after) <= limit { best = after } else { break }
                }
            }
            i = after
            if i >= body.endIndex { break }
        }
        if let best { return String(body[..<best]) }
        // One long sentence: cut at the last clause boundary inside the limit.
        let window = body.prefix(limit)
        if let comma = window.range(of: ", ", options: .backwards) { return String(body[..<comma.lowerBound]) + "," }
        return String(window)
    }
}
