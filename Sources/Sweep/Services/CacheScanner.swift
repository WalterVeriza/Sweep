import Foundation
import Combine

@MainActor
final class CacheScanner: ObservableObject {
    @Published var items: [CacheItem] = []
    @Published var isScanning = false
    @Published var isCleaning = false
    @Published var lastCleanedBytes: Int64 = 0
    @Published var statusMessage: String = ""
    @Published var freeDiskBytes: Int64 = 0
    @Published var totalDiskBytes: Int64 = 0
    @Published var menuBarTitle: String = ""
    @Published var lastScanDate: Date?
    @Published var lowDiskWarning = false

    let settings: AppSettings
    private var autoScanTask: Task<Void, Never>?
    private var nightTask: Task<Void, Never>?
    private var lastLowDiskNotify: Date?

    var totalSelectedBytes: Int64 {
        items.filter { $0.isSelected && $0.isActionable }.reduce(0) { $0 + $1.sizeBytes }
    }

    var totalReclaimableBytes: Int64 {
        items.filter(\.isActionable).reduce(0) { $0 + $1.sizeBytes }
    }

    var selectedRiskyItems: [CacheItem] {
        items.filter { $0.isSelected && $0.isActionable && $0.isRisky }
    }

    var hasRiskySelection: Bool { !selectedRiskyItems.isEmpty }

    var selectedItems: [CacheItem] {
        items.filter { $0.isSelected && $0.isActionable }
    }

    var confirmMessage: String {
        var lines: [String] = []
        if settings.dryRun {
            lines.append(L10n.t("confirm.dry"))
            lines.append("")
        }
        lines.append(L10n.tf("confirm.estimate", formattedSelected))

        let risky = selectedRiskyItems
        if !risky.isEmpty {
            lines.append("")
            lines.append(L10n.t("confirm.risky"))
            for item in risky {
                lines.append("• \(item.name) (\(item.risk.label))")
                if let d = item.localizedDisclaimer {
                    lines.append("  → \(d)")
                }
            }
        }

        if selectedItems.contains(where: { $0.id == "pnpm" }) {
            lines.append("")
            lines.append(L10n.t("confirm.pnpm"))
        }

        return lines.joined(separator: "\n")
    }

    var formattedSelected: String {
        ByteCountFormatter.string(fromByteCount: totalSelectedBytes, countStyle: .file)
    }

    var formattedReclaimable: String {
        ByteCountFormatter.string(fromByteCount: totalReclaimableBytes, countStyle: .file)
    }

    var freeDiskFormatted: String {
        ByteCountFormatter.string(fromByteCount: freeDiskBytes, countStyle: .file)
    }

    var lastScanFormatted: String {
        guard let lastScanDate else { return L10n.t("disk.never") }
        let f = RelativeDateTimeFormatter()
        f.locale = settings.dateLocale
        f.unitsStyle = .short
        return f.localizedString(for: lastScanDate, relativeTo: Date())
    }

    init(settings: AppSettings) {
        self.settings = settings
        statusMessage = L10n.t("ready")
        items = rebuildCatalog()
        refreshDiskSpace()
        restartAutoScan()
        restartNightClean()
    }

    func refreshLocalizedStatus() {
        if isScanning {
            statusMessage = L10n.t("scanning")
        } else if isCleaning {
            statusMessage = L10n.t("cleaning")
        } else if totalReclaimableBytes > 0 {
            statusMessage = L10n.tf("reclaimable", formattedReclaimable)
        } else if statusMessage.isEmpty {
            statusMessage = L10n.t("ready")
        }
    }

    func rebuildCatalog() -> [CacheItem] {
        var catalog = CacheCatalog.builtInItems()
        catalog += CacheCatalog.customItems(from: settings.customPaths)
        for i in catalog.indices {
            catalog[i].isExcluded = settings.isExcluded(catalog[i].id)
            if catalog[i].isExcluded {
                catalog[i].isSelected = false
            }
        }
        return catalog
    }

    func reloadCatalogPreservingState() {
        let previousSelection = Dictionary(uniqueKeysWithValues: items.map { ($0.id, $0.isSelected) })
        let previousSizes = Dictionary(uniqueKeysWithValues: items.map { ($0.id, ($0.sizeBytes, $0.exists)) })
        var catalog = rebuildCatalog()
        for i in catalog.indices {
            if let prev = previousSelection[catalog[i].id], !catalog[i].isExcluded {
                catalog[i].isSelected = prev
            }
            if let (size, exists) = previousSizes[catalog[i].id] {
                catalog[i].sizeBytes = size
                catalog[i].exists = exists
            }
        }
        items = catalog.sorted { $0.sizeBytes > $1.sizeBytes }
        updateMenuBarTitle()
    }

