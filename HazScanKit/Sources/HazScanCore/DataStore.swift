import Foundation

public enum DataStoreError: Error, LocalizedError, Equatable {
    case missingFile(String)
    case missingTableRow(material: String)
    case unknownSource(rule: String)

    public var errorDescription: String? {
        switch self {
        case .missingFile(let name): return "\(name) is missing from the app."
        case .missingTableRow(let id): return "No exact row of the Hazardous Materials Table for \(id)."
        case .unknownSource(let id): return "Rule \(id) cites text that is not in the bundled regulations."
        }
    }
}

/// The bundled, read-only reference data: edition, regulatory text, table
/// rows, rules and curated exceptions. Public reference data only; no
/// inspection data is ever stored here.
public struct DataStore: Sendable {
    public let edition: Edition
    public let materials: [Material]
    public let rules: [Rule]
    public let exceptions: [CuratedException]
    public let sections: [String: Section]
    public let hmtRows: [HMTRow]
    /// Every row of the Table with an identification number, as a material
    /// that can be inspected. Reviewed materials keep their reviewed data.
    public let tableMaterials: [Material]
    public let seeEntries: [SeeEntry]
    public let partAppendices: [PartAppendix]
    /// Bundled parts that were searched in full for `termCounts`.
    public let searchedParts: [String]
    /// How often a term occurs anywhere in the searched parts of the edition.
    public let termCounts: [String: Int]
    /// Codes cited in Column 7 of some row that have no text in § 172.102 of the edition.
    public let unresolvedSpecialProvisions: [String]
    /// Every passage by identifier.
    public let passages: [String: Passage]
    /// Passages whose text no longer matches its stored SHA-256. Never shown.
    public let failedPassages: Set<String>

    init(file: CorpusFile, materials: [Material], rules: [Rule], exceptions: [CuratedException]) throws {
        edition = file.edition
        sections = Dictionary(uniqueKeysWithValues: file.sections.map { ($0.id, $0) })
        hmtRows = file.hmt.rows
        seeEntries = file.hmt.seeEntries
        partAppendices = file.partAppendices
        searchedParts = file.termSearch.parts
        termCounts = file.termSearch.counts
        unresolvedSpecialProvisions = file.unresolvedSpecialProvisions
        var index: [String: Passage] = [:]
        var failed = Set<String>()
        for section in file.sections {
            for passage in section.passages {
                index[passage.id] = passage
                if Fidelity.sha256(passage.text) != passage.sha256 { failed.insert(passage.id) }
            }
        }
        passages = index
        failedPassages = failed

        // Join each material to its exact table row: same identification
        // number and same proper shipping name (roman type of column 2).
        self.materials = try materials.map { m in
            let rows = file.hmt.rows.filter {
                $0.isReviewed && $0.value(.identificationNumber) == m.unID && $0.properShippingName == m.properShippingName
            }
            guard rows.count == 1 else { throw DataStoreError.missingTableRow(material: m.id) }
            var joined = m
            joined.row = rows[0]
            return joined
        }
        let reviewed = self.materials
        let derive = Derivation(sections: sections, passages: index)
        tableMaterials = file.hmt.rows.enumerated().map { offset, row in
            if let m = reviewed.first(where: { $0.row == row }) { return m }
            return derive.material(for: row, id: "hmt-\(offset)")
        }
        self.rules = rules
        self.exceptions = exceptions
        for rule in rules where resolve(rule.source) == nil {
            throw DataStoreError.unknownSource(rule: rule.id)
        }
    }

    /// Loads the JSON files shipped inside the app. No network access.
    public static func bundled() throws -> DataStore {
        struct MaterialFile: Decodable { let materials: [Material] }
        struct RuleFile: Decodable { let rules: [Rule] }
        struct ExceptionFile: Decodable { let exceptions: [CuratedException] }

        func load<T: Decodable>(_ name: String) throws -> T {
            guard let url = Bundle.module.url(forResource: name, withExtension: "json") else {
                throw DataStoreError.missingFile("\(name).json")
            }
            return try JSONDecoder().decode(T.self, from: Data(contentsOf: url))
        }

        let corpus: CorpusFile = try load("corpus")
        let materialFile: MaterialFile = try load("materials")
        let ruleFile: RuleFile = try load("rules")
        let exceptionFile: ExceptionFile = try load("exceptions")
        return try DataStore(file: corpus, materials: materialFile.materials, rules: ruleFile.rules, exceptions: exceptionFile.exceptions)
    }

