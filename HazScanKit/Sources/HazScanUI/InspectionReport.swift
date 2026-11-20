#if canImport(UIKit)
import HazScanCore
import UIKit

/// Lays out a saved inspection as a US Letter PDF.
struct InspectionReport {
    let record: InspectionRecord
    /// Every requirement produced for the declared shipment, checked or not.
    let findings: [Finding]
    let material: HazScanCore.Material?
    let edition: Edition

    func pdfData() -> Data {
        // First pass counts pages so the footer can read "Page 1 of 3".
        let total = render(totalPages: 0).pages
        return render(totalPages: total).data
    }

    private func render(totalPages: Int) -> (data: Data, pages: Int) {
        let format = UIGraphicsPDFRendererFormat()
        format.documentInfo = [
            kCGPDFContextTitle as String: "HazScan inspection report \(record.reportNumber)",
            kCGPDFContextCreator as String: "HazScan",
        ]
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: Layout.page), format: format)
        var pages = 0
        let data = renderer.pdfData { context in
            let canvas = Canvas(context: context, report: self, totalPages: totalPages)
            canvas.drawReport()
            pages = canvas.pageNumber
        }
        return (data, pages)
    }
}

private enum Layout {
    static let page = CGSize(width: 612, height: 792)
    static let margin: CGFloat = 44
    static let width = page.width - margin * 2
    static let bottom = page.height - 64
}

private enum Ink {
    static let navy = UIColor(red: 0.00, green: 0.13, blue: 0.29, alpha: 1)
    static let blue = UIColor(red: 0.00, green: 0.42, blue: 0.65, alpha: 1)
    static let red = UIColor(red: 0.84, green: 0.16, blue: 0.15, alpha: 1)
    static let green = UIColor(red: 0.10, green: 0.55, blue: 0.24, alpha: 1)
    static let gray = UIColor(white: 0.42, alpha: 1)
    static let rule = UIColor(white: 0.82, alpha: 1)
    static let band = UIColor(white: 0.94, alpha: 1)

    static func status(_ status: ChecklistStatus?) -> UIColor {
        switch status {
        case .verified: return green
        case .deficient: return red
        case .notApplicable, nil: return gray
        }
    }
}

private final class Canvas {
    let context: UIGraphicsPDFRendererContext
    let report: InspectionReport
    let totalPages: Int
    private(set) var pageNumber = 0
    private var y: CGFloat = 0

    init(context: UIGraphicsPDFRendererContext, report: InspectionReport, totalPages: Int) {
        self.context = context
        self.report = report
        self.totalPages = totalPages
    }

    private var record: InspectionRecord { report.record }

    // MARK: Document

    func drawReport() {
        beginPage()
        drawDeclared()
        drawSummary()
        drawDeficiencies()
        drawChecklist()
        drawSignatures()
    }

    private func drawDeclared() {
        heading("Shipment declared")
        let declared = record.declarations.map { id in
            report.material?.declarationOptions.first { $0.id == id }?.label ?? id
        }
        let rows: [(String, String)] = [
            ("Basic description", report.material?.basicDescription ?? "\(record.unID), \(record.properShippingName)"),
            ("Total quantity", "\(record.quantity.formatted(.number.precision(.fractionLength(0...2)))) \(record.unit.rawValue)"),
            ("Physical state", record.state.label),
            ("Packaging", record.packaging.label),
            ("Mode", record.mode.label),
            ("Also declared", declared.isEmpty ? "Nothing further" : declared.joined(separator: "; ")),
            ("Container / reference", record.reference ?? "Not recorded"),
            ("Location", record.location ?? "Not recorded"),
            ("Inspector", record.inspector ?? "Not recorded"),
            ("Inspected", record.created.formatted(date: .long, time: .shortened)),
            ("Regulation edition", record.edition),
        ]
        for (label, value) in rows {
            let labelWidth: CGFloat = 140
            let height = max(measure(value, Fonts.body, Layout.width - labelWidth), 13)
            ensure(height + 6)
            draw(label, Fonts.label, Ink.gray, x: Layout.margin, width: labelWidth)
            draw(value, Fonts.body, .black, x: Layout.margin + labelWidth, width: Layout.width - labelWidth)
            y += height + 6
        }
        y += 8
    }

