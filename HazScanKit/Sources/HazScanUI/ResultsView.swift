import HazScanCore
import SwiftUI

/// Screen 2: grouped requirements to verify, each with its citation.
/// Doubles as the checklist (screen 4).
struct ResultsView: View {
    @Environment(AppModel.self) private var model
    let item: ShipmentItem

    @State private var results: [String: ChecklistResult] = [:]
    @State private var recordID = UUID()
    @State private var saved: InspectionRecord?
    @State private var remainingOnly = false
    @State private var showingSave = false
    @State private var report: InspectionRecord?

    private var findings: [Finding] {
        model.store.checklist(for: item)
    }

    var body: some View {
        let findings = findings
        let checklist: [Finding] = findings.filter { $0.rule.kind != .exception }
        List {
            Section {
                ProgressCard(item: item, total: findings.count, results: results)
                    .listRowInsets(EdgeInsets())
                if !results.isEmpty, results.count < findings.count {
                    Toggle("Show remaining only", isOn: $remainingOnly.animation())
                        .font(.headline)
                        .frame(minHeight: 44)
                }
            }

            ExceptionsSection(item: item, findings: findings, results: $results)

            TableRowSection(material: item.material)

            CategorySections(findings: checklist, item: item, results: $results, remainingOnly: remainingOnly)

            AppendixSection(material: item.material)

            NotCoveredSection(notes: item.material.notCovered)
        }
        .navigationTitle("To verify")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .scrollDismissesKeyboard(.interactively)
        .sensoryFeedback(.selection, trigger: results)
        .sensoryFeedback(.success, trigger: saved) { _, now in now != nil }
        .sheet(isPresented: $showingSave) {
            SaveInspectionSheet(reference: saved?.reference, location: saved?.location) { reference, location, inspector in
                let record = InspectionRecord(
                    item: item, edition: model.store.edition, results: results,
                    reference: reference, location: location, inspector: inspector, id: recordID
                )
                model.save(record)
                saved = record
                report = record
            }
        }
        .navigationDestination(item: $report) { ReportScreen(record: $0) }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 10) {
                if let saved, !edited(since: saved) {
                    Button {
                        report = saved
                    } label: {
                        Label("View and share report", systemImage: "doc.richtext.fill")
                    }
                    .buttonStyle(PrimaryButtonStyle())
                } else {
                    Button {
                        showingSave = true
                    } label: {
                        Label(saved == nil ? "Finish and create report" : "Update report", systemImage: "doc.richtext.fill")
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(results.isEmpty)
                }
                EditionLabel(edition: model.store.edition)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .background(.bar)
        }
    }

    private func binding(for finding: Finding) -> Binding<ChecklistResult?> {
        Binding(
            get: { results[finding.id] },
            set: { results[finding.id] = $0 }
        )
    }

    private func edited(since record: InspectionRecord) -> Bool {
        record.results != results
    }
}

/// What was declared, and how far through the list the inspector is.
private struct ProgressCard: View {
    let item: ShipmentItem
    let total: Int
    let results: [String: ChecklistResult]

    private func count(_ status: ChecklistStatus) -> Int {
        results.values.filter { $0.status == status }.count
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(item.material.basicDescription)
                    .font(.title3.weight(.bold))
                Text("\(item.quantityText) · \(item.state.label) · \(item.packaging.label) · \(item.mode.label)")
                    .font(.subheadline)
                    .opacity(0.8)
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("\(results.count) of \(total) checked")
                        .font(.headline.monospacedDigit())
                    Spacer()
                    if results.count == total {
                        Label("Complete", systemImage: "checkmark.seal.fill")
                            .font(.subheadline.weight(.bold))
                    }
                }
                ProgressView(value: Double(results.count), total: Double(max(total, 1)))
                    .tint(.white)
                    .scaleEffect(y: 2, anchor: .center)
            }

            HStack(spacing: 8) {
                ForEach(ChecklistStatus.allCases) { status in
                    HStack(spacing: 6) {
                        Image(systemName: status.symbol)
                            .font(.caption.weight(.black))
                            .frame(width: 22, height: 22)
                            .background(status.color, in: Circle())
                        Text("\(count(status)) \(status.label)")
                            .font(.subheadline.weight(.semibold).monospacedDigit())
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }

            Text("Items to verify, not a compliance verdict.")
                .font(.footnote)
                .opacity(0.8)
        }
        .foregroundStyle(.white)
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Brand.navy)
        .accessibilityElement(children: .combine)
    }
}

