import HazScanCore
import SwiftUI

/// Screen 3: one checklist item. The regulation first, word for word; then,
/// kept apart, why HazScan listed it and how to check it.
struct WhyView: View {
    @Environment(AppModel.self) private var model
    let finding: Finding
    let item: ShipmentItem
    @Binding var result: ChecklistResult?

    var body: some View {
        let source = model.store.sourcePassage(for: finding.rule)
        List {
            Section {
                Text(finding.rule.citation)
                    .font(.title3.weight(.bold).monospacedDigit())
                if let source, let section = model.store.sections[source.section] {
                    Text("§ \(section.id) \(section.heading)")
                        .font(.headline)
                }
                if let source {
                    ExcerptBlock(fragments: finding.rule.excerpt, passage: source, font: .body)
                    SourceFooter(passage: source)
                } else {
                    VerificationFailed()
                }
            } header: {
                Text("Regulation, word for word")
            }

            if let source {
                let ancestors = model.store.ancestors(of: source)
                if !ancestors.isEmpty {
                    Section("Lead-in of the enclosing paragraphs") {
                        ForEach(ancestors) { PassageRow(passage: $0) }
                    }
                }
                Section {
                    ForEach(model.store.provision(source)) { p in
                        PassageRow(passage: p, indent: p.depth - source.depth)
                    }
                    NavigationLink {
                        ProvisionView(passage: source)
                    } label: {
                        Label("View complete regulation and cross-references", systemImage: "book.fill")
                            .font(.headline)
                            .frame(minHeight: 44)
                    }
                } header: {
                    Text("Complete original text")
                } footer: {
                    HighlightLegend()
                }
            }

            Section {
                GuidanceBox {
                    Text(finding.title).font(.headline)
                    Text(finding.guidance).font(.subheadline)
                    Divider()
                    Text("Why this is listed").font(.subheadline.weight(.semibold))
                    Text(finding.trace).font(.subheadline)
                    ForEach(finding.facts, id: \.self) { fact in
                        Label(fact.text, systemImage: fact.undetermined ? "questionmark.circle.fill" : "checkmark.circle.fill")
                            .foregroundStyle(fact.undetermined ? Color.orange : Color.primary)
                            .font(.subheadline)
                    }
                    if !finding.determined {
                        Text("The inputs could not settle every condition, so this item is shown for you to decide.")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.orange)
                    }
                    Divider()
                    Text("How to verify").font(.subheadline.weight(.semibold))
                    Text(finding.verificationHint).font(.subheadline)
                }
            }

            Section("Your result") {
                StatusButtons(result: $result)
                if result != nil {
                    NoteField(result: $result, prompt: "Note")
                }
            }
        }
        .navigationTitle(finding.rule.category.label)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }
}