    private func drawSummary() {
        heading("Summary")
        let unchecked = report.findings.filter { record.results[$0.id] == nil }.count
        let boxes: [(String, Int, UIColor)] = [
            ("Verified", record.count(.verified), Ink.green),
            ("Deficient", record.count(.deficient), Ink.red),
            ("Not applicable", record.count(.notApplicable), Ink.gray),
            ("Not checked", unchecked, .black),
        ]
        let gap: CGFloat = 10
        let boxWidth = (Layout.width - gap * 3) / 4
        let boxHeight: CGFloat = 58
        ensure(boxHeight + 16)
        for (index, box) in boxes.enumerated() {
            let rect = CGRect(x: Layout.margin + CGFloat(index) * (boxWidth + gap), y: y, width: boxWidth, height: boxHeight)
            let path = UIBezierPath(roundedRect: rect, cornerRadius: 6)
            Ink.band.setFill()
            path.fill()
            box.2.setFill()
            UIBezierPath(roundedRect: CGRect(x: rect.minX, y: rect.minY, width: 4, height: boxHeight), cornerRadius: 2).fill()
            draw("\(box.1)", Fonts.number, box.2, at: CGPoint(x: rect.minX + 14, y: rect.minY + 7), width: boxWidth - 20)
            draw(box.0.uppercased(), Fonts.caption, Ink.gray, at: CGPoint(x: rect.minX + 14, y: rect.minY + 38), width: boxWidth - 20)
        }
        y += boxHeight + 18
    }

    private func drawDeficiencies() {
        let deficient = report.findings.filter { record.results[$0.id]?.status == .deficient }
        guard !deficient.isEmpty else { return }
        heading("Deficiencies", color: Ink.red)
        for finding in deficient {
            let note = record.results[finding.id]?.note ?? ""
            let line = "\(finding.rule.citation)  \(finding.title)"
            let height = measure(line, Fonts.bodyBold, Layout.width - 14)
                + (note.isEmpty ? 0 : measure(note, Fonts.body, Layout.width - 14) + 2)
            ensure(height + 8)
            Ink.red.setFill()
            UIBezierPath(ovalIn: CGRect(x: Layout.margin, y: y + 4, width: 5, height: 5)).fill()
            var offset = y
            offset += draw(line, Fonts.bodyBold, .black, at: CGPoint(x: Layout.margin + 14, y: offset), width: Layout.width - 14)
            if !note.isEmpty {
                draw(note, Fonts.body, .black, at: CGPoint(x: Layout.margin + 14, y: offset + 2), width: Layout.width - 14)
            }
            y += height + 8
        }
        y += 8
    }

    private func drawChecklist() {
        heading("Checklist")
        for group in RuleEngine.grouped(report.findings) {
            ensure(24 + 50)
            Ink.band.setFill()
            UIBezierPath(roundedRect: CGRect(x: Layout.margin, y: y, width: Layout.width, height: 20), cornerRadius: 4).fill()
            let done = group.findings.filter { record.results[$0.id] != nil }.count
            draw(group.category.label.uppercased(), Fonts.caption, Ink.navy, at: CGPoint(x: Layout.margin + 8, y: y + 5), width: 300)
            draw("\(done) of \(group.findings.count) checked", Fonts.caption, Ink.gray,
                 at: CGPoint(x: Layout.margin, y: y + 5), width: Layout.width - 8, alignment: .right)
            y += 28
            for finding in group.findings {
                drawRow(finding)
            }
            y += 6
        }
    }

