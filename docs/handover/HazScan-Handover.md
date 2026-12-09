# HazScan — Handover

**For:** U.S. Coast Guard sponsor and CITAT trainers  
**Date:** 22 November 2026 (updated 9 December 2026)  
**Regulation edition used:** 49 CFR, eCFR as of 2026-11-12 (confirmed current on 22 November 2026; § 172.101 amended in the eCFR on 2 December 2026, see 4.1)  
**Prepared by:** Guhan Kesavasamy, Lead Developer & Architect, with Eshwar Desetty, Harshitha Pingala and Susana Peng  
**Under the guidance of:** Kathleen H. Rice, U.S. Coast Guard mission partner

---

## 1. Summary

HazScan is an offline iPhone app for Coast Guard hazardous materials
container inspectors. The inspector enters what the shipping paper declares.
HazScan then lists the 49 CFR requirements to verify, quoting the regulation
**word for word** with its exact citation, shows the exceptions and special
cases with every condition, and produces a PDF report.

| | |
|---|---|
| Coverage | All **2,480** entries of the Hazardous Materials Table (49 CFR 172.101) that have an identification number |
| Reviewed checklists | 5 entries (4 materials): UN3480 and UN3481 (two rows) lithium ion batteries, UN1203 gasoline, UN1017 chlorine. Reviewed against the text by the developers; CITAT review pending |
| Other entries | Checklist generated from the entry's own Table columns, quoting exact text, marked "not reviewed by an instructor" |
| Regulation text | 146 sections of Parts 171, 172, 173 and 176 (12,212 passages), from the eCFR |
| Network | None. Everything is on the phone |
| AI or language model | None. Results come from fixed rules over the bundled regulation |
| Inspection data stored | None. Kept in memory for the session only |
| Testing | 83 automated tests (81 pass, 2 reported as incomplete; re-run 9 December 2026 with the same result) and 17,219 independent checks against the eCFR (0 failures, 19 November 2026) |

**Status:** a working prototype. It is **not yet approved for field use**.
Two things are needed before field use (section 11): CITAT review of the
rules and examples, and a field trial with inspectors. Before operational deployment the
regulation data must also be rebuilt for the current eCFR edition (4.1), and
the Coast Guard must decide distribution and ownership (section 11).

**What HazScan is not:** a compliance verdict. It lists items to verify. The
regulation text governs, and the inspector decides.

---

## 2. Quick start for inspectors

1. **Open HazScan.** The footer shows the regulation edition in use.
2. **Search** for what the shipping paper declares: a UN, NA or ID number
   (for example `UN1203` or `1203`) or a name (`gasoline`).
   - If more than one Table entry fits, HazScan lists them. **Pick the one on
     the paper.** HazScan never picks for you.
   - A name the Table only refers ("Petrol, see Gasoline") leads to the entry it names.
3. **Declare the shipment:** total quantity and unit, physical state,
   packaging (non-bulk or limited quantity), and mode (vessel or highway).
4. **Tap "Show what to verify".** The checklist opens with **Exceptions &
   Special Cases** at the top, then documentation, marking, labeling,
   placarding, packaging and stowage.
5. **Check each item** against the container and papers. Mark **Verified**,
   **Deficient** (add a note) or **N/A**. Swipe right to verify, left for
   deficient or N/A.
6. **Tap any item** to read the regulation itself: the citation, the exact
   text, the complete provision and its cross-references.
7. **Tap "Finish and create report"**, add the container number, location and
   inspector name if wanted, and share the PDF. HazScan keeps no copy.
8. **Closing HazScan clears the session.** Nothing about the inspection stays
   on the phone.

<p>
  <img src="../screenshots/tour/06-declare.png" width="170" alt="Declare the shipment">
  <img src="../screenshots/tour/07-checklist.png" width="170" alt="Checklist">
  <img src="../screenshots/tour/08-checklist-item.png" width="170" alt="Checklist item with the regulation word for word">
  <img src="../screenshots/tour/17-report.png" width="170" alt="Report">
</p>

### Trying HazScan without an iPhone

HazScan runs in the free iPhone simulator that comes with Apple's Xcode, on
any Mac. No iPhone and no Apple developer account are needed.

1. Install **Xcode** (version 16 or later) from the Mac App Store and open it
   once. If asked, install the **iOS** platform (or later: Xcode > Settings >
   Components).
2. Download the code from `https://github.com/guhankesav/HazScan`
   (green **Code** button > **Download ZIP**) and unzip it.
