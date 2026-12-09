import HazScanCore
import SwiftUI

// Views that display regulatory text. Every one of them takes the text from
// a corpus passage and checks it against its stored hash before drawing it.
// Styling (bold, colour) is applied on top; the characters are never changed.

// MARK: Highlighted passage text

/// One passage, with significant phrases highlighted. If the passage fails
/// its integrity check, nothing of it is shown.
struct PassageText: View {
    @Environment(AppModel.self) private var model
    let passage: Passage
    var highlight = true
    var font: Font = .callout

    var body: some View {
        if model.store.verifiedText(passage) != nil {
            Text(attributed)
                .font(font)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            VerificationFailed()
        }
    }

    private var attributed: AttributedString {
        var out = AttributedString()
        for run in Highlighter.runs(passage.text) {
            var piece = AttributedString(run.text)
            if highlight, let mark = run.mark {
                switch mark {
                case .obligation:
                    piece.font = font.weight(.bold)
                case .condition:
                    piece.font = font.weight(.bold)
                    piece.foregroundColor = .orange
                case .quantity:
                    piece.font = font.weight(.heavy)
                    piece.backgroundColor = Color.yellow.opacity(0.35)
                case .mode:
                    piece.font = font.weight(.semibold)
                    piece.foregroundColor = Brand.blue
                case .reference:
                    piece.foregroundColor = Brand.blue
                    piece.underlineStyle = .single
                }
            }
            out += piece
        }
        return out
    }
}

struct VerificationFailed: View {
    var body: some View {
        Label("Source verification failed. The text is withheld rather than shown in other words.", systemImage: "exclamationmark.octagon.fill")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Brand.red)
    }
}

/// Key to the highlight colours.
struct HighlightLegend: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Highlighting is added by HazScan; the words are unchanged.")
                .font(.footnote.weight(.semibold))
            HStack(spacing: 12) {
                Text("must / shall").bold()
                Text("except / unless").bold().foregroundStyle(.orange)
                Text("454 kg").fontWeight(.heavy).background(Color.yellow.opacity(0.35))
                Text("vessel").fontWeight(.semibold).foregroundStyle(Brand.blue)
                Text("§ ref").foregroundStyle(Brand.blue).underline()
            }
            .font(.caption)
        }
        .foregroundStyle(.secondary)
    }
}

// MARK: Word-for-word excerpts

