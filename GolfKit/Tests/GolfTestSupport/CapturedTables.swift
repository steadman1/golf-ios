import Foundation

/// Snapshots taken from the real server by `tools/ios/capture_snapshots.py`: every kind of
/// table, in every situation a few games of it reached.
public struct CapturedTable: Sendable, CustomStringConvertible {
    public let kind: String
    public let index: Int
    public let data: Data

    public var description: String { "\(kind)[\(index)]" }

    public static let kinds = [
        "bonanza", "daily-puzzle", "every-rule", "fog", "four-kind", "house", "locks", "many",
        "pass-play", "practice", "quick", "ranked", "rule-draft", "rule-puzzle", "tutorial",
    ]

    /// Every snapshot of one kind of table.
    public static func all(_ kind: String) throws -> [CapturedTable] {
        let file = try repositoryRoot().appendingPathComponent("Fixtures/snapshots/\(kind).json")
        let document = try jsonObject(Data(contentsOf: file))
        guard let snapshots = document["snapshots"] as? [[String: Any]] else {
            throw ReferenceError.notFound("snapshots in \(kind).json")
        }
        return try snapshots.enumerated().map { index, snapshot in
            CapturedTable(
                kind: kind, index: index,
                data: try JSONSerialization.data(withJSONObject: snapshot))
        }
    }
}

/// The answers that are not tables: the session, the avatars, and presence.
public func capturedAnswers() throws -> [String: Any] {
    let file = try repositoryRoot().appendingPathComponent("Fixtures/answers.json")
    return try jsonObject(Data(contentsOf: file))
}

public func capturedAnswerData(
    _ name: String, changing change: (inout [String: Any]) -> Void = { _ in }
) throws -> Data {
    guard var answer = try capturedAnswers()[name] as? [String: Any] else {
        throw ReferenceError.notFound(name)
    }
    change(&answer)
    return try JSONSerialization.data(withJSONObject: answer)
}

public func capturedAnswer<T: Decodable>(
    _ name: String, changing change: (inout [String: Any]) -> Void = { _ in }
) throws -> T {
    try JSONDecoder().decode(T.self, from: capturedAnswerData(name, changing: change))
}
