import Foundation

public struct SubjectAnalytics: Equatable, Sendable {
    public let average: Double?
    public let numericCount: Int
    public let totalMarkCount: Int
    public let neededToReach: Int?

    public init(average: Double?, numericCount: Int, totalMarkCount: Int, neededToReach: Int?) {
        self.average = average
        self.numericCount = numericCount
        self.totalMarkCount = totalMarkCount
        self.neededToReach = neededToReach
    }
}
