import XCTest
@testable import HazScanCore

/// Reviewed sample cases. Expected values are literals copied from the eCFR
/// (49 CFR as of 2026-11-12, https://www.ecfr.gov/on/2026-11-12/title-49) and
/// checked by tools/verify_corpus.py against a fresh download of the XML.
/// They are written out here rather than read from the corpus so that a
/// change to the corpus or the code cannot quietly agree with itself.
final class SampleCaseTests: XCTestCase {
    private var store: DataStore!

    override func setUpWithError() throws {
        store = try DataStore.bundled()
    }

    private func material(_ id: String) throws -> Material {
        try XCTUnwrap(store.materials.first { $0.id == id })
    }

    private func columns(_ m: Material) throws -> [String] {
        let row = try XCTUnwrap(m.row)
        return HMTColumn.allCases.map { row.value($0) ?? "<missing>" }
    }

    private func item(_ id: String, _ q: Double, _ u: QuantityUnit, mode: TransportMode = .vessel, packaging: PackagingType = .nonBulk, declarations: Set<String> = []) throws -> ShipmentItem {
        ShipmentItem(material: try material(id), quantity: q, unit: u, packaging: packaging, mode: mode, declarations: declarations)
    }

    private func passage(_ id: String) throws -> String {
        try XCTUnwrap(store.passages[id], id).text
    }

    // MARK: UN1203 Gasoline

    func testUN1203GasolineTableRow() throws {
        let m = try material("un1203")
        XCTAssertEqual(try columns(m), [
            "", "Gasoline includes gasoline mixed with ethyl alcohol, with not more than 10% alcohol", "3", "UN1203", "II", "3",
            "144, 177, B1, B33, IB2, T4", "150", "202", "242", "5 L", "60 L", "E", "",
        ])
        XCTAssertEqual(m.properShippingName, "Gasoline", "italic words are not part of the proper shipping name (§ 172.101(c)(2))")
        XCTAssertEqual(m.row?.italicText, "includes gasoline mixed with ethyl alcohol, with not more than 10% alcohol")
    }

    func testUN1203GasolineSourceText() throws {
        XCTAssertEqual(try passage("173.150(b)(2)"), "(2) For flammable liquids in Packing Group II, inner packagings not over 1.0 L (0.3 gallons) net capacity each, packed in a strong outer packaging.")
        XCTAssertEqual(store.codedEntry(section: "172.102", code: "177").first?.text,
                       "177 Gasoline, or, ethanol and gasoline mixtures, for use in internal combustion engines (e.g., in automobiles, stationary engines and other engines) must be assigned to Packing Group II regardless of variations in volatility.")
        XCTAssertEqual(try passage("172.101(k)(5)"), "(5) Stowage category “E” means the material may be stowed “on deck” or “under deck” on a cargo vessel or on a passenger vessel carrying a number of passengers limited to not more than the larger of 25 passengers, or one passenger per each 3 m of overall vessel length, but is prohibited from carriage on a passenger vessel in which the limiting number of passengers is exceeded.")
    }

    func testUN1203GasolineByVesselChecklistAndExceptions() throws {
        let i = try item("un1203", 200, .L)
        let findings = RuleEngine.evaluate(i, rules: store.rules)
        let citations = Set(findings.map(\.rule.citation))
        XCTAssertTrue(citations.isSuperset(of: ["49 CFR 172.203(i)(2)", "49 CFR 172.102(c)(1), special provision 177", "49 CFR 173.202(a)", "49 CFR 172.101(k)(5)"]))
        let cases = store.specialCases(for: i, excluding: findings)
        XCTAssertEqual(cases.first?.tableValue, "150")
        XCTAssertEqual(cases.filter { $0.kind == .specialProvision }.map(\.tableValue), ["144", "177", "B1", "B33", "IB2", "T4"])
        XCTAssertEqual(store.appendixEntries(for: i.material).map(\.match), [.related], "only “Gasoline, leaded”, which is not the same entry")
        XCTAssertEqual(store.appendixEntries(for: i.material).first?.name, "Gasoline, leaded")
    }

