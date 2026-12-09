# HazScan test cases

Automated tests in `HazScanKit/Tests/HazScanCoreTests`, plus the
independent corpus verifier `tools/verify_corpus.py`. Run with
`cd HazScanKit && swift test` and `python3 tools/verify_corpus.py`.

**Latest run (2026-11-19, re-run 2026-12-09 with the same result):** 83
tests, **81 passed, 0 failed, 2 skipped as incomplete**. Verifier against a
fresh eCFR download (2026-11-19): **17,219 checks, 0 failures**.

## 0. Whole Table (AllRowsTests, 8)

| Test | What it proves |
|---|---|
| testEveryRowWithAnIdentificationNumberIsAMaterial | All 2,480 rows load as inspectable materials |
| testProperShippingNamesComeFromRomanType | Names come from roman type; italic “or” separates alternatives |
| testEveryReferencedPart173SectionIsBundled | Every § 173.x in Columns 8A/8B/8C is bundled |
| testEveryStowageCodeResolves | Every Column 10B code resolves in § 176.84 |
| testEveryChecklistOfEveryRowIsWordForWord | Every item of every row, both modes, every packaging choice (40,000+ items): exact text, computed citation |
| testGeneratedItemsFollowTheColumns | 8B, 10A, 10B items; placard choice when a class matches several rows |
| testDerivedValuesComeFromTheText | Inhalation zone from SP 1–4, marine pollutant from Appendix B |
| testSearchFindsAnyRow | Search by UN/NA/ID number finds the row |

Per-test results: `docs/audit/test-results.txt`.

## 1. Source fidelity (FidelityTests, 20)

| Test | What it proves |
|---|---|
| testEveryPassageMatchesItsStoredHash | Every one of the 12,212 stored passages matches its SHA-256 |
| testEveryPassageWasCheckedAgainstTheCanonicalXML | Every passage was matched to the eCFR XML when built |
| testOneCharacterDifferenceIsDetected | Changing, deleting or adding one character in any passage is caught |
| testOnlyWhitespaceMayDiffer | Whitespace is the only allowed difference ("20 Wh" → "20Wh" fails) |
| testTamperedCorpusIsRefused | A threshold edited in the corpus (454 kg → 545 kg) fails |
| testFullSectionsAreComplete | Sections copied in full have every passage |
| testExcerptedSectionsSayWhatTheyKeep | Every excerpt states what it keeps |
| testPassagesAreInPublishedOrder | Order is as published |
| testCompleteProvisionIncludesEverySubparagraph | The detail view of any paragraph includes all its sub-paragraphs |
| testCodedEntriesKeepAllTheirParts | SP 181 (a–c), 388 (a, i–iv, b), B33 Table I, IB2 additional requirement are complete |
| testEverySpecialProvisionOfEveryRowIsBundled | Every Column 7 code of every bundled row resolves |
| testEveryRuleExcerptIsExactSourceText | Every bold checklist excerpt is word for word |
| testExcerptsDoNotDropALeadingQualifier | No excerpt starts after "Except…", "Unless…", "Notwithstanding…" |
| testRuleCitationsMatchTheirSourcePassage | Every citation is computed from the passage shown |
| testCuratedExceptionsAreWordForWord | Every exception excerpt, condition and mode basis is exact |
| testEverySpecialCaseShownIsWordForWord | All special cases, all materials, both modes |
| testHighlightingNeverChangesTheText | Highlighted runs join back to the exact text, for every passage |
| testHighlightingMarksKeyPhrases | must/shall, except/unless, quantities, § references are marked |
| testEveryPassageCarriesItsVersionedSource | Source URL with edition date, section, 64-character hash |
| testExcerptPickerOnlyCutsAtSentenceEnds | Automatic excerpts are contiguous source text |

## 2. Reviewed sample cases (SampleCaseTests, 11)

Expected values are literals copied from the eCFR, not read from the corpus.

| Material | Tests |
|---|---|
| UN1203 Gasoline | Table row, all 14 columns · § 173.150(b)(2), SP 177, § 172.101(k)(5) word for word · vessel checklist citations, 8A "150", SPs, Appendix B "Gasoline, leaded" shown as related only |
| UN3480 Lithium ion batteries | Table row · § 173.185(c) exception keeps all 9 conditions and its 29-passage provision, including Figure 1, never claimed to apply · SPs and aircraft-only scope of A54/A100 |
| UN3481 contained in / packed with equipment | Both rows · the app asks which row · SP 181 complete |
| UN1017 Chlorine | Table row · Appendix A RQ "10 (4.54)" and Appendix B entry · 8A "None" · SP 2 Zone B · T50 = § 172.102(c)(7)(iii) |
| All | Marine pollutant flag, placard table and inhalation zone agree with the source |

## 3. Edge cases (EdgeCaseTests, 16)

See `docs/edge-cases.md` for the examples and their basis. EC01–EC14 pass;
two parts are skipped and reported as **incomplete**:

- EC07 segregation between different hazmat in one container (§ 176.83 not bundled)
- EC10 comparison with the IMDG Code list (not public eCFR text)

## 4. Safety (SafetyTests, 4)

| Test | What it proves |
|---|---|
| testHighwayOnlyExceptionsAreNotOfferedForVessel | § 173.185(c)(1)(iv), § 173.185(d), § 172.504(c), § 173.150(h), (i) show "not available by vessel" with the exact limiting words |
| testNoExceptionIsEverClaimedToApply | No "exempt" or "applies" anywhere in exception status or rule text |
| testNothingIsShownForTheWrongMaterial | SPs, exceptions and rules only for the row they belong to (e.g. no SP 181 for UN3480, no § 173.185 for chlorine) |
| testAppendicesAreNotConfused | Appendices to § 172.101 vs appendices to Part 172/173; "Lithium chromate" never matched |

## 5. Privacy (PrivacyTests, 5)

| Test | What it proves |
|---|---|
| testNoPersistentStorageOfInspectionData | No UserDefaults, AppStorage, SceneStorage, Core Data, SwiftData, archivers, keychain, network |
| testFilesAreWrittenOnlyAsTemporaryReports | The only file write is the temporary report; legacy folders are only deleted |
| testFilesAppSharingIsOff | Files-app access keys removed from Info.plist |
| testSessionLivesInMemoryOnly | A new session starts empty |
| testTemporaryReportsAreDeleted | Report files are removed and purged |

## 6. Rule engine (RuleEngineTests, 19)

The original tests, kept: expected rule sets for each material and mode,
placard threshold at 453.9 / 454 kg, undetermined weight thresholds,
ambiguous names, every input combination repeatable.

## 7. Independent verifier (`tools/verify_corpus.py`, 17,219 checks)

Re-downloads the canonical eCFR XML and checks every passage hash, every
passage's text in order, completeness of full sections, every HMT row column
by column (parsed straight from the XML table), and the ORM-D term count.
It was itself tested by planting faults: a one-character change (20 Wh →
26 Wh), a deleted paragraph (§ 172.504(c)(1)) and a wrong column (10A) were
each caught.
