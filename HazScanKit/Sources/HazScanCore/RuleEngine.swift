import Foundation

/// One requirement that came out of the engine for a declared shipment.
public struct Finding: Identifiable, Hashable, Sendable {
    public let rule: Rule
    /// False when an input could not settle a condition; the item is still
    /// shown so nothing is silently dropped.
    public let determined: Bool
    /// App label. Not regulatory text.
    public let title: String
    /// Inspector guidance in plain words. Not regulatory text.
    public let guidance: String
    public let verificationHint: String
    /// Plain-language reason the rule applies.
    public let trace: String
    /// The inputs and table values the conditions looked at.
    public let facts: [Fact]

    public var id: String { rule.id }
}

/// Deterministic rule evaluation. A pure function of the declared shipment and
/// the rule list: the same input and edition always give the same output.
public enum RuleEngine {
    public static func evaluate(_ item: ShipmentItem, rules: [Rule]) -> [Finding] {
        let fields = FieldValues(item)
        let placeholders = self.placeholders(for: item)

        return rules.compactMap { rule in
            var facts: [Fact] = []
            let result = fields.evaluate(.all(rule.conditions), facts: &facts)
            guard result != .no else { return nil }

            var seen = Set<Fact>()
            return Finding(
                rule: rule,
                determined: result == .yes,
                title: fill(rule.title, placeholders),
                guidance: fill(rule.guidance, placeholders),
                verificationHint: fill(rule.verificationHint, placeholders),
                trace: fill(rule.trace, placeholders),
                facts: facts.filter { seen.insert($0).inserted }
            )
        }
    }

    /// Findings grouped by category in a fixed display order.
    public static func grouped(_ findings: [Finding]) -> [(category: RuleCategory, findings: [Finding])] {
        RuleCategory.allCases.compactMap { category in
            let matches = findings.filter { $0.rule.category == category }
            return matches.isEmpty ? nil : (category, matches)
        }
    }

    static func placeholders(for item: ShipmentItem) -> [String: String] {
        let m = item.material
        return [
            "un_id": m.unID,
            "proper_shipping_name": m.properShippingName,
            "hazard_class": m.hazardClass,
            "packing_group": m.packingGroup ?? "none",
            "labels": m.labels.joined(separator: ", "),
            "basic_description": m.basicDescription,
            "placard": m.placard?.name ?? "none",
            "placard_table": m.placard?.table ?? "none",
            "pih_zone": m.pihZone ?? "none",
            "pih_special_provision": m.pihSpecialProvision ?? "none",
            "stowage_category": m.stowageCategory,
            "mode": item.mode.rawValue,
            "quantity": item.quantityText,
        ]
    }

    static func fill(_ template: String, _ values: [String: String]) -> String {
        values.reduce(template) { $0.replacingOccurrences(of: "{\($1.key)}", with: $1.value) }
    }
}
