import Foundation
import SwiftUI

struct CacheItem: Identifiable, Hashable {
    let id: String
    let name: String
    let detail: String
    /// Optional L10n key that overrides `detail` when present
    let detailKey: String?
    let category: CacheCategory
    let path: URL
    let isDirectory: Bool
    let cleanStrategy: CleanStrategy
    let shellCommand: String?
    let risk: CacheRisk
    /// L10n key for disclaimer
    let disclaimerKey: String?
    let isCustom: Bool

    var sizeBytes: Int64 = 0
    var isSelected: Bool = true
    var isScanning: Bool = false
    var exists: Bool = false
    var isExcluded: Bool = false

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file)
    }

    var isRisky: Bool {
        risk == .caution || risk == .danger
    }

    var isActionable: Bool {
        exists && sizeBytes > 0 && !isExcluded
    }

    @MainActor
    var localizedDetail: String {
        if let detailKey { return L10n.t(detailKey) }
        return detail
    }

    @MainActor
    var localizedDisclaimer: String? {
        guard let disclaimerKey else { return nil }
        return L10n.t(disclaimerKey)
    }
}

enum CleanStrategy: Hashable {
    case deletePath
    case deleteContents
    case shellOnly
    case shellThenDeletePath
}

enum CacheRisk: String, Hashable, CaseIterable {
    case safe
    case caution
    case danger

    @MainActor
    var label: String {
        switch self {
        case .safe: return L10n.t("risk.safe")
        case .caution: return L10n.t("risk.caution")
        case .danger: return L10n.t("risk.danger")
        }
    }

    var icon: String {
        switch self {
        case .safe: return "checkmark.shield"
        case .caution: return "exclamationmark.triangle.fill"
        case .danger: return "exclamationmark.octagon.fill"
        }
    }

    var color: Color {
        switch self {
        case .safe: return Color(red: 0.35, green: 0.85, blue: 0.65)
        case .caution: return Color(red: 1.0, green: 0.75, blue: 0.25)
        case .danger: return Color(red: 1.0, green: 0.4, blue: 0.4)
        }
    }
}

enum CacheCategory: String, CaseIterable, Identifiable {
    case packageManagers
    case buildTools
    case appleDev
    case containers
    case editors
    case custom
    case system

    var id: String { rawValue }

    @MainActor
    var localizedName: String {
        L10n.t("cat.\(rawValue)")
    }

    var icon: String {
        switch self {
        case .packageManagers: return "shippingbox"
        case .buildTools: return "hammer.fill"
        case .appleDev: return "apple.logo"
        case .containers: return "shippingbox.and.arrow.backward"
        case .editors: return "chevron.left.forwardslash.chevron.right"
        case .custom: return "folder.badge.plus"
        case .system: return "internaldrive"
        }
    }
}
