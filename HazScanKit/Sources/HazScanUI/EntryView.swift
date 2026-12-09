import HazScanCore
import SwiftUI

/// The single entry point of the app.
public struct RootView: View {
    @State private var model: AppModel

    public init(model: AppModel) {
        _model = State(initialValue: model)
    }

    @State private var showingSplash = true

    public var body: some View {
        ZStack {
            NavigationStack {
                #if DEBUG
                if let preview = DebugPreview(store: model.store) {
                    preview
                } else {
                    EntryView()
                }
                #else
                EntryView()
                #endif
            }
            if showingSplash && !previewActive {
                SplashView(edition: model.store.edition)
                    .transition(.opacity)
                    .zIndex(1)
                    .onTapGesture { dismissSplash() }
                    .task {
                        try? await Task.sleep(for: .seconds(2))
                        dismissSplash()
                    }
            }
        }
        .environment(model)
    }

    /// True when a debug build was launched with -preview; always false in
    /// release builds, where DebugPreview is compiled out.
    private var previewActive: Bool {
        #if DEBUG
        return DebugPreview.isActive
        #else
        return false
        #endif
    }

    private func dismissSplash() {
        withAnimation(.easeOut(duration: 0.35)) { showingSplash = false }
    }
}

/// Screen 1: what the shipping paper declares.
struct EntryView: View {
    @Environment(AppModel.self) private var model

    @State private var query: String

    init(initialQuery: String = "", initialMaterial: Material? = nil, initialQuantity: String = "") {
        _query = State(initialValue: initialQuery)
        _material = State(initialValue: initialMaterial)
        _quantityText = State(initialValue: initialQuantity)
        if let m = initialMaterial {
            _state = State(initialValue: m.defaultState)
            _unit = State(initialValue: m.defaultState == .liquid ? .L : .kg)
        }
    }
    @State private var material: Material?
    @State private var quantityText = ""
    @State private var unit: QuantityUnit = .kg
    @State private var state: PhysicalState = .solid
    @State private var packaging: PackagingType = .nonBulk
    @State private var mode: TransportMode = .vessel
    @State private var declarations: Set<String> = []
    @State private var showingAbout = false
    @FocusState private var focus: Field?

    private enum Field { case search, quantity }

