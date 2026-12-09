# HazScan: screen guide and architecture

HazScan is an offline iPhone app for U.S. Coast Guard hazardous materials
container inspectors. The inspector enters what the shipping paper declares;
HazScan lists the 49 CFR requirements to verify, quoting the regulation word
for word, shows the exceptions and special cases with their conditions, and
produces a PDF report.

Lead Developer & Architect: **Guhan Kesavasamy**. Project Coordinator: **Susana Peng**.
Contributors: **Eshwar Desetty** and **Harshitha Pingala**. Course: Hacking for
Defense, Lean Innovation Lab, Carnegie Mellon University, with Professor
**J. David Riel** and Teaching Assistant **Hojun Jin**. Under the guidance of
**Kathleen H. Rice**, U.S. Coast Guard mission partner.

**No iPhone?** Every screen below can be tried in the free iPhone simulator on
a Mac ([run-in-simulator.md](run-in-simulator.md)) or in a web browser on a
Windows laptop ([try-on-windows.md](try-on-windows.md)).

---

## 1. Regulation edition

| | |
|---|---|
| Edition in the app | **49 CFR, eCFR as of 2026-11-12** |
| Latest eCFR issue of Title 49 (checked 2026-11-19) | **2026-11-12** (eCFR up to date as of 2026-11-18) |
| Changes to Parts 171, 172, 173, 176 since 2026-11-12 | **None** as of 2026-11-19 |
| Result | The app's text was the current eCFR text when checked |
| Re-checked 2026-12-09 | eCFR issue of 2026-12-02 amends § 172.101 (bundled) and §§ 171.8, 173.29 (not bundled). **A rebuild is needed** |

Where the edition is shown: the footer of every main screen, the launch
screen, About › Edition (with the link `https://www.ecfr.gov/on/2026-11-12/title-49`),
the source footer under every regulatory passage, and the header and footer
of every PDF report.

To move to a newer edition: `python3 tools/build_corpus.py --date YYYY-MM-DD --refresh`,
then `python3 tools/verify_corpus.py` and `swift test`. Full procedure:
"Changing the data" in `../README.md`.

---

## 2. Screens

### 2.1 Launch

<img src="screenshots/tour/01-launch.png" width="260">

HazScan logo, app name, and the regulation edition the app uses. The logo
is the team's own design; the app does not use Coast Guard marks.
Shown for two seconds; a tap skips it.

### 2.2 Home

<img src="screenshots/tour/02-home.png" width="260">

One question: what does the shipping paper declare? The search box takes a
UN, NA or ID number or a name, and covers **all 2,480 entries** of the
Hazardous Materials Table. The banner states that HazScan covers 49 CFR
only and that the IMDG Code is not included (added after this screenshot was
taken). Below are the materials with reviewed checklists (reviewed by the
developers; CITAT review pending).
The tray button opens this session's inspections; the ⓘ button opens About.

### 2.3 Search asks rather than guesses

<img src="screenshots/tour/03-search-asks.png" width="260">

When more than one Table entry fits (UN3481 has two rows), HazScan lists
them and the inspector picks. It never chooses for the inspector.

### 2.4 "see" entries

<img src="screenshots/tour/04-search-see-entry.png" width="260">

Typing a name the Table only refers ("Petrol, see Gasoline") shows the
Table's own wording and leads to the entry it names, with the rule for
"see" entries (§ 172.101(c)(5)) one tap away.

### 2.5 Terms not in the regulation

<img src="screenshots/tour/05-search-ormd.png" width="260">

"ORM-D" does not occur anywhere in Parts 171, 172, 173 and 176 of the
edition (counted when the data is built). HazScan says so, and links to
ID8000 Consumer commodity and the limited quantity marking.

### 2.6 Declare the shipment

<img src="screenshots/tour/06-declare.png" width="260">

The selected Table row, then quantity and unit, physical state, packaging
(limited quantity is offered only when Column 8A allows exceptions) and mode
(vessel or highway). Some materials add declarations, such as damaged
lithium batteries. Tapping the row header opens all 14 columns.

### 2.7 Checklist

<img src="screenshots/tour/07-checklist.png" width="260">

Progress card, then **Exceptions & Special Cases** at the top, then the
requirements by documentation, marking, labeling, placarding, packaging and
stowage. Each item shows its citation and the regulation **word for word in
bold**; the inspector marks Verified, Deficient (with a note) or N/A.
Results are items to verify, not a compliance verdict.

### 2.8 Checklist item

<img src="screenshots/tour/08-checklist-item.png" width="260">

