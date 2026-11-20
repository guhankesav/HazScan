import XCTest
@testable import HazScanCore

/// Every row of the Hazardous Materials Table with an identification number
/// can be inspected, and everything shown for it is word for word.
final class AllRowsTests: XCTestCase {
    private var store: DataStore!

    override func setUpWithError() throws {
        store = try DataStore.bundled()
    }

    func testEveryRowWithAnIdentificationNumberIsAMaterial() {
        XCTAssertEqual(store.hmtRows.count, 2480, "rows with an identification number in the 2026-11-12 Table")
        XCTAssertEqual(store.tableMaterials.count, store.hmtRows.count)
        XCTAssertEqual(Set(store.tableMaterials.map(\.id)).count, store.tableMaterials.count)
        XCTAssertEqual(store.tableMaterials.filter(\.isReviewed).map(\.id).sorted(), store.materials.map(\.id).sorted())
        for m in store.tableMaterials {
            XCTAssertNotNil(m.row)
            XCTAssertFalse(m.unID.isEmpty)
            XCTAssertFalse(m.properShippingName.isEmpty, m.unID)
            XCTAssertTrue(Fidelity.matches(displayed: m.row!.passage == "" ? "" : store.passages[m.row!.passage]!.text, passage: store.passages[m.row!.passage]!))
        }
    }

    func testProperShippingNamesComeFromRomanType() throws {
        let acetic = try XCTUnwrap(store.tableMaterials.first { $0.unID == "UN2789" })
        XCTAssertEqual(acetic.row?.names, ["Acetic acid, glacial", "Acetic acid solution"])
        let dithionite = try XCTUnwrap(store.tableMaterials.first { $0.unID == "UN1923" })
        XCTAssertEqual(dithionite.row?.names, ["Calcium dithionite", "Calcium hydrosulfite"])
        for m in store.tableMaterials {
            for name in m.row!.names {
                XCTAssertTrue(m.tableDescription.contains(name), "\(m.unID): name not in Column 2: \(name)")
            }
        }
    }

    func testEveryReferencedPart173SectionIsBundled() {
        for m in store.tableMaterials {
            for ref in [m.exceptionsRef, m.nonbulkRef] + m.bulkRefs {
                for token in ref.split(whereSeparator: { $0 == "," || $0.isWhitespace }) where token.first?.isNumber == true {
                    let section = "173." + token.prefix { $0.isNumber || $0.isLetter }
                    XCTAssertNotNil(store.sections[section], "\(m.unID): § \(section) not bundled")
                }
            }
        }
    }

    func testEveryStowageCodeResolves() {
        for m in store.tableMaterials {
            for code in m.stowageCodes {
                XCTAssertNotNil(store.resolve(SourceRef(section: "176.84", code: code)), "\(m.unID): stowage code \(code)")
            }
        }
    }

    /// The whole Table, both modes, every packaging choice: every item and
    /// every special case shows exact source text with a computed citation.
    func testEveryChecklistOfEveryRowIsWordForWord() throws {
        var items = 0
        for m in store.tableMaterials {
            for mode in TransportMode.allCases {
                for packaging in m.packagingOptions {
                    let item = ShipmentItem(material: m, quantity: 100, unit: m.defaultState == .liquid ? .L : .kg, packaging: packaging, mode: mode)
                    let findings = store.checklist(for: item)
                    XCTAssertFalse(findings.isEmpty, m.unID)
                    for f in findings {
                        items += 1
                        let source = try XCTUnwrap(store.sourcePassage(for: f.rule), "\(m.unID) \(f.id)")
                        XCTAssertEqual(f.rule.citation, store.citation(for: source), "\(m.unID) \(f.id)")
                        for fragment in f.rule.excerpt {
                            let p = try XCTUnwrap(fragment.passage.map { store.passages[$0] } ?? source)
                            XCTAssertTrue(Fidelity.isExactFragment(fragment.text, of: p), "\(m.unID) \(f.id): \(fragment.text)")
                        }
                        for text in [f.title, f.guidance, f.trace, f.verificationHint] {
                            XCTAssertFalse(text.contains("{"), "\(m.unID) \(f.id): unfilled placeholder")
                            XCTAssertFalse(text.contains(" none placard"), "\(m.unID) \(f.id): placard missing")
                        }
                    }
                    for sc in store.specialCases(for: item, excluding: findings) {
                        for fragment in sc.excerpt {
                            let p = try XCTUnwrap(fragment.passage.map { store.passages[$0] } ?? sc.passage)
                            XCTAssertTrue(Fidelity.isExactFragment(fragment.text, of: p), "\(m.unID) \(sc.id)")
                        }
                    }
                }
            }
        }
        XCTAssertGreaterThan(items, 40_000)
    }

