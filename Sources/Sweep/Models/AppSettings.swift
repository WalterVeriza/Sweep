import Foundation
import Combine

@MainActor
final class AppSettings: ObservableObject {
    static let shared = AppSettings()

    private let defaults = UserDefaults.standard
    private enum Key {
        static let excludedIds = "sweep.excludedIds"
        static let autoScanMinutes = "sweep.autoScanMinutes"
        static let dryRun = "sweep.dryRun"
        static let showMenuBarSize = "sweep.showMenuBarSize"
        static let lowDiskGB = "sweep.lowDiskGB"
        static let notifyOnClean = "sweep.notifyOnClean"
        static let notifyLowDisk = "sweep.notifyLowDisk"
        static let customPaths = "sweep.customPaths"
        static let totalFreedLifetime = "sweep.totalFreedLifetime"
        static let cleanHistory = "sweep.cleanHistory"
        static let onlySafeOnSelectAll = "sweep.onlySafeOnSelectAll"
        static let protectPnpm = "sweep.protectPnpm"
        static let language = "sweep.language"
        static let nightClean = "sweep.nightClean"
        static let nightHour = "sweep.nightHour"
        static let lastNightCleanDay = "sweep.lastNightCleanDay"
        static let moduleRoots = "sweep.moduleRoots"
        static let moduleMinMB = "sweep.moduleMinMB"
        static let updateSource = "sweep.updateSource"
        static let autoCheckUpdates = "sweep.autoCheckUpdates"
    }

    /// Bumps when language changes so SwiftUI refreshes all `L10n.t` call sites.
    @Published private(set) var localeEpoch: Int = 0

    @Published var language: AppLanguage {
        didSet {
            defaults.set(language.rawValue, forKey: Key.language)
            localeEpoch += 1
        }
    }

    @Published var excludedIds: Set<String> {
        didSet { defaults.set(Array(excludedIds), forKey: Key.excludedIds) }
    }

    @Published var autoScanMinutes: Int {
        didSet { defaults.set(autoScanMinutes, forKey: Key.autoScanMinutes) }
    }

    @Published var dryRun: Bool {
        didSet { defaults.set(dryRun, forKey: Key.dryRun) }
    }

    @Published var showMenuBarSize: Bool {
        didSet { defaults.set(showMenuBarSize, forKey: Key.showMenuBarSize) }
    }

    @Published var lowDiskThresholdGB: Double {
        didSet { defaults.set(lowDiskThresholdGB, forKey: Key.lowDiskGB) }
    }

    @Published var notifyOnClean: Bool {
        didSet { defaults.set(notifyOnClean, forKey: Key.notifyOnClean) }
    }

    @Published var notifyLowDisk: Bool {
        didSet { defaults.set(notifyLowDisk, forKey: Key.notifyLowDisk) }
    }

    @Published var onlySafeOnSelectAll: Bool {
        didSet { defaults.set(onlySafeOnSelectAll, forKey: Key.onlySafeOnSelectAll) }
    }

    @Published var protectPnpm: Bool {
        didSet { defaults.set(protectPnpm, forKey: Key.protectPnpm) }
    }

    @Published var nightCleanEnabled: Bool {
        didSet { defaults.set(nightCleanEnabled, forKey: Key.nightClean) }
    }

    /// Local hour 0-23 after which night clean may run once per day
    @Published var nightCleanHour: Int {
        didSet { defaults.set(nightCleanHour, forKey: Key.nightHour) }
    }

    @Published var lastNightCleanDay: String {
        didSet { defaults.set(lastNightCleanDay, forKey: Key.lastNightCleanDay) }
    }

    @Published var moduleScanRoots: String {
        didSet { defaults.set(moduleScanRoots, forKey: Key.moduleRoots) }
    }

    @Published var moduleMinSizeMB: Int {
        didSet { defaults.set(moduleMinSizeMB, forKey: Key.moduleMinMB) }
    }

    /// GitHub `owner/repo` or HTTPS JSON / releases URL. Empty = updates disabled.
    @Published var updateSource: String {
        didSet { defaults.set(updateSource, forKey: Key.updateSource) }
    }

    @Published var autoCheckUpdates: Bool {
        didSet { defaults.set(autoCheckUpdates, forKey: Key.autoCheckUpdates) }
    }

    @Published var customPaths: [CustomPathEntry] {
        didSet {
            if let data = try? JSONEncoder().encode(customPaths) {
                defaults.set(data, forKey: Key.customPaths)
            }
        }
    }

    @Published var totalFreedLifetime: Int64 {
        didSet { defaults.set(totalFreedLifetime, forKey: Key.totalFreedLifetime) }
    }

