import HazScanCore
import SwiftUI

/// Sizes chosen for gloved, one-handed use in bright light.
enum Metrics {
    static let touchTarget: CGFloat = 56
    static let corner: CGFloat = 14
}

/// Full-width primary action.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.title3.weight(.bold))
            .frame(maxWidth: .infinity, minHeight: Metrics.touchTarget)
            .foregroundStyle(.white)
            .background(isEnabled ? Color.accentColor : Color.gray, in: RoundedRectangle(cornerRadius: Metrics.corner))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// A row of large mutually exclusive choices; easier to hit than a segmented control.
struct ChoiceRow<Value: Hashable>: View {
    let options: [(value: Value, label: String)]
    @Binding var selection: Value

    var body: some View {
        HStack(spacing: 8) {
            ForEach(options, id: \.value) { option in
                let selected = option.value == selection
                Button {
                    selection = option.value
                } label: {
                    Text(option.label)
                        .font(.headline)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, minHeight: Metrics.touchTarget)
                        .padding(.horizontal, 4)
                        .foregroundStyle(selected ? Color.white : Color.primary)
                        .background(selected ? Color.accentColor : Color.gray.opacity(0.18), in: RoundedRectangle(cornerRadius: Metrics.corner))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }
}

struct EditionLabel: View {
    let edition: Edition

    var body: some View {
        Label(edition.label, systemImage: "book.closed.fill")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.secondary)
            .accessibilityLabel("Edition: \(edition.label)")
    }
}

extension RuleCategory {
    var symbol: String {
        switch self {
        case .documentation: return "doc.text.fill"
        case .marking: return "tag.fill"
        case .labeling: return "diamond.fill"
        case .placarding: return "signpost.right.fill"
        case .packaging: return "shippingbox.fill"
        case .stowage: return "ferry.fill"
        }
    }
}

extension ChecklistStatus {
    var symbol: String {
        switch self {
        case .verified: return "checkmark"
        case .deficient: return "xmark"
        case .notApplicable: return "minus"
        }
    }

    var color: Color {
        switch self {
        case .verified: return Color(red: 0.10, green: 0.55, blue: 0.24)
        case .deficient: return Brand.red
        case .notApplicable: return Color(red: 0.40, green: 0.43, blue: 0.48)
        }
    }
}

// HazScanCore and SwiftUI both define these names. In the UI, `Material` is
// the table row and `Section` is the SwiftUI list section.
typealias Material = HazScanCore.Material
typealias Section = SwiftUI.Section