3. Double-click **`HazScan.xcodeproj`**, pick any **iPhone** simulator in the
   device menu at the top of the Xcode window, and press **Run** (the triangle Play button, or Command-R).
4. After a few minutes a virtual iPhone opens with HazScan. Click to tap,
   drag to scroll, and type with the Mac keyboard.

The full guide, with troubleshooting, is `docs/run-in-simulator.md`.

**On a Windows laptop**, HazScan can be tried hands-on in a web browser, with
nothing to install: open `https://appetize.io/app/b_5tzt2nvozfwgtrvtrzv7unfsru` in Chrome or Edge and click "Tap to play". An
iPhone running HazScan appears in the page (hosted by Appetize.io). Government
networks may block the site; a home network works. Steps and a short test
inspection are in `docs/try-on-windows.md`. The
2-minute demo video `docs/demo/HazScan-demo.mp4` and `docs/app-guide.md`
show the whole app without any setup.

**Reading the labels**

| Label | Meaning |
|---|---|
| Bold text with a blue bar | The regulation, copied word for word |
| Grey box "Inspector guidance — not regulatory text" | HazScan's own explanation |
| Needs your check | The inputs could not settle a condition (for example a weight limit when the quantity is in litres) |
| Not determined (badge) | Applicability not determined: an exception that may apply; check every listed condition |
| Not by vessel (badge) | Not available by vessel under the cited text: the regulation itself limits this exception to other modes; the limiting words are quoted |
| 8A: None (badge) | Column 8A of the Table reads "None": no packaging exceptions |
| Reviewed checklist | The rules for this entry were reviewed by the developers (CITAT review pending); other entries are generated from the Table |

Badges on the cards are short; the detail view and VoiceOver give the full
wording.

---

## 3. Features

| Feature | What it does |
|---|---|
| Search the whole Table | 2,480 entries by number or name; asks when several fit |
| "see" entries | Follows the Table's own cross-references (§ 172.101(c)(5)) |
| Checklist | Requirements to verify, grouped, each with citation and exact text |
| Exceptions & Special Cases | Column 8A exceptions, curated exceptions with their conditions, every special provision in Column 7 with its scope |
| Mode limits | Exceptions the text limits to highway or rail are shown as not available by vessel, with the limiting words |
| Complete provision | The full paragraph with all sub-paragraphs, original numbering, highlighting, cross-references |
| Table row | All 14 columns of the § 172.101 row exactly as published; blanks labelled |
| Appendices to § 172.101 | Appendix A (hazardous substances, reportable quantities) and Appendix B (marine pollutants) entries by exact name |
| Terms not in the regulation | "ORM-D" is reported as absent from the edition |
| PDF report | Shipment, summary, deficiencies with notes, checklist with citations and quoted text |
| Session list | This session's inspections, in memory only |
| Offline | No network at any point |

Every screen is shown with an explanation in `docs/app-guide.md`.

---

## 4. Information used

### 4.1 Source

All regulatory text comes from the **Electronic Code of Federal Regulations
(eCFR)**, published by the Office of the Federal Register, edition
**2026-11-12** (`https://www.ecfr.gov/on/2026-11-12/title-49`). On
22 November 2026 this was still the latest issue of Title 49, with no changes
to Parts 171, 172, 173 or 176 since that date.

**Update, 9 December 2026:** the eCFR now lists a substantive amendment to
§ 172.101 (the section that holds the Hazardous Materials Table), and to
§§ 171.8 and 173.29 (not bundled), issued 2 December 2026. The bundled text
is therefore no longer the latest edition. The regulation data must be
rebuilt and the changes reviewed (section 10) before any field use.

### 4.2 What is bundled

| Part | Sections |
|---|---|
| 171 | § 171.4 (marine pollutants) |
| 172 | § 172.101 in full (the Table, Appendix A, Appendix B), § 172.102 in full (special provisions), shipping papers (§§ 172.201–172.204), marking (§§ 172.301, .302, .312, .313, .315, .322), labeling (§ 172.400), placarding (§§ 172.500, .504), emergency response (§ 172.604) |
| 173 | § 173.24 and every § 173 section referenced in Columns 8A, 8B or 8C of any Table row (123 Part 173 sections in all) |
| 176 | §§ 176.24, .27, .30, .63, .76 and § 176.84 in full (stowage codes) |

### 4.3 How the text is checked

1. Each section is downloaded twice from the eCFR: the rendered page (for
   official paragraph numbers and cross-references) and the canonical XML
   (for the text). Every passage must match the XML exactly, or the build
   stops. Only whitespace may differ.
2. Each passage is stored with its paragraph number, exact text, source link
   and a fingerprint (SHA-256).
