import Foundation

public enum ReferenceError: Error {
    case notFound(String)
    case notAnObject(String)
}

/// The checkout these sources are in.
public func repositoryRoot(filePath: String = #filePath) throws -> URL {
    var directory = URL(fileURLWithPath: filePath).deletingLastPathComponent()
    while directory.pathComponents.count > 1 {
        let marker = directory.appendingPathComponent("WEB_COMMIT")
        if FileManager.default.fileExists(atPath: marker.path) { return directory }
        directory.deleteLastPathComponent()
    }
    throw ReferenceError.notFound("the repository root above \(filePath)")
}

/// The small, hand-checked set of server answers (`docs/superpowers/reference/`): one of
/// each moment of a House rules game, by name.
public func referenceDocument() throws -> [String: Any] {
    let file = try repositoryRoot()
        .appendingPathComponent("docs/superpowers/reference/golfbot-4dd1b2b.json")
    return try jsonObject(Data(contentsOf: file))
}

public func referenceObject(_ name: String) throws -> [String: Any] {
    guard let object = try referenceDocument()[name] as? [String: Any] else {
        throw ReferenceError.notFound(name)
    }
    return object
}

/// The named answer, decoded, after any change made to its JSON.
public func reference<T: Decodable>(
    _ name: String, as type: T.Type = T.self,
    changing change: (inout [String: Any]) -> Void = { _ in }
) throws -> T {
    try JSONDecoder().decode(type, from: referenceData(name, changing: change))
}

public func referenceData(
    _ name: String, changing change: (inout [String: Any]) -> Void = { _ in }
) throws -> Data {
    var object = try referenceObject(name)
    change(&object)
    return try JSONSerialization.data(withJSONObject: object)
}

public func jsonObject(_ data: Data) throws -> [String: Any] {
    guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
        throw ReferenceError.notAnObject(String(decoding: data.prefix(80), as: UTF8.self))
    }
    return object
}

extension [String: Any] {
    /// Changes an object inside this one, such as a snapshot's `game`.
    public mutating func change(_ key: String, _ change: (inout [String: Any]) -> Void) {
        var object = self[key] as? [String: Any] ?? [:]
        change(&object)
        self[key] = object
    }
}
