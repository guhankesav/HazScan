import XCTest
@testable import HazScanCore

/// Inspection information stays in memory for the session. These tests scan
/// the app's source for storage APIs and exercise the temporary report files.
final class PrivacyTests: XCTestCase {
    private var root: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    }

    private func sources() throws -> [(name: String, text: String)] {
        let dirs = ["HazScanKit/Sources/HazScanCore", "HazScanKit/Sources/HazScanUI", "HazScanApp"]
        var out: [(String, String)] = []
        for dir in dirs {
            let url = root.appendingPathComponent(dir)
            let files = try FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil).filter { $0.pathExtension == "swift" }
            XCTAssertFalse(files.isEmpty, dir)
            for f in files { out.append((dir + "/" + f.lastPathComponent, try String(contentsOf: f, encoding: .utf8))) }
        }
        return out
    }

    func testNoPersistentStorageOfInspectionData() throws {
        let forbidden = ["UserDefaults", "@AppStorage", "@SceneStorage", "NSUbiquitousKeyValueStore", "import CoreData", "import SwiftData",
                         "NSKeyedArchiver", "Keychain", "SecItemAdd", "CloudKit", "URLSession"]
        for (name, text) in try sources() {
            for token in forbidden {
                XCTAssertFalse(text.contains(token), "\(name) uses \(token)")
            }
        }
    }

    func testFilesAreWrittenOnlyAsTemporaryReports() throws {
        for (name, text) in try sources() {
            let writes = text.components(separatedBy: ".write(to:").count - 1
            if name.hasSuffix("/Checklist.swift") {
                XCTAssertEqual(writes, 1, "only TemporaryReportFiles.write")
            } else {
                XCTAssertEqual(writes, 0, "\(name) writes a file")
            }
            if text.contains(".documentDirectory") || text.contains(".applicationSupportDirectory") {
                XCTAssertTrue(name.hasSuffix("/Checklist.swift"), "\(name) touches persistent folders")
            }
        }
        let checklist = try XCTUnwrap(try sources().first { $0.name.hasSuffix("/Checklist.swift") }).text
        let legacy = try XCTUnwrap(checklist.range(of: "enum LegacyInspectionData"))
        XCTAssertFalse(checklist[legacy.lowerBound...].contains(".write("), "legacy folders are only deleted")
    }

    func testFilesAppSharingIsOff() throws {
        let plist = try String(contentsOf: root.appendingPathComponent("Config/Info.plist"), encoding: .utf8)
        XCTAssertFalse(plist.contains("UIFileSharingEnabled"))
        XCTAssertFalse(plist.contains("LSSupportsOpeningDocumentsInPlace"))
    }

    func testSessionLivesInMemoryOnly() throws {
        let store = try DataStore.bundled()
        var session = InspectionSession()
        let item = ShipmentItem(material: store.materials[0], quantity: 10, unit: .kg)
        session.save(InspectionRecord(item: item, edition: store.edition, results: [:], reference: "ABCU 1234567", location: "Berth 4", inspector: "Name"))
        XCTAssertEqual(session.records.count, 1)
        // A fresh session (a new launch) starts empty: nothing was stored.
        XCTAssertEqual(InspectionSession().records.count, 0)
    }

    func testTemporaryReportsAreDeleted() throws {
        let files = TemporaryReportFiles(directory: FileManager.default.temporaryDirectory.appendingPathComponent("hazscan-test-\(UUID().uuidString)"))
        let a = try files.write(Data("one".utf8), name: "a.pdf")
        _ = try files.write(Data("two".utf8), name: "b.pdf")
        XCTAssertEqual(files.files().count, 2)
        files.remove(a)
        XCTAssertEqual(files.files().map(\.lastPathComponent), ["b.pdf"])
        files.purge()
        XCTAssertEqual(files.files(), [])
        XCTAssertFalse(FileManager.default.fileExists(atPath: files.directory.path))
    }
}