3. A separate check re-downloads the XML and confirms every passage, every
   Table row column by column, and that no paragraph is missing.
4. On the phone, every passage is re-checked at each launch. If one fails,
   HazScan shows "Source verification failed" and **never substitutes other
   wording**.

### 4.4 What HazScan works out, and from where

| Value | Taken from |
|---|---|
| Hazard class, packing group, labels, special provisions, packaging sections, quantity limits, stowage | The entry's Table row, column by column |
| Proper shipping name | Column 2 in roman type (words in italics are not part of the name, § 172.101(c)(2)) |
| Placard | The tables in § 172.504(e); when a class matches more than one row (for example 6.1), the inspector chooses |
| Inhalation hazard zone | The text of special provision 1, 2, 3 or 4 on the row |
| Marine pollutant | An entry of the same name in Appendix B to § 172.101 |

### 4.5 What HazScan does not use

- The IMDG Code, ICAO Technical Instructions or any other international text.
- Segregation tables (§ 176.83, § 177.848).
- Interpretations, letters of clarification or special permits.
- Any information from the internet at run time.

### 4.6 Irregularities found in the source

| Item | How HazScan handles it |
|---|---|
| Special provision IP16 is cited in Column 7 (UN3375) but has no text in § 172.102 | Says "no text in § 172.102 of this edition"; shows nothing in its place |
| Some special provisions are set in unusual styles (398, R1, IP15, IP22) | Found and shown in full |
| Some Column 10B cells read "52.", "124*" or "… 52 and 100" | Codes read without the marks; the cell itself is shown as published |
| One Column 7 cell lacks a comma ("B120 IB8") | Read as two codes; shown as published |
| "ORM-D" appears nowhere in Parts 171, 172, 173 or 176 | Reported as not in this edition |

---

## 5. How results are produced

1. The inspector's search selects one row of the Table.
2. Fixed rules test the row's columns and the declared inputs (quantity,
   state, packaging, mode). The same input and edition always give the same
   list.
3. A rule that cannot be settled from the inputs is still shown, marked
   "Needs your check". Nothing is dropped silently.
4. Exceptions are never applied automatically. HazScan shows the text and
   the conditions; the inspector decides.

---

## 6. Testing

### 6.1 Results (22 November 2026; automated tests re-run 9 December 2026, same result)

| Suite | Tests | What it proves |
|---|---|---|
| Source fidelity | 20 | A one-character change to any passage is caught; excerpts are exact; no excerpt drops "Except…" or "Unless…"; citations match the text |
| Rule engine | 19 | Expected requirements for each reviewed material and mode; thresholds just below and above limits |
| Edge cases | 16 | The 14 inspector edge cases (6.2) |
| Reviewed sample cases | 11 | UN1203, UN3480, UN3481, UN1017 against values typed from the eCFR |
| Whole Table | 8 | Every one of the 2,480 entries; more than 40,000 checklist items checked word for word |
| Privacy | 5 | No storage of inspection data; report files deleted |
| Safety | 4 | No highway-only exception offered by vessel; nothing shown for the wrong material; never "exempt" |
| **Total** | **83** | **81 pass, 2 reported as incomplete, 0 fail** |

Independent check against a fresh eCFR download: **17,219 checks, 0 failures.**

### 6.2 Inspector edge cases

| # | Edge case | Example (from the Table) | Status |
|---|---|---|---|
| 1 | "see" cross-references | Petrol, see Gasoline | Covered |
| 2 | Column 1 symbols | + Aniline UN1547; A W UN2071; D / I Ammonia, anhydrous UN1005; G UN1993 | Covered |
| 3 | Correct hazard class | Chlorine UN1017: Division 2.3 (5.1 and 8 subsidiary) | Covered |
| 4 | Packaging above the minimum packing group | Gasoline (PG II) in PG I-level packaging, § 173.202(a) | Covered |
| 5 | Column 8 packaging exceptions | 8A "150" gasoline, "185" lithium, "None" chlorine | Covered |
| 6 | Special provisions taking precedence | § 172.102(a)(2); SP 177, SP N86 | Covered |
| 7 | Multiple commodities in one container | Gasoline + lithium batteries: DANGEROUS placard, § 172.504(b) | Partly: segregation not covered |
| 8 | Part 173 packaging | § 173.202, § 173.304, § 173.185 | Covered |
| 9 | Limited quantity | Gasoline by vessel; chlorine flagged | Covered |
| 10 | Marine pollutants not otherwise listed | Gasoline vs "Gasoline, leaded"; UN3082 | Partly: IMDG comparison not covered |
| 11 | Poison-inhalation hazards unique to 49 CFR | UN1005: Div 2.2 with SP 13 (domestic) vs Div 2.3 with SP 4 | Covered |
| 12 | Toxic-inhalation hazard wording | Chlorine, SP 2 (Zone B), § 172.203(m) | Covered |
| 13 | Structural integrity by type | § 173.202 liquids, § 173.304 cylinders, § 173.185(c)(2) 1.2 m drop test | Covered |
| 14 | ORM-D | Not in the edition; ID8000 Consumer commodity | Covered |

