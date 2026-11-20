import XCTest
@testable import HazScanCore

/// The inspector edge cases (docs/edge-cases.md). Each test names a real
/// example from the Hazardous Materials Table and checks it against the exact
/// eCFR text (49 CFR as of 2026-11-12). Examples are proposed for validation
/// by field inspectors and CITAT trainers. A case the app does not cover is
/// reported as skipped with the reason, never passed with made-up data.
// Every row of the Table now has a checklist generated from its columns.
final class EdgeCaseTests: XCTestCase {
    private var store: DataStore!

    override func setUpWithError() throws {
        store = try DataStore.bundled()
    }

    private func material(_ id: String) throws -> Material { try XCTUnwrap(store.materials.first { $0.id == id }) }
    private func text(_ id: String) throws -> String { try XCTUnwrap(store.passages[id], id).text }
    private func rows(_ id: String) -> [HMTRow] { store.hmtRows.filter { $0.value(.identificationNumber) == id } }
    private func columns(_ row: HMTRow) -> [String] { HMTColumn.allCases.map { row.value($0) ?? "<missing>" } }
    private func ids(_ item: ShipmentItem) -> Set<String> { Set(RuleEngine.evaluate(item, rules: store.rules).map(\.id)) }

    // EC01 — Descriptions containing "see [X]" cross-references.
    // Example: "Petrol, see Gasoline"; "Motor spirit, see Gasoline"; "Battery lithium type, see Lithium batteries etc".
    func testEC01SeeCrossReferences() throws {
        XCTAssertEqual(try text("172.101(c)(5)"), "(5) When one entry references another entry by use of the word “see”, if both names are in Roman type, either name may be used as the proper shipping name (e.g., Ethyl alcohol, see Ethanol).")
        for (query, entry) in [("petrol", "Petrol, see Gasoline"), ("motor spirit", "Motor spirit, see Gasoline"), ("casinghead", "Casinghead gasoline see Gasoline")] {
            let result = store.lookup(query)
            XCTAssertTrue(result.seeEntries.contains { $0.text == entry }, "\(query): the Table's own wording is shown")
            let lead: Material?
            switch result.match {
            case .unique(let m): lead = m
            case .ambiguous(let ms): lead = ms.first
            case .none: lead = nil
            }
            XCTAssertEqual(lead?.id, "un1203", "\(query) should lead to Gasoline first")
        }
        let battery = store.lookup("battery lithium type")
        XCTAssertEqual(battery.seeEntries.map(\.text), ["Battery lithium type, see Lithium batteries etc"])
        guard case .ambiguous(let rows) = battery.match else { return XCTFail("a family reference must ask, not guess") }
        XCTAssertEqual(Array(rows.prefix(3)).map(\.id), ["un3480", "un3481-contained", "un3481-packed"])
        XCTAssertTrue(rows.contains { $0.unID == "UN3090" } && rows.contains { $0.unID == "UN3091" }, "lithium metal batteries too")
        // "Lithium in cartridges, see Lithium" leads to UN1415 Lithium (the metal), not to lithium ion batteries.
        let cartridges = store.lookup("lithium in cartridges")
        XCTAssertEqual(cartridges.seeEntries.map(\.target), ["Lithium"])
        guard case .ambiguous(let metal) = cartridges.match else { return XCTFail("should lead to UN1415 first") }
        XCTAssertEqual(metal.first?.unID, "UN1415")
    }

