import SwiftUI
import AppKit

@main
struct SweepApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings { EmptyView() }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?
    private var popover: NSPopover?
    private var scanner: CacheScanner!
    private var eventMonitor: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        NotificationService.requestPermission()

        // Keep creator watermark in the linked binary (not dead-stripped)
        _ = Authorship.retainInBinary()

        let settings = AppSettings.shared
        scanner = CacheScanner(settings: settings)

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            button.image = NSImage(systemSymbolName: "sparkles", accessibilityDescription: "Sweep")
            button.image?.isTemplate = true
            button.imagePosition = .imageLeading
            button.toolTip = Authorship.aboutLine
            button.target = self
            button.action = #selector(statusItemClicked(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        statusItem = item

        let popover = NSPopover()
        popover.contentSize = NSSize(width: 430, height: 620)
        popover.behavior = .transient
        popover.animates = true
        popover.contentViewController = NSHostingController(
            rootView: PopoverView(
                scanner: scanner,
                settings: settings,
                onMenuBarUpdate: { [weak self] title in self?.updateMenuBarTitle(title) },
                onQuit: { [weak self] in self?.quit() }
            )
        )
        self.popover = popover

        Task {
            await scanner.scanAll()
            updateMenuBarTitle(scanner.menuBarTitle)

            // Free GitHub update check — no Apple Developer / no Sparkle install
            if settings.autoCheckUpdates,
               !settings.updateSource.trimmingCharacters(in: .whitespaces).isEmpty {
                let checker = UpdateChecker()
                await checker.checkIfNeeded(source: settings.updateSource)
                if let result = checker.lastResult, result.isUpdateAvailable {
                    NotificationService.notify(
                        title: "Sweep",
                        body: L10n.tf("update.available", AppVersion.display, result.latestVersion),
                        id: "sweep-update-\(result.latestVersion)"
                    )
                }
            }
        }
    }

    @objc private func statusItemClicked(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else {
            togglePopover()
            return
        }
        if event.type == .rightMouseUp {
            showContextMenu()
        } else {
            togglePopover()
        }
    }

    private func showContextMenu() {
        let menu = NSMenu()

        let scan = NSMenuItem(title: L10n.t("menu.scan"), action: #selector(scanNow), keyEquivalent: "r")
        scan.target = self
        menu.addItem(scan)

        let cleanSafe = NSMenuItem(title: L10n.t("menu.clean_safe"), action: #selector(cleanSafe), keyEquivalent: "")
        cleanSafe.target = self
        menu.addItem(cleanSafe)

        menu.addItem(.separator())

        let dry = NSMenuItem(
            title: AppSettings.shared.dryRun ? L10n.t("menu.dry_on") : L10n.t("menu.dry_off"),
            action: #selector(toggleDryRun),
            keyEquivalent: "d"
        )
        dry.target = self
        menu.addItem(dry)

        let langMenu = NSMenu()
        for lang in AppLanguage.allCases {
            let title: String = {
                switch lang {
                case .system: return L10n.t("lang.system")
                case .french: return "Français"
                case .english: return "English"
                }
            }()
            let item = NSMenuItem(title: title, action: #selector(setLanguage(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = lang.rawValue
            item.state = AppSettings.shared.language == lang ? .on : .off
            langMenu.addItem(item)
        }
        let langRoot = NSMenuItem(title: L10n.t("menu.language"), action: nil, keyEquivalent: "")
        langRoot.submenu = langMenu
        menu.addItem(langRoot)

        menu.addItem(.separator())

        let open = NSMenuItem(title: L10n.t("menu.open"), action: #selector(openPopover), keyEquivalent: "o")
        open.target = self
        menu.addItem(open)

        let quitItem = NSMenuItem(title: L10n.t("menu.quit"), action: #selector(quit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem?.menu = menu
        statusItem?.button?.performClick(nil)
        DispatchQueue.main.async { [weak self] in
            self?.statusItem?.menu = nil
        }
    }

    @objc private func setLanguage(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let lang = AppLanguage(rawValue: raw) else { return }
        AppSettings.shared.language = lang
        scanner.refreshLocalizedStatus()
        // Rebuild popover root so UI language refreshes
        if let popover {
            popover.contentViewController = NSHostingController(
                rootView: PopoverView(
                    scanner: scanner,
                    settings: AppSettings.shared,
                    onMenuBarUpdate: { [weak self] title in self?.updateMenuBarTitle(title) },
                    onQuit: { [weak self] in self?.quit() }
                )
            )
        }
    }

    @objc private func scanNow() {
        Task {
            await scanner.scanAll()
            updateMenuBarTitle(scanner.menuBarTitle)
        }
    }

    @objc private func cleanSafe() {
        Task {
            await scanner.cleanSafeOnly()
            updateMenuBarTitle(scanner.menuBarTitle)
        }
    }

    @objc private func toggleDryRun() {
        AppSettings.shared.dryRun.toggle()
    }

    @objc private func openPopover() {
        togglePopover(forceOpen: true)
    }

    @objc func quit() {
        NSApp.terminate(nil)
    }

    private func updateMenuBarTitle(_ title: String) {
        guard let button = statusItem?.button else { return }
        if title.isEmpty || !AppSettings.shared.showMenuBarSize {
            button.title = ""
        } else {
            button.title = " \(title)"
        }
    }

    private func togglePopover(forceOpen: Bool = false) {
        guard let button = statusItem?.button, let popover else { return }
        if popover.isShown && !forceOpen {
            popover.performClose(nil)
            removeMonitor()
        } else if !popover.isShown {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
            NSApp.activate(ignoringOtherApps: true)
            eventMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
                self?.popover?.performClose(nil)
                self?.removeMonitor()
            }
        }
    }

    private func removeMonitor() {
        if let eventMonitor {
            NSEvent.removeMonitor(eventMonitor)
            self.eventMonitor = nil
        }
    }

    @objc private func togglePopover() {
        togglePopover(forceOpen: false)
    }
}
