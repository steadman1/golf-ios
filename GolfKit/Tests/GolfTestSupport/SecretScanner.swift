import Foundation

/// Looks through captured JSON for anything that must never be committed: credentials,
/// private identifiers, and the face of a card the viewer could not see.
public enum SecretScanner {
    public struct Findings: Equatable {
        public var secretKeyPaths: [String] = []
        public var hiddenCardLeaks: [String] = []

        public init() {}
    }

    /// Key fragments that mark a credential or private identifier. Matched
    /// case-insensitively anywhere inside a key.
    static let forbiddenSubstrings: [String] = [
        "cookie", "token", "secret", "password", "passwd", "nonce",
        "credential", "authorization", "api_key", "apikey",
        "session_id", "sessionid", "csrf", "account_id", "accountid",
    ]

    public static func scan(_ root: Any) -> Findings {
        var findings = Findings()
        walk(root, path: "$", into: &findings)
        findings.secretKeyPaths.sort()
        findings.hiddenCardLeaks.sort()
        return findings
    }

    private static func walk(_ value: Any, path: String, into findings: inout Findings) {
        if let dict = value as? [String: Any] {
            for (key, child) in dict {
                let childPath = "\(path).\(key)"
                let lowercasedKey = key.lowercased()
                if forbiddenSubstrings.contains(where: { lowercasedKey.contains($0) }) {
                    findings.secretKeyPaths.append(childPath)
                }
                if key == "visible", (child as? Bool) == false,
                    let card = dict["card"], !(card is NSNull)
                {
                    findings.hiddenCardLeaks.append("\(path).card")
                }
                walk(child, path: childPath, into: &findings)
            }
        } else if let array = value as? [Any] {
            for (index, child) in array.enumerated() {
                walk(child, path: "\(path)[\(index)]", into: &findings)
            }
        }
    }
}