    func refreshDiskSpace() {
        let home = URL(fileURLWithPath: NSHomeDirectory())
        if let values = try? home.resourceValues(forKeys: [
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeTotalCapacityKey
        ]) {
            freeDiskBytes = Int64(values.volumeAvailableCapacityForImportantUsage ?? 0)
            totalDiskBytes = Int64(values.volumeTotalCapacity ?? 0)
        }
        let freeGB = Double(freeDiskBytes) / 1_000_000_000
        lowDiskWarning = freeGB < settings.lowDiskThresholdGB && freeDiskBytes > 0

        if settings.notifyLowDisk, lowDiskWarning {
            let now = Date()
            if lastLowDiskNotify == nil || now.timeIntervalSince(lastLowDiskNotify!) > 3600 {
                lastLowDiskNotify = now
                NotificationService.notify(
                    title: L10n.t("notif.disk.title"),
                    body: L10n.tf("notif.disk.body", freeDiskFormatted, formattedReclaimable),
                    id: "sweep-low-disk"
                )
            }
        }
    }

    func scanAll() async {
        isScanning = true
        statusMessage = L10n.t("scanning")
        refreshDiskSpace()

        let previousSelection = Dictionary(uniqueKeysWithValues: items.map { ($0.id, $0.isSelected) })
        var updated = rebuildCatalog()
        for i in updated.indices {
            if let prev = previousSelection[updated[i].id], !updated[i].isExcluded {
                updated[i].isSelected = prev
            }
        }

        await withTaskGroup(of: (Int, Int64, Bool).self) { group in
            for (index, item) in updated.enumerated() {
                if item.isExcluded {
                    continue
                }
                group.addTask {
                    let result = Self.measure(item)
                    return (index, result.size, result.exists)
                }
            }
            for await (index, size, exists) in group {
                updated[index].sizeBytes = size
                updated[index].exists = exists
            }
        }

        items = updated.sorted { $0.sizeBytes > $1.sizeBytes }
        lastScanDate = Date()
        isScanning = false
        statusMessage = totalReclaimableBytes > 0
            ? L10n.tf("reclaimable", formattedReclaimable)
            : L10n.t("nothing_to_clean")
        updateMenuBarTitle()
        refreshDiskSpace()
    }

    func updateMenuBarTitle() {
        guard settings.showMenuBarSize else {
            menuBarTitle = ""
            return
        }
        if totalReclaimableBytes > 0 {
            menuBarTitle = compactBytes(totalReclaimableBytes)
        } else {
            menuBarTitle = ""
        }
    }

    private func compactBytes(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        formatter.allowedUnits = bytes >= 1_000_000_000 ? .useGB : (bytes >= 1_000_000 ? .useMB : .useKB)
        formatter.includesUnit = true
        formatter.isAdaptive = false
        return formatter.string(fromByteCount: bytes)
    }

    func toggle(_ id: String) {
        guard let i = items.firstIndex(where: { $0.id == id }) else { return }
        guard !items[i].isExcluded else { return }
        // Hard protect pnpm selection messaging is UI-side; still allow prune selection
        items[i].isSelected.toggle()
    }

    func selectAll(_ selected: Bool, includeRisky: Bool? = nil) {
        let safeOnly = includeRisky == false || (includeRisky == nil && settings.onlySafeOnSelectAll)
        for i in items.indices where items[i].isActionable {
            if selected && safeOnly && items[i].isRisky {
                items[i].isSelected = false
            } else {
                items[i].isSelected = selected
            }
        }
    }

    func setExcluded(_ id: String, excluded: Bool) {
        var next = settings.excludedIds
        if excluded {
            next.insert(id)
        } else {
            next.remove(id)
        }
        settings.excludedIds = next
        reloadCatalogPreservingState()
        Task { await scanAll() }
    }

