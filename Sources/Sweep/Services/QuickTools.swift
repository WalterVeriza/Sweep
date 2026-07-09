import AppKit
import Foundation

enum QuickTools {
    @MainActor
    @discardableResult
    static func killPort(_ port: Int) -> String {
        guard port > 0, port < 65536 else { return L10n.t("tools.port.invalid") }
        let find = shell("lsof -ti tcp:\(port) 2>/dev/null")
        let pids = find.output
            .split(whereSeparator: { $0.isWhitespace || $0.isNewline })
            .map(String.init)
            .filter { !$0.isEmpty }

        guard !pids.isEmpty else {
            return L10n.tf("tools.port.none", port)
        }

        let kill = shell("kill -9 \(pids.joined(separator: " ")) 2>/dev/null")
        if kill.status == 0 {
            return L10n.tf("tools.port.killed", port, pids.count)
        }
        return L10n.tf("tools.port.fail", port)
    }

    static func copyToClipboard(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    static func openInFinder(_ url: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    static func openTerminal(at url: URL) {
        let path = url.path.replacingOccurrences(of: "'", with: "'\\''")
        let script = """
        tell application "Terminal"
            activate
            do script "cd '\(path)'"
        end tell
        """
        var error: NSDictionary?
        if let appleScript = NSAppleScript(source: script) {
            appleScript.executeAndReturnError(&error)
        }
        if error != nil {
            NSWorkspace.shared.open(url)
        }
    }

    static func openURL(_ string: String) {
        guard let url = URL(string: string) else { return }
        NSWorkspace.shared.open(url)
    }

    struct ShellResult {
        let output: String
        let status: Int32
    }

    static func shell(_ command: String) -> ShellResult {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/bin/zsh")
        task.arguments = ["-lc", command]
        let out = Pipe()
        task.standardOutput = out
        task.standardError = Pipe()
        do {
            try task.run()
            task.waitUntilExit()
            let data = out.fileHandleForReading.readDataToEndOfFile()
            let text = String(data: data, encoding: .utf8) ?? ""
            return ShellResult(output: text.trimmingCharacters(in: .whitespacesAndNewlines), status: task.terminationStatus)
        } catch {
            return ShellResult(output: "", status: -1)
        }
    }
}