struct FindingRow: View {
    @Environment(AppModel.self) private var model
    let finding: Finding
    let item: ShipmentItem
    @Binding var result: ChecklistResult?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            NavigationLink {
                WhyView(finding: finding, item: item, result: $result)
            } label: {
                HStack(alignment: .top, spacing: 12) {
                    StatusMark(status: result?.status)
                    VStack(alignment: .leading, spacing: 6) {
                        badges
                        Text(finding.title)
                            .font(.headline)
                        Text(finding.rule.citation)
                            .font(.subheadline.weight(.bold).monospacedDigit())
                            .foregroundStyle(Color.accentColor)
                        if let source = model.store.sourcePassage(for: finding.rule) {
                            ExcerptBlock(fragments: finding.rule.excerpt, passage: source)
                        } else {
                            VerificationFailed()
                        }
                        Text("View complete regulation ›")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Color.accentColor)
                    }
                }
                .frame(minHeight: Metrics.touchTarget, alignment: .leading)
            }

            StatusButtons(result: $result)

            if result?.status == .deficient {
                NoteField(result: $result, prompt: "What is wrong? (optional)")
            } else if let note = result?.note, !note.isEmpty {
                Label(note, systemImage: "note.text")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 6)
        .listRowBackground(result.map { $0.status.color.opacity(0.10) })
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            Button {
                mark(.verified)
            } label: {
                Label("Verified", systemImage: ChecklistStatus.verified.symbol)
            }
            .tint(ChecklistStatus.verified.color)
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button {
                mark(.deficient)
            } label: {
                Label("Deficient", systemImage: ChecklistStatus.deficient.symbol)
            }
            .tint(ChecklistStatus.deficient.color)
            Button {
                mark(.notApplicable)
            } label: {
                Label("N/A", systemImage: ChecklistStatus.notApplicable.symbol)
            }
            .tint(ChecklistStatus.notApplicable.color)
        }
    }

    private func mark(_ status: ChecklistStatus) {
        result = ChecklistResult(status: status, note: result?.note ?? "")
    }

    @ViewBuilder
    private var badges: some View {
        if finding.rule.kind != .requirement || !finding.determined {
            HStack(spacing: 6) {
                switch finding.rule.kind {
                case .requirement: EmptyView()
                case .exception: Badge(text: "Exception", color: Brand.blue)
                case .flag: Badge(text: "Conflict", color: Brand.red)
                }
                if !finding.determined {
                    Badge(text: "Needs your check", color: .orange)
                }
            }
        }
    }
}

/// Leading indicator: an empty ring until the item is marked.
struct StatusMark: View {
    let status: ChecklistStatus?

    var body: some View {
        ZStack {
            if let status {
                Circle().fill(status.color)
                Image(systemName: status.symbol)
                    .font(.subheadline.weight(.black))
                    .foregroundStyle(.white)
            } else {
                Circle().strokeBorder(Color.gray.opacity(0.6), lineWidth: 2.5)
            }
        }
        .frame(width: 30, height: 30)
        .accessibilityLabel(status?.label ?? "Not checked")
    }
}

struct Badge: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text.uppercased())
            .font(.caption.weight(.heavy))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .foregroundStyle(.white)
            .background(color, in: Capsule())
    }
}

/// Verified / deficient / not applicable. Each button carries its own colour
/// so the three are distinguishable before any is chosen. Tapping the selected
/// one clears it.
struct StatusButtons: View {
    @Binding var result: ChecklistResult?

    var body: some View {
        HStack(spacing: 8) {
            ForEach(ChecklistStatus.allCases) { status in
                let selected = result?.status == status
                Button {
                    withAnimation(.snappy(duration: 0.2)) {
                        result = selected ? nil : ChecklistResult(status: status, note: result?.note ?? "")
                    }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: status.symbol)
                            .font(.title3.weight(.black))
                        Text(status.label)
                            .font(.footnote.weight(.bold))
                    }
                    .frame(maxWidth: .infinity, minHeight: Metrics.touchTarget)
                    .foregroundStyle(selected ? Color.white : status.color)
                    .background(selected ? status.color : status.color.opacity(0.14), in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(status.color.opacity(selected ? 0 : 0.55), lineWidth: 1.5))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(status == .notApplicable ? "Not applicable" : status.label)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }
}

struct NoteField: View {
    @Binding var result: ChecklistResult?
    let prompt: String

    var body: some View {
        TextField(prompt, text: Binding(
            get: { result?.note ?? "" },
            set: { result?.note = $0 }
        ), axis: .vertical)
        .lineLimit(1...4)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(minHeight: 48)
        .background(Color.gray.opacity(0.15), in: RoundedRectangle(cornerRadius: 10))
    }
}

/// Exceptions & Special Cases: exception items of the checklist, then the
/// column 8A reference, curated exceptions and every special provision on
/// the row. Nothing here is ever marked as applying.
private struct ExceptionsSection: View {
    @Environment(AppModel.self) private var model
    let item: ShipmentItem
    let findings: [Finding]
    @Binding var results: [String: ChecklistResult]