    private func drawRow(_ finding: Finding) {
        let result = record.results[finding.id]
        let pillWidth: CGFloat = 82
        let textX = Layout.margin + pillWidth + 12
        let textWidth = Layout.width - pillWidth - 12
        let note = result?.note ?? ""

        var height = measure(finding.title, Fonts.bodyBold, textWidth) + 2
        height += measure(finding.rule.citation, Fonts.citation, textWidth) + 2
        let excerpt = Self.quoted(finding.rule)
        height += measure(excerpt, Fonts.small, textWidth)
        if !note.isEmpty { height += measure("Note: \(note)", Fonts.note, textWidth) + 3 }
        ensure(height + 14)

        let color = Ink.status(result?.status)
        let pill = CGRect(x: Layout.margin, y: y, width: pillWidth, height: 18)
        let path = UIBezierPath(roundedRect: pill, cornerRadius: 9)
        if result == nil {
            Ink.gray.setStroke()
            path.lineWidth = 1
            path.stroke()
        } else {
            color.setFill()
            path.fill()
        }
        let label = result.map { $0.status == .notApplicable ? "N/A" : $0.status.label } ?? "Not checked"
        draw(label.uppercased(), Fonts.pill, result == nil ? Ink.gray : .white,
             at: CGPoint(x: pill.minX, y: pill.minY + 4.5), width: pillWidth, alignment: .center)

        var offset = y
        offset += draw(finding.title, Fonts.bodyBold, .black, at: CGPoint(x: textX, y: offset), width: textWidth) + 2
        offset += draw(finding.rule.citation, Fonts.citation, Ink.blue, at: CGPoint(x: textX, y: offset), width: textWidth) + 2
        offset += draw(excerpt, Fonts.small, Ink.gray, at: CGPoint(x: textX, y: offset), width: textWidth)
        if !note.isEmpty {
            draw("Note: \(note)", Fonts.note, .black, at: CGPoint(x: textX, y: offset + 3), width: textWidth)
        }
        y += height + 7
        line(at: y)
        y += 7
    }

    /// The rule's exact source fragments in quotation marks. Gaps between
    /// fragments are shown with an ellipsis outside the quotes.
    static func quoted(_ rule: Rule) -> String {
        rule.excerpt.map { "“\($0.text)”" }.joined(separator: " … ")
    }

    private func drawSignatures() {
        ensure(86)
        y += 22
        let gap: CGFloat = 24
        let columnWidth = (Layout.width - gap) / 2
        for (index, label) in ["Inspector signature", "Date"].enumerated() {
            let x = Layout.margin + CGFloat(index) * (columnWidth + gap)
            UIColor.black.setStroke()
            let path = UIBezierPath()
            path.move(to: CGPoint(x: x, y: y + 28))
            path.addLine(to: CGPoint(x: x + columnWidth, y: y + 28))
            path.lineWidth = 0.75
            path.stroke()
            draw(label.uppercased(), Fonts.caption, Ink.gray, at: CGPoint(x: x, y: y + 33), width: columnWidth)
        }
        y += 52
    }

    // MARK: Page furniture

    private func beginPage() {
        context.beginPage()
        pageNumber += 1
        if pageNumber == 1 {
            drawTitleBand()
        } else {
            draw("HazScan inspection report \(record.reportNumber)", Fonts.caption, Ink.gray,
                 at: CGPoint(x: Layout.margin, y: 30), width: Layout.width)
            draw("\(record.unID) \(record.properShippingName)", Fonts.caption, Ink.gray,
                 at: CGPoint(x: Layout.margin, y: 30), width: Layout.width, alignment: .right)
            line(at: 46)
            y = 60
        }
        drawFooter()
    }

    private func drawTitleBand() {
        let band = CGRect(x: 0, y: 0, width: Layout.page.width, height: 104)
        Ink.navy.setFill()
        UIRectFill(band)
        Ink.red.setFill()
        UIRectFill(CGRect(x: 0, y: band.maxY, width: Layout.page.width, height: 4))

        var x = Layout.margin
        if let emblem = UIImage(named: Brand.emblemAsset) {
            // Keep the emblem's own proportions.
            let height: CGFloat = 64
            let width = height * emblem.size.width / max(emblem.size.height, 1)
            emblem.draw(in: CGRect(x: x, y: 20, width: width, height: height))
            x += width + 14
            draw("UNITED STATES COAST GUARD", Fonts.caption, UIColor(white: 1, alpha: 0.85), at: CGPoint(x: x, y: 24), width: 300)
        }
        draw("Hazardous Materials Inspection Report", Fonts.title, .white, at: CGPoint(x: x, y: 38), width: 360)
        draw("HazScan", Fonts.bodyBold, UIColor(white: 1, alpha: 0.85), at: CGPoint(x: x, y: 66), width: 300)

        draw("REPORT NO.", Fonts.caption, UIColor(white: 1, alpha: 0.7), at: CGPoint(x: Layout.margin, y: 30), width: Layout.width, alignment: .right)
        draw(record.reportNumber, Fonts.bodyBold, .white, at: CGPoint(x: Layout.margin, y: 42), width: Layout.width, alignment: .right)
        draw(record.created.formatted(date: .abbreviated, time: .shortened), Fonts.small, UIColor(white: 1, alpha: 0.85),
             at: CGPoint(x: Layout.margin, y: 60), width: Layout.width, alignment: .right)
        y = band.maxY + 26
    }

