import Foundation

struct NodeModuleHit: Identifiable, Hashable {
    let id: String
    let url: URL
    let sizeBytes: Int64
    var isSelected: Bool = false

    var name: String { url.deletingLastPathComponent().lastPathComponent }
    var path: String { url.path }

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file)
    }
}

@MainActor
final class NodeModulesFinder: ObservableObject {
    @Published var hits: [NodeModuleHit] = []
    @Published var isScanning = false
    @Published var status = ""
    @Published var lastFreed: Int64 = 0

    var selectedBytes: Int64 {
        hits.filter(\.isSelected).reduce(0) { $0 + $1.sizeBytes }
    }

    var selectedCount: Int {
        hits.filter(\.isSelected).count
    }

    func scan(roots: [String], minSizeMB: Int) async {
        isScanning = true
        status = L10n.t("modules.scanning")
        hits = []

        let minBytes = Int64(minSizeMB) * 1_024 * 1_024
        let expanded = roots
            .map { ($0 as NSString).expandingTildeInPath }
            .filter { FileManager.default.fileExists(atPath: $0) }

        let found = await Task.detached(priority: .userInitiated) {
            Self.findNodeModules(roots: expanded, minBytes: minBytes)
        }.value

        hits = found.sorted { $0.sizeBytes > $1.sizeBytes }
        isScanning = false
        status = hits.isEmpty ? L10n.t("modules.empty") : "\(hits.count)"
    }

    func toggle(_ id: String) {
        guard let i = hits.firstIndex(where: { $0.id == id }) else { return }
        hits[i].isSelected.toggle()
    }

    func selectAll(_ on: Bool) {
        for i in hits.indices { hits[i].isSelected = on }
    }

    func deleteSelected(dryRun: Bool) async -> Int64 {
        let targets = hits.filter(\.isSelected)
        guard !targets.isEmpty else { return 0 }
        var freed: Int64 = 0
        if dryRun {
            freed = targets.reduce(0) { $0 + $1.sizeBytes }
        } else {
            let fm = FileManager.default
            for hit in targets {
                try? fm.removeItem(at: hit.url)
                freed += hit.sizeBytes
            }
            hits.removeAll { hit in targets.contains(where: { $0.id == hit.id }) }
        }
        lastFreed = freed
        return freed
    }

    nonisolated private static func findNodeModules(roots: [String], minBytes: Int64) -> [NodeModuleHit] {
        var results: [NodeModuleHit] = []
        let fm = FileManager.default

        for root in roots {
            let rootURL = URL(fileURLWithPath: root)
            guard let enumerator = fm.enumerator(
                at: rootURL,
                includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey],
                options: [.skipsHiddenFiles]
            ) else { continue }

            // Cap work
            var visited = 0
            let maxVisit = 80_000

            while let item = enumerator.nextObject() as? URL {
                visited += 1
                if visited > maxVisit { break }

                let name = item.lastPathComponent
                guard name == "node_modules" else { continue }

                // Skip nested node_modules inside another node_modules
                let path = item.path
                if path.components(separatedBy: "/node_modules/").count > 1,
                   !path.hasSuffix("/node_modules") {
                    enumerator.skipDescendants()
                    continue
                }
                // If path contains node_modules more than once as intermediate
                let parts = path.split(separator: "/")
                let nmCount = parts.filter { $0 == "node_modules" }.count
                if nmCount > 1 {
                    enumerator.skipDescendants()
                    continue
                }

                enumerator.skipDescendants()

                let size = directorySize(at: item)
                if size >= minBytes {
                    results.append(NodeModuleHit(
                        id: path,
                        url: item,
                        sizeBytes: size,
                        isSelected: false
                    ))
                }
            }
        }
        return results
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
}
