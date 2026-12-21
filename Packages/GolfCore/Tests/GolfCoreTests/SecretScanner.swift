import Foundation

/// Scans raw fixture JSON for credentials, private identifiers and hidden-card
/// leaks. Used by ModelsTests to guard the reference file: the fixture must
/// never carry secrets, and a hidden slot must never expose a card identity.
enum SecretScanner {
    struct Findings: Equatable {
        var secretKeyPaths: [String] = []
        var hiddenCardLeaks: [String] = []
    }

    /// Key fragments that mark a credential or private identifier. Matched
    /// case-insensitively anywhere inside a key.
    static let forbiddenSubstrings: [String] = [
        "cookie", "token", "secret", "password", "passwd", "nonce",
        "credential", "authorization", "api_key", "apikey",
        "session_id", "sessionid", "csrf", "account_id", "accountid",
    ]

    static func scan(_ root: Any) -> Findings {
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
                   let card = dict["card"], !(card is NSNull) {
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