    private func drawFooter() {
        let top = Layout.page.height - 46
        line(at: top)
        draw("Items to verify, not a compliance verdict. The regulation text governs. Based on \(record.edition).",
             Fonts.footer, Ink.gray, at: CGPoint(x: Layout.margin, y: top + 8), width: Layout.width - 90)
        let page = totalPages > 0 ? "Page \(pageNumber) of \(totalPages)" : "Page \(pageNumber)"
        draw(page, Fonts.footer, Ink.gray, at: CGPoint(x: Layout.margin, y: top + 8), width: Layout.width, alignment: .right)
    }

    private func heading(_ text: String, color: UIColor = Ink.navy) {
        ensure(60)
        draw(text, Fonts.heading, color, at: CGPoint(x: Layout.margin, y: y), width: Layout.width)
        y += 20
        color.setFill()
        UIRectFill(CGRect(x: Layout.margin, y: y, width: 36, height: 2))
        y += 12
    }

    private func line(at position: CGFloat) {
        Ink.rule.setFill()
        UIRectFill(CGRect(x: Layout.margin, y: position, width: Layout.width, height: 0.75))
    }

    /// Starts a new page when `height` would run into the footer.
    private func ensure(_ height: CGFloat) {
        if y + height > Layout.bottom { beginPage() }
    }

    // MARK: Text

    private func attributes(_ font: UIFont, _ color: UIColor, _ alignment: NSTextAlignment = .left) -> [NSAttributedString.Key: Any] {
        let style = NSMutableParagraphStyle()
        style.alignment = alignment
        style.lineBreakMode = .byWordWrapping
        return [.font: font, .foregroundColor: color, .paragraphStyle: style]
    }

    private func measure(_ text: String, _ font: UIFont, _ width: CGFloat) -> CGFloat {
        let rect = (text as NSString).boundingRect(
            with: CGSize(width: width, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: attributes(font, .black), context: nil
        )
        return ceil(rect.height)
    }

    @discardableResult
    private func draw(_ text: String, _ font: UIFont, _ color: UIColor, at point: CGPoint, width: CGFloat, alignment: NSTextAlignment = .left) -> CGFloat {
        let height = measure(text, font, width)
        (text as NSString).draw(
            with: CGRect(x: point.x, y: point.y, width: width, height: height),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: attributes(font, color, alignment), context: nil
        )
        return height
    }

    @discardableResult
    private func draw(_ text: String, _ font: UIFont, _ color: UIColor, x: CGFloat, width: CGFloat) -> CGFloat {
        draw(text, font, color, at: CGPoint(x: x, y: y), width: width)
    }
}

private enum Fonts {
    static let title = UIFont.systemFont(ofSize: 19, weight: .bold)
    static let heading = UIFont.systemFont(ofSize: 13, weight: .bold)
    static let number = UIFont.monospacedDigitSystemFont(ofSize: 24, weight: .bold)
    static let body = UIFont.systemFont(ofSize: 10.5)
    static let bodyBold = UIFont.systemFont(ofSize: 10.5, weight: .semibold)
    static let label = UIFont.systemFont(ofSize: 10, weight: .medium)
    static let citation = UIFont.monospacedDigitSystemFont(ofSize: 9.5, weight: .semibold)
    static let small = UIFont.systemFont(ofSize: 9.5)
    static let note = UIFont.italicSystemFont(ofSize: 9.5)
    static let caption = UIFont.systemFont(ofSize: 8, weight: .bold)
    static let pill = UIFont.systemFont(ofSize: 7.5, weight: .heavy)
    static let footer = UIFont.systemFont(ofSize: 8)
}

/// Report PDFs exist only while they are being viewed or shared. They are
/// written to a temporary folder and deleted when the report screen closes;
/// leftovers are deleted at launch. The app keeps no copy.
enum ReportStore {
    static let files = TemporaryReportFiles()

    static func write(_ report: InspectionReport) throws -> URL {
        let stamp = report.record.created.formatted(.iso8601.year().month().day().dateSeparator(.dash))
        return try files.write(report.pdfData(), name: "HazScan-\(report.record.unID)-\(stamp)-\(report.record.reportNumber).pdf")
    }

    static func remove(_ url: URL) { files.remove(url) }
}
#endif
