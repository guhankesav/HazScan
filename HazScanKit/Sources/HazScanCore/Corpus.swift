import CryptoKit
import Foundation

/// One unit of regulatory text exactly as published in the eCFR: a numbered
/// paragraph, an unnumbered paragraph, a heading, or a table row.
///
/// `text` is the source text with whitespace collapsed and nothing else
/// changed. It is never edited by the app; styling is applied on top of it
/// at display time.
public struct Passage: Codable, Identifiable, Hashable, Sendable {
    public enum Kind: String, Codable, Sendable {
        case paragraph, text, heading, row
        case tableTitle = "table_title"
        case tableHeader = "table_header"
        case noteHeader = "note_header"
        case sourceNote = "source_note"
    }

    /// The eCFR paragraph identifier ("173.185(c)(1)(i)") for numbered
    /// paragraphs; otherwise "<section>#<position in the section>".
    public let id: String
    public let kind: Kind
    public let text: String
    /// Table cells, for rows and header rows.
    public let cells: [String]?
    /// Text set in italics in each cell (column 2 of the Table uses italics
    /// for words that are not part of the proper shipping name).
    public let italic: [String]?
    /// The paragraph designators after the section number, "(c)(1)(i)".
    public let label: String?
    public let depth: Int
    /// Enclosing numbered paragraph of a numbered paragraph.
    public let parent: String?
    /// Last numbered paragraph before an unnumbered passage.
    public let under: String?
    /// Position in the complete section as published, before any excerpting.
    public let ordinal: Int
    /// "body", or "hmt", "appendix-a", "appendix-b" inside § 172.101.
    public let region: String
    /// Special provision code (172.102) or stowage code (176.84).
    public let code: String?
    /// True for the sub-items and tables that belong to the code above them.
    public let continuation: Bool?
    public let table: Int?
    /// Cross-references drawn by the eCFR, as paragraph identifiers
    /// ("173.185(c)(3)"), sections ("172.447") or parts ("part 172").
    public let xrefs: [String]
    public let sha256: String
    public let url: String?
    public let hasImage: Bool?
    public let xmlVerified: Bool?

    enum CodingKeys: String, CodingKey {
        case id, kind, text, cells, italic, label, depth, parent, under, ordinal, region, code, continuation, table, xrefs, url
        case sha256
        case hasImage = "has_image"
        case xmlVerified = "xml_verified"
    }

    /// The section number this passage belongs to.
    public var section: String {
        if let hash = id.firstIndex(of: "#") { return String(id[..<hash]) }
        if let paren = id.firstIndex(of: "(") { return String(id[..<paren]) }
        return id
    }
}

/// A section of the CFR as bundled with the app.
public struct Section: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let citation: String
    public let heading: String
    public let sourceURL: String
    /// True when only part of the section is bundled; `excerptRule` says which part.
    public let excerpted: Bool
    public let excerptRule: String?
    /// Number of passages in the complete published section.
    public let totalPassages: Int
    public let passages: [Passage]

    enum CodingKeys: String, CodingKey {
        case id, citation, heading, excerpted, passages
        case sourceURL = "source_url"
        case excerptRule = "excerpt_rule"
        case totalPassages = "total_passages"
    }
}

/// The 14 columns of the Hazardous Materials Table, § 172.101.
public enum HMTColumn: String, CaseIterable, Identifiable, Sendable {
    case symbols = "1"
    case description = "2"
    case hazardClass = "3"
    case identificationNumber = "4"
    case packingGroup = "5"
    case labels = "6"
    case specialProvisions = "7"
    case exceptions = "8A"
    case nonBulk = "8B"
    case bulk = "8C"
    case passengerAircraftRail = "9A"
    case cargoAircraft = "9B"
    case stowageLocation = "10A"
    case stowageOther = "10B"

    public var id: String { rawValue }

    /// Column name as used in the paragraph of § 172.101 that explains it.
    public var name: String {
        switch self {
        case .symbols: return "Symbols"
        case .description: return "Hazardous materials descriptions and proper shipping names"
        case .hazardClass: return "Hazard class or Division"
        case .identificationNumber: return "Identification Numbers"
        case .packingGroup: return "PG"
        case .labels: return "Label Codes"
        case .specialProvisions: return "Special provisions (§ 172.102)"
        case .exceptions: return "Packaging: Exceptions"
        case .nonBulk: return "Packaging: Non-bulk"
        case .bulk: return "Packaging: Bulk"
        case .passengerAircraftRail: return "Quantity limitations: Passenger aircraft/rail"
        case .cargoAircraft: return "Quantity limitations: Cargo aircraft only"
        case .stowageLocation: return "Vessel stowage: Location"
        case .stowageOther: return "Vessel stowage: Other"
        }
    }

