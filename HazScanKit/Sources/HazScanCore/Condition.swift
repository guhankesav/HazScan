import Foundation

/// A literal in a rule file: string, number, boolean or list of strings.
public enum RuleValue: Codable, Hashable, Sendable {
    case string(String)
    case number(Double)
    case bool(Bool)
    case list([String])

    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if let b = try? c.decode(Bool.self) {
            self = .bool(b)
        } else if let n = try? c.decode(Double.self) {
            self = .number(n)
        } else if let s = try? c.decode(String.self) {
            self = .string(s)
        } else {
            self = .list(try c.decode([String].self))
        }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .string(let s): try c.encode(s)
        case .number(let n): try c.encode(n)
        case .bool(let b): try c.encode(b)
        case .list(let l): try c.encode(l)
        }
    }

    var text: String {
        switch self {
        case .string(let s): return s
        case .number(let n): return n.formatted(.number.precision(.fractionLength(0...2)))
        case .bool(let b): return b ? "yes" : "no"
        case .list(let l): return l.joined(separator: ", ")
        }
    }
}

public enum ConditionOperator: String, Codable, Sendable {
    case equals = "="
    case notEquals = "!="
    case isIn = "in"
    case contains
    case containsAny = "contains_any"
    case lessThan = "<"
    case lessOrEqual = "<="
    case greaterThan = ">"
    case greaterOrEqual = ">="
    case exists
}

/// A condition is either a single test or a group, so rules can express
/// "unless X, except when Y".
public indirect enum Condition: Codable, Hashable, Sendable {
    case test(field: String, op: ConditionOperator, value: RuleValue?, unit: String?)
    case all([Condition])
    case any([Condition])
    case not(Condition)

    enum CodingKeys: String, CodingKey {
        case field, `operator`, value, unit, all, any, not
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        if let group = try c.decodeIfPresent([Condition].self, forKey: .all) {
            self = .all(group)
        } else if let group = try c.decodeIfPresent([Condition].self, forKey: .any) {
            self = .any(group)
        } else if let inner = try c.decodeIfPresent(Condition.self, forKey: .not) {
            self = .not(inner)
        } else {
            self = .test(
                field: try c.decode(String.self, forKey: .field),
                op: try c.decode(ConditionOperator.self, forKey: .operator),
                value: try c.decodeIfPresent(RuleValue.self, forKey: .value),
                unit: try c.decodeIfPresent(String.self, forKey: .unit)
            )
        }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .all(let group): try c.encode(group, forKey: .all)
        case .any(let group): try c.encode(group, forKey: .any)
        case .not(let inner): try c.encode(inner, forKey: .not)
        case .test(let field, let op, let value, let unit):
            try c.encode(field, forKey: .field)
            try c.encode(op, forKey: .operator)
            try c.encodeIfPresent(value, forKey: .value)
            try c.encodeIfPresent(unit, forKey: .unit)
        }
    }
}

/// Three-valued result. `unknown` means the inputs cannot settle the test,
/// for example a weight threshold when the quantity was entered in litres.
public enum Truth: Sendable {
    case yes, no, unknown

    var negated: Truth {
        switch self {
        case .yes: return .no
        case .no: return .yes
        case .unknown: return .unknown
        }
    }
}

/// One evaluated test, kept so the "why this applies" screen can show it.
public struct Fact: Hashable, Sendable {
    public let text: String
    public let undetermined: Bool
}

/// The declared shipment flattened to named fields that rule files refer to.
struct FieldValues {
    enum Value {
        case scalar(String)
        case list([String])
        case flag(Bool)
        case quantity(Double, unit: String)
        case missing
    }

    private let values: [String: Value]
    private static let labels: [String: String] = [
        "un_id": "UN number",
        "hazard_class": "Hazard class",
        "packing_group": "Packing group",
        "labels": "Label codes (column 6)",
        "special_provisions": "Special provisions (column 7)",
        "exceptions_ref": "Exceptions (column 8A)",
        "nonbulk_ref": "Non-bulk packaging (column 8B)",
        "stowage_category": "Vessel stowage (column 10A)",
        "stowage_codes": "Stowage codes (column 10B)",
        "placard_table": "Placarding table",
        "pih_zone": "Inhalation hazard zone",
        "marine_pollutant": "Marine pollutant",
        "mode": "Mode",
        "state": "Physical state",
        "packaging": "Packaging",
        "declarations": "Declared on the paper",
        "quantity": "Quantity",
    ]

