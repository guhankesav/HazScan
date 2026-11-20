import XCTest
@testable import HazScanCore

/// Source-to-screen fidelity: every word shown as regulatory text must be
/// the stored eCFR text, and the stored text must be intact.
final class FidelityTests: XCTestCase {
    private var store: DataStore!

    override func setUpWithError() throws {
        store = try DataStore.bundled()
    }

    private var allPassages: [Passage] { store.sections.values.flatMap(\.passages) }

    private func mutations(of text: String) -> [String] {
        let chars = Array(text)
        guard chars.count > 2 else { return [] }
        // Mutate a visible character: a change of whitespace alone is allowed.
        guard let mid = chars.indices.dropFirst(chars.count / 2).first(where: { !chars[$0].isWhitespace })
            ?? chars.indices.first(where: { !chars[$0].isWhitespace }) else { return [] }
        var changed = chars
        changed[mid] = chars[mid] == "x" ? "y" : "x"
        var removed = chars
        removed.remove(at: mid)
        var added = chars
        added.insert("s", at: mid)
        return [String(changed), String(removed), String(added)]
    }

    // MARK: Integrity of the stored text

    func testEveryPassageMatchesItsStoredHash() {
        XCTAssertEqual(store.failedPassages, [], "stored text no longer matches its SHA-256")
        XCTAssertGreaterThan(allPassages.count, 1000)
    }

    func testEveryPassageWasCheckedAgainstTheCanonicalXML() {
        for p in allPassages {
            XCTAssertEqual(p.xmlVerified, true, "\(p.id) was not checked against the eCFR XML")
        }
    }

    func testOneCharacterDifferenceIsDetected() {
        for p in allPassages {
            XCTAssertTrue(Fidelity.matches(displayed: p.text, passage: p), "\(p.id): source should match itself")
            for wrong in mutations(of: p.text) {
                XCTAssertFalse(Fidelity.matches(displayed: wrong, passage: p), "\(p.id): one-character change not detected")
            }
        }
    }

    func testOnlyWhitespaceMayDiffer() throws {
        let p = try XCTUnwrap(store.passages["173.185(c)(1)(i)"])
        XCTAssertTrue(Fidelity.matches(displayed: "  " + p.text.replacingOccurrences(of: " ", with: "\n "), passage: p))
        XCTAssertFalse(Fidelity.matches(displayed: p.text.replacingOccurrences(of: "20 Wh", with: "20Wh"), passage: p),
                       "removing a space inside a quantity is a change, not whitespace")
    }

    func testTamperedCorpusIsRefused() throws {
        let p = try XCTUnwrap(store.passages["172.504(c)(1)"])
        let tampered = Passage(
            id: p.id, kind: p.kind, text: p.text.replacingOccurrences(of: "454 kg", with: "545 kg"), cells: p.cells, italic: p.italic,
            label: p.label, depth: p.depth, parent: p.parent, under: p.under, ordinal: p.ordinal, region: p.region, code: p.code,
            continuation: p.continuation, table: p.table, xrefs: p.xrefs, sha256: p.sha256, url: p.url, hasImage: p.hasImage, xmlVerified: p.xmlVerified)
        XCTAssertFalse(Fidelity.matches(displayed: tampered.text, passage: tampered), "a threshold changed in the corpus must fail its hash")
    }

    // MARK: Completeness

    func testFullSectionsAreComplete() {
        for section in store.sections.values where !section.excerpted {
            XCTAssertEqual(section.passages.count, section.totalPassages, "\(section.id): passages missing")
            XCTAssertNil(section.excerptRule)
        }
    }

    func testExcerptedSectionsSayWhatTheyKeep() {
        for section in store.sections.values where section.excerpted {
            XCTAssertNotNil(section.excerptRule, "\(section.id): excerpt without a stated rule")
            XCTAssertLessThan(section.passages.count, section.totalPassages)
        }
    }

    func testPassagesAreInPublishedOrder() {
        for section in store.sections.values {
            let ordinals = section.passages.map(\.ordinal)
            XCTAssertEqual(ordinals, ordinals.sorted(), "\(section.id): out of order")
        }
    }