    // EC02 — Interpretation of the Column 1 symbols (+, A, D, G, I, W).
    // Examples: + UN1547 Aniline; A W UN2071 Ammonium nitrate based fertilizer; D and I UN1005 Ammonia, anhydrous; G UN1993 Flammable liquids, n.o.s.
    func testEC02ColumnOneSymbols() throws {
        XCTAssertEqual(rows("UN1547").map { $0.symbols }, [["+"]])
        XCTAssertEqual(rows("UN2071").map { $0.symbols }, [["A", "W"]])
        XCTAssertEqual(rows("UN1005").map { $0.symbols }, [["I"], ["D"]])
        XCTAssertEqual(rows("UN1993").map { $0.symbols }, [["G"]])
        XCTAssertTrue(try text("172.101(b)(1)").hasPrefix("(1) The plus (+) sign fixes the proper shipping name, hazard class and packing group for that entry without regard to whether the material meets the definition of that class"))
        XCTAssertTrue(try text("172.101(b)(2)").hasPrefix("(2) The letter “A” denotes a material that is subject to the requirements of this subchapter only when offered or intended for transportation by aircraft, unless the material is a hazardous substance or a hazardous waste."))
        XCTAssertTrue(try text("172.101(b)(6)").hasPrefix("(6) The letter “W” denotes a material that is subject to the requirements of this subchapter only when offered or intended for transportation by vessel"))
        for symbol in ["+", "A", "D", "G", "I", "W"] {
            XCTAssertNotNil(store.symbolMeaning(symbol), symbol)
        }
        for m in store.materials { XCTAssertEqual(m.row?.symbols, [], "\(m.id): covered rows have a blank Column 1") }
        let aniline = try XCTUnwrap(store.tableMaterials.first { $0.unID == "UN1547" })
        XCTAssertFalse(aniline.isReviewed, "generated from the Table, not a reviewed checklist")
        XCTAssertFalse(store.checklist(for: ShipmentItem(material: aniline, quantity: 10, unit: .L)).isEmpty)
    }

    // EC03 — Correct hazard class identification.
    // Examples: UN1017 Chlorine is Division 2.3 (5.1 and 8 are subsidiary labels); UN1005 is 2.2 on its "D" row and 2.3 on its "I" row.
    func testEC03HazardClassIdentification() throws {
        let chlorine = try material("un1017")
        XCTAssertEqual(chlorine.hazardClass, "2.3", "Column 3, not the first label code")
        XCTAssertEqual(chlorine.labels, ["2.3", "5.1", "8"])
        XCTAssertEqual(rows("UN1005").map { $0.value(.hazardClass) }, ["2.3", "2.2"])
        guard case .ambiguous(let ammonia) = store.lookup("UN1005").match else { return XCTFail("both rows are shown; the app does not pick one") }
        XCTAssertEqual(ammonia.map(\.hazardClass), ["2.3", "2.2"])
        XCTAssertTrue(try text("172.101(d)").hasPrefix("(d) Column 3: Hazard class or Division. Column 3 contains a designation of the hazard class or division corresponding to each proper shipping name"))
        XCTAssertTrue(try text("172.101(g)").hasPrefix("(g) Column 6: Labels."))
    }

    // EC04 — Use of a packing group higher than the minimum required.
    // Example: UN1203 Gasoline is PG II (special provision 177); § 173.202(a) allows packagings at the PG I or II performance level.
    func testEC04HigherPerformancePackaging() throws {
        let gasoline = try material("un1203")
        XCTAssertEqual(gasoline.packingGroup, "II")
        XCTAssertTrue(try text("173.202(a)").contains("to the requirements of part 178 of this subchapter at the Packing Group I or II performance level (unless otherwise excepted)"))
        XCTAssertTrue(try text("172.101(f)").contains("For packing purposes, any requirement for a specific packaging performance level is set out in the applicable packing authorizations of part 173."))
        XCTAssertTrue(store.codedEntry(section: "172.102", code: "177").first!.text.contains("must be assigned to Packing Group II regardless of variations in volatility"))
        let rule = try XCTUnwrap(store.rules.first { $0.id == "pkg-nonbulk-liquid-pg2" })
        XCTAssertTrue(rule.excerpt.contains { $0.text.contains("Packing Group I or II performance level") }, "the checklist quotes the performance level words")
        XCTAssertTrue(ids(ShipmentItem(material: gasoline, quantity: 200, unit: .L)).isSuperset(of: ["pkg-nonbulk-liquid-pg2", "doc-packing-group-gasoline"]))
    }