    /// The paragraph of § 172.101 that explains the column.
    public var explainedIn: String {
        switch self {
        case .symbols: return "172.101(b)"
        case .description: return "172.101(c)"
        case .hazardClass: return "172.101(d)"
        case .identificationNumber: return "172.101(e)"
        case .packingGroup: return "172.101(f)"
        case .labels: return "172.101(g)"
        case .specialProvisions: return "172.101(h)"
        case .exceptions: return "172.101(i)(1)"
        case .nonBulk: return "172.101(i)(2)"
        case .bulk: return "172.101(i)(3)"
        case .passengerAircraftRail, .cargoAircraft: return "172.101(j)"
        case .stowageLocation, .stowageOther: return "172.101(k)"
        }
    }
}

/// One row of the Hazardous Materials Table with every column as published.
public struct HMTRow: Codable, Hashable, Sendable {
    /// Identifier of the table-row passage in § 172.101.
    public let passage: String
    public let columns: [String: String]
    /// Column 2 in roman type (alternatives joined by " or ").
    public let properShippingName: String
    /// Each proper shipping name in Column 2: roman runs, split at an italic "or".
    public let names: [String]
    /// Column 2 in italics; descriptive, not part of the proper shipping name.
    public let italicText: String
    public let sha256: String
    /// "reviewed" for rows with a hand-reviewed checklist; "table" for rows
    /// whose checklist is generated from the Table columns.
    public let coverage: String

    enum CodingKeys: String, CodingKey {
        case passage, columns, sha256, coverage, names
        case properShippingName = "proper_shipping_name"
        case italicText = "italic_text"
    }

    /// Column 1 symbols, split ("A W" -> ["A", "W"]).
    public var symbols: [String] {
        (value(.symbols) ?? "").split(separator: " ").map(String.init)
    }

    public var isReviewed: Bool { coverage == "reviewed" }

    /// The published value. An empty string is a blank cell in the Table.
    public func value(_ column: HMTColumn) -> String? { columns[column.rawValue] }
}

/// A row of the Table that only refers to another entry, "Petrol, see Gasoline".
public struct SeeEntry: Codable, Hashable, Sendable, Identifiable {
    public let passage: String
    public let name: String
    public let target: String
    /// Column 2 exactly as published.
    public let text: String
    public var id: String { passage }
}

/// An appendix to Part 172 or Part 173 (not the appendices to § 172.101,
/// which are published inside § 172.101 and bundled as its passages).
public struct PartAppendix: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let label: String
    public let heading: String
    /// Always "part" here: these are appendices to a part.
    public let structure: String
    public let sourceURL: String?
    public let bundled: Bool

    enum CodingKeys: String, CodingKey {
        case id, label, heading, structure, bundled
        case sourceURL = "source_url"
    }
}

/// The file `corpus.json`.
struct CorpusFile: Decodable {
    struct HMT: Decodable {
        let section: String
        let columns: [String]
        let rows: [HMTRow]
        let seeEntries: [SeeEntry]

        enum CodingKeys: String, CodingKey {
            case section, columns, rows
            case seeEntries = "see_entries"
        }
    }
    struct TermSearch: Decodable {
        let parts: [String]
        let counts: [String: Int]
    }
    let schema: Int
    let edition: Edition
    let hmt: HMT
    let partAppendices: [PartAppendix]
    let termSearch: TermSearch
    let unresolvedSpecialProvisions: [String]
    let sections: [Section]

    enum CodingKeys: String, CodingKey {
        case schema, edition, hmt, sections
        case partAppendices = "part_appendices"
        case termSearch = "term_search"
        case unresolvedSpecialProvisions = "unresolved_special_provisions"
    }
}

public enum Fidelity {
    /// SHA-256 of text as stored in the corpus, hex encoded.
    public static func sha256(_ text: String) -> String {
        SHA256.hash(data: Data(text.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    /// The only normalisation allowed between source and screen: runs of
    /// whitespace collapse to one space and the ends are trimmed.
    public static func normalized(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    /// True when `displayed` is the passage text, allowing only whitespace
    /// differences. A single changed, added or removed character fails.
    public static func matches(displayed: String, passage: Passage) -> Bool {
        normalized(displayed) == normalized(passage.text) && sha256(passage.text) == passage.sha256
    }

    /// True when `fragment` occurs word for word in the passage.
    public static func isExactFragment(_ fragment: String, of passage: Passage) -> Bool {
        !fragment.isEmpty && normalized(passage.text).contains(normalized(fragment)) && sha256(passage.text) == passage.sha256
    }
}
