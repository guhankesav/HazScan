# Source-to-screen fidelity audit

Edition: 49 CFR, eCFR as of **2026-11-12** (latest issue at build time;
§ 172.101 was amended in the eCFR issue of 2026-12-02, so a rebuild is due).
Run: 2026-11-19, after whole-Table coverage. Result: **83 tests: 81 passed,
0 failed, 2 incomplete (skipped with reason); verifier 17,219 checks, 0
failures against a fresh download.**

## How text gets from the eCFR to the screen

1. `tools/build_corpus.py` downloads each section twice from the eCFR: the
   renderer HTML (official paragraph ids, cross-references) and the versioner
   XML (canonical text). Every passage taken from the HTML must occur, in
   order, in the XML of the same section, character for character after
   removing whitespace, or the build stops.
2. Each passage is stored in `corpus.json` with section, paragraph id,
   kind, exact text, table cells, cross-references, versioned source URL and
   SHA-256.
3. At launch the app re-hashes every passage. A passage that fails is
   never shown; the screen says "Source verification failed. The text is
   withheld rather than shown in other words."
4. Screens only ever draw corpus text: whole passages, or excerpts that a
   test proves are exact substrings. Highlighting is styling on top; a test
   proves the styled runs join back to the exact text for every passage.
5. App-written text (titles, guidance, "conditions to verify" labels) lives
   in separate fields and is shown in a grey box labelled
   "Inspector guidance — not regulatory text".

Allowed normalisation, the only one: runs of whitespace (including line
breaks and `<br>` in table cells) become one space. The renderer's fraction
slash (U+2044) is written back as the XML's "/".

## Findings in the previous version, now fixed

| Finding | Effect | Fix |
|---|---|---|
| Checklist rows showed a hand-written summary | Paraphrase presented next to citations | Bold word-for-word excerpts; summaries moved to labelled guidance |
| SP 181 sub-items a., b., c. missing | Incomplete special provision | Coded entries keep all sub-items and tables |
| SP 388 missing entirely | Provision on lithium rows not available | All of § 172.102 bundled; any code with no text in the edition is listed (only IP16) and shown as such |
| SP B33 Table I, IB2 additional requirement, T4 row missing | Incomplete provisions | Same |
| HMT values typed by hand in materials.json | Could drift from the Table | Columns read from the verified row only |
| Five citations imprecise (e.g. "172.102, special provision 177", "173.185(b)") | Citation broader than the text | Citations computed from the passage: "172.102(c)(1), special provision 177", "173.185(b)(1)" |
| Excerpt for § 172.203(m) dropped "Notwithstanding the hazard class…" (caught by a new test during this work) | Qualifier omitted | Excerpt now starts at the qualifier |
| Inspections, reports and inspector name saved on device; Files app access on | Inspection data persisted | In-memory session; reports in a temp folder, deleted on leaving the screen and at launch; old saved data deleted on first launch |

## Whole Table (added 2026-11-19)

All 2,480 rows of the Table with an identification number can be inspected.
Rows other than the five reviewed entries (four materials) get a checklist generated from
their columns; each item quotes the cited passage word for word and is
labelled "not reviewed by an instructor". Source irregularities found and
handled without changing the text:

- Special provision **IP16** is cited in Column 7 (UN3375) but has **no text
  in § 172.102** of the edition. The app says so and shows no substitute.
- Special provisions 398 and R1 and IBC codes IP15 and IP22 are set in
  irregular styles in the source; they are found and shown in full.
- One Column 7 cell lacks a comma ("B120 IB8"); some Column 10B cells end a
  code with a period ("52."), add an asterisk ("124*") or use "and". Codes
  are read without those marks; the cells are shown exactly as published.
- Typing a name never selects a row by itself: "lithium" lists UN1415
  Lithium first and the battery entries after it, and the inspector chooses.

## Limits (what this audit does not show)

- **Expert review is still pending.** Excerpt choice, guidance wording,
  rule conditions and curated exception conditions were reviewed against
  the text by the developer, not by a qualified instructor.
- Highlighting is pattern-based; it can miss or over-mark phrases. It never
  changes text.
- Figures (marks, formulas) are not reproduced; 13 passages are flagged and
  link to eCFR.
- Sections not referenced by any row (for example segregation, § 176.83) are not bundled; cross-references to them open eCFR.
- Segregation (§ 176.83) and IMDG comparisons are not covered.
- iOS may keep keyboard learning and app-switcher snapshots; outside the app.
  A report the user shares is a copy outside the app's control.
