import XCTest
@testable import HazScanCore

final class RuleEngineTests: XCTestCase {
    private var store: DataStore!

    override func setUpWithError() throws {
        store = try DataStore.bundled()
    }

    private func material(_ id: String) throws -> Material {
        try XCTUnwrap(store.materials.first { $0.id == id }, "no material \(id)")
    }

    private func item(
        _ id: String, _ quantity: Double, _ unit: QuantityUnit,
        packaging: PackagingType = .nonBulk, mode: TransportMode = .vessel, declarations: Set<String> = []
    ) throws -> ShipmentItem {
        ShipmentItem(material: try material(id), quantity: quantity, unit: unit, packaging: packaging, mode: mode, declarations: declarations)
    }

    private func ruleIDs(_ item: ShipmentItem) -> Set<String> {
        Set(RuleEngine.evaluate(item, rules: store.rules).map(\.id))
    }

    // MARK: Known inputs and the rules they must produce

    func testChlorineByVessel() throws {
        let findings = RuleEngine.evaluate(try item("un1017", 900, .kg), rules: store.rules)
        XCTAssertEqual(Set(findings.map(\.id)), [
            "doc-basic-description", "doc-pih-zone", "doc-marine-pollutant", "doc-emergency-phone",
            "doc-certification", "doc-container-packing-certificate",
            "mark-name-and-id", "mark-inhalation-hazard", "mark-marine-pollutant",
            "label-column-6", "placard-required",
            "pkg-general", "pkg-cylinders-liquefied-gas", "pkg-no-aluminum-receptacles",
            "stow-category-d", "stow-clear-of-living-quarters", "stow-secure-packages",
        ])
        XCTAssertTrue(findings.allSatisfy(\.determined))

        let citations = Set(findings.map(\.rule.citation))
        XCTAssertTrue(citations.contains("49 CFR 172.203(m)"))
        XCTAssertTrue(citations.contains("49 CFR 172.504(a)"))
        let placard = try XCTUnwrap(findings.first { $0.id == "placard-required" })
        XCTAssertEqual(placard.title, "POISON GAS placards on the freight container")
    }

    func testGasolineByVessel() throws {
        XCTAssertEqual(ruleIDs(try item("un1203", 200, .L)), [
            "doc-basic-description", "doc-flashpoint", "doc-packing-group-gasoline", "doc-emergency-phone",
            "doc-certification", "doc-container-packing-certificate",
            "mark-name-and-id", "mark-orientation", "label-column-6", "placard-required",
            "pkg-general", "pkg-nonbulk-liquid-pg2",
            "stow-category-e", "stow-secure-packages",
        ])
    }

    func testGasolineLimitedQuantityByVessel() throws {
        XCTAssertEqual(ruleIDs(try item("un1203", 20, .L, packaging: .limitedQuantity)), [
            "doc-basic-description", "doc-flashpoint", "doc-limited-quantity-entry", "doc-packing-group-gasoline",
            "doc-certification", "doc-container-packing-certificate",
            "mark-limited-quantity",
            "pkg-general", "pkg-limited-quantity-eligibility",
            "stow-limited-quantity", "stow-secure-packages",
        ])
    }

    func testLithiumIonByVessel() throws {
        XCTAssertEqual(ruleIDs(try item("un3480", 500, .kg)), [
            "doc-basic-description", "doc-emergency-phone", "doc-certification", "doc-container-packing-certificate",
            "mark-name-and-id", "label-column-6", "label-lithium-battery", "placard-class-9",
            "pkg-general", "pkg-lithium",
            "stow-category-a", "stow-secure-packages",
        ])
    }

    func testDamagedLithiumMovesOnDeck() throws {
        let ids = ruleIDs(try item("un3480", 500, .kg, declarations: ["damaged_defective"]))
        XCTAssertTrue(ids.isSuperset(of: ["doc-lithium-status", "pkg-lithium-damaged", "stow-lithium-on-deck"]))
        XCTAssertFalse(ids.contains("stow-category-a"))
        XCTAssertFalse(ids.contains("pkg-lithium"))
    }