    var body: some View {
        let exceptionFindings = findings.filter { $0.rule.kind == .exception }
        let cases = model.store.specialCases(for: item, excluding: exceptionFindings)
        Section {
            ForEach(exceptionFindings) { finding in
                FindingRow(finding: finding, item: item, result: Binding(
                    get: { results[finding.id] },
                    set: { results[finding.id] = $0 }
                ))
            }
            ForEach(cases) { sc in
                NavigationLink {
                    SpecialCaseView(specialCase: sc)
                } label: {
                    SpecialCaseRow(specialCase: sc)
                }
            }
        } header: {
            VStack(alignment: .leading, spacing: 4) {
                Label("Exceptions & Special Cases", systemImage: "exclamationmark.shield.fill")
                    .font(.title3.weight(.heavy))
                    .foregroundStyle(Brand.blue)
                Text("Never treated as applying. Each shows its exact text and the conditions to verify.")
                    .font(.footnote)
                    .textCase(nil)
            }
            .padding(.vertical, 4)
        }
    }
}

/// Entries of the appendices to § 172.101 whose name matches the material.
private struct AppendixSection: View {
    @Environment(AppModel.self) private var model
    let material: Material

    var body: some View {
        let entries = model.store.appendixEntries(for: material)
        Section {
            if entries.isEmpty {
                Text("No entry in Appendix A or Appendix B to § 172.101 has the name “\(material.properShippingName)” or begins with it. Name search only: a material can still be a hazardous substance or marine pollutant under the appendix text.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            ForEach(entries) { entry in
                NavigationLink {
                    AppendixEntryView(entry: entry)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Badge(text: entry.match == .identical ? "Same name" : "Related name, not the same entry",
                                  color: entry.match == .identical ? Brand.blue : .orange)
                            Badge(text: "Not determined", color: .orange)
                                .accessibilityLabel("Applicability not determined")
                        }
                        Text(entry.citation).font(.subheadline.weight(.bold).monospacedDigit()).foregroundStyle(Color.accentColor)
                        if let header = entry.header?.cells, let cells = entry.row.cells {
                            ForEach(Array(cells.enumerated()), id: \.offset) { i, cell in
                                HStack(alignment: .firstTextBaseline) {
                                    Text(i < header.count ? header[i] : "").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                                    Spacer()
                                    Text(cell.isEmpty ? "(blank)" : cell).font(.headline.monospacedDigit())
                                }
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        } header: {
            Label("Appendices to § 172.101", systemImage: "list.bullet.rectangle.fill")
                .font(.headline)
        } footer: {
            Text("Appendices to § 172.101 are part of § 172.101; they are not the appendices to Part 172.")
        }
    }
}

private struct TableRowSection: View {
    let material: Material

    var body: some View {
        if let row = material.row {
            Section {
                NavigationLink {
                    HMTRowView(row: row)
                } label: {
                    Label("All 14 columns of the § 172.101 Table row", systemImage: "tablecells.fill")
                        .font(.headline)
                        .frame(minHeight: Metrics.touchTarget)
                }
            } header: {
                Label("Hazardous Materials Table", systemImage: "tablecells")
                    .font(.headline)
            }
        }
    }
}

/// The checklist, grouped by documentation, marking, labeling, placarding,
/// packaging and stowage.
private struct CategorySections: View {
    let findings: [Finding]
    let item: ShipmentItem
    @Binding var results: [String: ChecklistResult]
    let remainingOnly: Bool

    var body: some View {
        ForEach(RuleEngine.grouped(findings), id: \.category) { group in
            let visible = group.findings.filter { !remainingOnly || results[$0.id] == nil }
            if !visible.isEmpty {
                Section {
                    ForEach(visible) { finding in
                        FindingRow(finding: finding, item: item, result: Binding(
                            get: { results[finding.id] },
                            set: { results[finding.id] = $0 }
                        ))
                    }
                } header: {
                    HStack {
                        Label(group.category.label, systemImage: group.category.symbol)
                        Spacer()
                        Text("\(group.findings.filter { results[$0.id] != nil }.count) of \(group.findings.count)")
                            .monospacedDigit()
                    }
                    .font(.headline)
                }
            }
        }
    }
}

private struct NotCoveredSection: View {
    let notes: [String]

    var body: some View {
        if !notes.isEmpty {
            Section("Not covered") {
                ForEach(notes, id: \.self) { note in
                    Label(note, systemImage: "exclamationmark.triangle.fill")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}
