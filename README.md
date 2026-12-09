# HazScan

An offline iPhone app for hazardous materials container inspectors. Enter what
a shipping paper declares and get a cited list of 49 CFR requirements to
verify, each with the regulation quoted word for word, the exceptions and
special cases with their conditions, and a PDF report of the inspection.

HazScan was built in Hacking for Defense (Lean Innovation Lab, Carnegie Mellon
University) with the U.S. Coast Guard as mission partner. Inspectors check
declared hazmat against 49 CFR at the berth, often with little or no network,
and a summary of the regulation can change its meaning. HazScan works fully
offline and shows the regulation itself rather than a paraphrase.

**Every word shown as regulatory text is the eCFR text** (49 CFR as of
2026-11-12), checked against two eCFR sources at build time and by hash at
launch.

### ▶ [Watch the demo (2 min): one inspection from lookup to PDF report](docs/demo/HazScan-demo.mp4)

Recorded on 9 December 2026 in the iPhone 18 Pro simulator (iOS 27.1) with the
app as it is in this repository: UN1203 gasoline, 200 L, by vessel. It shows the
About screen, the lookup, the declaration, exceptions and special cases, a
checklist item with its exact regulation text, marking items verified and
deficient, and the PDF report. The report details are made-up sample values.
The video does not show a network cut-off; offline operation rests on the code
having no networking calls, which `PrivacyTests` checks (see
[Architecture](#architecture)).

<p>
  <img src="docs/screenshots/tour/02-home.png" width="230" alt="Home screen with the Coast Guard banner and the covered materials">
  <img src="docs/screenshots/tour/07-checklist.png" width="230" alt="Checklist with exceptions and special cases">
  <img src="docs/screenshots/tour/08-checklist-item.png" width="230" alt="Checklist item with the regulation word for word">
</p>

**Status:** working prototype, not approved for field use. Every Table entry
with an identification number gets a checklist. Four materials (UN3480,
UN3481, UN1203, UN1017; five Table entries) have hand-written rules checked
against the text by the developers and pending review by a qualified
instructor (CITAT); checklists for the other entries are generated from the
Table and not reviewed. Results are items to verify, not a compliance verdict.
The regulation text governs.

**Edition notice (checked 2026-12-09):** the eCFR shows a substantive
amendment to § 172.101 (and to §§ 171.8 and 173.29, which are not bundled)
issued 2026-12-02. The bundled 2026-11-12 text is therefore no longer the
latest edition; rebuild the corpus (see [Changing the data](#changing-the-data))
and have the differences reviewed before any field use.

## Where to find everything

| What | Where |
|---|---|
| Demo video (2 min) | [docs/demo/HazScan-demo.mp4](docs/demo/HazScan-demo.mp4) |
| Handover for the U.S. Coast Guard and CITAT: quick start, features, information used, testing, privacy, limits, troubleshooting, maintenance, decisions needed, glossary, contacts | [docs/handover/HazScan-Handover.md](docs/handover/HazScan-Handover.md) (also [PDF](docs/handover/HazScan-Handover.pdf) and [Word](docs/handover/HazScan-Handover.docx)) |
| Every screen explained, and the architecture | [docs/app-guide.md](docs/app-guide.md) |
| Test cases and latest results | [docs/test-cases.md](docs/test-cases.md), [docs/audit/test-results.txt](docs/audit/test-results.txt) |
| Inspector edge cases with real Table examples | [docs/edge-cases.md](docs/edge-cases.md) |
| Fidelity audit of the regulation text | [docs/audit/fidelity-audit.md](docs/audit/fidelity-audit.md), [docs/audit/verify-report.json](docs/audit/verify-report.json) |
| Sample PDF inspection report | [docs/sample-report.pdf](docs/sample-report.pdf) |
| Presentation deck (18 slides) | [docs/HazScan-presentation.pptx](docs/HazScan-presentation.pptx) |
| Source code | [HazScanApp/](HazScanApp), [HazScanKit/](HazScanKit) (see [Architecture](#architecture) and [Layout](#layout)) |
| Rules, exceptions and regulation data | [HazScanKit/Sources/HazScanCore/Data/](HazScanKit/Sources/HazScanCore/Data) |
| Tools to rebuild and verify the regulation text | [tools/](tools) (see [Changing the data](#changing-the-data)) |
| What is needed before field use | [Before field use](#before-field-use) |

## Authors

- **Guhan Kesavasamy** — Lead Developer & Architect · [LinkedIn](https://www.linkedin.com/in/guhankesav) · [guhankesav@gmail.com](mailto:guhankesav@gmail.com)
  Created HazScan in Hacking for Defense (Lean Innovation, Carnegie Mellon University), working with the U.S. Coast Guard on hazmat container inspection, and developed it further with funding from [Common Mission](https://commonmission.us).
- **Contributors:** Eshwar, Harshitha, Susana

## How it works

| Step | Screen |
|---|---|
| **1. Declare.** Search by UN number or name. If several table entries match, the app asks which one is on the paper. Then enter quantity, physical state, packaging and mode. | <img src="docs/screenshots/tour/06-declare.png" width="220" alt="Entry form"> |
| **2. Verify.** Requirements are grouped by documentation, marking, labeling, placarding, packaging and stowage. Mark each one Verified, Deficient or N/A; a deficient item takes a note. | <img src="docs/screenshots/tour/07-checklist.png" width="220" alt="Checklist"> |
| **3. Check the reason.** Every requirement shows why it applies, the values the rule looked at, the cited paragraph, and the full section text. | <img src="docs/screenshots/tour/08-checklist-item.png" width="220" alt="Why this applies"> |
| **4. Report.** Creates a PDF to share or print. HazScan keeps no copy: inspections stay in memory for the session only. | <img src="docs/screenshots/tour/17-report.png" width="220" alt="Report screen with share button"> |

A full example report is in [docs/sample-report.pdf](docs/sample-report.pdf).

## What is in it

| | |
|---|---|
| Materials | **All 2,480 entries of the Hazardous Materials Table** with an identification number. Developer-reviewed checklists (pending CITAT review) for lithium ion batteries (UN3480, UN3481, two rows), gasoline (UN1203) and chlorine (UN1017), in `materials.json`; every other entry gets a checklist generated from its columns, quoting the exact text, not reviewed |
| Rules | 37, in `HazScanKit/Sources/HazScanCore/Data/rules.json`, each with exact excerpts |
| Exceptions | 10 curated, plus Column 8A and every Column 7 special provision, in `exceptions.json` |
| Source text | 146 sections of 49 CFR parts 171, 172, 173 and 176 (12,212 passages): the whole § 172.101 Table and its Appendices A and B, all of § 172.102 and § 176.84, and every Part 173 section any row references; eCFR as of 2026-11-12, in `corpus.json` |
| Modes | Vessel and highway |
| Network | None. All data is bundled; the app makes no network requests. Links to eCFR open in the browser only when tapped. |
| LLM | None. Results come from deterministic rules. |

Not covered: the IMDG Code (HazScan covers 49 CFR only), segregation between
different cargoes, bulk packagings, air and rail, undeclared hazmat, shipping
paper scanning.

## Run it

Requires a Mac with Xcode 16 or later (the project file uses the Xcode 16
format; the package needs Swift tools 5.9). The app targets iOS 17.0 and
later, iPhone only, portrait. Last verified 2026-12-09 with Xcode 27.1 and an
iPhone 18 Pro simulator (iOS 27.1). No third-party dependencies.

1. Open `HazScan.xcodeproj`.
2. Select the **HazScan** scheme and an iPhone simulator.
3. Press Run.

To run on a physical iPhone, set your own team under Signing & Capabilities
(the project is set to automatic signing with the original developer's team)
and, if needed, change the bundle identifier (`com.guhan.hazscan.demo`).

Run the tests without opening Xcode (83 tests; 2 are skipped on purpose and
reported as incomplete, see [docs/test-cases.md](docs/test-cases.md)). Needs
macOS 14 or later. If `swift test` or `xcodebuild` reports a missing SDK or
XCTest, point the command line tools at Xcode:
`sudo xcode-select -s /Applications/Xcode.app/Contents/Developer`.

```bash
(cd HazScanKit && swift test)
python3 tools/verify_corpus.py      # re-checks the corpus against a fresh eCFR download (Python 3, standard library only)
```

## Architecture

- **Language and UI:** Swift and SwiftUI (Observation framework), iOS 17+.
  No third-party packages.
- **App target** (`HazScanApp`) is a thin entry point; all code lives in the
  local Swift package `HazScanKit`:
  - `HazScanCore`: models, data loading and launch-time hash check
    (`DataStore`), the rule engine (`RuleEngine`), checklists generated from
    any Table row (`TableChecklist`), exceptions and special provisions
    (`SpecialCases`), highlighting. No UI; tested with XCTest.
  - `HazScanUI`: SwiftUI screens, app state (`AppModel`, in memory only) and
    the PDF report.
- **Data pipeline:** `tools/build_corpus.py` (Python 3, standard library)
  downloads the eCFR renderer HTML and versioner XML and writes `corpus.json`;
  `tools/verify_corpus.py` re-checks it independently. The JSON files are
  bundled as package resources and read at launch.
- **No network, no LLM, no storage:** results come from fixed rules over the
  bundled text; inspections stay in memory for the session.

More detail, with a diagram: [docs/app-guide.md](docs/app-guide.md#3-architecture).

## Layout

```
HazScanApp/              App target: entry point and assets
Config/Info.plist        Launch screen colour and export-compliance flag
HazScanKit/              Swift package
  Sources/HazScanCore/   Models, rule engine, data loading (no UI)
    Data/                corpus.json, materials.json, rules.json, exceptions.json
  Sources/HazScanUI/     SwiftUI screens and the PDF report
  Tests/                 XCTest: fidelity, rules, edge cases, whole Table, privacy, safety
tools/build_corpus.py    Rebuilds corpus.json from the eCFR (HTML checked against XML)
tools/verify_corpus.py   Independent check of corpus.json against the eCFR XML
docs/                    Guides, test and audit records, handover, screenshots, sample report
```

## How results are produced

1. The UN number or name selects one row of the Hazardous Materials Table
   (§172.101).
2. Each rule's conditions are tested against that row and the declared inputs.
   Conditions can be nested with `all`, `any` and `not`.
3. A rule whose conditions cannot be settled from the inputs (for example a
   weight limit when the quantity is in litres) is still shown, marked
   "Needs your check". Nothing is dropped silently.
4. Each result carries its citation, the exact source paragraph, and the facts
   the conditions looked at.

The engine (`RuleEngine.evaluate`) is a pure function of the declared shipment
and the rule list, so the same input and edition always give the same output.

## Changing the data

- **Rules:** edit `rules.json`. Each rule names its source passage by eCFR
  paragraph id (`source.passage`) or code, and its `excerpt` fragments must be
  exact substrings. `guidance` is HazScan's own wording and is shown apart.
- **Materials:** edit `materials.json`. Table values are not stored there;
  they come from the matching row of the corpus.
- **New edition:** run `python3 tools/build_corpus.py --date YYYY-MM-DD --refresh`,
  then `python3 tools/verify_corpus.py --report docs/audit/verify-report.json`
  and `swift test` (from `HazScanKit`), all from the repository root unless noted. Any excerpt or citation whose source changed fails a test.
  Some tests pin the edition on purpose (the edition date in `FidelityTests`,
  the row count of 2,480 in `AllRowsTests`, the literal values in
  `SampleCaseTests`); update them only after checking the new text. Then
  update the edition date and counts in this README and in `docs/`, and have
  changed rules reviewed. The verifier reads the edition date from
  `corpus.json`; `--offline` reuses the download cache in `tools/.cache/`.

## Launch screen and the Coast Guard emblem

<img src="docs/screenshots/tour/01-launch.png" width="200" alt="Launch screen: Coast Guard emblem and name above the HazScan name">

The app opens with the Coast Guard emblem and "United States Coast Guard",
then the app name. The emblem also appears on the home banner and the report
header. It comes from the image set `USCGEmblem` in
`HazScanApp/Assets.xcassets`; remove that image set and the app shows its own
name only.

The emblem file is from the Coast Guard's
[trademark page](https://www.uscg.mil/Community/trademark/). That page requires
prior written approval before producing anything that displays Coast Guard
brands, and federal law prohibits representing a product as Coast Guard
endorsed or approved. The app was built for a Coast Guard sponsor, and this
repository is currently public on GitHub. Written approval for the emblem has
not yet been obtained: get it, or remove the `USCGEmblem` image set, before the
app is given to anyone outside the project.

## Before field use

- [ ] Every rule reviewed by an expert (for example a CITAT instructor)
- [ ] Rules checked against worked training examples
- [ ] Written Coast Guard approval for use of the emblem
- [ ] Field trial with inspectors on a device (including gloves and sunlight)
- [ ] Corpus rebuilt for the current eCFR edition and the changes reviewed
- [ ] Distribution route decided (TestFlight, Coast Guard device management or other)
- [ ] Owner named for maintenance and regulation updates

See section 11 of the [handover](docs/handover/HazScan-Handover.md#11-decisions-needed-from-the-coast-guard).
