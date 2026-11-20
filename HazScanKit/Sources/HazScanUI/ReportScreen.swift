import HazScanCore
import SwiftUI

#if canImport(UIKit)
import PDFKit

/// The saved report as a PDF, with sharing.
struct ReportScreen: View {
    @Environment(AppModel.self) private var model
    let record: InspectionRecord

    @State private var url: URL?
    @State private var error: String?

    var body: some View {
        Group {
            if let url {
                PDFPreview(url: url)
                    .ignoresSafeArea(edges: .bottom)
                    .safeAreaInset(edge: .bottom) {
                        VStack(spacing: 8) {
                            ShareLink(item: url) {
                                Label("Share report", systemImage: "square.and.arrow.up")
                                    .font(.title3.weight(.bold))
                                    .frame(maxWidth: .infinity, minHeight: Metrics.touchTarget)
                                    .foregroundStyle(.white)
                                    .background(Color.accentColor, in: RoundedRectangle(cornerRadius: Metrics.corner))
                            }
                            Label("Not kept by HazScan. The file is deleted when you leave this screen.", systemImage: "lock.fill")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity)
                        .background(.bar)
                    }
            } else if let error {
                ContentUnavailableView("Report could not be created", systemImage: "exclamationmark.triangle.fill", description: Text(error))
            } else {
                ProgressView("Creating report")
            }
        }
        .navigationTitle("Report \(record.reportNumber)")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let url {
                ToolbarItem(placement: .primaryAction) {
                    ShareLink(item: url)
                }
            }
        }
        .task(id: record) {
            do {
                if let url { ReportStore.remove(url) }
                url = try ReportStore.write(report)
            } catch {
                self.error = error.localizedDescription
            }
        }
        .onDisappear {
            if let url { ReportStore.remove(url) }
            url = nil
        }
    }

    private var report: InspectionReport {
        let item = model.store.shipmentItem(for: record)
        return InspectionReport(
            record: record,
            findings: item.map { model.store.checklist(for: $0) } ?? [],
            material: item?.material,
            edition: model.store.edition
        )
    }
}

private struct PDFPreview: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.backgroundColor = .secondarySystemBackground
        return view
    }

    func updateUIView(_ view: PDFView, context: Context) {
        view.document = PDFDocument(url: url)
    }
}
#else
struct ReportScreen: View {
    let record: InspectionRecord

    var body: some View {
        Text("Reports are created on iPhone.")
    }
}
#endif

/// Optional details recorded with a saved inspection and printed on its report.
struct SaveInspectionSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) private var model
    @State private var inspector = ""
    @State private var reference: String
    @State private var location: String
    let onSave: (_ reference: String?, _ location: String?, _ inspector: String?) -> Void

    init(reference: String?, location: String?, onSave: @escaping (String?, String?, String?) -> Void) {
        _reference = State(initialValue: reference ?? "")
        _location = State(initialValue: location ?? "")
        self.onSave = onSave
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Container number or reference", text: $reference)
                        .autocorrectionDisabled()
                    TextField("Location", text: $location)
                        .autocorrectionDisabled()
                    TextField("Inspector", text: $inspector)
                        .autocorrectionDisabled()
                        .onAppear { inspector = model.inspectorName }
                } header: {
                    Text("Report details")
                } footer: {
                    Text("All optional. Printed on the PDF report and kept in memory for this session only.")
                }
                .font(.title3)
            }
            .navigationTitle("Report details")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button {
                    model.inspectorName = inspector
                    onSave(clean(reference), clean(location), clean(inspector))
                    dismiss()
                } label: {
                    Label("Create report", systemImage: "doc.richtext.fill")
                }
                .buttonStyle(PrimaryButtonStyle())
                .padding(16)
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func clean(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