    // MARK: UN3480 Lithium ion batteries

    func testUN3480TableRow() throws {
        XCTAssertEqual(try columns(material("un3480")), [
            "", "Lithium ion batteries including lithium ion polymer batteries", "9", "UN3480", "", "9",
            "388, 422, A54, A100", "185", "185", "185", "Forbidden", "35 kg", "A", "156",
        ])
    }

    func testUN3480SmallerCellsExceptionKeepsEveryCondition() throws {
        XCTAssertEqual(try passage("173.185(c)(1)(i)"), "(i) The Watt-hour (Wh) rating may not exceed 20 Wh for a lithium ion cell or 100 Wh for a lithium ion battery. After December 31, 2015, each lithium ion battery subject to this provision must be marked with the Watt-hour rating on the outside case.")
        XCTAssertEqual(try passage("173.185(c)(1)(vii)"), "(vii) Except when lithium cells or batteries are packed with, or contained in, equipment, each package must not exceed 30 kg (66 pounds) gross weight.")
        let i = try item("un3480", 50, .kg)
        let smaller = try XCTUnwrap(store.specialCases(for: i).first { $0.id == "li-smaller-cells" })
        XCTAssertEqual(smaller.applicability, .notDetermined, "never claimed as applying")
        XCTAssertEqual(Set(smaller.conditions.map(\.passage)), [
            "173.185(c)(1)(i)", "173.185(c)(1)(ii)", "173.185(c)(1)(iii)", "173.185(c)(1)(vi)", "173.185(c)(1)(vii)",
            "173.185(c)(2)", "173.185(c)(3)", "173.185(c)(4)", "173.185(c)(5)",
        ])
        // The complete provision shown in the detail view is all of (c).
        let provision = store.provision(smaller.passage).map(\.id)
        XCTAssertEqual(provision.first, "173.185(c)")
        XCTAssertTrue(provision.contains("173.185(c)(1)(iv)"))
        XCTAssertTrue(provision.contains("173.185(c)(5)(ii)"))
        XCTAssertEqual(provision.count, 29, "27 sub-paragraphs of (c), (c) itself, and the heading of Figure 1 (the lithium battery mark)")
        let figure = try XCTUnwrap(store.provision(smaller.passage).first { $0.text == "Figure 1 to paragraph (c)(3)(i) introductory text" })
        XCTAssertEqual(figure.hasImage, true, "the figure is flagged as not reproduced")
    }

    func testUN3480SpecialProvisionsAndAircraftScope() throws {
        let cases = store.specialCases(for: try item("un3480", 50, .kg)).filter { $0.kind == .specialProvision }
        XCTAssertEqual(cases.map(\.tableValue), ["388", "422", "A54", "A100"])
        for sc in cases where sc.tableValue!.hasPrefix("A") {
            XCTAssertEqual(sc.scope?.id, "172.102(b)(2)")
            guard case .notForMode(.vessel, let basis) = sc.applicability else { return XCTFail("\(sc.id) should be out of scope by vessel") }
            XCTAssertEqual(basis.text, "applies only to transportation by aircraft")
        }
    }

    // MARK: UN3481 Lithium ion batteries contained in or packed with equipment

    func testUN3481HasTwoRowsAndTheAppAsks() throws {
        XCTAssertEqual(try columns(material("un3481-contained")), [
            "", "Lithium ion batteries contained in equipment including lithium ion polymer batteries", "9", "UN3481", "", "9",
            "181, 360, 388, 422, A54", "185", "185", "185", "5 kg", "35 kg", "A", "156",
        ])
        XCTAssertEqual(try columns(material("un3481-packed")), [
            "", "Lithium ion batteries packed with equipment including lithium ion polymer batteries", "9", "UN3481", "", "9",
            "181, 360, 388, 422, A54", "185", "185", "185", "5 kg", "35 kg", "A", "156",
        ])
        guard case .ambiguous(let rows) = store.match("UN3481") else { return XCTFail("the app must ask which row") }
        XCTAssertEqual(rows.map(\.id), ["un3481-contained", "un3481-packed"])
    }

