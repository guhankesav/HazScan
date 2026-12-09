import HazScanCore
import SwiftUI

#if canImport(UIKit)
import UIKit
#endif

enum Brand {
    static let navy = Color(red: 0.00, green: 0.13, blue: 0.29)
    static let blue = Color(red: 0.00, green: 0.42, blue: 0.65)
    static let red = Color(red: 0.84, green: 0.16, blue: 0.15)

    /// Name of the image set in the app's asset catalog. The emblem is not
    /// shipped in the repository; see the README.
    static let emblemAsset = "USCGEmblem"

    static var hasEmblem: Bool {
        #if canImport(UIKit)
        return UIImage(named: emblemAsset) != nil
        #else
        return false
        #endif
    }
}

/// The Coast Guard emblem, shown only when the app bundle has the approved file.
struct Emblem: View {
    let size: CGFloat

    var body: some View {
        if Brand.hasEmblem {
            Image(Brand.emblemAsset, bundle: .main)
                .resizable()
                .scaledToFit()
                .frame(width: size, height: size)
                .accessibilityLabel("United States Coast Guard emblem")
        }
    }
}

/// Shown briefly at launch: the Coast Guard emblem and name first, then the
/// app name. Tap to skip.
struct SplashView: View {
    let edition: Edition
    @State private var appeared = false

    var body: some View {
        ZStack {
            LinearGradient(colors: [Brand.navy, Brand.blue], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer()
                if Brand.hasEmblem {
                    Emblem(size: 190)
                        .scaleEffect(appeared ? 1 : 0.85)
                    Text("UNITED STATES\nCOAST GUARD")
                        .font(.title2.weight(.heavy))
                        .tracking(3)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.white)
                        .padding(.top, 22)
                    Capsule()
                        .fill(Brand.red)
                        .frame(width: 72, height: 5)
                        .padding(.vertical, 26)
                }
                Text("HazScan")
                    .font(.system(size: Brand.hasEmblem ? 40 : 54, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                if !Brand.hasEmblem {
                    Capsule()
                        .fill(Brand.red)
                        .frame(width: 72, height: 5)
                        .padding(.top, 14)
                }
                Text("Hazardous materials inspection reference")
                    .font(.headline)
                    .foregroundStyle(.white.opacity(0.9))
                    .multilineTextAlignment(.center)
                    .padding(.top, 12)
                Spacer()
                Label(edition.label, systemImage: "book.closed.fill")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.7))
                    .padding(.bottom, 24)
            }
            .padding(.horizontal, 32)
            .opacity(appeared ? 1 : 0)
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.5)) { appeared = true }
        }
        #if os(iOS)
        .statusBarHidden()
        #endif
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Tap to continue")
    }
}

/// Banner at the top of the entry screen.
struct BrandHeader: View {
    var body: some View {
        HStack(spacing: 14) {
            Emblem(size: 56)
            VStack(alignment: .leading, spacing: 2) {
                if Brand.hasEmblem {
                    Text("UNITED STATES COAST GUARD")
                        .font(.caption.weight(.heavy))
                        .tracking(1.2)
                        .opacity(0.85)
                }
                Text("Hazmat inspection")
                    .font(.title3.weight(.heavy))
                Text("49 CFR requirements to verify")
                    .font(.subheadline)
                    .opacity(0.85)
                Text("Covers 49 CFR only. IMDG Code not included.")
                    .font(.caption.weight(.semibold))
                    .opacity(0.75)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(.white)
        .padding(16)
        .frame(maxWidth: .infinity)
        .background(
            LinearGradient(colors: [Brand.navy, Brand.blue], startPoint: .leading, endPoint: .trailing),
            in: RoundedRectangle(cornerRadius: Metrics.corner)
        )
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Brand.red)
                .frame(height: 4)
                .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: Metrics.corner, bottomTrailingRadius: Metrics.corner))
        }
    }
}

/// A small hazard-class diamond, coloured like the class's label.
struct ClassDiamond: View {
    let hazardClass: String

    private var colors: (fill: Color, text: Color) {
        switch hazardClass.prefix(1) {
        case "3": return (Brand.red, .white)
        case "2": return (.white, .black)
        case "9": return (.white, .black)
        default: return (.gray, .white)
        }
    }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 4)
                .fill(colors.fill)
                .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color.black, lineWidth: 1.5))
                .frame(width: 34, height: 34)
                .rotationEffect(.degrees(45))
            Text(hazardClass)
                .font(.caption.weight(.heavy))
                .foregroundStyle(colors.text)
        }
        .frame(width: 50, height: 50)
        .accessibilityLabel("Class \(hazardClass)")
    }
}