    // EC05 — Packaging exceptions under Column 8 (8A).
    // Examples: UN1203 8A "150"; UN3480/UN3481 8A "185"; UN1017 8A "None".
    func testEC05ColumnEightExceptions() throws {
        func eightA(_ id: String) throws -> SpecialCase {
            try XCTUnwrap(store.specialCases(for: ShipmentItem(material: try material(id), quantity: 10, unit: .kg)).first { $0.kind == .columnEightA })
        }
        XCTAssertEqual(try eightA("un1203").index.map(\.id), ["173.150(a)", "173.150(b)", "173.150(c)", "173.150(d)", "173.150(e)", "173.150(f)", "173.150(g)", "173.150(h)", "173.150(i)"])
        XCTAssertEqual(try eightA("un3480").index.map(\.id), ["173.185(a)", "173.185(b)", "173.185(c)", "173.185(d)", "173.185(e)", "173.185(f)", "173.185(g)", "173.185(h)"])
        XCTAssertEqual(try eightA("un1017").applicability, .noneAuthorized)
        XCTAssertTrue(try text("173.150(a)").contains("permitted only if this section is referenced for the specific hazardous material in the § 172.101 Table"))
        let lq = ids(ShipmentItem(material: try material("un1017"), quantity: 900, unit: .kg, packaging: .limitedQuantity))
        XCTAssertTrue(lq.contains("pkg-limited-quantity-not-authorized"), "8A None: a limited quantity claim is flagged")
    }

    // EC06 — Special provisions, which may take precedence over other requirements.
    // Example: UN1203 special provision 177 (PG II regardless of volatility); UN1017 N86 (no aluminum alloy UN pressure receptacles).
    func testEC06SpecialProvisionPrecedence() throws {
        XCTAssertEqual(try text("172.102(a)(2)"), "(2) To the extent a special provision imposes limitations or additional requirements on the packaging provisions set forth in column 8 of the § 172.101 table, packagings must conform to the requirements of the special provision.")
        let chlorine = ids(ShipmentItem(material: try material("un1017"), quantity: 900, unit: .kg))
        XCTAssertTrue(chlorine.contains("pkg-no-aluminum-receptacles"))
        let gasolineCases = store.specialCases(for: ShipmentItem(material: try material("un1203"), quantity: 200, unit: .L))
        let sp177 = try XCTUnwrap(gasolineCases.first { $0.tableValue == "177" })
        XCTAssertEqual(sp177.scope?.id, "172.102(b)(1)", "numeric codes are multi-modal")
        XCTAssertEqual(sp177.applicability, .notDetermined)
    }

    // EC07 — Multiple hazmat commodities in one container.
    // Example: Gasoline (Table 2, FLAMMABLE) and lithium ion batteries (Table 2, CLASS 9) in one freight container: § 172.504(b) DANGEROUS placard.
    func testEC07MultipleCommoditiesPlacarding() throws {
        let b = try text("172.504(b)")
        XCTAssertTrue(b.contains("which contains non-bulk packages with two or more categories of hazardous materials that require different placards specified in table 2 of paragraph (e) of this section may be placarded with a DANGEROUS placard"))
        XCTAssertTrue(b.contains("when 1,000 kg (2,205 pounds) aggregate gross weight or more of one category of material is loaded therein at one loading facility"))
        XCTAssertEqual(try material("un1203").placard?.table, "2")
        XCTAssertEqual(try material("un3480").placard?.table, "2")
        XCTAssertEqual(store.codedEntry(section: "172.102", code: "181").count, 4, "SP 181: contained in and packed with equipment in one package")
    }

    func testEC07MultipleCommoditiesSegregationIsNotCovered() throws {
        throw XCTSkip("INCOMPLETE: segregation between different hazmat in one container (49 CFR 176.83, 177.848) is not in the bundled corpus and the app takes one item at a time. Needs the source added and rules reviewed before this can be tested.")
    }

    // EC08 — Packaging requirements under 49 CFR Part 173 (Column 8B).
    // Examples: UN1203 → § 173.202; UN1017 → § 173.304; UN3480/UN3481 → § 173.185.
    func testEC08PartOneSeventyThreePackaging() throws {
        let expected = ["un1203": ("202", "Non-bulk packagings for liquid hazardous materials in Packing Group II"),
                        "un1017": ("304", "Filling of cylinders with liquefied compressed gases"),
                        "un3480": ("185", "Lithium cells and batteries")]
        for (id, (ref, heading)) in expected {
            let m = try material(id)
            XCTAssertEqual(m.nonbulkRef, ref)
            XCTAssertEqual(store.sections["173.\(ref)"]?.heading, heading)
            let packaging = RuleEngine.evaluate(ShipmentItem(material: m, quantity: 100, unit: .kg), rules: store.rules).filter { $0.rule.category == .packaging }
            XCTAssertTrue(packaging.contains { $0.rule.citation.hasPrefix("49 CFR 173.\(ref)") || $0.rule.citation.contains("173.\(ref)") }, "\(id): packaging item cites § 173.\(ref)")
        }
    }