    func cleanSelected() async {
        let targets = selectedItems
        guard !targets.isEmpty else { return }

        isCleaning = true
        var cleaned: Int64 = 0
        let names = targets.map(\.name)
        let dry = settings.dryRun
        statusMessage = L10n.t("cleaning")

        for target in targets {
            statusMessage = dry
                ? L10n.tf("simulating", target.name)
                : L10n.tf("cleaning_item", target.name)
            if dry {
                cleaned += target.sizeBytes
            } else {
                let freed = await Task.detached(priority: .userInitiated) {
                    Self.clean(target)
                }.value
                cleaned += freed
            }
        }

        lastCleanedBytes = cleaned
        isCleaning = false
        settings.recordClean(freed: cleaned, itemNames: names, dryRun: dry)

        if settings.notifyOnClean && cleaned > 0 {
            let amount = ByteCountFormatter.string(fromByteCount: cleaned, countStyle: .file)
            NotificationService.notify(
                title: dry ? L10n.t("notif.dry.title") : L10n.t("notif.clean.title"),
                body: dry
                    ? L10n.tf("notif.dry.body", amount)
                    : L10n.tf("notif.clean.body", amount, settings.totalFreedFormatted)
            )
        }

        refreshDiskSpace()
        await scanAll()
        let amount = ByteCountFormatter.string(fromByteCount: cleaned, countStyle: .file)
        statusMessage = dry
            ? L10n.tf("dry_result", amount)
            : (cleaned > 0 ? L10n.tf("freed", amount) : L10n.t("nothing_removed"))
    }

    /// Clean only safe (non-risky) actionable items — used by menu + night job.
    func cleanSafeOnly() async {
        selectAll(true, includeRisky: false)
        await cleanSelected()
    }

    // MARK: - Auto scan & night clean

    func restartAutoScan() {
        autoScanTask?.cancel()
        let minutes = settings.autoScanMinutes
        guard minutes > 0 else { return }
        autoScanTask = Task { [weak self] in
            while !Task.isCancelled {
                let ns = UInt64(minutes) * 60 * 1_000_000_000
                try? await Task.sleep(nanoseconds: ns)
                guard !Task.isCancelled else { break }
                await self?.scanAll()
            }
        }
    }

