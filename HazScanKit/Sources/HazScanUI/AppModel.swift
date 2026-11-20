import Foundation
import HazScanCore
import Observation

/// App-wide state: the bundled reference data and this session's inspections.
///
/// Inspection data (declarations, checklist results, notes, report details)
/// lives only in memory and is gone when the app is closed. Only the public
/// regulatory reference data is stored with the app.
@Observable
public final class AppModel {
    public let store: DataStore
    private var session = InspectionSession()
    /// Typed once per session for the report; never stored.
    var inspectorName = ""

    public var records: [InspectionRecord] { session.records }

    public init(store: DataStore) {
        self.store = store
        // Earlier versions kept inspections and reports on the device.
        LegacyInspectionData.remove()
        #if canImport(UIKit)
        ReportStore.files.purge()
        #endif
    }

    func save(_ record: InspectionRecord) {
        session.save(record)
    }

    func delete(at offsets: IndexSet) {
        session.remove(at: offsets)
    }

    func clearSession() {
        session.clear()
        inspectorName = ""
    }
}