    // EC09 — Limited-quantity shipments.
    // Example: UN1203 Gasoline as limited quantity by vessel (allowed, shipping paper still required by vessel); UN1017 as limited quantity (not authorized).
    func testEC09LimitedQuantity() throws {
        let gasoline = ShipmentItem(material: try material("un1203"), quantity: 20, unit: .L, packaging: .limitedQuantity, mode: .vessel)
        XCTAssertTrue(ids(gasoline).isSuperset(of: ["doc-limited-quantity-entry", "mark-limited-quantity", "stow-limited-quantity", "pkg-limited-quantity-eligibility"]))
        XCTAssertTrue(try text("173.150(b)").contains("unless the material meets the definition of a hazardous substance, hazardous waste, marine pollutant, or is offered for transportation and transported by aircraft or vessel"))
        XCTAssertTrue(try text("172.101(k)").contains("Hazardous materials offered for transportation as limited quantities are allocated stowage category A and are not subject to the stowage codes assigned by column 10B."))
        XCTAssertTrue(ids(ShipmentItem(material: try material("un1017"), quantity: 10, unit: .kg, packaging: .limitedQuantity)).contains("pkg-limited-quantity-not-authorized"))
    }

    // EC10 — Marine pollutants not otherwise listed.
    // Examples: UN1017 Chlorine is listed in Appendix B; Gasoline is not (only "Gasoline, leaded"); unlisted marine pollutants go to UN3082/UN3077.
    func testEC10MarinePollutantsNotListed() throws {
        XCTAssertEqual(store.appendixEntries(for: try material("un1017")).filter { $0.appendix == "B" }.map(\.match), [.identical])
        let gasoline = store.appendixEntries(for: try material("un1203"))
        XCTAssertEqual(gasoline.map(\.name), ["Gasoline, leaded"])
        XCTAssertEqual(gasoline.map(\.match), [.related], "not treated as the same entry")
        let appendixB = store.appendixIntroduction("B").map(\.text)
        XCTAssertTrue(appendixB.contains { $0.hasPrefix("4. If a material is not listed in this appendix and meets the criteria for a marine pollutant as provided in Chapter 2.9 of the IMDG Code") })
        XCTAssertTrue(appendixB.contains { $0.contains("“Environmentally hazardous substances, liquid, n.o.s.,” UN3082, or “Environmentally hazardous substances, solid, n.o.s.” UN3077") })
        XCTAssertEqual(rows("UN3082").map { $0.symbols }, [["G"]])
        XCTAssertEqual(try text("171.4(c)(1)"), "(1) Except when all or part of the transportation is by vessel, the requirements of this subchapter specific to marine pollutants do not apply to non-bulk packagings transported by motor vehicle, rail car or aircraft.")
    }

    func testEC10ComparisonWithTheIMDGCodeIsNotCovered() throws {
        throw XCTSkip("INCOMPLETE: the IMDG Code Dangerous Goods List is not bundled (it is incorporated by reference, § 171.7, and not public eCFR text). Whether a material is a marine pollutant under IMDG but not under Appendix B, or the reverse, needs a CITAT trainer's validation.")
    }

    // EC11 — Poison-inhalation hazards unique to 49 CFR.
    // Example: UN1005 Ammonia, anhydrous, "D" row: Division 2.2 with special provision 13 (domestic); "I" row: Division 2.3 with special provision 4 (Zone D).
    func testEC11PoisonInhalationUniqueToFortyNineCFR() throws {
        let domestic = try XCTUnwrap(rows("UN1005").first { $0.symbols == ["D"] })
        let international = try XCTUnwrap(rows("UN1005").first { $0.symbols == ["I"] })
        XCTAssertEqual(columns(domestic), ["D", "Ammonia, anhydrous", "2.2", "UN1005", "", "2.2", "13, 379, T50", "None", "304", "314, 315", "Forbidden", "Forbidden", "D", "40, 52, 57"])
        XCTAssertEqual(columns(international), ["I", "Ammonia, anhydrous", "2.3", "UN1005", "", "2.3, 8", "4, 379, N87, T50", "None", "304", "314, 315", "Forbidden", "Forbidden", "D", "40, 52, 57"])
        let sp13 = try XCTUnwrap(store.codedEntry(section: "172.102", code: "13").first).text
        XCTAssertTrue(sp13.hasPrefix("13 The words “Inhalation Hazard” shall be entered on each shipping paper in association with the shipping description"))
        XCTAssertTrue(sp13.hasSuffix("The requirements of §§ 172.203(m) and 172.505 of this subchapter do not apply."))
        XCTAssertEqual(store.codedEntry(section: "172.102", code: "4").first?.text,
                       "4 This material is poisonous by inhalation (see § 171.8 of this subchapter) in Hazard Zone D (see § 173.116(a) of this subchapter), and must be described as an inhalation hazard under the provisions of this subchapter.")
    }

