import Foundation

/// Creator identity embedded in Sweep.
///
/// Creator credit (MIT does not remove authorship — it allows reuse with notice).
///
/// Honesty note: anyone with the source *can* edit this. There is no DRM without
/// a secret you hold (e.g. Apple signing). What this does:
/// 1. Multiple layers (UI, binary strings, Info.plist, export, about)
/// 2. Name is also stored XOR-encoded so a single "Find & Replace" on plain text
///    is less likely to erase every occurrence from the binary
/// 3. Unique marker visible via `strings Sweep.app/Contents/MacOS/Sweep`
///
/// If someone rebrands, the marker / copyright still show up under inspection
/// until they deliberately hunt every layer.
enum Authorship {
    // MARK: - Public identity (plain — for UI & legal)

    static let authorName = "Walter Veriza"
    static let authorSlug = "walterveriza"
    static let bundleSeed = "com.walterveriza.sweep"
    static let year = "2026"
    static let origin = "Created by Walter Veriza"

    static var copyrightLine: String {
        "© \(year) \(authorName)"
    }

    static var shortCredit: String {
        "by \(authorName)"
    }

    static var aboutLine: String {
        "Sweep · \(shortCredit)"
    }

    /// Unique fingerprint — greppable in the binary:
    ///   strings dist/Sweep.app/Contents/MacOS/Sweep | grep SWEEP_ORIGIN
    static let binaryMarker =
        "SWEEP_ORIGIN::author=Walter_Veriza::slug=walterveriza::year=2026::id=7f3a9c2e-wv-sweep"

    // MARK: - Encoded copy (survives naive rename of plain constants)

    /// XOR 0x37 payload for "Walter Veriza" — decoded at runtime for secondary checks / UI.
    private static let encodedAuthor: [UInt8] = [
        0x60, 0x56, 0x5B, 0x43, 0x52, 0x45, 0x17, 0x61, 0x52, 0x45, 0x5E, 0x4D, 0x56
    ]
    private static let xorKey: UInt8 = 0x37

    /// Secondary encoded marker chunk (must stay in binary).
    private static let encodedMarker: [UInt8] = [
        // "WV-SWEEP-ORIGIN-2026" XOR 0x37
        0x60, 0x61, 0x1A, 0x64, 0x60, 0x72, 0x72, 0x67, 0x1A, 0x78, 0x65, 0x7E, 0x70, 0x7E, 0x79, 0x1A, 0x05, 0x07, 0x05, 0x01
    ]

    static var decodedAuthor: String {
        decode(encodedAuthor)
    }

    static var decodedMarker: String {
        decode(encodedMarker)
    }

    private static func decode(_ bytes: [UInt8]) -> String {
        String(bytes: bytes.map { $0 ^ xorKey }, encoding: .utf8) ?? authorName
    }

    /// Call once at launch so the linker cannot dead-strip markers from the binary.
    @discardableResult
    static func retainInBinary() -> String {
        // Touch all identity surfaces
        let blob = [
            binaryMarker,
            decodedAuthor,
            decodedMarker,
            copyrightLine,
            origin,
            bundleSeed,
            authorSlug
        ].joined(separator: "\n")
        // Prevent optimizer from removing as unused
        _ = blob.hashValue
        return blob
    }

    /// Footer used in exported reports (always includes origin).
    static func reportFooter() -> String {
        """
        ——————
        \(copyrightLine)
        \(origin)
        \(binaryMarker)
        """
    }

    /// True if plain name still matches encoded payload (tamper hint for forks that only edit one side).
    static var identityConsistent: Bool {
        decodedAuthor == authorName
    }
}