The exact citation and section heading, the excerpt, the lead-in of the
enclosing paragraph when it carries a condition (here "Each shipment by
water…"), the edition, the eCFR link and the integrity check ("SHA-256 …
verified"). Below: the complete original text, then HazScan's own guidance
in a grey box labelled "not regulatory text".

### 2.9 Complete original provision

<img src="screenshots/tour/09-complete-provision.png" width="260">

The whole provision with every sub-paragraph, in published order and
numbering. Highlighting marks obligations (must, shall), conditions
(except, unless), quantities, modes and cross-references; it never changes
a character. Cross-references open in the app or on eCFR.

### 2.10 Exception and its conditions

<img src="screenshots/tour/10-exception.png" width="260">

An exception (here § 173.185(c), smaller lithium cells) with its exact
text and every condition to verify, each tied to the paragraph that states
it. Always "Applicability not determined" (the badge on the card reads
"Not determined"; the full wording is in the detail view and VoiceOver):
HazScan never declares a shipment exempt.

### 2.11 Exception not available by vessel

<img src="screenshots/tour/11-exception-not-by-vessel.png" width="260">

When the cited text itself limits an exception to other modes, HazScan
says so ("Not available by vessel under the cited text"; the card badge
reads "Not by vessel") and quotes the limiting words ("For transportation by
highway or rail only"). A Column 8A value of "None" shows the badge
"8A: None".

### 2.12 Special provision

<img src="screenshots/tour/12-special-provision.png" width="260">

Every Column 7 code, word for word, with the paragraph of § 172.102(b)
that states the code's scope (multi-modal, aircraft only, bulk only…).

### 2.13 Hazardous Materials Table row

<img src="screenshots/tour/13-table-row.png" width="260">

All 14 columns exactly as published. A blank cell reads "Blank in the
Table". Each column opens the paragraph of § 172.101 that explains it;
Column 1 symbols show their meaning from § 172.101(b).

### 2.14 Appendix entry

<img src="screenshots/tour/14-appendix.png" width="260">

Entries of Appendix A (hazardous substances and reportable quantities) and
Appendix B (marine pollutants) to § 172.101 whose name matches. Values and
units are as published ("10 (4.54)"). A similar name ("Gasoline, leaded")
is shown as related, never as a match.

### 2.15 Whole section

<img src="screenshots/tour/15-section.png" width="260">

Any bundled section in full, with the highlight key.

### 2.16 Checklist for any Table entry

<img src="screenshots/tour/16-generated-checklist.png" width="260">

Entries without a reviewed checklist (here UN1090 Acetone) get one built
from their own columns: packaging section (8B), stowage category (10A),
stowage codes (10B), special provisions, Column 8A exceptions and
appendices. Every item still quotes the exact text, and the entry is
marked as not reviewed by an instructor.

### 2.17 Report

<img src="screenshots/tour/17-report.png" width="260">

PDF report: shipment declared, summary, deficiencies with notes, and the
checklist with each citation and quoted text. Shared through the iOS share
sheet. HazScan keeps no copy: the file is deleted when the screen closes.

### 2.18 This session

<img src="screenshots/tour/18-session.png" width="260">

Inspections of this session, held in memory only. Closing HazScan clears
them; "Clear this session now" clears them at once.

### 2.19 About

<img src="screenshots/tour/19-about.png" width="260">

What HazScan is, its coverage and limits (including "Covers 49 CFR only.
The IMDG Code is not included"), and the edition.

### 2.20 Credits and contact

<img src="screenshots/tour/20-credits.png" width="260">

Lead developer, contributors (full names), the guidance of Kathleen H. Rice,
the course professor and teaching assistant, and contact.

---

## 3. Architecture

```
            eCFR (ecfr.gov)                       build time, on a computer
 ┌───────────────────────────────────┐
 │ renderer HTML      versioner XML  │
 │ (paragraph ids,    (canonical     │
 │  cross-references)  text)         │
 └─────────┬───────────────┬─────────┘
           │               │
           ▼               ▼
   tools/build_corpus.py ── every passage must match the XML, or the build stops
           │
           ▼
   corpus.json  (146 sections, 12,212 passages, 2,480 Table rows,
                 each with paragraph id, exact text, source URL, SHA-256)
           │                       tools/verify_corpus.py re-downloads the XML
           │                       and checks all 17,219 items independently
───────────┼──────────────────────────────────────────────────────────────────
           ▼                                              on the iPhone, offline
   HazScanCore (Swift package, no UI)
   ├─ DataStore      loads corpus, materials, rules, exceptions; re-hashes every
   │                 passage at launch and withholds any that fail
   ├─ RuleEngine     37 rules (developer-reviewed, CITAT review pending),
   │                 conditions on Table columns and inputs
   ├─ TableChecklist items generated from any row's columns
   ├─ SpecialCases   Column 8A, curated exceptions, special provisions, appendices
   ├─ Highlighter    styling runs that always join back to the exact text
   └─ Session        inspections in memory; report files in a temporary folder
           │
           ▼
   HazScanUI (SwiftUI)  screens above; every regulatory string comes from a
                        corpus passage and is checked before it is drawn
           │
           ▼
   HazScan app (iOS 17+)
```

**Data files** (in `HazScanKit/Sources/HazScanCore/Data`)

| File | What it holds | Who writes it |
|---|---|---|
| `corpus.json` | All regulatory text, the Table, the appendices | `tools/build_corpus.py` only |
| `materials.json` | App data for the 5 reviewed entries (keywords, input choices) | Developers |
| `rules.json` | 37 rules (developer-reviewed, CITAT review pending): conditions, source passage, exact excerpt, guidance | Developers |
| `exceptions.json` | 10 curated exceptions with exact conditions and mode limits | Developers |

**Principles**

1. **Regulatory text only from the eCFR.** Text is checked against two eCFR
   renditions when built and by hash at every launch. App wording (titles,
   guidance) lives in separate fields and is shown as guidance.
2. **Deterministic.** No network and no language model; the same input and
   edition always give the same list.
3. **Never decides for the inspector.** Ambiguous entries ask; exceptions are
   never marked as applying; unknown inputs are shown as "Needs your check".
4. **Private.** Inspection data stays in memory for the session; nothing is
   stored on the device.

**Tests:** 83 automated tests (81 pass, 2 reported as incomplete) and the
independent verifier (17,219 checks, 0 failures). See `test-cases.md`,
`edge-cases.md` and `audit/fidelity-audit.md`.