/// Exact fragments of the source in bold, each checked before it is drawn.
/// A fragment from a passage other than the item's own carries that
/// passage's citation. Gaps between fragments are marked with an ellipsis
/// set apart from the quoted text.
struct ExcerptBlock: View {
    @Environment(AppModel.self) private var model
    let fragments: [ExcerptFragment]
    let passage: Passage
    var font: Font = .subheadline

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(fragments.enumerated()), id: \.offset) { index, fragment in
                let source = fragment.passage.flatMap { model.store.passages[$0] } ?? passage
                if index > 0 {
                    Text("…").font(font).foregroundStyle(.secondary).accessibilityLabel("gap in quotation")
                }
                if fragment.passage != nil, fragment.passage != passage.id {
                    Text(model.store.citation(for: source))
                        .font(.caption.weight(.bold).monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                if Fidelity.isExactFragment(fragment.text, of: source), model.store.verifiedText(source) != nil {
                    Text(fragment.text)
                        .font(font.weight(.bold))
                        .padding(.leading, 10)
                        .overlay(alignment: .leading) {
                            Rectangle().fill(Brand.blue).frame(width: 3)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    VerificationFailed()
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityHint("Quoted word for word from the regulation")
    }
}

/// Plain-language text written by HazScan, kept visibly apart from the regulation.
struct GuidanceBox<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    init(_ title: String = "Inspector guidance — not regulatory text", @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: "person.fill.questionmark")
                .font(.footnote.weight(.heavy))
                .foregroundStyle(.secondary)
            content
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.gray.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
    }
}

/// Where the text comes from: edition, source link and hash.
struct SourceFooter: View {
    @Environment(AppModel.self) private var model
    let passage: Passage

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            EditionLabel(edition: model.store.edition)
            if let url = passage.url.flatMap(URL.init(string:)) {
                Link(destination: url) {
                    Label("Source: eCFR \(passage.section)", systemImage: "link")
                        .font(.footnote.weight(.semibold))
                }
            }
            Text("SHA-256 \(passage.sha256.prefix(16))… · \(model.store.verifiedText(passage) == nil ? "verification FAILED" : "verified")")
                .font(.caption2.monospaced())
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: Complete provision

/// The complete original provision: lead-in of the enclosing paragraphs,
/// the paragraph and everything below it, cross-references and the source.
struct ProvisionView: View {
    @Environment(AppModel.self) private var model
    let passage: Passage

    var body: some View {
        let provision = model.store.provision(passage)
        let ancestors = model.store.ancestors(of: passage)
        List {
            Section {
                Text(model.store.citation(for: passage))
                    .font(.title3.weight(.bold).monospacedDigit())
                if let section = model.store.sections[passage.section] {
                    Text("§ \(section.id) \(section.heading)")
                        .font(.headline)
                }
                SourceFooter(passage: passage)
            }
            if !ancestors.isEmpty {
                Section {
                    ForEach(ancestors) { p in PassageRow(passage: p, headers: headers(for: p)) }
                } header: {
                    Text("Lead-in of the enclosing paragraphs")
                }
            }
            Section {
                ForEach(provision) { p in PassageRow(passage: p, headers: headers(for: p), indent: p.depth - passage.depth) }
            } header: {
                Text(provision.count > 1 ? "Complete original text, \(provision.count) passages" : "Complete original text")
            } footer: {
                HighlightLegend()
            }
            CrossReferenceSection(passages: ancestors + provision)
            if let section = model.store.sections[passage.section] {
                Section {
                    NavigationLink {
                        SectionView(section: section, focus: passage.id)
                    } label: {
                        Label("Open the whole of § \(section.id)", systemImage: "book.fill")
                            .font(.headline)
                            .frame(minHeight: 44)
                    }
                }
            }
        }
        .navigationTitle(passage.section)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }

    private func headers(for p: Passage) -> [String]? {
        guard p.kind == .row, let table = p.table, let section = model.store.sections[p.section] else { return nil }
        return section.passages.last { $0.table == table && $0.kind == .tableHeader && $0.ordinal < p.ordinal }?.cells
    }
}

/// One passage in a list, indented by depth. Table rows show each cell under
/// its column heading when the heading is known.
struct PassageRow: View {
    @Environment(AppModel.self) private var model
    let passage: Passage
    var headers: [String]? = nil
    var indent: Int = 0
    var emphasized = false

    var body: some View {
        Group {
            if passage.kind == .row, let cells = passage.cells, model.store.verifiedText(passage) != nil {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(cells.enumerated()), id: \.offset) { i, cell in
                        HStack(alignment: .firstTextBaseline) {
                            if let headers, i < headers.count, !headers[i].isEmpty {
                                Text(headers[i]).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                                    .frame(width: 110, alignment: .leading)
                            }
                            Text(cell.isEmpty ? "(blank)" : cell)
                                .font(.callout.weight(cell.isEmpty ? .regular : .semibold))
                                .foregroundStyle(cell.isEmpty ? .secondary : .primary)
                                .italic(cell.isEmpty)
                                .textSelection(.enabled)
                        }
                    }
                }
            } else if passage.kind == .heading || passage.kind == .tableTitle {
                PassageText(passage: passage, highlight: false, font: .headline)
            } else {
                PassageText(passage: passage)
            }
            if passage.hasImage == true, let url = passage.url.flatMap(URL.init(string:)) {
                Link("This passage contains a figure that is not reproduced. View it on eCFR.", destination: url)
                    .font(.footnote.weight(.semibold))
            }
        }
        .padding(.leading, CGFloat(max(0, indent)) * 14)
        .listRowBackground(emphasized ? Color.yellow.opacity(0.25) : nil)
    }
}

/// Cross-references drawn by the eCFR in the given passages: bundled ones
/// open in the app, others open on eCFR.
struct CrossReferenceSection: View {
    @Environment(AppModel.self) private var model
    let passages: [Passage]

    var body: some View {
        let refs = orderedRefs
        if !refs.isEmpty {
            Section("Cross-references in this text") {
                ForEach(refs, id: \.self) { ref in
                    if let target = model.store.passages[ref] {
                        NavigationLink { ProvisionView(passage: target) } label: { refLabel(ref, bundled: true) }
                    } else if let section = model.store.sections[ref] {
                        NavigationLink { SectionView(section: section, focus: nil) } label: { refLabel(ref, bundled: true) }
                    } else if let url = externalURL(ref) {
                        Link(destination: url) { refLabel(ref, bundled: false) }
                    }
                }
            }
        }
    }

    private var orderedRefs: [String] {
        var seen = Set<String>()
        return passages.flatMap(\.xrefs).filter { seen.insert($0).inserted }
    }

    private func refLabel(_ ref: String, bundled: Bool) -> some View {
        HStack {
            Text(ref.hasPrefix("part") ? ref.capitalized : "§ \(ref)")
                .font(.body.monospacedDigit().weight(.semibold))
            Spacer()
            Text(bundled ? "In app" : "eCFR")
                .font(.caption.weight(.bold))
                .foregroundStyle(.secondary)
        }
        .frame(minHeight: 40)
    }