Details: `docs/edge-cases.md`, `docs/test-cases.md`, `docs/audit/fidelity-audit.md`.

### 6.3 What we ask CITAT to review

1. **The four reviewed materials.** For each, are the requirements complete
   and correct for a container inspection by vessel and by highway?
2. **The edge-case examples.** Are they the examples you would use in
   training? Better examples for 7, 10 and 11 are especially welcome.
3. **Edge case 4.** We read "packing group higher than the minimum" as
   packaging tested to a higher level than the material needs. Confirm or correct.
4. **Edge case 10.** Which IMDG edition do inspectors check against?
5. **Edge case 14.** For a package or paper marked "ORM-D", is "flag as not
   in the current regulation" the right outcome?
6. **The curated exceptions** (for example § 173.185(c) smaller lithium
   cells): are the listed conditions the ones you would check?
7. **Generated checklists.** Spot-check a few entries outside the reviewed
   five (for example UN1090 acetone, UN1005 anhydrous ammonia).

---

## 7. Privacy and security

- **Nothing about an inspection is stored on the phone.** Shipment details,
  checklist results, notes and report details are kept in memory and cleared
  when HazScan closes.
- **Reports** are written to a temporary file only for the share sheet, and
  deleted when the report screen closes. A copy the inspector shares (email,
  Files, AirDrop) is outside HazScan's control.
- **No network, no analytics, no accounts, no AI model.**
- Data from earlier test versions that stored inspections is deleted on launch.
- Outside HazScan's control: iOS keyboard learning and the app-switcher
  snapshot.

---

## 8. Limits and known issues

- **Not yet reviewed by CITAT.** Rules, excerpts and exception conditions were
  reviewed against the text by the developers only.
- **Generated checklists** for 2,475 entries are not reviewed.
- **Not covered:** the IMDG Code (HazScan covers 49 CFR only; the app says
  so on the home banner and the About screen); segregation between different
  hazmat in one container; bulk packaging; air and rail; undeclared hazmat;
  reading the shipping paper by camera.
- **Edition:** the bundled text is eCFR 2026-11-12; § 172.101 has since been
  amended (4.1). A rebuild is needed.
- **Modes:** vessel and highway only.
- **Figures** (marks, formulas) are not reproduced; HazScan links to them on the eCFR.
- **Highlighting** is automatic; it can miss or over-mark a phrase, but it
  never changes the text.
- **Special provision IP16** has no text in § 172.102 of this edition.

---

## 9. Troubleshooting

| What you see | What to do |
|---|---|
| "Source verification failed. The text is withheld…" | The bundled text on this phone does not match its fingerprint. Do not rely on that item; reinstall HazScan and report it to the developer. |
| "Reference data failed to load" when opening | The app's data is damaged or incomplete. Reinstall HazScan. |
| Search finds nothing | Try the number only (`1203`), or fewer words. Check the spelling of the shipping name. |
| Search lists many entries | Type more of the name or the full number, then pick the entry on the paper. |
| An item says "Needs your check" | The inputs cannot settle it (for example a weight limit with a quantity in litres). Decide from the package. |
| An exception says "Not available by vessel" | The regulation text limits it to other modes; the quoted words show why. |
| A special provision says "no text in § 172.102" | The Table cites a code the regulation does not define in this edition (IP16). Check the current eCFR. |
| The report does not share | Try again from the report screen; HazScan deletes the file when you leave the screen. |
| The edition shown is old | A newer eCFR edition may exist. Ask the developer for an updated build (section 10). |
| A saved inspection is missing after reopening | Expected: inspections are never stored. Share the report before closing HazScan. |

---

## 10. Maintenance

- **When the regulation changes:** the developer rebuilds the regulation data
  for the new eCFR date, runs the independent check and all tests, and issues
  a new build. Any quoted text or citation that changed fails a test, so a
  change cannot slip through unnoticed. Recommended at least quarterly and
  after any Federal Register amendment to Parts 171–176. The step-by-step
  procedure, including the tests that pin the edition on purpose, is in
  "Changing the data" in `README.md`.