    init(_ item: ShipmentItem) {
        let m = item.material
        values = [
            "un_id": .scalar(m.unID),
            "hazard_class": .scalar(m.hazardClass),
            "packing_group": m.packingGroup.map(Value.scalar) ?? .missing,
            "labels": .list(m.labels),
            "special_provisions": .list(m.specialProvisions),
            "exceptions_ref": .scalar(m.exceptionsRef),
            "nonbulk_ref": .scalar(m.nonbulkRef),
            "stowage_category": .scalar(m.stowageCategory),
            "stowage_codes": .list(m.stowageCodes),
            "placard_table": m.placard.map { .scalar($0.table) } ?? .missing,
            "pih_zone": m.pihZone.map(Value.scalar) ?? .missing,
            "marine_pollutant": .flag(m.marinePollutant),
            "mode": .scalar(item.mode.rawValue),
            "state": .scalar(item.state.rawValue),
            "packaging": .scalar(item.packaging.rawValue),
            "declarations": .list(item.declarations.sorted()),
            "quantity": .quantity(item.quantity, unit: item.unit.rawValue),
        ]
    }

    static var knownFields: Set<String> { Set(labels.keys) }

    func evaluate(_ condition: Condition, facts: inout [Fact]) -> Truth {
        switch condition {
        case .all(let group):
            let results = group.map { evaluate($0, facts: &facts) }
            if results.contains(where: { $0 == .no }) { return .no }
            return results.contains(where: { $0 == .unknown }) ? .unknown : .yes
        case .any(let group):
            let results = group.map { evaluate($0, facts: &facts) }
            if results.contains(where: { $0 == .yes }) { return .yes }
            return results.contains(where: { $0 == .unknown }) ? .unknown : .no
        case .not(let inner):
            return evaluate(inner, facts: &facts).negated
        case .test(let field, let op, let value, let unit):
            let actual = values[field] ?? .missing
            let result = Self.test(actual, op, value, unit)
            facts.append(Fact(text: describe(field, actual, result, unit), undetermined: result == .unknown))
            return result
        }
    }

    private static func test(_ actual: Value, _ op: ConditionOperator, _ expected: RuleValue?, _ unit: String?) -> Truth {
        func truth(_ b: Bool) -> Truth { b ? .yes : .no }

        if op == .exists {
            if case .missing = actual { return .no }
            return .yes
        }
        guard let expected else { return .unknown }

        switch (actual, op, expected) {
        case (.scalar(let a), .equals, .string(let e)): return truth(a == e)
        case (.scalar(let a), .notEquals, .string(let e)): return truth(a != e)
        case (.scalar(let a), .isIn, .list(let e)): return truth(e.contains(a))
        case (.flag(let a), .equals, .bool(let e)): return truth(a == e)
        case (.flag(let a), .notEquals, .bool(let e)): return truth(a != e)
        case (.list(let a), .contains, .string(let e)): return truth(a.contains(e))
        case (.list(let a), .containsAny, .list(let e)): return truth(!Set(a).isDisjoint(with: e))
        case (.missing, .equals, _), (.missing, .isIn, _): return .no
        case (.missing, .notEquals, _): return .yes
        case (.quantity(let a, let actualUnit), _, .number(let e)):
            // No density or gross-weight data: a threshold in another unit cannot be settled.
            guard unit == nil || unit == actualUnit else { return .unknown }
            switch op {
            case .lessThan: return truth(a < e)
            case .lessOrEqual: return truth(a <= e)
            case .greaterThan: return truth(a > e)
            case .greaterOrEqual: return truth(a >= e)
            case .equals: return truth(a == e)
            case .notEquals: return truth(a != e)
            default: return .unknown
            }
        default:
            return .unknown
        }
    }

    private func describe(_ field: String, _ actual: Value, _ result: Truth, _ unit: String?) -> String {
        let label = Self.labels[field] ?? field
        let shown: String
        switch actual {
        case .scalar(let s): shown = s.replacingOccurrences(of: "_", with: " ")
        case .list(let l): shown = l.isEmpty ? "none" : l.map { $0.replacingOccurrences(of: "_", with: " ") }.joined(separator: ", ")
        case .flag(let b): shown = b ? "yes" : "no"
        case .quantity(let q, let u): shown = "\(RuleValue.number(q).text) \(u)"
        case .missing: shown = "none"
        }
        if result == .unknown, let unit {
            return "\(label): \(shown). This rule needs the figure in \(unit)."
        }
        return "\(label): \(shown)"
    }
}