    func testGeneratedItemsFollowTheColumns() throws {
        let acetone = try XCTUnwrap(store.tableMaterials.first { $0.unID == "UN1090" })
        let vessel = store.checklist(for: ShipmentItem(material: acetone, quantity: 100, unit: .L, mode: .vessel))
        let citations = Set(vessel.map(\.rule.citation))
        XCTAssertTrue(citations.contains("49 CFR 173.\(acetone.nonbulkRef)(a)") || citations.contains { $0.hasPrefix("49 CFR 173.\(acetone.nonbulkRef)") }, "Column 8B")
        XCTAssertTrue(vessel.contains { $0.rule.title == "Stowage category \(acetone.stowageCategory)" } || vessel.contains { $0.rule.citation.hasPrefix("49 CFR 172.101(k)(") }, "Column 10A")
        let highway = store.checklist(for: ShipmentItem(material: acetone, quantity: 100, unit: .L, mode: .highway))
        XCTAssertFalse(highway.contains { $0.rule.category == .stowage }, "no vessel stowage by highway")

        // Division 6.1 matches more than one placarding row: the inspector chooses.
        let poison = try XCTUnwrap(store.tableMaterials.first { $0.hazardClass == "6.1" && !$0.isReviewed })
        XCTAssertNil(poison.placard)
        let item = try XCTUnwrap(store.checklist(for: ShipmentItem(material: poison, quantity: 10, unit: .kg)).first { $0.id == "table-placard" })
        XCTAssertFalse(item.determined)
        XCTAssertEqual(item.rule.excerpt.count, 3, "lead-in and the two 6.1 rows")
    }

    func testDerivedValuesComeFromTheText() throws {
        // Inhalation zone from special provision 1–4; marine pollutant from Appendix B.
        for m in store.tableMaterials where m.pihZone != nil {
            let sp = try XCTUnwrap(m.pihSpecialProvision)
            XCTAssertTrue(m.specialProvisions.contains(sp))
            XCTAssertTrue(store.codedEntry(section: "172.102", code: sp).first!.text.contains("Hazard Zone \(m.pihZone!)"), m.unID)
        }
        for m in store.tableMaterials where m.marinePollutant {
            XCTAssertTrue(store.appendixEntries(for: m).contains { $0.appendix == "B" && $0.match == .identical }, m.unID)
        }
        XCTAssertGreaterThan(store.tableMaterials.filter { $0.pihZone != nil }.count, 50)
        XCTAssertGreaterThan(store.tableMaterials.filter(\.marinePollutant).count, 50)
    }

    func testSearchFindsAnyRow() throws {
        for m in stride(from: 0, to: store.tableMaterials.count, by: 37).map({ store.tableMaterials[$0] }) {
            let result = store.match(m.unID)
            switch result {
            case .unique(let hit): XCTAssertEqual(hit.unID, m.unID)
            case .ambiguous(let hits): XCTAssertTrue(hits.contains(m), m.unID)
            case .none: XCTFail("\(m.unID) not found")
            }
        }
    }
}