    private var item: ShipmentItem? {
        guard let material, let quantity = Double(quantityText.replacingOccurrences(of: ",", with: ".")), quantity > 0 else { return nil }
        return ShipmentItem(material: material, quantity: quantity, unit: unit, state: state, packaging: packaging, mode: mode, declarations: declarations)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                if material == nil { BrandHeader() }
                if let material {
                    selectedCard(material)
                    details(material)
                } else {
                    search
                }
            }
            .padding(16)
        }
        .safeAreaInset(edge: .bottom) { footer }
        .navigationTitle("HazScan")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                NavigationLink {
                    SavedInspectionsView()
                } label: {
                    Label("This session", systemImage: "tray.full.fill")
                }
            }
            ToolbarItem(placement: .cancellationAction) {
                Button {
                    showingAbout = true
                } label: {
                    Label("About HazScan", systemImage: "info.circle")
                }
            }
        }
        .sheet(isPresented: $showingAbout) { AboutView() }
        .scrollDismissesKeyboard(.immediately)
    }

    // MARK: Search

    private var search: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("What does the shipping paper declare?")
                .font(.title2.weight(.bold))

            TextField("UN number or shipping name", text: $query)
                .font(.title3)
                .autocorrectionDisabled()
                #if os(iOS)
                .textInputAutocapitalization(.never)
                #endif
                .focused($focus, equals: .search)
                .padding(.horizontal, 14)
                .frame(minHeight: Metrics.touchTarget)
                .background(Color.gray.opacity(0.18), in: RoundedRectangle(cornerRadius: Metrics.corner))
                .accessibilityIdentifier("search")

            let lookup = model.store.lookup(query)
            if let term = lookup.absentTerm {
                AbsentTermNotice(term: term)
            }
            ForEach(lookup.seeEntries) { entry in
                SeeEntryNotice(entry: entry)
            }
            switch lookup.match {
            case .none:
                if query.trimmingCharacters(in: .whitespaces).isEmpty {
                    Label("Search any of the \(model.store.tableMaterials.count) entries of the Hazardous Materials Table by UN, NA or ID number or by name.", systemImage: "magnifyingglass")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text("Reviewed checklists")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                    materialButtons(model.store.materials)
                } else if lookup.absentTerm == nil {
                    Label("No entry of the Hazardous Materials Table matches. Try the UN number, or fewer words.", systemImage: "questionmark.circle.fill")
                        .font(.headline)
                }
            case .unique(let match):
                materialButtons([match])
            case .ambiguous(let matches):
                Label("\(matches.count) table entries match. Which one is on the shipping paper?", systemImage: "questionmark.circle.fill")
                    .font(.headline)
                    .foregroundStyle(.orange)
                materialButtons(Array(matches.prefix(60)))
                if matches.count > 60 {
                    Text("Showing the first 60. Type more of the name or the number to narrow the list.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func materialButtons(_ materials: [Material]) -> some View {
        VStack(spacing: 10) {
            ForEach(materials) { m in
                Button {
                    select(m)
                } label: {
                    HStack(spacing: 14) {
                        ClassDiamond(hazardClass: m.hazardClass)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(m.unID)
                                .font(.title3.weight(.heavy).monospacedDigit())
                            Text(m.properShippingName)
                                .font(.headline)
                                .multilineTextAlignment(.leading)
                            Text("Class \(m.hazardClass)" + (m.packingGroup.map { ", PG \($0)" } ?? ""))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            if m.isReviewed {
                                Badge(text: "Reviewed checklist", color: Brand.blue)
                            }
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .foregroundStyle(.secondary)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, minHeight: Metrics.touchTarget, alignment: .leading)
                    .background(Color.gray.opacity(0.12), in: RoundedRectangle(cornerRadius: Metrics.corner))
                    .overlay(alignment: .leading) {
                        UnevenRoundedRectangle(topLeadingRadius: Metrics.corner, bottomLeadingRadius: Metrics.corner)
                            .fill(Brand.blue)
                            .frame(width: 5)
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func select(_ m: Material) {
        material = m
        state = m.defaultState
        unit = m.defaultState == .liquid ? .L : .kg
        packaging = m.packagingOptions.first ?? .nonBulk
        declarations = []
        focus = .quantity
    }

    // MARK: Details

    private func selectedCard(_ m: Material) -> some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text(m.basicDescription)
                    .font(.title3.weight(.bold))
                if let row = m.row {
                    NavigationLink {
                        HMTRowView(row: row)
                    } label: {
                        Label("49 CFR 172.101 table row", systemImage: "tablecells")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.85))
                    }
                }
            }
            Spacer(minLength: 8)
            Button("Change") {
                material = nil
                query = ""
                focus = .search
            }
            .font(.headline)
            .frame(minHeight: 44)
        }
        .padding(14)
        .foregroundStyle(.white)
        .tint(.white)
        .background(Brand.navy, in: RoundedRectangle(cornerRadius: Metrics.corner))
    }

    @ViewBuilder
    private func details(_ m: Material) -> some View {
        field("Total quantity") {
            HStack(spacing: 8) {
                TextField("0", text: $quantityText)
                    .font(.title2.weight(.semibold).monospacedDigit())
                    #if os(iOS)
                    .keyboardType(.decimalPad)
                    #endif
                    .focused($focus, equals: .quantity)
                    .padding(.horizontal, 14)
                    .frame(minHeight: Metrics.touchTarget)
                    .background(Color.gray.opacity(0.18), in: RoundedRectangle(cornerRadius: Metrics.corner))
                    .accessibilityIdentifier("quantity")
                ChoiceRow(options: QuantityUnit.allCases.map { ($0, $0.rawValue) }, selection: $unit)
                    .frame(width: 140)
            }
        }
        field("Physical state") {
            ChoiceRow(options: PhysicalState.allCases.map { ($0, $0.label) }, selection: $state)
        }
        if m.packagingOptions.count > 1 {
            field("Packaging") {
                ChoiceRow(options: m.packagingOptions.map { ($0, $0.label) }, selection: $packaging)
            }
        }
        field("Mode") {
            ChoiceRow(options: TransportMode.allCases.map { ($0, $0.label) }, selection: $mode)
        }
        if !m.declarationOptions.isEmpty {
            field("Also declared on the paper") {
                VStack(spacing: 8) {
                    ForEach(m.declarationOptions) { option in
                        Toggle(isOn: Binding(
                            get: { declarations.contains(option.id) },
                            set: { on in
                                if on { declarations.insert(option.id) } else { declarations.remove(option.id) }
                            }
                        )) {
                            Text(option.label).font(.body.weight(.medium))
                        }
                        .padding(.horizontal, 14)
                        .frame(minHeight: Metrics.touchTarget)
                        .background(Color.gray.opacity(0.12), in: RoundedRectangle(cornerRadius: Metrics.corner))
                    }
                }
            }
        }
    }

    private func field(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.headline)
                .foregroundStyle(.secondary)
            content()
        }
    }

    // MARK: Footer

    private var footer: some View {
        VStack(spacing: 10) {
            if material != nil {
                NavigationLink {
                    if let item { ResultsView(item: item) }
                } label: {
                    Text("Show what to verify")
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(item == nil)
                .accessibilityIdentifier("show-results")
            }
            EditionLabel(edition: model.store.edition)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity)
        .background(.bar)
    }
}