    func restartNightClean() {
        nightTask?.cancel()
        guard settings.nightCleanEnabled else { return }
        nightTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 15 * 60 * 1_000_000_000) // check every 15 min
                guard !Task.isCancelled else { break }
                await self?.maybeRunNightClean()
            }
        }
    }

    private func maybeRunNightClean() async {
        guard settings.nightCleanEnabled else { return }
        let cal = Calendar.current
        let now = Date()
        let hour = cal.component(.hour, from: now)
        guard hour >= settings.nightCleanHour else { return }

        let dayKey = {
            let f = DateFormatter()
            f.dateFormat = "yyyy-MM-dd"
            return f.string(from: now)
        }()
        guard settings.lastNightCleanDay != dayKey else { return }

        await scanAll()
        selectAll(true, includeRisky: false)
        let beforeDry = settings.dryRun
        // Night clean always real unless user left dry-run on globally
        await cleanSelected()
        settings.lastNightCleanDay = dayKey

        if lastCleanedBytes > 0 {
            let amount = ByteCountFormatter.string(fromByteCount: lastCleanedBytes, countStyle: .file)
            NotificationService.notify(
                title: L10n.t("notif.night.title"),
                body: L10n.tf("notif.night.body", amount)
            )
        }
        _ = beforeDry
    }

    // MARK: - Export

    func exportReport() -> String {
        var lines: [String] = []
        lines.append(L10n.tf("report.header", "\(Date())"))
        lines.append(L10n.tf("report.free", freeDiskFormatted))
        lines.append(L10n.tf("report.reclaim", formattedReclaimable))
        lines.append(L10n.tf("report.lifetime", settings.totalFreedFormatted))
        lines.append(L10n.tf("report.dry", settings.dryRun ? L10n.t("report.yes") : L10n.t("report.no")))
        lines.append("")
        lines.append("Name | Size | Risk | Path")
        lines.append(String(repeating: "-", count: 90))
        for item in items where item.exists && item.sizeBytes > 0 {
            let flag = item.isExcluded ? "[excluded] " : ""
            lines.append("\(flag)\(item.name) | \(item.formattedSize) | \(item.risk.label) | \(item.path.path)")
        }
        lines.append("")
        lines.append(L10n.tf("report.history", settings.history.count))
        for h in settings.history.prefix(20) {
            lines.append("- \(h.formattedDate) · \(h.formattedFreed)\(h.wasDryRun ? " (dry)" : "") · \(h.itemNames.joined(separator: ", "))")
        }
        lines.append("")
        lines.append(Authorship.reportFooter())
        return lines.joined(separator: "\n")
    }

    // MARK: - Measure / Clean

    nonisolated private static func measure(_ item: CacheItem) -> (size: Int64, exists: Bool) {
        if item.id == "docker" {
            return measureDocker(item)
        }
        if item.id == "claude-cache" {
            return measurePrefixedCaches(prefix: "Claude", in: item.path)
        }
        return measureDirectory(item.path)
    }

    nonisolated private static func measureDirectory(_ url: URL) -> (size: Int64, exists: Bool) {
        let fm = FileManager.default
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: url.path, isDirectory: &isDir) else {
            return (0, false)
        }
        return (directorySize(at: url), true)
    }

    nonisolated private static func measurePrefixedCaches(prefix: String, in cachesURL: URL) -> (size: Int64, exists: Bool) {
        let fm = FileManager.default
        guard let children = try? fm.contentsOfDirectory(at: cachesURL, includingPropertiesForKeys: nil) else {
            return (0, false)
        }
        let matches = children.filter { $0.lastPathComponent.localizedCaseInsensitiveContains(prefix) }
        guard !matches.isEmpty else { return (0, false) }
        let size = matches.reduce(Int64(0)) { $0 + directorySize(at: $1) }
        return (size, size > 0)
    }

    nonisolated private static func measureDocker(_ item: CacheItem) -> (size: Int64, exists: Bool) {
        if let reclaimable = dockerReclaimableBytes() {
            return (reclaimable, reclaimable > 0 || FileManager.default.fileExists(atPath: item.path.path))
        }
        return measureDirectory(item.path)
    }

    nonisolated private static func dockerReclaimableBytes() -> Int64? {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/bin/zsh")
        task.arguments = ["-lc", "docker system df --format '{{.Reclaimable}}' 2>/dev/null"]
        let pipe = Pipe()
        task.standardOutput = pipe
        task.standardError = Pipe()
        do {
            try task.run()
            task.waitUntilExit()
            guard task.terminationStatus == 0 else { return nil }
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            guard let text = String(data: data, encoding: .utf8) else { return nil }
            var total: Int64 = 0
            for line in text.split(separator: "\n") {
                total += parseDockerReclaimable(String(line))
            }
            return total > 0 ? total : nil
        } catch {
            return nil
        }
    }

    nonisolated private static func parseDockerReclaimable(_ line: String) -> Int64 {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard let space = trimmed.firstIndex(of: " ") else {
            return parseHumanSize(trimmed)
        }
        return parseHumanSize(String(trimmed[..<space]))
    }

    nonisolated private static func parseHumanSize(_ s: String) -> Int64 {
        let upper = s.uppercased().replacingOccurrences(of: ",", with: ".")
        let mults: [(String, Double)] = [
            ("TB", 1e12), ("GB", 1e9), ("MB", 1e6), ("KB", 1e3), ("B", 1)
        ]
        for (suffix, m) in mults {
            if upper.hasSuffix(suffix) {
                let num = upper.dropLast(suffix.count)
                if let v = Double(num) {
                    return Int64(v * m)
                }
            }
        }
        return 0
    }

    nonisolated private static func directorySize(at url: URL) -> Int64 {
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(
            at: url,
            includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else { return 0 }

        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            guard let values = try? fileURL.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey]),
                  values.isRegularFile == true,
                  let size = values.fileSize else { continue }
            total += Int64(size)
        }
        return total
    }

    nonisolated private static func clean(_ item: CacheItem) -> Int64 {
        // Hard safety: never delete pnpm store path
        if item.id == "pnpm" {
            let before = measure(item).size
            runShell("pnpm store prune 2>/dev/null")
            let after = measure(item).size
            return max(0, before - after)
        }

        let before = measure(item).size
        let fm = FileManager.default

        switch item.cleanStrategy {
        case .shellOnly:
            if let cmd = item.shellCommand { runShell(cmd) }
        case .shellThenDeletePath:
            if let cmd = item.shellCommand { runShell(cmd) }
            if fm.fileExists(atPath: item.path.path) {
                try? fm.removeItem(at: item.path)
            }
        case .deletePath:
            if fm.fileExists(atPath: item.path.path) {
                try? fm.removeItem(at: item.path)
            }
        case .deleteContents:
            if item.id == "claude-cache" {
                cleanPrefixedCaches(prefix: "Claude", in: item.path)
            } else if let children = try? fm.contentsOfDirectory(at: item.path, includingPropertiesForKeys: nil) {
                for child in children {
                    try? fm.removeItem(at: child)
                }
            }
        }

        let after = measure(item).size
        return max(0, before - after)
    }

    nonisolated private static func cleanPrefixedCaches(prefix: String, in cachesURL: URL) {
        let fm = FileManager.default
        guard let children = try? fm.contentsOfDirectory(at: cachesURL, includingPropertiesForKeys: nil) else { return }
        for child in children where child.lastPathComponent.localizedCaseInsensitiveContains(prefix) {
            try? fm.removeItem(at: child)
        }
    }

    nonisolated private static func runShell(_ command: String) {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/bin/zsh")
        task.arguments = ["-lc", command]
        task.standardOutput = Pipe()
        task.standardError = Pipe()
        try? task.run()
        task.waitUntilExit()
    }
}
