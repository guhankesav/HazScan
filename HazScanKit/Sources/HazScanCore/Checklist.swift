import Foundation

public enum ChecklistStatus: String, Codable, CaseIterable, Identifiable, Sendable {
    case verified, deficient, notApplicable = "not_applicable"
    public var id: String { rawValue }
    public var label: String {
        switch self {
        case .verified: return "Verified"
        case .deficient: return "Deficient"
        case .notApplicable: return "N/A"
        }
    }
}

/// The inspector's result for one requirement.
public struct ChecklistResult: Codable, Hashable, Sendable {
    public var status: ChecklistStatus
    public var note: String
    public var timestamp: Date

    public init(status: ChecklistStatus, note: String = "", timestamp: Date = .now) {
        self.status = status
        self.note = note
        self.timestamp = timestamp
    }
}

/// One inspection of a declared item, held in memory for this session only.
public struct InspectionRecord: Codable, Identifiable, Hashable, Sendable {
    public var id: UUID
    public var created: Date
    public var edition: String
    public var materialID: String
    public var unID: String
    public var properShippingName: String
    public var quantity: Double
    public var unit: QuantityUnit
    public var state: PhysicalState
    public var packaging: PackagingType
    public var mode: TransportMode
    public var declarations: [String]
    /// Keyed by rule id.
    public var results: [String: ChecklistResult]
    /// Container number or other reference for the unit inspected.
    public var reference: String?
    public var location: String?
    public var inspector: String?

    public init(
        item: ShipmentItem, edition: Edition, results: [String: ChecklistResult],
        reference: String? = nil, location: String? = nil, inspector: String? = nil,
        id: UUID = UUID(), created: Date = .now
    ) {
        self.id = id
        self.created = created
        self.edition = edition.label
        self.materialID = item.material.id
        self.unID = item.material.unID
        self.properShippingName = item.material.properShippingName
        self.quantity = item.quantity
        self.unit = item.unit
        self.state = item.state
        self.packaging = item.packaging
        self.mode = item.mode
        self.declarations = item.declarations.sorted()
        self.results = results
        self.reference = reference
        self.location = location
        self.inspector = inspector
    }

    /// Short identifier printed on the report.
    public var reportNumber: String {
        String(id.uuidString.prefix(8))
    }

    public func count(_ status: ChecklistStatus) -> Int {
        results.values.filter { $0.status == status }.count
    }
}

/// The inspections of the current session. Held in memory only: nothing is
/// written to disk, so everything is gone when the app is closed.
public struct InspectionSession: Sendable {
    public private(set) var records: [InspectionRecord] = []

    public init() {}

    public mutating func save(_ record: InspectionRecord) {
        if let index = records.firstIndex(where: { $0.id == record.id }) {
            records[index] = record
        } else {
            records.insert(record, at: 0)
        }
    }

    public mutating func remove(at offsets: IndexSet) {
        for index in offsets.sorted(by: >) { records.remove(at: index) }
    }

    public mutating func clear() { records.removeAll() }
}

/// Report files exist only while the share sheet needs them. They are
/// written to a private temporary folder, deleted when the report screen
/// closes, and any left over (for example after a crash) are deleted at the
/// next launch. A copy the user shares elsewhere is outside the app's control.
public struct TemporaryReportFiles: Sendable {
    public let directory: URL

    public init(directory: URL = FileManager.default.temporaryDirectory.appendingPathComponent("HazScanReports", isDirectory: true)) {
        self.directory = directory
    }

    public func write(_ data: Data, name: String) throws -> URL {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent(name)
        try data.write(to: url, options: [.atomic, .completeFileProtection])
        return url
    }

    public func remove(_ url: URL) {
        try? FileManager.default.removeItem(at: url)
    }

    /// Deletes every report file.
    public func purge() {
        try? FileManager.default.removeItem(at: directory)
    }

    public func files() -> [URL] {
        (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
    }
}

/// Removes inspection data written by earlier versions of the app, which kept
/// inspections and report PDFs on the device.
public enum LegacyInspectionData {
    public static func remove(fileManager: FileManager = .default) {
        let support = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let documents = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        try? fileManager.removeItem(at: support.appendingPathComponent("inspections.json"))
        try? fileManager.removeItem(at: documents.appendingPathComponent("Reports", isDirectory: true))
    }
}
