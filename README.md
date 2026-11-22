# HazScan

An offline iPhone app for hazardous materials container inspectors. Enter what
a shipping paper declares and get a cited list of 49 CFR requirements to
verify, each with the regulation quoted word for word, the exceptions and
special cases with their conditions, and a PDF report of the inspection.

**Every word shown as regulatory text is the eCFR text** (49 CFR as of
2026-11-12), checked against two eCFR sources at build time and by hash at
launch. See [docs/app-guide.md](docs/app-guide.md) (every screen and the architecture), [docs/HazScan-presentation.pptx](docs/HazScan-presentation.pptx) (18-slide deck), [docs/audit/fidelity-audit.md](docs/audit/fidelity-audit.md),
[docs/test-cases.md](docs/test-cases.md) and [docs/edge-cases.md](docs/edge-cases.md).

<p>
  <img src="docs/screenshots/tour/02-home.png" width="230" alt="Home screen with the Coast Guard banner and the covered materials">
  <img src="docs/screenshots/tour/07-checklist.png" width="230" alt="Checklist with exceptions and special cases">
  <img src="docs/screenshots/tour/08-checklist-item.png" width="230" alt="Checklist item with the regulation word for word">
</p>

**Status:** covers three materials with hand-written rules that are pending
review by a qualified instructor. Results are items to verify, not a compliance
verdict. The regulation text governs.

## Handover

For the U.S. Coast Guard and CITAT: [docs/handover/HazScan-Handover.md](docs/handover/HazScan-Handover.md) (also as [PDF](docs/handover/HazScan-Handover.pdf) and [Word](docs/handover/HazScan-Handover.docx)): quick start, features, information used, testing, privacy, limits, troubleshooting, maintenance, decisions needed, resources, glossary and contacts.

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

### The report

<img src="docs/screenshots/tour/17-report.png" width="300" alt="First page of a PDF inspection report">

A full example is in [docs/sample-report.pdf](docs/sample-report.pdf).

## What is in it

| | |
|---|---|
| Materials | **All 2,480 entries of the Hazardous Materials Table** with an identification number. Reviewed checklists for lithium ion batteries (UN3480, UN3481), gasoline (UN1203) and chlorine (UN1017); every other entry gets a checklist generated from its columns, quoting the exact text |
| Rules | 37, in `HazScanKit/Sources/HazScanCore/Data/rules.json`, each with exact excerpts |
| Exceptions | 10 curated, plus Column 8A and every Column 7 special provision, in `exceptions.json` |
| Source text | 146 sections of 49 CFR parts 171, 172, 173 and 176 (12,212 passages): the whole § 172.101 Table and its Appendices A and B, all of § 172.102 and § 176.84, and every Part 173 section any row references; eCFR as of 2026-11-12, in `corpus.json` |
| Modes | Vessel and highway |
| Network | None. All data is bundled. |
| LLM | None. Results come from deterministic rules. |

Not covered: segregation between different cargoes, bulk packagings, air and
rail, undeclared hazmat, shipping paper scanning.

## Run it

Requires Xcode 16 or later.

1. Open `HazScan.xcodeproj`.
2. Select the **HazScan** scheme and an iPhone simulator.
3. Press Run.

Run the tests without Xcode (83 tests):

```bash
cd HazScanKit && swift test
python3 tools/verify_corpus.py      # re-checks the corpus against a fresh eCFR download
```

## Layout

```
HazScanApp/              App target: entry point and assets
Config/Info.plist        Launch screen colour and Files app access
HazScanKit/              Swift package
  Sources/HazScanCore/   Models, rule engine, data loading (no UI)
    Data/                corpus.json, materials.json, rules.json, exceptions.json
  Sources/HazScanUI/     SwiftUI screens and the PDF report
  Tests/                 XCTest table of known inputs and expected rules
tools/build_corpus.py    Rebuilds corpus.json from the eCFR (HTML checked against XML)
tools/verify_corpus.py   Independent check of corpus.json against the eCFR XML
docs/                    Screenshots and a sample report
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
  then `python3 tools/verify_corpus.py` and `swift test`. Any excerpt or
  citation whose source changed fails a test.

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
endorsed or approved. This repository is private and the app is being built
for a Coast Guard sponsor; get written approval before the repository is made
public or the app is given to anyone outside the project.

## Before field use

- [ ] Every rule reviewed by an expert (for example a CITAT instructor)
- [ ] Rules checked against worked training examples
- [ ] Written Coast Guard approval for use of the emblem
- [ ] Tried on a device with gloves and in sunlight