/// What the app is, what it covers and which edition it uses.
struct AboutView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    /// Debug screenshots only: open scrolled to the credits.
    var scrollToCredits = false

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
            List {
                Section("What this is") {
                    Text("HazScan turns what a shipping paper declares into a cited list of 49 CFR requirements to verify. It works with no network connection.")
                }
                Section("Coverage") {
                    Label("All \(model.store.tableMaterials.count) entries of the Hazardous Materials Table with an identification number.", systemImage: "shippingbox.fill")
                    Label("Reviewed checklists for \(model.store.materials.count) entries (lithium ion batteries, gasoline, chlorine); \(model.store.rules.count) rules, pending review by a qualified instructor. Other entries get a checklist generated from the Table.", systemImage: "list.bullet.clipboard.fill")
                    Label("Results are items to verify, not a compliance verdict. The regulation text governs.", systemImage: "checkmark.seal.fill")
                    Label("Covers 49 CFR only. The IMDG Code is not included; check it separately for international vessel shipments.", systemImage: "globe")
                    Label("Not covered: segregation between different cargoes, bulk packagings, undeclared hazmat.", systemImage: "exclamationmark.triangle.fill")
                }
                Section("Edition") {
                    Text(model.store.edition.label)
                    Text(model.store.edition.sourceURL)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Section("Developed by") {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(Credits.leadName)
                            .font(.headline)
                        Text(Credits.leadRole)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Brand.blue)
                        Text(Credits.leadSummary)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                    .id("credits")
                }
                Section("Contributors") {
                    LabeledContent(Credits.coordinatorName, value: Credits.coordinatorRole)
                    ForEach(Credits.contributors, id: \.self) { name in
                        LabeledContent(name, value: Credits.contributorRole)
                    }
                }
                Section("Under the guidance of") {
                    LabeledContent(Credits.guidanceName, value: Credits.guidanceRole)
                }
                Section("Hacking for Defense, Carnegie Mellon University") {
                    ForEach(Credits.course, id: \.0) { person in
                        LabeledContent(person.0, value: person.1)
                    }
                }
                Section("Contact") {
                    ForEach(Credits.emails, id: \.self) { email in
                        if let mail = URL(string: "mailto:\(email)") {
                            Link(destination: mail) {
                                Label(email, systemImage: "envelope.fill")
                            }
                        }
                    }
                    if let linkedIn = Credits.linkedIn {
                        Link(destination: linkedIn) {
                            Label("LinkedIn: linkedin.com/in/\(Credits.linkedInHandle)", systemImage: "person.crop.square.fill")
                        }
                    }
                }
            }
            .task {
                guard scrollToCredits else { return }
                try? await Task.sleep(for: .milliseconds(600))
                proxy.scrollTo("credits", anchor: .top)
            }
            }
            .navigationTitle("About HazScan")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

/// The Table refers this name to another entry ("Petrol, see Gasoline").
private struct SeeEntryNotice: View {
    @Environment(AppModel.self) private var model
    let entry: SeeEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("The Hazardous Materials Table says:", systemImage: "arrow.turn.down.right")
                .font(.subheadline.weight(.semibold))
            if let p = model.store.passages[entry.passage], model.store.verifiedText(p) != nil {
                Text(entry.text).font(.headline)
            } else {
                VerificationFailed()
            }
            if let rule = model.store.passages["172.101(c)(5)"] {
                NavigationLink {
                    ProvisionView(passage: rule)
                } label: {
                    Text("How “see” entries are used: § 172.101(c)(5) ›").font(.footnote.weight(.semibold))
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Brand.blue.opacity(0.12), in: RoundedRectangle(cornerRadius: Metrics.corner))
    }
}

/// The term typed does not occur anywhere in the searched parts of the edition.
private struct AbsentTermNotice: View {
    @Environment(AppModel.self) private var model
    let term: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("“\(term)” is not in this edition", systemImage: "exclamationmark.triangle.fill")
                .font(.headline)
                .foregroundStyle(.orange)
            Text("The term “\(term)” does not occur anywhere in 49 CFR parts \(model.store.searchedParts.joined(separator: ", ")) of the edition used (\(model.store.edition.label)). A shipment marked or described this way does not follow the current text.")
                .font(.subheadline)
            if term == "ORM-D", let row = model.store.hmtRows.first(where: { $0.value(.identificationNumber) == "ID8000" }) {
                NavigationLink {
                    HMTRowView(row: row)
                } label: {
                    Text("See the Table row for ID8000 Consumer commodity ›").font(.subheadline.weight(.semibold))
                }
                if let lq = model.store.passages["172.315(a)"] {
                    NavigationLink {
                        ProvisionView(passage: lq)
                    } label: {
                        Text("Limited quantity marking: § 172.315(a) ›").font(.subheadline.weight(.semibold))
                    }
                }
            }
            Text("Guidance, not regulatory text.").font(.caption).foregroundStyle(.secondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: Metrics.corner))
    }
}
