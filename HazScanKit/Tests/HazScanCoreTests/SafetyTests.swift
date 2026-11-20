import XCTest
@testable import HazScanCore

/// Exceptions are never applied to the wrong mode or the wrong material, and
/// the app never claims an exemption.
final class SafetyTests: XCTestCase {
    private var store: DataStore!

    override func setUpWithError() throws {
        store = try DataStore.bundled()
    }

    private func cases(_ id: String, _ mode: TransportMode) throws -> [SpecialCase] {
        let m = try XCTUnwrap(store.materials.first { $0.id == id })
        return store.specialCases(for: ShipmentItem(material: m, quantity: 100, unit: .kg, mode: mode))
    }

    func testHighwayOnlyExceptionsAreNotOfferedForVessel() throws {
        for id in ["un3480", "un3481-contained", "un3481-packed"] {
            let vessel = try cases(id, .vessel)
            for exceptionID in ["li-highway-rail-limits", "li-disposal-recycling", "placard-small-load"] {
                let sc = try XCTUnwrap(vessel.first { $0.id == exceptionID }, "\(id) \(exceptionID)")
                guard case .notForMode(.vessel, let basis) = sc.applicability else {
                    XCTFail("\(id): \(exceptionID) must not be offered by vessel"); continue
                }
                XCTAssertTrue(["For transportation by highway or rail only", "transported by motor vehicle", "are transported by highway or rail"].contains(basis.text))
            }
            let highway = try cases(id, .highway)
            XCTAssertEqual(highway.first { $0.id == "li-highway-rail-limits" }?.applicability, .notDetermined, "by highway it is left to the inspector")
        }
        for exceptionID in ["gasoline-dispenser", "flammable-reverse-logistics", "placard-small-load"] {
            let sc = try XCTUnwrap(try cases("un1203", .vessel).first { $0.id == exceptionID })
            guard case .notForMode(.vessel, _) = sc.applicability else { XCTFail("\(exceptionID) by vessel"); continue }
        }
        // The rule engine agrees: the small-load placard exception never appears by vessel.
        for m in store.materials {
            let ids = RuleEngine.evaluate(ShipmentItem(material: m, quantity: 100, unit: .kg, mode: .vessel), rules: store.rules).map(\.id)
            XCTAssertFalse(ids.contains("placard-small-load-exception"), m.id)
        }
    }

    func testNoExceptionIsEverClaimedToApply() throws {
        for m in store.materials {
            for mode in TransportMode.allCases {
                for sc in try cases(m.id, mode) {
                    XCTAssertFalse(sc.applicability.label.lowercased().contains("exempt"))
                    XCTAssertFalse(sc.applicability.label.lowercased().contains("applies"))
                }
            }
        }
        for rule in store.rules {
            for text in [rule.title, rule.guidance, rule.verificationHint, rule.trace] {
                XCTAssertNil(text.range(of: "exempt", options: .caseInsensitive), "\(rule.id): never claim an exemption")
            }
        }
    }

    func testNothingIsShownForTheWrongMaterial() throws {
        for m in store.materials {
            for mode in TransportMode.allCases {
                let item = ShipmentItem(material: m, quantity: 100, unit: .kg, mode: mode)
                let shown = store.specialCases(for: item)
                for sc in shown where sc.kind == .specialProvision {
                    XCTAssertTrue(m.specialProvisions.contains(sc.tableValue ?? ""), "\(m.id): special provision \(sc.tableValue ?? "") is not on its row")
                }
                for sc in shown where sc.kind == .exception {
                    XCTAssertTrue(store.exceptions.first { $0.id == sc.id }?.materials.contains(m.id) == true, "\(m.id): \(sc.id)")
                }
                for f in RuleEngine.evaluate(item, rules: store.rules) {
                    guard let p = store.sourcePassage(for: f.rule) else { continue }
                    if p.section == "172.102", let code = p.code {
                        XCTAssertTrue(m.specialProvisions.contains(code), "\(m.id): \(f.id) cites special provision \(code), not on its row")
                    }
                    if p.section == "173.185" { XCTAssertTrue(m.unID == "UN3480" || m.unID == "UN3481", "\(m.id): lithium rule \(f.id)") }
                    if p.section == "173.304" { XCTAssertEqual(m.defaultState, .gas, "\(m.id): cylinder rule \(f.id)") }
                    if p.section == "173.150" { XCTAssertEqual(m.exceptionsRef, "150", "\(m.id): § 173.150 rule \(f.id)") }
                }
            }
        }
        let un3480 = try cases("un3480", .vessel).compactMap(\.tableValue)
        XCTAssertFalse(un3480.contains("181"), "SP 181 is on UN3481 rows only")
        XCTAssertFalse(un3480.contains("360"))
        XCTAssertFalse(try cases("un1017", .vessel).contains { $0.passage.section == "173.185" })
        XCTAssertFalse(try cases("un1017", .highway).contains { $0.id == "placard-small-load" }, "chlorine is a table 1 material")
    }

    func testAppendicesAreNotConfused() throws {
        for m in store.materials {
            for entry in store.appendixEntries(for: m) {
                XCTAssertTrue(entry.citation.hasSuffix("to § 172.101"))
                XCTAssertEqual(entry.heading.section, "172.101")
                XCTAssertTrue(entry.heading.text.hasPrefix("Appendix \(entry.appendix) to § 172.101—"))
            }
        }
        XCTAssertTrue(store.partAppendices.allSatisfy { $0.structure == "part" && $0.id.contains("to Part 17") })
        XCTAssertTrue(store.partAppendices.contains { $0.heading == "Appendix H to Part 173—Method of Testing for Sustained Combustibility" })
        XCTAssertFalse(store.partAppendices.contains { $0.id.contains("172.101") })
        // Similar names are never matched: "Lithium chromate" in Appendix A is not lithium ion batteries.
        XCTAssertTrue(store.appendixEntries(properShippingName: "Lithium ion batteries").isEmpty)
        XCTAssertTrue(store.appendixEntries(properShippingName: "Lithium").isEmpty, "only exact names or 'name, qualifier'")
    }
}