    @Published var history: [CleanRecord] {
        didSet {
            if let data = try? JSONEncoder().encode(history) {
                defaults.set(data, forKey: Key.cleanHistory)
            }
        }
    }

    private init() {
        let excluded = defaults.stringArray(forKey: Key.excludedIds) ?? []
        excludedIds = Set(excluded)

        let langRaw = defaults.string(forKey: Key.language) ?? AppLanguage.system.rawValue
        language = AppLanguage(rawValue: langRaw) ?? .system

        autoScanMinutes = defaults.object(forKey: Key.autoScanMinutes) as? Int ?? 30
        dryRun = defaults.object(forKey: Key.dryRun) as? Bool ?? false
        showMenuBarSize = defaults.object(forKey: Key.showMenuBarSize) as? Bool ?? true
        lowDiskThresholdGB = defaults.object(forKey: Key.lowDiskGB) as? Double ?? 10
        notifyOnClean = defaults.object(forKey: Key.notifyOnClean) as? Bool ?? true
        notifyLowDisk = defaults.object(forKey: Key.notifyLowDisk) as? Bool ?? true
        onlySafeOnSelectAll = defaults.object(forKey: Key.onlySafeOnSelectAll) as? Bool ?? true
        protectPnpm = defaults.object(forKey: Key.protectPnpm) as? Bool ?? true
        nightCleanEnabled = defaults.object(forKey: Key.nightClean) as? Bool ?? false
        nightCleanHour = defaults.object(forKey: Key.nightHour) as? Int ?? 2
        lastNightCleanDay = defaults.string(forKey: Key.lastNightCleanDay) ?? ""
        moduleMinSizeMB = defaults.object(forKey: Key.moduleMinMB) as? Int ?? 100
        moduleScanRoots = defaults.string(forKey: Key.moduleRoots)
            ?? "~\n~/Documents\n~/Desktop\n~/dev\n~/Developer\n~/projects"
        // Leave empty until you publish a GitHub repo — then set e.g. "you/sweep"
        updateSource = defaults.string(forKey: Key.updateSource) ?? ""
        autoCheckUpdates = defaults.object(forKey: Key.autoCheckUpdates) as? Bool ?? true
        totalFreedLifetime = defaults.object(forKey: Key.totalFreedLifetime) as? Int64 ?? 0

        if let data = defaults.data(forKey: Key.customPaths),
           let decoded = try? JSONDecoder().decode([CustomPathEntry].self, from: data) {
            customPaths = decoded
        } else {
            customPaths = []
        }

        if let data = defaults.data(forKey: Key.cleanHistory),
           let decoded = try? JSONDecoder().decode([CleanRecord].self, from: data) {
            history = decoded
        } else {
            history = []
        }
    }

    var moduleRootsList: [String] {
        moduleScanRoots
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    func isExcluded(_ id: String) -> Bool {
        excludedIds.contains(id)
    }

    func addCustomPath(name: String, path: String) {
        customPaths.append(CustomPathEntry(id: UUID().uuidString, name: name, path: path))
    }

    func removeCustomPath(_ id: String) {
        customPaths.removeAll { $0.id == id }
    }

    func recordClean(freed: Int64, itemNames: [String], dryRun: Bool) {
        guard freed > 0 || dryRun else { return }
        if !dryRun {
            totalFreedLifetime += freed
        }
        let record = CleanRecord(
            id: UUID().uuidString,
            date: Date(),
            freedBytes: freed,
            itemNames: itemNames,
            wasDryRun: dryRun
        )
        history.insert(record, at: 0)
        if history.count > 50 {
            history = Array(history.prefix(50))
        }
    }

    var totalFreedFormatted: String {
        ByteCountFormatter.string(fromByteCount: totalFreedLifetime, countStyle: .file)
    }

    var dateLocale: Locale {
        language.resolved() == .french ? Locale(identifier: "fr_FR") : Locale(identifier: "en_US")
    }
}

struct CustomPathEntry: Codable, Identifiable, Hashable {
    let id: String
    var name: String
    var path: String
}

struct CleanRecord: Codable, Identifiable, Hashable {
    let id: String
    let date: Date
    let freedBytes: Int64
    let itemNames: [String]
    let wasDryRun: Bool

    var formattedFreed: String {
        ByteCountFormatter.string(fromByteCount: freedBytes, countStyle: .file)
    }

    @MainActor
    var formattedDate: String {
        let f = DateFormatter()
        f.dateStyle = .short
        f.timeStyle = .short
        f.locale = AppSettings.shared.dateLocale
        return f.string(from: date)
    }
}