    // MARK: Resolving text

    /// The passage a source reference names.
    public func resolve(_ ref: SourceRef) -> Passage? {
        if let id = ref.passage { return passages[id] }
        guard let sectionID = ref.section, let code = ref.code, let section = sections[sectionID] else { return nil }
        return section.passages.first { $0.code == code && $0.continuation != true }
    }

    /// The exact passage a rule rests on.
    public func sourcePassage(for rule: Rule) -> Passage? {
        resolve(rule.source)
    }

    /// The passage text, or nil when it fails its integrity check. Callers
    /// show "source verification failed" rather than any substitute.
    public func verifiedText(_ passage: Passage) -> String? {
        failedPassages.contains(passage.id) ? nil : passage.text
    }

    /// Citation of a passage, built from its eCFR identifier so that it can
    /// never disagree with the text shown.
    public func citation(for passage: Passage) -> String {
        if passage.kind == .paragraph { return "49 CFR \(passage.id)" }
        let section = passage.section
        if section == "172.101", let row = hmtRows.first(where: { $0.passage == passage.id }) {
            return "49 CFR 172.101, Hazardous Materials Table, \(row.value(.identificationNumber) ?? "") \(row.properShippingName)"
        }
        if section == "172.101", passage.region == "appendix-a" { return "Appendix A to § 172.101" }
        if section == "172.101", passage.region == "appendix-b" { return "Appendix B to § 172.101" }
        let base = "49 CFR \(passage.under ?? section)"
        if let code = passage.code {
            return section == "172.102" ? "\(base), special provision \(code)" : "\(base), code \(code)"
        }
        return base
    }

    /// The complete provision starting at a passage: the passage and every
    /// passage below it (sub-paragraphs, sub-items, tables), in published order.
    public func provision(_ passage: Passage) -> [Passage] {
        guard let section = sections[passage.section],
              let start = section.passages.firstIndex(where: { $0.id == passage.id }) else { return [passage] }
        var result = [passage]
        for next in section.passages[(start + 1)...] {
            if belongs(next, to: passage) { result.append(next) } else { break }
        }
        return result
    }

    private func belongs(_ next: Passage, to head: Passage) -> Bool {
        if let code = head.code, head.kind != .paragraph {
            return next.code == code && next.continuation == true
        }
        guard head.kind == .paragraph else { return false }
        if next.kind == .paragraph { return next.id.hasPrefix(head.id + "(") }
        guard let under = next.under, next.region == head.region else { return false }
        return under == head.id || under.hasPrefix(head.id + "(")
    }

    /// Lead-in text of the enclosing paragraphs, outermost first. A child
    /// paragraph often depends on its parent ("Each shipment by water must
    /// have the following...").
    public func ancestors(of passage: Passage) -> [Passage] {
        var chain: [Passage] = []
        var next = passage.parent ?? passage.under
        while let id = next, let p = passages[id] {
            chain.insert(p, at: 0)
            next = p.parent
        }
        return chain
    }

    /// The passages that make up a coded entry (special provision or stowage code).
    public func codedEntry(section: String, code: String) -> [Passage] {
        guard let head = resolve(SourceRef(section: section, code: code)) else { return [] }
        return provision(head)
    }
}

extension DataStore {
    /// Rebuilds the declared shipment of an inspection in this session.
    public func shipmentItem(for record: InspectionRecord) -> ShipmentItem? {
        guard let material = tableMaterials.first(where: { $0.id == record.materialID }) else { return nil }
        return ShipmentItem(
            material: material, quantity: record.quantity, unit: record.unit, state: record.state,
            packaging: record.packaging, mode: record.mode, declarations: Set(record.declarations)
        )
    }
}

public enum MaterialMatch: Equatable, Sendable {
    case none
    case unique(Material)
    /// Several table rows fit; the inspector picks rather than the app guessing.
    case ambiguous([Material])
}

extension DataStore {
    /// Matches a UN number ("UN3481", "3481") or part of a shipping name.
    public func match(_ query: String) -> MaterialMatch {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return .none }

