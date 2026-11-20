import HazScanCore
import SwiftUI

/// The inspections of this session, held in memory only.
struct SavedInspectionsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        List {
            if model.records.isEmpty {
                ContentUnavailableView("No inspections this session", systemImage: "tray", description: Text("Inspections are kept in memory until HazScan is closed. Nothing is saved on the device."))
            }
            ForEach(model.records) { record in
                NavigationLink {
                    InspectionDetailView(record: record)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(record.unID) \(record.properShippingName)")
                            .font(.headline)
                        if let reference = record.reference {
                            Text(reference)
                                .font(.subheadline.weight(.semibold).monospacedDigit())
                        }
                        Text(record.created.formatted(date: .abbreviated, time: .shortened))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        HStack(spacing: 6) {
                            ForEach(ChecklistStatus.allCases) { status in
                                Badge(text: "\(record.count(status)) \(status.label)", color: status.color)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .onDelete { model.delete(at: $0) }
            if !model.records.isEmpty {
                Section {
                    Button(role: .destructive) {
                        model.clearSession()
                    } label: {
                        Label("Clear this session now", systemImage: "trash.fill")
                    }
                } footer: {
                    Text("Kept in memory only. Closing HazScan clears them. Reports you share are copies outside the app.")
                }
            }
        }
        .navigationTitle("This session")
    }
}

private struct InspectionDetailView: View {
    @Environment(AppModel.self) private var model
    let record: InspectionRecord

    var body: some View {
        List {
            Section {
                NavigationLink {
                    ReportScreen(record: record)
                } label: {
                    Label("View and share PDF report", systemImage: "doc.richtext.fill")
                        .font(.headline)
                        .frame(minHeight: Metrics.touchTarget)
                }
            }
            Section("Declared") {
                LabeledContent("Material", value: "\(record.unID) \(record.properShippingName)")
                LabeledContent("Quantity", value: "\(record.quantity.formatted()) \(record.unit.rawValue)")
                LabeledContent("Packaging", value: record.packaging.label)
                LabeledContent("Mode", value: record.mode.label)
                LabeledContent("Edition", value: record.edition)
                if let reference = record.reference { LabeledContent("Reference", value: reference) }
                if let location = record.location { LabeledContent("Location", value: location) }
                if let inspector = record.inspector { LabeledContent("Inspector", value: inspector) }
            }
            Section("Results") {
                ForEach(record.results.sorted { $0.key < $1.key }, id: \.key) { ruleID, result in
                    let rule = model.store.rules.first { $0.id == ruleID }
                    VStack(alignment: .leading, spacing: 4) {
                        Badge(text: result.status.label, color: result.status.color)
                        Text(rule?.citation ?? ruleID)
                            .font(.headline.monospacedDigit())
                        if let rule {
                            Text(rule.title)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        if !result.note.isEmpty {
                            Label(result.note, systemImage: "note.text")
                                .font(.subheadline)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .navigationTitle(record.created.formatted(date: .abbreviated, time: .shortened))
    }
}
