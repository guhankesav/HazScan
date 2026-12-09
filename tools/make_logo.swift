// Draws the HazScan logo and writes it as vector PDF (for the app's asset
// catalog) and PNG (for documents). Run from the repository root:
//
//   swift tools/make_logo.swift
//
// The mark: a hazmat placard diamond (white, red inner border) holding a
// shipping container on a wave, with a check badge: hazardous materials,
// container inspection, maritime, verified. Colours are the app's own
// (Brand.navy, Brand.blue, Brand.red in HazScanUI/Brand.swift).

import AppKit
import CoreGraphics

let navy = CGColor(red: 0.00, green: 0.13, blue: 0.29, alpha: 1)
let blue = CGColor(red: 0.00, green: 0.42, blue: 0.65, alpha: 1)
let red = CGColor(red: 0.84, green: 0.16, blue: 0.15, alpha: 1)
let white = CGColor(red: 1, green: 1, blue: 1, alpha: 1)
let rib = CGColor(red: 1, green: 1, blue: 1, alpha: 0.28)

/// Draws the mark in a 512 x 512 box, origin top-left.
func drawMark(_ c: CGContext) {
    func diamond(inset: CGFloat) -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 256, y: inset))
        p.addLine(to: CGPoint(x: 512 - inset, y: 256))
        p.addLine(to: CGPoint(x: 256, y: 512 - inset))
        p.addLine(to: CGPoint(x: inset, y: 256))
        p.closeSubpath()
        return p
    }

    // Placard: white diamond with a red inner border.
    c.setLineJoin(.round)
    c.addPath(diamond(inset: 14))
    c.setFillColor(white)
    c.setStrokeColor(white)
    c.setLineWidth(24)
    c.drawPath(using: .fillStroke)

    c.addPath(diamond(inset: 46))
    c.setStrokeColor(red)
    c.setLineWidth(16)
    c.strokePath()

    // Shipping container, side view.
    let box = CGRect(x: 162, y: 214, width: 184, height: 90)
    c.addPath(CGPath(roundedRect: box, cornerWidth: 8, cornerHeight: 8, transform: nil))
    c.setFillColor(navy)
    c.fillPath()

    // Top rail.
    c.setFillColor(blue)
    c.fill(CGRect(x: box.minX, y: box.minY, width: box.width, height: 12))

    // Corrugation ribs.
    c.setStrokeColor(rib)
    c.setLineWidth(5)
    c.setLineCap(.round)
    var x = box.minX + 22
    while x < box.maxX - 16 {
        c.move(to: CGPoint(x: x, y: box.minY + 24))
        c.addLine(to: CGPoint(x: x, y: box.maxY - 12))
        x += 22
    }
    c.strokePath()

    // Wave under the container.
    c.setStrokeColor(blue)
    c.setLineWidth(10)
    c.setLineCap(.round)
    let wy: CGFloat = 330
    c.move(to: CGPoint(x: 176, y: wy))
    var wx: CGFloat = 176
    while wx < 332 {
        c.addQuadCurve(to: CGPoint(x: wx + 20, y: wy), control: CGPoint(x: wx + 10, y: wy - 11))
        c.addQuadCurve(to: CGPoint(x: wx + 40, y: wy), control: CGPoint(x: wx + 30, y: wy + 11))
        wx += 40
    }
    c.strokePath()

    // Check badge on the container's top-right corner.
    let center = CGPoint(x: 336, y: 220)
    let r: CGFloat = 38
    c.setFillColor(white)
    c.fillEllipse(in: CGRect(x: center.x - r - 7, y: center.y - r - 7, width: 2 * (r + 7), height: 2 * (r + 7)))
    c.setFillColor(red)
    c.fillEllipse(in: CGRect(x: center.x - r, y: center.y - r, width: 2 * r, height: 2 * r))
    c.setStrokeColor(white)
    c.setLineWidth(10)
    c.setLineCap(.round)
    c.setLineJoin(.round)
    c.move(to: CGPoint(x: center.x - 17, y: center.y + 1))
    c.addLine(to: CGPoint(x: center.x - 5, y: center.y + 13))
    c.addLine(to: CGPoint(x: center.x + 18, y: center.y - 12))
    c.strokePath()
}

/// Flips a context so the drawing code can use a top-left origin.
func topLeft(_ c: CGContext, height: CGFloat, scale: CGFloat) {
    c.translateBy(x: 0, y: height)
    c.scaleBy(x: scale, y: -scale)
}

func writePDF(_ url: URL, size: CGFloat) {
    var box = CGRect(x: 0, y: 0, width: size, height: size)
    let c = CGContext(url as CFURL, mediaBox: &box, nil)!
    c.beginPDFPage(nil)
    topLeft(c, height: size, scale: size / 512)
    drawMark(c)
    c.endPDFPage()
    c.closePDF()
}

func writePNG(_ url: URL, size: Int, background: [CGColor]? = nil) {
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let c = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                      space: cs, bitmapInfo: (background == nil ? CGImageAlphaInfo.premultipliedLast
                                                                 : CGImageAlphaInfo.noneSkipLast).rawValue)!
    let s = CGFloat(size)
    if let background {
        let g = CGGradient(colorsSpace: cs, colors: background as CFArray, locations: [0, 1])!
        c.drawLinearGradient(g, start: CGPoint(x: 0, y: s), end: CGPoint(x: s, y: 0), options: [])
        // App icon: the mark at 80% so it clears the rounded-corner mask.
        c.translateBy(x: s * 0.1, y: s * 0.1)
        topLeft(c, height: s * 0.8, scale: s * 0.8 / 512)
    } else {
        topLeft(c, height: s, scale: s / 512)
    }
    drawMark(c)
    let rep = NSBitmapImageRep(cgImage: c.makeImage()!)
    try! rep.representation(using: .png, properties: [:])!.write(to: url)
}

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let assets = root.appendingPathComponent("HazScanApp/Assets.xcassets")
let logoSet = assets.appendingPathComponent("HazScanLogo.imageset")
try? FileManager.default.createDirectory(at: logoSet, withIntermediateDirectories: true)
writePDF(logoSet.appendingPathComponent("HazScanLogo.pdf"), size: 512)

let docs = root.appendingPathComponent("docs/brand")
try? FileManager.default.createDirectory(at: docs, withIntermediateDirectories: true)
writePNG(docs.appendingPathComponent("hazscan-logo.png"), size: 1024)
writePNG(docs.appendingPathComponent("hazscan-logo-on-navy.png"), size: 1024, background: [blue, navy])
writePNG(assets.appendingPathComponent("AppIcon.appiconset/AppIcon-1024.png"), size: 1024, background: [blue, navy])
print("wrote logo PDF, PNGs and app icon")
