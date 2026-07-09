import Foundation

enum AppVersion {
    /// Bump with each release (also set in Scripts/build.sh)
    static let current = "2.1.0"

    static var display: String { current }

    /// Shown discreetly in Settings
    static var creditLine: String { Authorship.aboutLine }

    /// Compare semver-ish strings: "2.1.0" vs "v2.2.0"
    static func isNewer(_ remote: String, than local: String = current) -> Bool {
        let a = normalize(remote)
        let b = normalize(local)
        guard !a.isEmpty, !b.isEmpty else { return false }
        let maxLen = max(a.count, b.count)
        let pa = a + Array(repeating: 0, count: maxLen - a.count)
        let pb = b + Array(repeating: 0, count: maxLen - b.count)
        for i in 0..<maxLen {
            if pa[i] > pb[i] { return true }
            if pa[i] < pb[i] { return false }
        }
        return false
    }

    private static func normalize(_ s: String) -> [Int] {
        s.trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .replacingOccurrences(of: "v", with: "")
            .split(separator: ".")
            .compactMap { Int($0.filter(\.isNumber)) }
    }
}
