import HazScanCore
import SwiftUI

/// Debug builds only: open one screen directly, for screenshots on a
/// simulator without tapping. Launch with, for example,
///   -preview results -material un3480
///   -preview exception -material un3480 -case li-smaller-cells
///   -preview item -material un1203 -rule doc-flashpoint
///   -preview row -material un1017      -preview search -query petrol
/// Compiled out of release builds.
#if DEBUG
struct DebugPreview: View {
    let screen: String
    let item: ShipmentItem?
    let argument: String?
    let store: DataStore

    static var isActive: Bool { ProcessInfo.processInfo.arguments.contains("-preview") }

    private static func value(_ flag: String) -> String? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: flag), i + 1 < args.count else { return nil }
        return args[i + 1]
    }

    init?(store: DataStore) {
        guard let screen = Self.value("-preview") else { return nil }
        self.screen = screen
        self.store = store
        let mode = TransportMode(rawValue: Self.value("-mode") ?? "vessel") ?? .vessel
        if let id = Self.value("-material"), let m = store.tableMaterials.first(where: { $0.id == id || $0.unID == id }) {
            item = ShipmentItem(material: m, quantity: m.defaultState == .liquid ? 200 : 500, unit: m.defaultState == .liquid ? .L : .kg, mode: mode)
        } else {
            item = nil
        }
        argument = Self.value("-case") ?? Self.value("-rule") ?? Self.value("-query") ?? Self.value("-row") ?? Self.value("-passage")
    }

    var body: some View {
        switch screen {
        case "results":
            if let item { ResultsView(item: item) }
        case "exception":
            if let item, let sc = store.specialCases(for: item).first(where: { $0.id == argument }) { SpecialCaseView(specialCase: sc) }
        case "item":
            if let item, let f = store.checklist(for: item).first(where: { $0.id == argument }) {
                WhyView(finding: f, item: item, result: .constant(nil))
            }
        case "row":
            if let row = item?.material.row ?? store.hmtRows.first(where: { $0.value(.identificationNumber) == argument }) { HMTRowView(row: row) }
        case "appendix":
            if let item, let entry = store.appendixEntries(for: item.material).first { AppendixEntryView(entry: entry) }
        case "about":
            AboutView()
        case "credits":
            AboutView(scrollToCredits: true)
        case "entry":
            EntryView(initialMaterial: item?.material, initialQuantity: "500")
        case "provision":
            if let p = store.passages[argument ?? ""] { ProvisionView(passage: p) }
        case "section":
            if let s = store.sections[argument ?? ""] { SectionView(section: s, focus: nil) }
        case "report", "session":
            if let item { SampleInspection(item: item, store: store, showReport: screen == "report") }
        case "search":
            EntryView(initialQuery: argument ?? "")
        default:
            EntryView()
        }
    }
}
/// A sample inspection in this session, for screenshots of the session list and the report.
private struct SampleInspection: View {
    @Environment(AppModel.self) private var model
    let item: ShipmentItem
    let store: DataStore
    let showReport: Bool
    @State private var record: InspectionRecord?

    var body: some View {
        Group {
            if let record, showReport {
                ReportScreen(record: record)
            } else if record != nil {
                SavedInspectionsView()
            } else {
                ProgressView()
            }
        }
        .onAppear {
            let findings = store.checklist(for: item)
            var results: [String: ChecklistResult] = [:]
            for (i, f) in findings.enumerated() {
                let deficient = f.id == "mark-orientation"
                results[f.id] = ChecklistResult(status: deficient ? .deficient : (i % 5 == 4 ? .notApplicable : .verified),
                                                note: deficient ? "Orientation arrows missing on two packages" : "")
            }
            let r = InspectionRecord(item: item, edition: store.edition, results: results, reference: "MSKU 123456-7", location: "Berth 4", inspector: "Sample inspector")
            model.save(r)
            record = r
        }
    }
}
#endif
