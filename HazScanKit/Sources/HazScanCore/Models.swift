import Foundation

/// The CFR edition the bundled text was taken from. Shown on screen so an
/// inspector can tell which text the results are based on.
public struct Edition: Codable, Equatable, Sendable {
    public let label: String
    public let effectiveDate: String
    public let sourceURL: String
    /// Date the corpus was built from the eCFR.
    public let built: String?
    /// How the text was obtained and checked.
    public let method: String?

    enum CodingKeys: String, CodingKey {
        case label, built, method
        case effectiveDate = "effective_date"
        case sourceURL = "source_url"
    }
}

/// One material the app covers: the app's own data (search keywords, input
/// choices, placard mapping) joined to its exact row of the Hazardous
/// Materials Table. Every table value comes from `row`, never from app data.
public struct Material: Codable, Identifiable, Hashable, Sendable {
    public struct Placard: Codable, Hashable, Sendable {
        public let name: String
        public let table: String
    }

    public struct DeclarationOption: Codable, Hashable, Identifiable, Sendable {
        public let id: String
        public let label: String
    }

    public let id: String
    public let unID: String
    /// Column 2 in roman type: the proper shipping name (§ 172.101(c)(2)).
    public let properShippingName: String
    public let placard: Placard?
    public let pihZone: String?
    public let pihSpecialProvision: String?
    public let marinePollutant: Bool
    public let defaultState: PhysicalState
    public let basicDescription: String
    public let keywords: [String]
    public let packagingOptions: [PackagingType]
    public let declarationOptions: [DeclarationOption]
    public let notCovered: [String]

    /// The exact table row, attached when the data store loads.
    public internal(set) var row: HMTRow?

    /// True when the checklist rules were reviewed for this material; false
    /// when the checklist is generated from the Table columns alone.
    public var isReviewed: Bool { row?.isReviewed ?? false }

    /// A material for a Table row without hand-written data. Values that are
    /// not in the row (placard, inhalation zone, marine pollutant) are
    /// derived from the bundled text by the data store.
    init(row: HMTRow, id: String, placard: Placard?, pihZone: String?, pihSpecialProvision: String?, marinePollutant: Bool) {
        self.id = id
        self.row = row
        unID = row.value(.identificationNumber) ?? ""
        properShippingName = row.properShippingName
        self.placard = placard
        self.pihZone = pihZone
        self.pihSpecialProvision = pihSpecialProvision
        self.marinePollutant = marinePollutant
        let hazardClass = row.value(.hazardClass) ?? ""
        let words = row.properShippingName.lowercased()
        if words.contains("liquid") { defaultState = .liquid }
        else if words.contains("solid") { defaultState = .solid }
        else if hazardClass.hasPrefix("2") { defaultState = .gas }
        else if hazardClass == "3" { defaultState = .liquid }
        else { defaultState = .solid }
        let labels = (row.value(.labels) ?? "").split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        let subsidiary = labels.filter { $0 != hazardClass && !$0.isEmpty }
        var description = "\(unID), \(row.names.first ?? row.properShippingName), \(hazardClass)"
        if !subsidiary.isEmpty { description += " (\(subsidiary.joined(separator: ", ")))" }
        if let pg = row.value(.packingGroup), !pg.isEmpty { description += ", PG \(pg)" }
        basicDescription = description
        keywords = []
        let eightA = row.value(.exceptions) ?? ""
        packagingOptions = eightA.isEmpty || eightA == "None" ? [.nonBulk] : [.nonBulk, .limitedQuantity]
        declarationOptions = []
        notCovered = [
            "Checklist generated from the Table columns and the bundled text. Not reviewed by an instructor for this material.",
            "Special provisions and Column 8A exceptions are shown word for word but are not evaluated.",
            "Bulk packaging (Column 8C), aircraft quantity limits (Columns 9A and 9B) and segregation from other cargo are not evaluated.",
        ]
    }

    enum CodingKeys: String, CodingKey {
        case id, placard, keywords
        case unID = "un_id"
        case properShippingName = "proper_shipping_name"
        case pihZone = "pih_zone"
        case pihSpecialProvision = "pih_special_provision"
        case marinePollutant = "marine_pollutant"
        case defaultState = "default_state"
        case basicDescription = "basic_description"
        case packagingOptions = "packaging_options"
        case declarationOptions = "declaration_options"
        case notCovered = "not_covered"
    }

    // MARK: Table values, read from the row

    private func column(_ c: HMTColumn) -> String { row?.value(c) ?? "" }
    /// Codes in a column. Split at commas and spaces: the published cell is
    /// kept as is, but one source cell lacks a comma ("B120 IB8").
    private func list(_ c: HMTColumn) -> [String] {
        column(c).split(whereSeparator: { $0 == "," || $0.isWhitespace }).map(String.init)
    }