        let prefix = ["un", "na", "id"].first { q.hasPrefix($0) }
        let digits = prefix.map { _ in String(q.dropFirst(2)).trimmingCharacters(in: .whitespaces) } ?? q
        var hits: [Material]
        if !digits.isEmpty, digits.allSatisfy(\.isNumber) {
            hits = tableMaterials.filter { m in
                m.unID.dropFirst(2).hasPrefix(digits) && (prefix == nil || m.unID.lowercased().hasPrefix(prefix!))
            }
        } else {
            // Every word typed must begin a word of the table description or a keyword.
            let typed = Self.words(q)
            hits = typed.isEmpty ? [] : tableMaterials.filter { m in
                let known = Self.words(([m.tableDescription] + m.keywords).joined(separator: " ").lowercased())
                return typed.allSatisfy { word in known.contains { $0.hasPrefix(word) } }
            }
        }

        // Order only; the app never picks for the inspector. Rows whose proper
        // shipping name is exactly what was typed come first, then reviewed rows.
        func rank(_ m: Material) -> Int {
            ((m.row?.names ?? [m.properShippingName]).contains { $0.lowercased() == q } ? 0 : 2) + (m.isReviewed ? 0 : 1)
        }
        let ranked: [(offset: Int, element: Material)] = Array(hits.enumerated())
        hits = ranked.sorted { a, b in
            let ra = rank(a.element), rb = rank(b.element)
            return ra != rb ? ra < rb : a.offset < b.offset
        }.map { $0.element }
        switch hits.count {
        case 0: return .none
        case 1: return .unique(hits[0])
        default: return .ambiguous(hits)
        }
    }

    private static func words(_ text: String) -> [String] {
        text.split { !$0.isLetter && !$0.isNumber }.map(String.init)
    }
}

/// Values a Table row does not state directly, derived from the bundled text
/// only: the placard from the tables of § 172.504(e), the inhalation hazard
/// zone from the text of special provision 1, 2, 3 or 4, and marine
/// pollutant status from an identical entry in Appendix B to § 172.101.
struct Derivation {
    let placardRows: [(table: String, category: String, name: String)]
    let marinePollutants: Set<String>
    let zones: [String: String]

    init(sections: [String: Section], passages: [String: Passage]) {
        var rows: [(String, String, String)] = []
        if let placarding = sections["172.504"] {
            let titles = Dictionary(placarding.passages.filter { $0.kind == .tableTitle }.compactMap { p -> (Int, String)? in
                guard let t = p.table else { return nil }
                if p.text == "Table 1 to Paragraph (e)" { return (t, "1") }
                if p.text == "Table 2 to Paragraph (e)" { return (t, "2") }
                return nil
            }, uniquingKeysWith: { a, _ in a })
            for p in placarding.passages where p.kind == .row {
                if let t = p.table, let table = titles[t], let cells = p.cells, cells.count >= 2 {
                    rows.append((table, cells[0], cells[1]))
                }
            }
        }
        placardRows = rows
        marinePollutants = Set(sections["172.101"]?.passages.filter { $0.region == "appendix-b" && $0.kind == .row }
            .compactMap { $0.cells?.dropFirst().first?.lowercased() } ?? [])
        var zones: [String: String] = [:]
        for code in ["1", "2", "3", "4"] {
            if let p = sections["172.102"]?.passages.first(where: { $0.code == code && $0.continuation != true }),
               let r = p.text.range(of: #"Hazard Zone [A-D]"#, options: .regularExpression) {
                zones[code] = String(p.text[r].suffix(1))
            }
        }
        self.zones = zones
    }

    func material(for row: HMTRow, id: String) -> Material {
        let hazardClass = row.value(.hazardClass) ?? ""
        // A placard only when exactly one row of the § 172.504(e) tables has
        // this class as its whole category; otherwise the inspector decides.
        let exact = placardRows.filter { $0.category == hazardClass }
        var placard: Material.Placard?
        if exact.count == 1, exact[0].name != "NONE" {
            let name = exact[0].name.components(separatedBy: " (").first ?? exact[0].name
            placard = Material.Placard(name: name, table: exact[0].table)
        }
        let codes = (row.value(.specialProvisions) ?? "").split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        let zoneCode = codes.first { zones[$0] != nil }
        return Material(
            row: row, id: id, placard: placard,
            pihZone: zoneCode.flatMap { zones[$0] }, pihSpecialProvision: zoneCode,
            marinePollutant: row.names.contains { marinePollutants.contains($0.lowercased()) }
        )
    }

    /// Rows of § 172.504(e) whose category begins with the class, for the
    /// inspector to choose from when no single row matches.
    func placardCandidates(for hazardClass: String) -> [(table: String, category: String, name: String)] {
        placardRows.filter { $0.category == hazardClass || $0.category.hasPrefix(hazardClass + " ") }
    }
}