    func testSmallerLithiumCellsException() throws {
        XCTAssertEqual(ruleIDs(try item("un3481-contained", 50, .kg, declarations: ["smaller_cells"])), [
            "doc-container-packing-certificate", "mark-lithium-battery-mark",
            "pkg-general", "pkg-lithium-smaller-cells",
            "stow-category-a", "stow-secure-packages",
        ])
    }

    // MARK: Edge cases

    func testPlacardThresholdJustBelowAndAbove() throws {
        let below = ruleIDs(try item("un1203", 453.9, .kg, mode: .highway))
        XCTAssertTrue(below.contains("placard-small-load-exception"))
        XCTAssertFalse(below.contains("placard-required"))

        let at = ruleIDs(try item("un1203", 454, .kg, mode: .highway))
        XCTAssertFalse(at.contains("placard-small-load-exception"))
        XCTAssertTrue(at.contains("placard-required"))
    }

    func testPlacardExceptionDoesNotApplyByVessel() throws {
        let ids = ruleIDs(try item("un1203", 100, .kg, mode: .vessel))
        XCTAssertTrue(ids.contains("placard-required"))
        XCTAssertFalse(ids.contains("placard-small-load-exception"))
    }

    func testPlacardExceptionNeverAppliesToTable1Material() throws {
        let ids = ruleIDs(try item("un1017", 10, .kg, mode: .highway))
        XCTAssertTrue(ids.contains("placard-required"))
        XCTAssertFalse(ids.contains("placard-small-load-exception"))
    }

    func testWeightThresholdWithVolumeInputIsShownAsUndetermined() throws {
        let findings = RuleEngine.evaluate(try item("un1203", 300, .L, mode: .highway), rules: store.rules)
        for id in ["placard-required", "placard-small-load-exception"] {
            let finding = try XCTUnwrap(findings.first { $0.id == id }, "\(id) must not be silently dropped")
            XCTAssertFalse(finding.determined)
            XCTAssertTrue(finding.facts.contains(where: \.undetermined))
        }
    }

    func testLimitedQuantityDeclaredForChlorineIsFlaggedAndStillFullyRegulated() throws {
        let regular = ruleIDs(try item("un1017", 900, .kg))
        let declaredLQ = ruleIDs(try item("un1017", 900, .kg, packaging: .limitedQuantity))
        XCTAssertEqual(declaredLQ, regular.union(["pkg-limited-quantity-not-authorized"]))
    }

    func testVesselOnlyRulesDropOutByHighway() throws {
        let ids = ruleIDs(try item("un1017", 900, .kg, mode: .highway))
        let vesselOnly = ids.filter { $0.hasPrefix("stow-") || $0 == "doc-container-packing-certificate" || $0 == "doc-marine-pollutant" }
        XCTAssertEqual(vesselOnly, [])
    }

    // MARK: Matching

    /// The first row a query lists, unique or not. The app always lets the inspector choose.
    private func first(_ query: String) -> Material? {
        switch store.match(query) {
        case .unique(let m): return m
        case .ambiguous(let ms): return ms.first
        case .none: return nil
        }
    }

    func testAmbiguousNamesAskRatherThanGuess() {
        guard case .ambiguous(let rows) = store.match("lithium") else { return XCTFail("expected a clarifying question") }
        XCTAssertEqual(rows.first?.unID, "UN1415", "the row named exactly “Lithium” is listed first")
        XCTAssertTrue(rows.contains { $0.id == "un3480" } && rows.contains { $0.unID == "UN3090" }, "batteries are still offered")

        guard case .ambiguous(let un3481) = store.match("UN3481") else { return XCTFail("expected a clarifying question") }
        XCTAssertEqual(un3481.count, 2)
        guard case .ambiguous(let ammonia) = store.match("Ammonia, anhydrous") else { return XCTFail("two rows share the name") }
        XCTAssertEqual(Array(ammonia.prefix(2)).map(\.unID), ["UN1005", "UN1005"])
    }

