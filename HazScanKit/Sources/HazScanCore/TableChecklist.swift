import Foundation

/// The checklist for any Table row: the rule engine's items, plus items
/// generated from the row's own columns where no rule covers them. Every
/// generated item quotes the cited passage word for word (the leading
/// sentence or sentences, never edited) and computes its citation from it.
extension DataStore {
    public func checklist(for item: ShipmentItem) -> [Finding] {
        let ruled = RuleEngine.evaluate(item, rules: rules)
        var cited = Set(ruled.compactMap { sourcePassage(for: $0.rule)?.id })
        var extra: [Finding] = []
        let m = item.material
        let limitedQuantity = item.packaging == .limitedQuantity && m.exceptionsRef != "None" && !m.exceptionsRef.isEmpty

        func add(_ id: String, _ title: String, _ category: RuleCategory, _ passage: Passage,
                 fragments: [ExcerptFragment]? = nil, guidance: String, hint: String, trace: String,
                 facts: [Fact], determined: Bool = true) {
            guard !cited.contains(passage.id) else { return }
            cited.insert(passage.id)
            let excerpt = fragments ?? [ExcerptFragment(passage: nil, text: Excerpt.leading(passage.text))]
            let source = passage.kind == .paragraph ? SourceRef(passage: passage.id)
                : (passage.code.map { SourceRef(section: passage.section, code: $0) } ?? SourceRef(passage: passage.id))
            let rule = Rule(id: "table-\(id)", title: title, guidance: guidance, category: category, kind: .requirement,
                            citation: citation(for: passage), source: source, excerpt: excerpt,
                            verificationHint: hint, conditions: [], trace: trace)
            extra.append(Finding(rule: rule, determined: determined, title: title, guidance: guidance,
                                 verificationHint: hint, trace: trace, facts: facts))
        }

        // Column 8B: the non-bulk packaging section.
        if item.packaging == .nonBulk, let ref = m.nonbulkRef.split(separator: ",").first.map({ $0.trimmingCharacters(in: .whitespaces) }),
           ref != "None", let section = sections["173.\(ref)"],
           let first = section.passages.first(where: { $0.kind == .paragraph }) ?? section.passages.first {
            add("8b", "Non-bulk packaging: § \(section.id) \(section.heading)", .packaging, first,
                guidance: "Column 8B of the Table row refers to § \(section.id) for non-bulk packaging. Read the complete section for the packagings it authorizes.",
                hint: "Compare the packaging marks and type with the packagings § \(section.id) authorizes.",
                trace: "Listed because Column 8B of the \(m.unID) row reads “\(m.nonbulkRef)”.",
                facts: [Fact(text: "Non-bulk packaging (column 8B): \(m.nonbulkRef)", undetermined: false)])
        }

        if item.mode == .vessel {
            // Column 10A: the stowage category.
            let categories = ["A": 1, "B": 2, "C": 3, "D": 4, "E": 5, "01": 6, "02": 7, "03": 8, "04": 9, "05": 10]
            if !limitedQuantity, let n = categories[m.stowageCategory], let p = passages["172.101(k)(\(n))"] {
                add("10a", "Stowage category \(m.stowageCategory)", .stowage, p,
                    guidance: "Column 10A of the Table row gives stowage category \(m.stowageCategory). The paragraph quoted defines it.",
                    hint: "Check where the container is stowed on board against the category.",
                    trace: "Listed because the shipment goes by vessel and Column 10A reads “\(m.stowageCategory)”.",
                    facts: [Fact(text: "Vessel stowage (column 10A): \(m.stowageCategory)", undetermined: false)])
            }
            // Column 10B: each stowage code.
            if !limitedQuantity {
                for code in m.stowageCodes {
                    guard let p = resolve(SourceRef(section: "176.84", code: code)), let cell = p.cells?.dropFirst().first else { continue }
                    add("10b-\(code)", "Stowage code \(code)", .stowage, p,
                        fragments: [ExcerptFragment(passage: nil, text: cell)],
                        guidance: "Column 10B of the Table row lists stowage code \(code). § 176.84 sets out its meaning.",
                        hint: "Check stowage and segregation on board against the code.",
                        trace: "Listed because the shipment goes by vessel and Column 10B includes “\(code)”.",
                        facts: [Fact(text: "Stowage codes (column 10B): \(m.stowageCodes.joined(separator: ", "))", undetermined: false)])
                }
            }
        }

        // Placard: when no single row of § 172.504(e) has this class as its
        // whole category, show the candidate rows for the inspector to choose.
        if m.placard == nil, item.packaging == .nonBulk || m.exceptionsRef == "None",
           let tables = passages["172.504(e)"], let section = sections["172.504"] {
            let candidates = section.passages.filter { p in
                p.kind == .row && (p.cells?.first == m.hazardClass || p.cells?.first?.hasPrefix(m.hazardClass + " ") == true)
            }
            if !candidates.isEmpty {
                add("placard", "Placard for class \(m.hazardClass): choose from § 172.504(e)", .placarding, tables,
                    fragments: [ExcerptFragment(passage: nil, text: Excerpt.leading(tables.text))]
                        + candidates.map { ExcerptFragment(passage: $0.id, text: $0.text) },
                    guidance: "More than one row of the placarding tables, or a row with a condition, matches this class. Decide which applies to the shipment.",
                    hint: "Check the placards on each side and end of the container against the row that applies.",
                    trace: "Listed because the class \(m.hazardClass) does not match exactly one row of the placarding tables.",
                    facts: [Fact(text: "Hazard class: \(m.hazardClass)", undetermined: true)], determined: false)
            }
        }

        return ruled + extra
    }
}