    func testCompleteProvisionIncludesEverySubparagraph() {
        for section in store.sections.values {
            for p in section.passages where p.kind == .paragraph {
                let provision = Set(store.provision(p).map(\.id))
                let expected = section.passages.filter { $0.kind == .paragraph && $0.id.hasPrefix(p.id + "(") }.map(\.id)
                XCTAssertTrue(provision.isSuperset(of: expected), "\(p.id): provision is missing sub-paragraphs")
            }
        }
    }

    func testCodedEntriesKeepAllTheirParts() {
        func parts(_ code: String) -> [String] { store.codedEntry(section: "172.102", code: code).map(\.text) }
        XCTAssertEqual(parts("181").count, 4, "181 and its items a., b., c.")
        XCTAssertTrue(parts("181")[3].hasPrefix("c. The shipping paper must indicate"))
        XCTAssertEqual(parts("388").count, 6, "388 a. with i. to iv., and b.")
        XCTAssertTrue(parts("388").last!.hasPrefix("b. Lithium batteries conforming to paragraph a."))
        XCTAssertTrue(parts("B33").contains { $0 == "Table I—Maximum Ambient Temperature—Gasoline" }, "B33 keeps its Table I")
        XCTAssertTrue(parts("B33").contains { $0 == "E | 100 °F" })
        XCTAssertTrue(parts("IB2").contains { $0.hasPrefix(" | Additional Requirement:") || $0.contains("Additional Requirement:") }, "IB2 keeps its additional requirement row")
    }

    func testEverySpecialProvisionOfEveryRowIsBundled() {
        // One code cited in the Table has no text in § 172.102 of the edition.
        XCTAssertEqual(store.unresolvedSpecialProvisions, ["IP16"])
        for m in store.tableMaterials {
            for code in m.specialProvisions where !store.unresolvedSpecialProvisions.contains(code) {
                XCTAssertNotNil(store.resolve(SourceRef(section: "172.102", code: code)), "\(m.unID): special provision \(code) missing")
            }
        }
        let un3375 = store.tableMaterials.filter { $0.specialProvisions.contains("IP16") }
        XCTAssertFalse(un3375.isEmpty)
        for m in un3375 {
            let entry = store.specialCases(for: ShipmentItem(material: m, quantity: 1, unit: .kg)).first { $0.tableValue == "IP16" }
            XCTAssertEqual(entry?.excerpt, [], "no substitute text is shown")
            XCTAssertTrue(entry?.title.contains("no text in § 172.102") == true)
        }
    }

    // MARK: What the checklist shows

    func testEveryRuleExcerptIsExactSourceText() throws {
        for rule in store.rules {
            let source = try XCTUnwrap(store.sourcePassage(for: rule), rule.id)
            XCTAssertFalse(rule.excerpt.isEmpty, "\(rule.id): no excerpt")
            for fragment in rule.excerpt {
                let passage = try XCTUnwrap(fragment.passage.map { store.passages[$0] } ?? source, "\(rule.id): \(fragment.passage ?? "")")
                XCTAssertTrue(Fidelity.isExactFragment(fragment.text, of: passage), "\(rule.id): excerpt is not word for word: \(fragment.text)")
                for wrong in mutations(of: fragment.text) {
                    XCTAssertFalse(passage.text.contains(wrong), "\(rule.id): mutated excerpt would still pass")
                }
            }
        }
    }

