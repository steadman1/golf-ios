import Foundation

/// Errors raised while loading reference fixtures.
enum FixtureError: Error, CustomStringConvertible {
    case resourceMissing(String)
    case unknownKey(String)
    case schemaMismatch(String)

    var description: String {
        switch self {
        case .resourceMissing(let name): return "Fixture resource missing: \(name)"
        case .unknownKey(let key): return "No fixture object named '\(key)'"
        case .schemaMismatch(let detail): return "Fixture schema mismatch: \(detail)"
        }
    }
}

/// Loads a top-level fixture object by key from the bundled reference file and
/// decodes it as the requested type. Only the selected object is decoded; the
/// public lobby, preview and guest session responses have different schemas.
func fixture<T: Decodable>(_ name: String, as type: T.Type) throws -> T {
    let object = try fixtureObject(name)
    return try decodeFixture(object, as: type)
}

/// Raw JSON object for a fixture key, used to build negative fixtures.
func fixtureObject(_ name: String) throws -> [String: Any] {
    let top = try fixtureDocument()
    guard let object = top[name] as? [String: Any] else {
        throw FixtureError.unknownKey(name)
    }
    return object
}

/// Re-decodes an arbitrary JSON object as the requested type.
func decodeFixture<T: Decodable>(_ object: Any, as type: T.Type) throws -> T {
    let data = try JSONSerialization.data(withJSONObject: object)
    return try JSONDecoder().decode(type, from: data)
}

/// The raw reference document, parsed once per access.
func fixtureDocument() throws -> [String: Any] {
    let data = try fixtureData()
    let top = try JSONSerialization.jsonObject(with: data)
    guard let document = top as? [String: Any] else {
        throw FixtureError.schemaMismatch("reference document is not a JSON object")
    }
    return document
}

/// The bundled reference file's raw bytes.
func fixtureData() throws -> Data {
    let candidates: [URL?] = [
        Bundle.module.url(forResource: "golfbot-4dd1b2b", withExtension: "json", subdirectory: "Fixtures"),
        Bundle.module.url(forResource: "golfbot-4dd1b2b", withExtension: "json"),
    ]
    guard let url = candidates.compactMap({ $0 }).first else {
        throw FixtureError.resourceMissing("golfbot-4dd1b2b.json")
    }
    return try Data(contentsOf: url)
}