    private func externalURL(_ ref: String) -> URL? {
        let date = model.store.edition.effectiveDate
        if ref.hasPrefix("part ") {
            let parts = ref.split(separator: " ")
            return URL(string: "https://www.ecfr.gov/on/\(date)/title-49/part-\(parts[1])")
        }
        let section = ref.split(separator: "(").first.map(String.init) ?? ref
        let anchor = ref.contains("(") ? "#p-\(ref)" : ""
        return URL(string: "https://www.ecfr.gov/on/\(date)/title-49/section-\(section)\(anchor)"
            .addingPercentEncoding(withAllowedCharacters: .urlFragmentAllowed) ?? "")
    }
}

// MARK: Whole section

/// The bundled text of one CFR section, scrolled to a passage.
struct SectionView: View {
    @Environment(AppModel.self) private var model
    let section: HazScanCore.Section
    let focus: String?

    var body: some View {
        ScrollViewReader { proxy in
            List {
                Section {
                    Text("§ \(section.id) \(section.heading)")
                        .font(.title3.weight(.bold))
                    EditionLabel(edition: model.store.edition)
                    if let rule = section.excerptRule {
                        Label("Excerpt. \(rule)", systemImage: "scissors")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.orange)
                        if let url = URL(string: section.sourceURL) {
                            Link("Read the complete section on eCFR", destination: url)
                                .font(.subheadline.weight(.semibold))
                        }
                    }
                    HighlightLegend()
                }
                Section {
                    ForEach(section.passages) { p in
                        PassageRow(passage: p, headers: headers(for: p), indent: p.depth - 1, emphasized: p.id == focus)
                            .id(p.id)
                    }
                }
            }
            .onAppear {
                if let focus { proxy.scrollTo(focus, anchor: .top) }
            }
        }
        .navigationTitle(section.citation)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }

    private func headers(for p: Passage) -> [String]? {
        guard p.kind == .row, let table = p.table else { return nil }
        return section.passages.last { $0.table == table && $0.kind == .tableHeader && $0.ordinal < p.ordinal }?.cells
    }
}

// MARK: Hazardous Materials Table row

struct HMTRowView: View {
    @Environment(AppModel.self) private var model
    let row: HMTRow

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(row.value(.identificationNumber) ?? "") \(row.properShippingName)")
                        .font(.title3.weight(.bold))
                    Text("49 CFR 172.101, Hazardous Materials Table")
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                if !row.isReviewed {
                    Label("Checklist generated from these columns and the bundled text. Not reviewed by an instructor for this material.", systemImage: "info.circle.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.orange)
                }
                if let p = model.store.passage(for: row) {
                    SourceFooter(passage: p)
                }
            }
            if let p = model.store.passage(for: row), model.store.verifiedText(p) != nil {
                Section("Every column as published") {
                    ForEach(HMTColumn.allCases) { column in
                        ColumnRow(row: row, column: column)
                    }
                }
            } else {
                Section { VerificationFailed() }
            }
            if !row.symbols.isEmpty {
                Section("Column 1 symbols, § 172.101(b)") {
                    ForEach(row.symbols, id: \.self) { symbol in
                        if let meaning = model.store.symbolMeaning(symbol) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("“\(symbol)”").font(.headline)
                                PassageText(passage: meaning)
                            }
                        }
                    }
                }
            }
            if !row.italicText.isEmpty, let rule = model.store.passages["172.101(c)(2)"] {
                Section("Column 2: words in italics") {
                    Text(row.italicText).italic().font(.callout)
                    PassageText(passage: rule)
                }
            }
        }
        .navigationTitle("Table row")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }
}

private struct ColumnRow: View {
    @Environment(AppModel.self) private var model
    let row: HMTRow
    let column: HMTColumn

    var body: some View {
        let value = row.value(column)
        NavigationLink {
            if let p = model.store.passages[column.explainedIn] { ProvisionView(passage: p) }
        } label: {
            VStack(alignment: .leading, spacing: 3) {
                Text("(\(column.rawValue)) \(column.name)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                switch value {
                case .some(let v) where !v.isEmpty:
                    Text(v).font(.body.weight(.semibold)).textSelection(.enabled)
                case .some:
                    Text("Blank in the Table").font(.body).italic().foregroundStyle(.secondary)
                case .none:
                    Label("Not available: column missing from the bundled row", systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(Brand.red)
                }
            }
            .padding(.vertical, 2)
        }
    }
}

// MARK: Exceptions & special cases

struct ApplicabilityBadge: View {
    let applicability: Applicability