    func testUniqueMatches() {
        for (query, id) in [("UN3480", "un3480"), ("un 1017", "un1017")] {
            guard case .unique(let m) = store.match(query) else { XCTFail("\(query) should match one row"); continue }
            XCTAssertEqual(m.id, id)
        }
        XCTAssertEqual(first("Gasoline")?.id, "un1203", "exact name listed first")
        XCTAssertEqual(first("chlorine")?.id, "un1017")
        XCTAssertEqual(first("acetone")?.unID, "UN1090")
        XCTAssertEqual(first("NA1993")?.unID, "NA1993")
        XCTAssertEqual(first("UN1993")?.unID, "UN1993")
        XCTAssertEqual(store.match("lithiumlithium"), .none)
        XCTAssertEqual(store.match("gasoline tanker"), .none)
        XCTAssertEqual(store.match("  "), .none)
    }

    // MARK: Data integrity

    func testEveryRuleResolvesToExactlyOneSourcePassage() throws {
        for rule in store.rules {
            let passage = try XCTUnwrap(store.sourcePassage(for: rule), "\(rule.id): source not in the corpus")
            XCTAssertTrue(rule.citation.contains(passage.section), "\(rule.id): citation and source section differ")
        }
    }

    func testRuleIDsAreUniqueAndFieldsAreKnown() {
        XCTAssertEqual(Set(store.rules.map(\.id)).count, store.rules.count)

        func fields(_ c: Condition) -> [String] {
            switch c {
            case .test(let field, _, _, _): return [field]
            case .all(let g), .any(let g): return g.flatMap(fields)
            case .not(let inner): return fields(inner)
            }
        }
        for rule in store.rules {
            for field in rule.conditions.flatMap(fields) {
                XCTAssertTrue(FieldValues.knownFields.contains(field), "\(rule.id) uses unknown field \(field)")
            }
        }
    }

    /// Every combination of inputs: output is repeatable, all text is filled in,
    /// and every rule in the file is reachable.
    func testAllInputCombinations() {
        var fired = Set<String>()
        for m in store.materials {
            let declarationSets: [Set<String>] = [[]] + m.declarationOptions.map { [$0.id] }
            for packaging in PackagingType.allCases {
                for mode in TransportMode.allCases {
                    for (quantity, unit) in [(100.0, QuantityUnit.kg), (1000, .kg), (100, .L)] {
                        for declarations in declarationSets {
                            let item = ShipmentItem(material: m, quantity: quantity, unit: unit, packaging: packaging, mode: mode, declarations: declarations)
                            let first = RuleEngine.evaluate(item, rules: store.rules)
                            XCTAssertEqual(first, RuleEngine.evaluate(item, rules: store.rules))
                            XCTAssertFalse(first.isEmpty)
                            for f in first {
                                fired.insert(f.id)
                                for text in [f.title, f.guidance, f.verificationHint, f.trace] {
                                    XCTAssertFalse(text.contains("{"), "\(f.id): unfilled placeholder in \(text)")
                                    XCTAssertFalse(text.contains("none"), "\(f.id): missing value in \(text)")
                                }
                            }
                        }
                    }
                }
            }
        }
        XCTAssertEqual(fired, Set(store.rules.map(\.id)), "every rule should be reachable")
    }

    func testEditionLabelMatchesLoadedData() {
        XCTAssertTrue(store.edition.label.contains(store.edition.effectiveDate))
        XCTAssertTrue(store.edition.sourceURL.hasPrefix("https://www.ecfr.gov/"))
    }

    func testSessionKeepsInspectionsInMemory() throws {
        var session = InspectionSession()
        XCTAssertEqual(session.records, [])
        let declared = try item("un3480", 900, .kg, declarations: ["damaged_defective"])
        let record = InspectionRecord(
            item: declared, edition: store.edition,
            results: ["pkg-lithium-damaged": ChecklistResult(status: .deficient, note: "No cushioning", timestamp: Date(timeIntervalSince1970: 1_780_000_000))],
            reference: "MSKU 123456-7", location: "Berth 4", created: Date(timeIntervalSince1970: 1_780_000_000)
        )
        session.save(record)
        session.save(record)
        XCTAssertEqual(session.records, [record])
        XCTAssertEqual(record.count(.deficient), 1)
        XCTAssertEqual(store.shipmentItem(for: record), declared)
        session.clear()
        XCTAssertEqual(session.records, [])
    }
}