- **Installing:** HazScan currently runs from Xcode 16 or later on a Mac
  (in the iPhone simulator, or on a connected iPhone with iOS 17 or later);
  see "Trying HazScan without an iPhone" in section 2,
  `docs/run-in-simulator.md` and "Run it" in `README.md`. Distribution to inspectors (TestFlight or a Coast Guard
  device management system) is a next step.
- **Source code and documentation:** repository
  `github.com/guhankesav/HazScan` (currently public).

---

## 11. Decisions needed from the Coast Guard

1. **CITAT review** of the items in section 6.3 before any field use,
   including the changes from the next regulation rebuild (4.1).
2. **Field trial:** which unit, how many inspectors, and when.
3. **Distribution:** TestFlight, Coast Guard device management, or another route.
4. **Ownership and maintenance** after handover: who updates the regulation
   data, and how often.

HazScan uses its own logo (a hazmat placard with a shipping container and a
check mark). It does not use the Coast Guard emblem or other Coast Guard marks,
and it does not claim Coast Guard endorsement. (Earlier versions showed the
emblem and listed written approval for it as a decision; the emblem has been
removed instead.)

---

## 12. Resources and acknowledgements

- **eCFR**, Office of the Federal Register: `https://www.ecfr.gov`
  (versioner and renderer APIs, edition 2026-11-12).
- **Kathleen H. Rice**, U.S. Coast Guard mission partner, under whose guidance
  HazScan was built.
- **U.S. Coast Guard** inspectors and staff who explained container inspection.
- **Hacking for Defense (Lean Innovation, Carnegie Mellon University)**:
  Professor J. David Riel and Teaching Assistant Hojun Jin.
- **Interviewees** in the Coast Guard and beyond who gave their time.
- **Common Mission** (`https://commonmission.us`), funding.
- **CITAT**, the Coast Guard Container Inspection Training and Assist Team, for review.
- Built with Apple Xcode, Swift and SwiftUI; regulation tools in Python.

---

## 13. Glossary

| Term | Meaning |
|---|---|
| 49 CFR | Title 49 of the Code of Federal Regulations (Transportation); Parts 171–180 are the Hazardous Materials Regulations |
| eCFR | Electronic Code of Federal Regulations, the continuously updated online CFR |
| HMT / the Table | Hazardous Materials Table, § 172.101 |
| Column 1–10B | The Table's columns: symbols, name, class, ID number, packing group, labels, special provisions, packaging (8A exceptions, 8B non-bulk, 8C bulk), quantity limits (9A, 9B), vessel stowage (10A, 10B) |
| Special provision (SP) | A code in Column 7, defined in § 172.102 |
| Packing group (PG) | I, II or III: great, medium or minor danger |
| PIH / TIH | Poison- or toxic-inhalation hazard, with hazard zones A–D |
| RQ | Reportable quantity of a hazardous substance (Appendix A to § 172.101) |
| Marine pollutant | A material listed in Appendix B to § 172.101 or meeting its criteria |
| Limited quantity | A reduced quantity shipped under the exceptions referenced in Column 8A |
| CITAT | Coast Guard Container Inspection Training and Assist Team |
| ORM-D | A former designation for consumer commodities; not in the current regulation |

---

## 14. Contacts

| Role | Name | Contact |
|---|---|---|
| Lead Developer & Architect | Guhan Kesavasamy | guhankesav@gmail.com · linkedin.com/in/guhankesav |
| Project Coordinator | Susana Peng | via the lead developer |
| Contributors | Eshwar Desetty, Harshitha Pingala | via the lead developer |
| Guidance | Kathleen H. Rice, U.S. Coast Guard mission partner | |

---

## Appendix: where to find more

| Document | Contents |
|---|---|
| `docs/run-in-simulator.md` | Running HazScan on a Mac without an iPhone |
| `docs/try-on-windows.md` | Trying HazScan in a web browser on a Windows laptop |
| `docs/demo/HazScan-demo.mp4` | 2-minute demo video |
| `docs/app-guide.md` | Every screen with a screenshot and explanation; architecture |
| `docs/HazScan-presentation.pptx` | Presentation deck |
| `docs/edge-cases.md` | Edge-case examples and questions for validators |
| `docs/test-cases.md` | Every automated test and what it proves |
| `docs/audit/fidelity-audit.md` | How source text reaches the screen, and what the checks found |
| `docs/audit/test-results.txt` | Result of each test |
| `docs/audit/verify-report.json` | Independent check results |