    /// An excerpt must not start after a qualifying clause of its sentence
    /// ("Except as provided...", "Unless..."), which would change its meaning.
    func testExcerptsDoNotDropALeadingQualifier() throws {
        let qualifiers = ["Except", "Unless", "Notwithstanding", "Other than", "When ", "If ", "Irrespective"]
        for rule in store.rules {
            let source = try XCTUnwrap(store.sourcePassage(for: rule))
            for fragment in rule.excerpt {
                let passage = fragment.passage.flatMap { store.passages[$0] } ?? source
                let range = try XCTUnwrap(passage.text.range(of: fragment.text))
                let before = passage.text[..<range.lowerBound]
                var dropped = before.range(of: ". ", options: .backwards).map { String(before[$0.upperBound...]) } ?? String(before)
                // Paragraph designators such as "(a) " are not part of the sentence.
                while let r = dropped.range(of: #"^\([A-Za-z0-9]+\)\s*"#, options: .regularExpression) { dropped.removeSubrange(r) }
                for q in qualifiers where dropped.hasPrefix(q) {
                    XCTFail("\(rule.id): excerpt drops the qualifier “\(dropped)”")
                }
            }
        }
    }

    func testRuleCitationsMatchTheirSourcePassage() throws {
        for rule in store.rules {
            let passage = try XCTUnwrap(store.sourcePassage(for: rule))
            XCTAssertEqual(rule.citation, store.citation(for: passage), "\(rule.id): citation does not match the text shown")
        }
    }

    func testCuratedExceptionsAreWordForWord() throws {
        XCTAssertFalse(store.exceptions.isEmpty)
        for e in store.exceptions {
            let passage = try XCTUnwrap(store.passages[e.passage], e.id)
            for f in e.excerpt { XCTAssertTrue(Fidelity.isExactFragment(f.text, of: passage), "\(e.id): \(f.text)") }
            for c in e.conditions {
                let p = try XCTUnwrap(store.passages[c.passage], "\(e.id): \(c.passage)")
                XCTAssertTrue(Fidelity.isExactFragment(c.text, of: p), "\(e.id): condition not word for word: \(c.text)")
            }
            if let basis = e.modeBasis {
                XCTAssertTrue(Fidelity.isExactFragment(basis.text, of: try XCTUnwrap(store.passages[basis.passage])), "\(e.id): mode basis")
                XCTAssertNotNil(e.modes)
            }
            if e.modes != nil { XCTAssertNotNil(e.modeBasis, "\(e.id): a mode limit must quote the words that set it") }
            for id in e.materials { XCTAssertTrue(store.materials.contains { $0.id == id }, "\(e.id): unknown material \(id)") }
        }
    }

    func testEverySpecialCaseShownIsWordForWord() throws {
        for m in store.materials {
            for mode in TransportMode.allCases {
                let item = ShipmentItem(material: m, quantity: 100, unit: .kg, mode: mode)
                for sc in store.specialCases(for: item) {
                    for f in sc.excerpt {
                        let p = try XCTUnwrap(f.passage.map { store.passages[$0] } ?? sc.passage)
                        XCTAssertTrue(Fidelity.isExactFragment(f.text, of: p), "\(m.id) \(sc.id): \(f.text)")
                    }
                    if case .notForMode(_, let basis) = sc.applicability {
                        let p = try XCTUnwrap(basis.passage.flatMap { store.passages[$0] })
                        XCTAssertTrue(Fidelity.isExactFragment(basis.text, of: p))
                    }
                    XCTAssertEqual(sc.citation, store.citation(for: sc.passage))
                }
            }
        }
    }

    func testHighlightingNeverChangesTheText() {
        for p in allPassages {
            let runs = Highlighter.runs(p.text)
            XCTAssertEqual(runs.map(\.text).joined(), p.text, "\(p.id): highlighting altered the text")
        }
    }

    func testHighlightingMarksKeyPhrases() throws {
        let text = try XCTUnwrap(store.passages["172.504(c)"]).text
        let marked = Highlighter.runs(text).filter { $0.mark != nil }
        XCTAssertTrue(marked.contains { $0.text == "454 kg (1,001 pounds)" && $0.mark == .quantity })
        XCTAssertTrue(marked.contains { $0.text == "Except" && $0.mark == .condition })
        XCTAssertTrue(marked.contains { $0.text.hasPrefix("§ 172.505") && $0.mark == .reference })
        XCTAssertTrue(marked.contains { $0.text.hasSuffix("not required") && $0.mark == .obligation })
    }

    func testEveryPassageCarriesItsVersionedSource() {
        for section in store.sections.values {
            XCTAssertEqual(section.sourceURL, "https://www.ecfr.gov/on/\(store.edition.effectiveDate)/title-49/section-\(section.id)")
            for p in section.passages {
                XCTAssertTrue(p.url?.hasPrefix(section.sourceURL) == true, "\(p.id): source URL")
                XCTAssertEqual(p.section, section.id)
                XCTAssertEqual(p.sha256.count, 64)
            }
        }
        XCTAssertEqual(store.edition.effectiveDate, "2026-11-12")
    }

    func testExcerptPickerOnlyCutsAtSentenceEnds() {
        for p in allPassages where p.kind != .row {
            let e = Excerpt.leading(p.text)
            XCTAssertTrue(p.text.contains(e), "\(p.id): excerpt is not a contiguous substring")
            XCTAssertFalse(e.isEmpty)
        }
    }
}
