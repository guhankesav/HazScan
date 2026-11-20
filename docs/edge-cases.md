# Edge cases: examples for field and CITAT validation

**Status (2026-11-19): 12 covered, 2 partly covered (EC7 segregation, EC10 IMDG comparison), each with passing tests; the 2 uncovered parts are reported as incomplete.** Every one of the 2,480 Table entries now has a checklist.

Each edge case below has at least one real example from the Hazardous
Materials Table (49 CFR 172.101, eCFR as of 2026-11-12), the exact text it
rests on, what HazScan does with it today, and the automated test that checks
it. **The examples are proposals.** Field inspectors and CITAT trainers should
confirm each one before it is used for training or in a presentation.

Legend: **Covered** = the app handles it and a test passes.
**Partly** = the app shows the exact text but does not evaluate it.
**Not covered** = reported as incomplete; the test is skipped with the reason.

| # | Edge case | Example hazmat (from the Table) | Basis (exact citation) | App today | Test |
|---|---|---|---|---|---|
| 1 | "see [X]" cross-references | Petrol, see Gasoline · Motor spirit, see Gasoline · Casinghead gasoline see Gasoline · Battery lithium type, see Lithium batteries etc | § 172.101(c)(5) | **Covered.** Typing "petrol" shows the Table's own wording and leads to UN1203. A family reference ("Lithium batteries etc") asks which row. "Lithium in cartridges, see Lithium" (lithium metal, not bundled) is *not* routed to lithium ion batteries. | `EdgeCaseTests.testEC01SeeCrossReferences` |
| 2 | Column 1 symbols | `+` UN1547 Aniline · `A W` UN2071 Ammonium nitrate based fertilizer · `D` and `I` UN1005 Ammonia, anhydrous · `G` UN1993 Flammable liquids, n.o.s. | § 172.101(b)(1)–(6) | **Covered.** Every row is searchable with a checklist generated from its columns; the row view shows each symbol's exact meaning from § 172.101(b). Not reviewed by an instructor for these entries. | `testEC02ColumnOneSymbols` |
| 3 | Correct hazard class | UN1017 Chlorine: Division 2.3 (5.1 and 8 are subsidiary label codes) · UN1005: 2.2 on the `D` row, 2.3 on the `I` row | § 172.101(d), (g) | **Covered.** Class comes from Column 3 only. For UN1005 both rows are shown and the app does not pick one. | `testEC03HazardClassIdentification` |
| 4 | Packing group higher than the minimum | UN1203 Gasoline, PG II, in packaging at the PG I level | § 173.202(a) "at the Packing Group I or II performance level"; § 172.101(f); SP 177 | **Covered.** The checklist quotes the performance-level words; SP 177 fixes gasoline at PG II. | `testEC04HigherPerformancePackaging` |
| 5 | Packaging exceptions, Column 8 | UN1203 8A "150" · UN3480/UN3481 8A "185" · UN1017 8A "None" | § 172.101(i)(1); § 173.150(a); § 173.185 | **Covered.** Exceptions & Special Cases shows the 8A value, every paragraph of the referenced section, and for "None" the exact meaning. A limited-quantity claim for chlorine is flagged. | `testEC05ColumnEightExceptions` |
| 6 | Special provisions taking precedence | UN1203 SP 177 · UN1017 SP N86 | § 172.102(a)(2) | **Covered.** Every Column 7 code is shown verbatim with its scope from § 172.102(b). | `testEC06SpecialProvisionPrecedence` |
| 7 | Multiple commodities in one container | Gasoline (FLAMMABLE, table 2) + lithium ion batteries (CLASS 9, table 2) in one freight container · SP 181 (batteries contained in and packed with equipment in one package) | § 172.504(b) DANGEROUS placard; SP 181 | **Partly.** The text is bundled and tested. Segregation between materials (§ 176.83) is **not covered**: the app takes one item at a time. | `testEC07MultipleCommoditiesPlacarding` · `testEC07…SegregationIsNotCovered` (skipped, incomplete) |
| 8 | Part 173 packaging | UN1203 → § 173.202 · UN1017 → § 173.304 · UN3480 → § 173.185 | Column 8B; § 172.101(i)(2) | **Covered.** | `testEC08PartOneSeventyThreePackaging` |
| 9 | Limited quantity | UN1203 as limited quantity by vessel (shipping paper still required) · UN1017 as limited quantity (not authorized) | § 173.150(b); § 172.101(k); § 172.315(a) | **Covered.** | `testEC09LimitedQuantity` |
| 10 | Marine pollutants not otherwise listed | UN1203 Gasoline: not in Appendix B (only "Gasoline, leaded") · UN1017 Chlorine: listed · UN3082 for unlisted marine pollutants | Appendix B to § 172.101, paragraphs 2 and 4; § 171.4(c)(1) | **Partly.** Appendix B entries are matched by exact name; "Gasoline, leaded" is shown as related, never as a match. Comparison with the IMDG Code list is **not covered** (not public eCFR text). | `testEC10MarinePollutantsNotListed` · `testEC10…IMDGCodeIsNotCovered` (skipped, incomplete) |
| 11 | Poison-inhalation hazards unique to 49 CFR | UN1005 Ammonia, anhydrous: `D` row Division 2.2 with SP 13 ("Inhalation Hazard"); `I` row Division 2.3 with SP 4 (Zone D) | SP 13, SP 4; § 172.101(b)(3), (b)(5) | **Covered.** Searching UN1005 lists both rows (the app asks which). Each row's checklist includes its own special provision word for word; the inhalation hazard zone (SP 4, Zone D) is derived from the provision's text. Checklist generated, not reviewed. | `testEC11PoisonInhalationUniqueToFortyNineCFR` |
| 12 | Toxic-inhalation hazards | UN1017 Chlorine, SP 2 (Zone B) | § 172.203(m): “Poison-Inhalation Hazard” or “Toxic-Inhalation Hazard”; § 172.313(a) | **Covered** by vessel and highway. | `testEC12ToxicInhalationHazardWording` |
| 13 | Structural integrity by hazmat type | Gasoline → § 173.202 · Chlorine → § 173.304 cylinders and SP N86 · Lithium → § 173.185(b)(1), (c)(2) 1.2 m drop test · all → § 173.24(b) | as listed | **Covered.** Cylinder rules are never shown for a liquid. | `testEC13StructuralIntegrityByType` |
| 14 | ORM-D | A paper or package marked "ORM-D" · ID8000 Consumer commodity | The term "ORM-D" occurs **0 times** in 49 CFR parts 171, 172, 173 and 176 of the edition (counted by the corpus build and re-checked by the verifier) | **Covered.** Searching "ORM-D" says it is not in this edition and links to ID8000 and § 172.315(a). | `testEC14ORMDIsNotInTheEdition` |

## Questions for the validators

1. Are these the examples you would use in training, or do you have better
   ones from the field (especially for 7, 10 and 11)?
2. EC4: the scenario is read as "packaging tested to a higher packing group
   level than the material's". If you meant declaring a higher packing group
   on the shipping paper, say so; the test would change.
3. EC10: the scenario mentions IMDG. Which IMDG edition do inspectors check
   against, and can the relevant entries be supplied?
4. EC14: ORM-D does not appear in the current text. Is the expected outcome
   "flag as obsolete marking", or should the app say more?