    /// Stowage codes in Column 10B. Some published cells end a code with a
    /// period ("52."), mark one with an asterisk ("124*") or join with "and";
    /// § 176.84 lists the codes without them. The cell itself is shown as published.
    private func codes(_ c: HMTColumn) -> [String] {
        list(c).map { String($0.trimmingCharacters(in: CharacterSet(charactersIn: ".*"))) }.filter { !$0.isEmpty && $0 != "and" }
    }

    /// Column 2 in full, including words in italics.
    public var tableDescription: String { column(.description) }
    public var hazardClass: String { column(.hazardClass) }
    public var packingGroup: String? { column(.packingGroup).isEmpty ? nil : column(.packingGroup) }
    public var labels: [String] { list(.labels) }
    public var specialProvisions: [String] { list(.specialProvisions) }
    public var exceptionsRef: String { column(.exceptions) }
    public var nonbulkRef: String { column(.nonBulk) }
    public var bulkRefs: [String] { list(.bulk) }
    public var stowageCategory: String { column(.stowageLocation) }
    public var stowageCodes: [String] { codes(.stowageOther) }
}

public enum PhysicalState: String, Codable, CaseIterable, Identifiable, Sendable {
    case solid, liquid, gas
    public var id: String { rawValue }
    public var label: String { rawValue.capitalized }
}

public enum PackagingType: String, Codable, CaseIterable, Identifiable, Sendable {
    case nonBulk = "non_bulk"
    case limitedQuantity = "limited_quantity"
    public var id: String { rawValue }
    public var label: String {
        switch self {
        case .nonBulk: return "Non-bulk packages"
        case .limitedQuantity: return "Limited quantity"
        }
    }
}

public enum TransportMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case vessel, highway
    public var id: String { rawValue }
    public var label: String { rawValue.capitalized }
}

public enum QuantityUnit: String, Codable, CaseIterable, Identifiable, Sendable {
    case kg, L
    public var id: String { rawValue }
}

/// What the shipping paper declares for one item. The only input to the rule engine.
public struct ShipmentItem: Hashable, Sendable {
    public var material: Material
    public var quantity: Double
    public var unit: QuantityUnit
    public var state: PhysicalState
    public var packaging: PackagingType
    public var mode: TransportMode
    public var declarations: Set<String>

    public init(
        material: Material,
        quantity: Double,
        unit: QuantityUnit,
        state: PhysicalState? = nil,
        packaging: PackagingType = .nonBulk,
        mode: TransportMode = .vessel,
        declarations: Set<String> = []
    ) {
        self.material = material
        self.quantity = quantity
        self.unit = unit
        self.state = state ?? material.defaultState
        self.packaging = packaging
        self.mode = mode
        self.declarations = declarations
    }

    public var quantityText: String {
        "\(quantity.formatted(.number.precision(.fractionLength(0...2)))) \(unit.rawValue)"
    }
}

public enum RuleCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case documentation, marking, labeling, placarding, packaging, stowage
    public var id: String { rawValue }
    public var label: String { rawValue.capitalized }
}

public enum RuleKind: String, Codable, Sendable {
    /// Something that must be present or true.
    case requirement
    /// An exception that appears to be claimed; the inspector verifies eligibility.
    case exception
    /// The declaration conflicts with the table row.
    case flag
}

/// Where a piece of regulatory text comes from: a paragraph by its eCFR
/// identifier ("173.185(c)(1)"), or a coded entry of a section ("176.84" code "156").
public struct SourceRef: Codable, Hashable, Sendable {
    public let passage: String?
    public let section: String?
    public let code: String?

    public init(passage: String) {
        self.passage = passage
        self.section = nil
        self.code = nil
    }

    public init(section: String, code: String) {
        self.passage = nil
        self.section = section
        self.code = code
    }
}

/// A word-for-word fragment of a passage, shown in bold on the checklist.
/// `passage` is set when the fragment comes from a passage other than the
/// one the item cites (for example the lead-in of the parent paragraph).
public struct ExcerptFragment: Codable, Hashable, Sendable {
    public let passage: String?
    public let text: String

    public init(passage: String?, text: String) {
        self.passage = passage
        self.text = text
    }
}

public struct Rule: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    /// App label for the checklist item. Not regulatory text.
    public let title: String
    /// Inspector guidance in plain words. Not regulatory text; shown apart from it.
    public let guidance: String
    public let category: RuleCategory
    public let kind: RuleKind
    public let citation: String
    public let source: SourceRef
    /// Exact fragments of the source, in order.
    public let excerpt: [ExcerptFragment]
    public let verificationHint: String
    /// All top-level conditions must hold.
    public let conditions: [Condition]
    public let trace: String

    enum CodingKeys: String, CodingKey {
        case id, title, guidance, category, kind, citation, source, excerpt, conditions, trace
        case verificationHint = "verification_hint"
    }
}
