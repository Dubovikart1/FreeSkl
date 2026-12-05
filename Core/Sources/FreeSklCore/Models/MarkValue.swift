import Foundation

public struct MarkValue: Equatable, Sendable {
    public let raw: String
    public let kind: MarkKind
    public let numeric: [Int]

    public var isNumeric: Bool { !numeric.isEmpty }

    public init(raw: String, kind: MarkKind) {
        self.raw = raw
        self.kind = kind
        switch kind {
        case .single, .double:
            self.numeric = raw
                .split(separator: "/")
                .compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
                .filter { (1...10).contains($0) }
        default:
            self.numeric = []
        }
    }
}