    // EC12 — Toxic-inhalation hazards unique to 49 CFR.
    // Example: UN1017 Chlorine, special provision 2 (Zone B): "Poison-Inhalation Hazard" or "Toxic-Inhalation Hazard" and "Zone B" on the shipping paper.
    func testEC12ToxicInhalationHazardWording() throws {
        let m = try text("172.203(m)")
        XCTAssertTrue(m.contains("the words “Poison-Inhalation Hazard” or “Toxic-Inhalation Hazard” and the words “Zone A”, “Zone B”, “Zone C”, or “Zone D” for gases"))
        let chlorine = try material("un1017")
        XCTAssertEqual(chlorine.pihZone, "B")
        for mode in TransportMode.allCases {
            XCTAssertTrue(ids(ShipmentItem(material: chlorine, quantity: 900, unit: .kg, mode: mode)).isSuperset(of: ["doc-pih-zone", "mark-inhalation-hazard"]), mode.rawValue)
        }
        XCTAssertFalse(ids(ShipmentItem(material: try material("un1203"), quantity: 200, unit: .L)).contains("doc-pih-zone"), "not shown for a material that is not PIH")
    }

    // EC13 — Structural-integrity requirements that differ by hazmat type.
    // Examples: Gasoline → § 173.202 (PG II liquids); Chlorine → § 173.304 cylinders and SP N86; lithium → § 173.185(c)(2) 1.2 m drop test; all → § 173.24(b).
    func testEC13StructuralIntegrityByType() throws {
        func packaging(_ id: String, _ unit: QuantityUnit = .kg) throws -> Set<String> {
            Set(RuleEngine.evaluate(ShipmentItem(material: try material(id), quantity: 100, unit: unit), rules: store.rules).filter { $0.rule.category == .packaging }.map(\.rule.citation))
        }
        XCTAssertTrue(try packaging("un1203", .L).isSuperset(of: ["49 CFR 173.24(b)", "49 CFR 173.202(a)"]))
        XCTAssertTrue(try packaging("un1017").isSuperset(of: ["49 CFR 173.24(b)", "49 CFR 173.304(a)", "49 CFR 172.102(c)(5), special provision N86"]))
        XCTAssertTrue(try packaging("un3480").isSuperset(of: ["49 CFR 173.24(b)", "49 CFR 173.185(b)(1)"]))
        XCTAssertTrue(try text("173.185(c)(2)").contains("must be capable of withstanding a 1.2 meter drop test, in any orientation"))
        XCTAssertFalse(try packaging("un1203", .L).contains("49 CFR 173.304(a)"), "cylinder rules are not shown for a liquid")
    }

    // EC14 — Other Regulated Materials, Domestic (ORM-D).
    // Example: a package or paper marked "ORM-D". The term does not occur in parts 171, 172, 173 or 176 of the edition; ID8000 Consumer commodity is the Table row.
    func testEC14ORMDIsNotInTheEdition() throws {
        XCTAssertEqual(store.termCounts["ORM-D"], 0)
        XCTAssertEqual(store.searchedParts, ["171", "172", "173", "176"])
        XCTAssertEqual(store.lookup("ORM-D").absentTerm, "ORM-D")
        XCTAssertEqual(store.lookup("orm d").absentTerm, "ORM-D")
        XCTAssertNil(store.lookup("gasoline").absentTerm)
        let consumer = try XCTUnwrap(rows("ID8000").first)
        XCTAssertEqual(columns(consumer), ["", "Consumer commodity", "9", "ID8000", "", "9", "", "167", "167", "None", "30 kg gross", "30 kg gross", "", ""])
        XCTAssertFalse(store.sections.values.flatMap(\.passages).contains { $0.text.contains("ORM-D") })
    }
}