    var body: some View {
        let color: Color = {
            switch applicability {
            case .notDetermined: return .orange
            case .notForMode: return Color(red: 0.40, green: 0.43, blue: 0.48)
            case .noneAuthorized: return Brand.red
            }
        }()
        Badge(text: applicability.shortLabel, color: color)
            .accessibilityLabel(applicability.label)
    }
}

struct SpecialCaseRow: View {
    let specialCase: SpecialCase

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Badge(text: specialCase.kind == .specialProvision ? "Special provision" : (specialCase.kind == .columnEightA ? "Column 8A" : "Exception"), color: Brand.blue)
                ApplicabilityBadge(applicability: specialCase.applicability)
            }
            Text(specialCase.title)
                .font(.headline)
            Text(specialCase.citation)
                .font(.subheadline.weight(.bold).monospacedDigit())
                .foregroundStyle(Color.accentColor)
            ExcerptBlock(fragments: specialCase.excerpt, passage: specialCase.passage)
            Text("View complete original text ›")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.accentColor)
        }
        .padding(.vertical, 6)
    }
}

struct SpecialCaseView: View {
    @Environment(AppModel.self) private var model
    let specialCase: SpecialCase

    var body: some View {
        List {
            Section {
                Text(specialCase.title).font(.title3.weight(.bold))
                Text("Citation: \(specialCase.citation)")
                    .font(.headline.monospacedDigit())
                if let value = specialCase.tableValue {
                    LabeledContent("Table value", value: value)
                }
                VStack(alignment: .leading, spacing: 4) {
                    ApplicabilityBadge(applicability: specialCase.applicability)
                    Text(specialCase.applicability.label + ".")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                if case .notForMode(_, let basis) = specialCase.applicability, let p = basis.passage.flatMap({ model.store.passages[$0] }) {
                    Text("The cited text limits it:").font(.subheadline.weight(.semibold))
                    ExcerptBlock(fragments: [basis], passage: p)
                }
            }
            Section("Exact text") {
                ExcerptBlock(fragments: specialCase.excerpt, passage: specialCase.passage, font: .body)
                NavigationLink {
                    ProvisionView(passage: specialCase.passage)
                } label: {
                    Label("View complete original text", systemImage: "book.fill").font(.headline).frame(minHeight: 44)
                }
            }
            if let scope = specialCase.scope {
                Section("Scope of this code, § 172.102(b)") {
                    PassageText(passage: scope)
                }
            }
            if !specialCase.conditions.isEmpty {
                Section {
                    ForEach(specialCase.conditions, id: \.self) { c in
                        ConditionRow(condition: c)
                    }
                } header: {
                    Text("Conditions to verify")
                } footer: {
                    Text("Grey labels are HazScan's guidance; the quoted words are the regulation. The complete text may contain further conditions. Applicability not determined until each is verified.")
                }
            }
            if !specialCase.index.isEmpty {
                Section("Paragraphs of the referenced section") {
                    ForEach(specialCase.index) { p in
                        NavigationLink { ProvisionView(passage: p) } label: {
                            Text(Excerpt.leading(p.text, limit: 140)).font(.footnote)
                        }
                    }
                }
            }
            Section {
                GuidanceBox {
                    Text("HazScan never decides that an exception applies. Check every condition in the complete text against the shipment.")
                        .font(.subheadline)
                }
            }
        }
        .navigationTitle(specialCase.kind.rawValue)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }
}

/// One condition to verify: HazScan's label, then the exact words it rests on.
private struct ConditionRow: View {
    @Environment(AppModel.self) private var model
    let condition: CuratedException.ConditionRef

    var body: some View {
        if let p = model.store.passages[condition.passage] {
            NavigationLink {
                ProvisionView(passage: p)
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(condition.input).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                    Text(model.store.citation(for: p)).font(.caption.weight(.bold).monospacedDigit())
                    ExcerptBlock(fragments: [ExcerptFragment(passage: nil, text: condition.text)], passage: p, font: .footnote)
                }
                .padding(.vertical, 4)
            }
        }
    }
}

// MARK: Appendices to § 172.101

struct AppendixEntryView: View {
    @Environment(AppModel.self) private var model
    let entry: AppendixEntry

    var body: some View {
        List {
            Section {
                PassageText(passage: entry.heading, highlight: false, font: .headline)
                Text(entry.citation).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                SourceFooter(passage: entry.row)
            }
            Section(entry.tableTitle?.text ?? "Entry") {
                PassageRow(passage: entry.row, headers: entry.header?.cells)
            }
            Section {
                GuidanceBox {
                    switch entry.match {
                    case .identical:
                        Text("The entry's name is identical to the proper shipping name. Applicability not determined: whether this appendix applies to the shipment depends on the conditions in its text (for example quantity per package and concentration).")
                    case .related:
                        Text("Not the same entry. The name begins with the proper shipping name followed by a qualifier. Applicability not determined: check whether the material declared is this entry.")
                    }
                }
                .font(.subheadline)
            }
            Section("Introductory text of the appendix") {
                ForEach(model.store.appendixIntroduction(entry.appendix)) { p in
                    PassageRow(passage: p)
                }
            }
        }
        .navigationTitle(entry.citation)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }
}