    func testUN3481SpecialProvision181IsComplete() throws {
        let entry = store.codedEntry(section: "172.102", code: "181").map(\.text)
        XCTAssertEqual(entry.first, "181 When a package contains a combination of lithium batteries contained in equipment and lithium batteries packed with equipment, the following requirements apply:")
        XCTAssertEqual(entry.count, 4)
        let cases = store.specialCases(for: try item("un3481-packed", 20, .kg)).filter { $0.kind == .specialProvision }
        XCTAssertEqual(cases.map(\.tableValue), ["181", "360", "388", "422", "A54"])
    }

    // MARK: UN1017 Chlorine

    func testUN1017ChlorineTableRow() throws {
        XCTAssertEqual(try columns(material("un1017")), [
            "", "Chlorine", "2.3", "UN1017", "", "2.3, 5.1, 8",
            "2, B9, B14, N86, T50, TP19", "None", "304", "314, 315", "Forbidden", "Forbidden", "D", "40, 51, 55, 62, 68, 89, 90",
        ])
    }

    func testUN1017ChlorineAppendicesAndExceptions() throws {
        let entries = store.appendixEntries(for: try material("un1017"))
        XCTAssertEqual(entries.map(\.citation), ["Appendix A to § 172.101", "Appendix B to § 172.101"])
        XCTAssertEqual(entries.map(\.match), [.identical, .identical])
        XCTAssertEqual(entries[0].row.cells, ["Chlorine", "10 (4.54)"], "RQ in pounds (kilograms), unchanged")
        XCTAssertEqual(entries[0].header?.cells, ["Hazardous substance", "Reportable quantity (RQ) pounds (kilograms)"])
        XCTAssertEqual(entries[1].row.cells, ["", "Chlorine"], "blank S.M.P.: not a severe marine pollutant")

        let i = try item("un1017", 900, .kg)
        let eightA = try XCTUnwrap(store.specialCases(for: i).first { $0.kind == .columnEightA })
        XCTAssertEqual(eightA.applicability, .noneAuthorized)
        XCTAssertEqual(eightA.tableValue, "None")
        XCTAssertEqual(store.codedEntry(section: "172.102", code: "2").first?.text,
                       "2 This material is poisonous by inhalation (see § 171.8 of this subchapter) in Hazard Zone B (see § 173.116(a) or § 173.133(a) of this subchapter), and must be described as an inhalation hazard under the provisions of this subchapter.")
        XCTAssertEqual(store.resolve(SourceRef(section: "172.102", code: "T50"))?.id, "172.102(c)(7)(iii)")
    }

    // MARK: App data agrees with the source

    func testMaterialDataAgreesWithTheSource() throws {
        let placarding = try XCTUnwrap(store.sections["172.504"]).passages
        for m in store.materials {
            // Marine pollutant flag = an identical entry in Appendix B to § 172.101.
            XCTAssertEqual(m.marinePollutant, store.appendixEntries(for: m).contains { $0.appendix == "B" && $0.match == .identical }, m.id)
            // Placard name and table come from § 172.504(e).
            if let placard = m.placard {
                let title = "Table \(placard.table) to Paragraph (e)"
                let tableIndex = try XCTUnwrap(placarding.first { $0.text == title }?.table, title)
                XCTAssertTrue(placarding.contains { $0.table == tableIndex && $0.cells?.first == m.hazardClass && $0.cells?[1].hasPrefix(placard.name) == true },
                              "\(m.id): \(placard.name) is not the \(title) placard for class \(m.hazardClass)")
            }
            // Inhalation zone comes from the special provision on the row.
            if let zone = m.pihZone, let sp = m.pihSpecialProvision {
                XCTAssertTrue(m.specialProvisions.contains(sp))
                XCTAssertTrue(store.codedEntry(section: "172.102", code: sp).first?.text.contains("Hazard Zone \(zone)") == true, m.id)
            }
            XCTAssertTrue(m.basicDescription.hasPrefix("\(m.unID), \(m.properShippingName), \(m.hazardClass)"), m.id)
        }
    }
}
