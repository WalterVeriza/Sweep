import SwiftUI
import AppKit

enum SweepTab: String, CaseIterable {
    case clean, tools, modules, history, settings

    @MainActor
    var title: String {
        switch self {
        case .clean: return L10n.t("tab.clean")
        case .tools: return L10n.t("tab.tools")
        case .modules: return L10n.t("tab.modules")
        case .history: return L10n.t("tab.history")
        case .settings: return L10n.t("tab.settings")
        }
    }

    var icon: String {
        switch self {
        case .clean: return "trash"
        case .tools: return "wrench.and.screwdriver"
        case .modules: return "folder.fill.badge.gearshape"
        case .history: return "clock.arrow.circlepath"
        case .settings: return "gearshape"
        }
    }
}

struct PopoverView: View {
    @ObservedObject var scanner: CacheScanner
    @ObservedObject var settings: AppSettings
    @StateObject private var modules = NodeModulesFinder()
    @StateObject private var updates = UpdateChecker()
    var onMenuBarUpdate: ((String) -> Void)?
    var onQuit: (() -> Void)?

    @State private var tab: SweepTab = .clean
    @State private var confirmClean = false
    @State private var confirmModules = false
    @State private var expandedDisclaimerId: String?
    @State private var portText = "3000"
    @State private var toolsMessage = ""
    @State private var launchAtLogin = LoginItemManager.isEnabled
    @State private var loginError: String?
    @State private var customName = ""
    @State private var customPath = ""
    @State private var showExcluded = false
    @State private var searchText = ""
    @State private var modulesMessage = ""
    @State private var versionTapCount = 0
    @State private var showAuthorReveal = false

    /// Forces body recompute when language changes
    private var langTick: Int { settings.localeEpoch }

    var body: some View {
        ZStack {
            background
            VStack(spacing: 0) {
                header
                tabPicker.padding(.horizontal, 12).padding(.bottom, 8)

                switch tab {
                case .clean: cleanTab
                case .tools: toolsContent
                case .modules: modulesContent
                case .history: historyContent
                case .settings: settingsContent
                }
            }
        }
        .frame(width: 430, height: 620)
        .id(langTick) // full refresh on language switch
        .onAppear {
            Task {
                await scanner.scanAll()
                onMenuBarUpdate?(scanner.menuBarTitle)
            }
        }
        .onChange(of: scanner.menuBarTitle) { v in onMenuBarUpdate?(v) }
        .onChange(of: settings.showMenuBarSize) { _ in
            scanner.updateMenuBarTitle(); onMenuBarUpdate?(scanner.menuBarTitle)
        }
        .onChange(of: settings.autoScanMinutes) { _ in scanner.restartAutoScan() }
        .onChange(of: settings.nightCleanEnabled) { _ in scanner.restartNightClean() }
        .onChange(of: settings.nightCleanHour) { _ in scanner.restartNightClean() }
        .onChange(of: settings.language) { _ in
            scanner.refreshLocalizedStatus()
        }
        .alert(L10n.t("confirm.title"), isPresented: $confirmClean) {
            Button(L10n.t("btn.cancel"), role: .cancel) {}
            if settings.dryRun {
                Button(L10n.tf("btn.simulate", scanner.formattedSelected)) {
                    Task { await scanner.cleanSelected(); onMenuBarUpdate?(scanner.menuBarTitle) }
                }
            } else {
                Button(
                    scanner.hasRiskySelection ? L10n.t("btn.understand") : L10n.tf("btn.clean", scanner.formattedSelected),
                    role: .destructive
                ) {
                    Task { await scanner.cleanSelected(); onMenuBarUpdate?(scanner.menuBarTitle) }
                }
            }
        } message: {
            Text(scanner.confirmMessage)
        }
        .alert(L10n.t("modules.title"), isPresented: $confirmModules) {
            Button(L10n.t("btn.cancel"), role: .cancel) {}
            Button(L10n.t("btn.delete_selected_modules"), role: .destructive) {
                Task {
                    let count = modules.selectedCount
                    let freed = await modules.deleteSelected(dryRun: settings.dryRun)
                    let amount = ByteCountFormatter.string(fromByteCount: freed, countStyle: .file)
                    modulesMessage = L10n.tf("modules.deleted", count, amount)
                    if freed > 0 {
                        settings.recordClean(freed: freed, itemNames: ["node_modules"], dryRun: settings.dryRun)
                    }
                }
            }
        } message: {
            Text(L10n.t("modules.confirm"))
        }
    }

    private var background: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.06, green: 0.07, blue: 0.12), Color(red: 0.08, green: 0.09, blue: 0.16)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
            Circle().fill(Color(red: 0.45, green: 0.35, blue: 1.0).opacity(0.18))
                .frame(width: 220, height: 220).blur(radius: 60).offset(x: 130, y: -170)
            Circle().fill(Color(red: 0.2, green: 0.85, blue: 0.75).opacity(0.12))
                .frame(width: 180, height: 180).blur(radius: 50).offset(x: -110, y: 220)
        }.ignoresSafeArea()
    }

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(LinearGradient(
                        colors: [Color(red: 0.55, green: 0.4, blue: 1.0), Color(red: 0.25, green: 0.8, blue: 0.85)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    ))
                    .frame(width: 36, height: 36)
                    .shadow(color: Color(red: 0.45, green: 0.4, blue: 1).opacity(0.45), radius: 10, y: 4)
                Image(systemName: "sparkles").font(.system(size: 16, weight: .semibold)).foregroundStyle(.white)
            }
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(L10n.t("app.name"))
                        .font(.system(size: 16, weight: .semibold, design: .rounded)).foregroundStyle(.white)
                    if settings.dryRun {
                        Text(L10n.t("dry_badge"))
                            .font(.system(size: 9, weight: .bold, design: .rounded))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 5).padding(.vertical, 2)
                            .background(Color.yellow.opacity(0.9), in: Capsule())
                    }
                }
                Text(scanner.statusMessage)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.55)).lineLimit(1)
            }
            Spacer()
            if tab == .clean {
                Button {
                    Task { await scanner.scanAll(); onMenuBarUpdate?(scanner.menuBarTitle) }
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.8))
                        .frame(width: 28, height: 28)
                        .background(Color.white.opacity(0.08), in: Circle())
                }
                .buttonStyle(.plain)
                .disabled(scanner.isScanning || scanner.isCleaning)
            }
        }
        .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 8)
    }

    private var tabPicker: some View {
        HStack(spacing: 2) {
            ForEach(SweepTab.allCases, id: \.self) { t in
                Button {
                    withAnimation(.easeInOut(duration: 0.12)) { tab = t }
                } label: {
                    VStack(spacing: 2) {
                        Image(systemName: t.icon).font(.system(size: 10, weight: .semibold))
                        Text(t.title).font(.system(size: 8, weight: .semibold, design: .rounded)).lineLimit(1)
                    }
                    .foregroundStyle(tab == t ? .white : .white.opacity(0.4))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 8).fill(tab == t ? Color.white.opacity(0.12) : Color.clear))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 10))
    }

    // MARK: Clean

    private var cleanTab: some View {
        VStack(spacing: 0) {
            diskBar.padding(.horizontal, 14).padding(.bottom, 6)
            if scanner.lowDiskWarning {
                HStack(spacing: 8) {
                    Image(systemName: "externaldrive.badge.exclamationmark").foregroundStyle(.orange)
                    Text(L10n.tf("disk.low", Int(settings.lowDiskThresholdGB)))
                        .font(.system(size: 10, weight: .semibold, design: .rounded)).foregroundStyle(.orange.opacity(0.9))
                    Spacer()
                }
                .padding(8).background(Color.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
                .padding(.horizontal, 14).padding(.bottom, 6)
            }
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "lock.shield.fill").foregroundStyle(Color(red: 1, green: 0.75, blue: 0.3)).font(.system(size: 12))
                Text(L10n.t("banner.risk"))
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.55)).fixedSize(horizontal: false, vertical: true)
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 10).fill(Color(red: 1, green: 0.75, blue: 0.25).opacity(0.08))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(red: 1, green: 0.75, blue: 0.25).opacity(0.2), lineWidth: 1))
            )
            .padding(.horizontal, 14).padding(.bottom, 6)

            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(.white.opacity(0.35)).font(.system(size: 11))
                TextField(L10n.t("banner.filter"), text: $searchText)
                    .textFieldStyle(.plain).font(.system(size: 12, design: .rounded)).foregroundStyle(.white)
            }
            .padding(8).background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 10))
            .padding(.horizontal, 14).padding(.bottom, 4)

            Toggle(isOn: $showExcluded) {
                Text(L10n.t("banner.show_excluded"))
                    .font(.system(size: 10, weight: .medium, design: .rounded)).foregroundStyle(.white.opacity(0.45))
            }
            .toggleStyle(.switch).controlSize(.mini)
            .padding(.horizontal, 16).padding(.bottom, 4)

            Divider().overlay(Color.white.opacity(0.08))
            list
            cleanFooter
        }
    }

    private var diskBar: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(L10n.t("disk.space")).font(.system(size: 11, weight: .medium, design: .rounded)).foregroundStyle(.white.opacity(0.5))
                Spacer()
                Text(L10n.tf("disk.free", scanner.freeDiskFormatted))
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(scanner.lowDiskWarning ? Color.orange : .white.opacity(0.85))
            }
            GeometryReader { geo in
                let usedRatio: CGFloat = {
                    guard scanner.totalDiskBytes > 0 else { return 0.5 }
                    let used = Double(scanner.totalDiskBytes - scanner.freeDiskBytes)
                    return CGFloat(min(1, max(0, used / Double(scanner.totalDiskBytes))))
                }()
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.08))
                    Capsule().fill(LinearGradient(
                        colors: scanner.lowDiskWarning
                            ? [Color.orange, Color.red.opacity(0.8)]
                            : [Color(red: 0.45, green: 0.4, blue: 1.0), Color(red: 0.3, green: 0.85, blue: 0.75)],
                        startPoint: .leading, endPoint: .trailing
                    )).frame(width: max(8, geo.size.width * usedRatio))
                }
            }.frame(height: 6)
            HStack {
                Label(scanner.formattedReclaimable, systemImage: "arrow.down.circle")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(Color(red: 0.4, green: 0.9, blue: 0.75))
                Text(L10n.t("disk.reclaimable"))
                    .font(.system(size: 10, design: .rounded)).foregroundStyle(.white.opacity(0.35))
                Text(L10n.tf("disk.scan", scanner.lastScanFormatted))
                    .font(.system(size: 10, design: .rounded)).foregroundStyle(.white.opacity(0.3))
                Spacer()
                Text("Σ \(settings.totalFreedFormatted)")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.4))
                    .help(L10n.t("disk.lifetime_help"))
            }
        }
        .padding(12).background(cardBackground)
    }

    private var filteredItems: [CacheItem] {
        scanner.items.filter { item in
            if item.isExcluded { return showExcluded }
            guard item.exists && item.sizeBytes > 0 else { return false }
            if searchText.isEmpty { return true }
            let q = searchText.lowercased()
            return item.name.lowercased().contains(q)
                || item.localizedDetail.lowercased().contains(q)
                || item.category.localizedName.lowercased().contains(q)
        }
    }

    private var list: some View {
        ScrollView(showsIndicators: false) {
            LazyVStack(spacing: 6) {
                if scanner.isScanning && scanner.totalReclaimableBytes == 0 {
                    ForEach(0..<4, id: \.self) { _ in
                        RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.05)).frame(height: 52)
                    }
                } else {
                    ForEach(CacheCategory.allCases) { category in
                        let catItems = filteredItems.filter { $0.category == category }
                        if !catItems.isEmpty {
                            HStack(spacing: 6) {
                                Image(systemName: category.icon).font(.system(size: 10, weight: .semibold))
                                Text(category.localizedName.uppercased())
                                    .font(.system(size: 10, weight: .semibold, design: .rounded)).tracking(0.5)
                                Spacer()
                            }
                            .foregroundStyle(.white.opacity(0.35)).padding(.top, 6).padding(.horizontal, 4)
                            ForEach(catItems) { item in
                                CacheRow(
                                    item: item,
                                    isExpanded: expandedDisclaimerId == item.id,
                                    onToggle: { scanner.toggle(item.id) },
                                    onInfo: {
                                        withAnimation {
                                            expandedDisclaimerId = expandedDisclaimerId == item.id ? nil : item.id
                                        }
                                    },
                                    onExclude: { scanner.setExcluded(item.id, excluded: !item.isExcluded) }
                                )
                            }
                        }
                    }
                    if !scanner.isScanning && filteredItems.isEmpty {
                        VStack(spacing: 8) {
                            Image(systemName: "checkmark.seal.fill").font(.system(size: 28))
                                .foregroundStyle(Color(red: 0.35, green: 0.85, blue: 0.7))
                            Text(searchText.isEmpty ? L10n.t("empty.clean") : L10n.t("empty.no_results"))
                                .font(.system(size: 14, weight: .semibold, design: .rounded)).foregroundStyle(.white)
                        }.frame(maxWidth: .infinity).padding(.vertical, 32)
                    }
                }
            }.padding(.horizontal, 12).padding(.vertical, 8)
        }
    }

    private var cleanFooter: some View {
        VStack(spacing: 8) {
            Divider().overlay(Color.white.opacity(0.08))
            if scanner.hasRiskySelection {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Color.orange).font(.system(size: 10))
                    Text(L10n.t("banner.risky_selection"))
                        .font(.system(size: 10, weight: .semibold, design: .rounded)).foregroundStyle(Color.orange.opacity(0.9))
                    Spacer()
                }.padding(.horizontal, 14)
            }
            HStack(spacing: 8) {
                Button { scanner.selectAll(true, includeRisky: false) } label: { chip(L10n.t("btn.safe")) }.buttonStyle(.plain)
                Button { scanner.selectAll(false) } label: { chip(L10n.t("btn.none")) }.buttonStyle(.plain)
                Spacer()
                Button { confirmClean = true } label: {
                    HStack(spacing: 6) {
                        if scanner.isCleaning {
                            ProgressView().controlSize(.small).scaleEffect(0.7)
                        } else {
                            Image(systemName: settings.dryRun ? "eye.fill" : (scanner.hasRiskySelection ? "exclamationmark.triangle.fill" : "trash.fill"))
                                .font(.system(size: 11, weight: .semibold))
                        }
                        Text(scanner.isCleaning ? "…" : (settings.dryRun
                             ? L10n.tf("btn.simulate", scanner.formattedSelected)
                             : L10n.tf("btn.clean", scanner.formattedSelected)))
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12).padding(.vertical, 9)
                    .background(cleanGrad, in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(scanner.totalSelectedBytes == 0 || scanner.isCleaning || scanner.isScanning)
            }
            .padding(.horizontal, 12).padding(.bottom, 12)
        }.background(Color.black.opacity(0.2))
    }

    private var cleanGrad: LinearGradient {
        if scanner.totalSelectedBytes == 0 {
            return LinearGradient(colors: [Color.white.opacity(0.12), Color.white.opacity(0.08)], startPoint: .leading, endPoint: .trailing)
        }
        if settings.dryRun {
            return LinearGradient(colors: [Color.yellow.opacity(0.7), Color.orange.opacity(0.7)], startPoint: .leading, endPoint: .trailing)
        }
        if scanner.hasRiskySelection {
            return LinearGradient(colors: [Color(red: 0.9, green: 0.45, blue: 0.2), Color(red: 0.85, green: 0.3, blue: 0.35)], startPoint: .leading, endPoint: .trailing)
        }
        return accentGradient
    }

    private func chip(_ t: String) -> some View {
        Text(t).font(.system(size: 11, weight: .medium, design: .rounded)).foregroundStyle(.white.opacity(0.6))
            .padding(.horizontal, 10).padding(.vertical, 6).background(Color.white.opacity(0.06), in: Capsule())
    }

    // MARK: Tools

    private var toolsContent: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 12) {
                toolCard(L10n.t("tools.kill.title"), L10n.t("tools.kill.sub")) {
                    HStack(spacing: 8) {
                        TextField("3000", text: $portText)
                            .textFieldStyle(.plain).font(.system(size: 13, weight: .medium, design: .monospaced))
                            .foregroundStyle(.white).padding(8)
                            .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8)).frame(width: 90)
                        Button {
                            toolsMessage = QuickTools.killPort(Int(portText.trimmingCharacters(in: .whitespaces)) ?? 0)
                        } label: {
                            Text(L10n.t("btn.kill")).font(.system(size: 12, weight: .semibold, design: .rounded))
                                .foregroundStyle(.white).padding(.horizontal, 14).padding(.vertical, 8)
                                .background(accentGradient, in: Capsule())
                        }.buttonStyle(.plain)
                        Spacer()
                    }
                }
                toolCard(L10n.t("tools.paths.title"), L10n.t("tools.paths.sub")) {
                    VStack(spacing: 6) {
                        quickPath("Home", FileManager.default.homeDirectoryForCurrentUser)
                        quickPath("npm", FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".npm"))
                        quickPath("pnpm", FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/pnpm/store"))
                        quickPath("DerivedData", FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Developer/Xcode/DerivedData"))
                        quickPath("Sweep", FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Sweep"))
                    }
                }
                toolCard(L10n.t("tools.export.title"), L10n.t("tools.export.sub")) {
                    Button {
                        QuickTools.copyToClipboard(scanner.exportReport())
                        toolsMessage = L10n.t("tools.export.done")
                    } label: {
                        Text(L10n.t("btn.export")).font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white).padding(.horizontal, 14).padding(.vertical, 8)
                            .background(accentGradient, in: Capsule())
                    }.buttonStyle(.plain)
                }
                if !toolsMessage.isEmpty {
                    Text(toolsMessage).font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(Color(red: 0.4, green: 0.9, blue: 0.75))
                        .padding(10).frame(maxWidth: .infinity, alignment: .leading).background(cardBackground)
                }
            }.padding(14)
        }
    }

    private func quickPath(_ name: String, _ url: URL) -> some View {
        HStack {
            Text(name).font(.system(size: 12, weight: .medium, design: .rounded)).foregroundStyle(.white.opacity(0.85))
            Spacer()
            Button {
                QuickTools.copyToClipboard(url.path)
                toolsMessage = L10n.tf("tools.copied", url.path)
            } label: {
                Image(systemName: "doc.on.doc").font(.system(size: 11)).foregroundStyle(.white.opacity(0.6))
                    .frame(width: 28, height: 28).background(Color.white.opacity(0.08), in: Circle())
            }.buttonStyle(.plain)
            Button { QuickTools.openInFinder(url) } label: {
                Image(systemName: "folder").font(.system(size: 11)).foregroundStyle(.white.opacity(0.6))
                    .frame(width: 28, height: 28).background(Color.white.opacity(0.08), in: Circle())
            }.buttonStyle(.plain)
            Button {
                QuickTools.openTerminal(at: url)
                toolsMessage = L10n.tf("tools.terminal", name)
            } label: {
                Image(systemName: "terminal").font(.system(size: 11)).foregroundStyle(.white.opacity(0.6))
                    .frame(width: 28, height: 28).background(Color.white.opacity(0.08), in: Circle())
            }.buttonStyle(.plain)
        }
    }

    // MARK: Modules

    private var modulesContent: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                Text(L10n.t("modules.title"))
                    .font(.system(size: 14, weight: .semibold, design: .rounded)).foregroundStyle(.white)
                Text(L10n.t("modules.sub"))
                    .font(.system(size: 11, design: .rounded)).foregroundStyle(.white.opacity(0.45))
                Text(L10n.t("modules.hint"))
                    .font(.system(size: 10, design: .rounded)).foregroundStyle(.white.opacity(0.35))
                HStack {
                    Button {
                        Task {
                            await modules.scan(roots: settings.moduleRootsList, minSizeMB: settings.moduleMinSizeMB)
                        }
                    } label: {
                        HStack {
                            if modules.isScanning { ProgressView().controlSize(.small).scaleEffect(0.7) }
                            Text(L10n.t("btn.scan_modules"))
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                        }
                        .foregroundStyle(.white).padding(.horizontal, 14).padding(.vertical, 8)
                        .background(accentGradient, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(modules.isScanning)

                    if modules.selectedCount > 0 {
                        Text(L10n.tf("modules.selected", modules.selectedCount,
                                     ByteCountFormatter.string(fromByteCount: modules.selectedBytes, countStyle: .file)))
                            .font(.system(size: 10, design: .rounded)).foregroundStyle(.white.opacity(0.5))
                    }
                    Spacer()
                }
            }
            .padding(14)

            if modules.hits.isEmpty && !modules.isScanning {
                Spacer()
                Text(modules.status.isEmpty ? L10n.t("modules.empty") : modules.status)
                    .font(.system(size: 13, design: .rounded)).foregroundStyle(.white.opacity(0.4))
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(modules.hits) { hit in
                            Button { modules.toggle(hit.id) } label: {
                                HStack {
                                    Image(systemName: hit.isSelected ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(hit.isSelected ? Color(red: 0.55, green: 0.5, blue: 1) : .white.opacity(0.3))
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(hit.name).font(.system(size: 12, weight: .medium, design: .rounded)).foregroundStyle(.white)
                                        Text(hit.path).font(.system(size: 9, design: .rounded)).foregroundStyle(.white.opacity(0.35)).lineLimit(1)
                                    }
                                    Spacer()
                                    Text(hit.formattedSize)
                                        .font(.system(size: 11, weight: .semibold, design: .monospaced)).foregroundStyle(.white.opacity(0.7))
                                    Button {
                                        QuickTools.openInFinder(hit.url)
                                    } label: {
                                        Image(systemName: "folder").font(.system(size: 10)).foregroundStyle(.white.opacity(0.4))
                                    }.buttonStyle(.plain)
                                }
                                .padding(10).background(cardBackground)
                            }.buttonStyle(.plain)
                        }
                    }.padding(.horizontal, 14)
                }
            }

            if !modulesMessage.isEmpty {
                Text(modulesMessage).font(.system(size: 11, design: .rounded))
                    .foregroundStyle(Color(red: 0.4, green: 0.9, blue: 0.75)).padding(.horizontal, 14)
            }

            HStack {
                Button { modules.selectAll(true) } label: { chip("All") }
                    .buttonStyle(.plain)
                Button { modules.selectAll(false) } label: { chip(L10n.t("btn.none")) }.buttonStyle(.plain)
                Spacer()
                Button { confirmModules = true } label: {
                    Text(L10n.t("btn.delete_selected_modules"))
                        .font(.system(size: 12, weight: .semibold, design: .rounded)).foregroundStyle(.white)
                        .padding(.horizontal, 14).padding(.vertical, 9)
                        .background(
                            modules.selectedCount > 0
                                ? LinearGradient(colors: [Color.orange, Color.red.opacity(0.8)], startPoint: .leading, endPoint: .trailing)
                                : LinearGradient(colors: [Color.white.opacity(0.12), Color.white.opacity(0.08)], startPoint: .leading, endPoint: .trailing),
                            in: Capsule()
                        )
                }
                .buttonStyle(.plain)
                .disabled(modules.selectedCount == 0)
            }
            .padding(14)
            .background(Color.black.opacity(0.2))
        }
    }

    // MARK: History

    private var historyContent: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.t("history.total")).font(.system(size: 11, weight: .medium, design: .rounded)).foregroundStyle(.white.opacity(0.45))
                    Text(settings.totalFreedFormatted).font(.system(size: 22, weight: .bold, design: .rounded)).foregroundStyle(.white)
                }
                Spacer()
                if !settings.history.isEmpty {
                    Button { settings.history = [] } label: {
                        Text(L10n.t("btn.clear")).font(.system(size: 11, weight: .medium, design: .rounded)).foregroundStyle(.white.opacity(0.5))
                    }.buttonStyle(.plain)
                }
            }.padding(16)

            if settings.history.isEmpty {
                Spacer()
                Text(L10n.t("empty.history")).font(.system(size: 13, design: .rounded)).foregroundStyle(.white.opacity(0.4))
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(settings.history) { record in
                            HStack(alignment: .top) {
                                VStack(alignment: .leading, spacing: 3) {
                                    HStack {
                                        Text(record.formattedFreed)
                                            .font(.system(size: 13, weight: .semibold, design: .monospaced))
                                            .foregroundStyle(record.wasDryRun ? Color.yellow : Color(red: 0.4, green: 0.9, blue: 0.75))
                                        if record.wasDryRun {
                                            Text(L10n.t("dry_label")).font(.system(size: 9, weight: .bold)).foregroundStyle(.black)
                                                .padding(.horizontal, 5).padding(.vertical, 1)
                                                .background(Color.yellow.opacity(0.85), in: Capsule())
                                        }
                                    }
                                    Text(record.itemNames.joined(separator: ", "))
                                        .font(.system(size: 10, design: .rounded)).foregroundStyle(.white.opacity(0.45)).lineLimit(2)
                                }
                                Spacer()
                                Text(record.formattedDate).font(.system(size: 10, design: .rounded)).foregroundStyle(.white.opacity(0.35))
                            }
                            .padding(12).background(cardBackground)
                        }
                    }.padding(.horizontal, 16).padding(.bottom, 16)
                }
            }
        }
    }

    // MARK: Settings

    private var settingsContent: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 12) {
                settingsCard(L10n.t("lang.section")) {
                    Picker(selection: $settings.language) {
                        Text(L10n.t("lang.system")).tag(AppLanguage.system)
                        Text("Français").tag(AppLanguage.french)
                        Text("English").tag(AppLanguage.english)
                    } label: {
                        settingLabel(L10n.t("lang.picker"), L10n.t("lang.picker.sub"))
                    }
                    .pickerStyle(.menu).tint(.white)
                }

                settingsCard(L10n.t("settings.security")) {
                    Toggle(isOn: $settings.dryRun) { settingLabel(L10n.t("settings.dry"), L10n.t("settings.dry.sub")) }.toggleStyle(.switch)
                    Toggle(isOn: $settings.protectPnpm) { settingLabel(L10n.t("settings.pnpm"), L10n.t("settings.pnpm.sub")) }.toggleStyle(.switch)
                    Toggle(isOn: $settings.onlySafeOnSelectAll) { settingLabel(L10n.t("settings.safe_only"), L10n.t("settings.safe_only.sub")) }.toggleStyle(.switch)
                }

                settingsCard(L10n.t("settings.scan")) {
                    Picker(selection: $settings.autoScanMinutes) {
                        Text(L10n.t("settings.off")).tag(0)
                        Text(L10n.t("settings.15m")).tag(15)
                        Text(L10n.t("settings.30m")).tag(30)
                        Text(L10n.t("settings.1h")).tag(60)
                        Text(L10n.t("settings.2h")).tag(120)
                    } label: {
                        settingLabel(L10n.t("settings.interval"), L10n.t("settings.interval.sub"))
                    }.pickerStyle(.menu).tint(.white)
                }

                settingsCard(L10n.t("settings.night")) {
                    Toggle(isOn: $settings.nightCleanEnabled) {
                        settingLabel(L10n.t("settings.night.enable"), L10n.t("settings.night.sub"))
                    }.toggleStyle(.switch)
                    HStack {
                        Text(L10n.t("settings.night.hour"))
                            .font(.system(size: 12, weight: .medium, design: .rounded)).foregroundStyle(.white)
                        Spacer()
                        Picker("", selection: $settings.nightCleanHour) {
                            ForEach([0, 1, 2, 3, 4, 22, 23], id: \.self) { h in
                                Text(String(format: "%02d:00", h)).tag(h)
                            }
                        }.labelsHidden().tint(.white)
                    }
                }

                settingsCard(L10n.t("settings.menubar")) {
                    Toggle(isOn: $settings.showMenuBarSize) { settingLabel(L10n.t("settings.show_size"), L10n.t("settings.show_size.sub")) }.toggleStyle(.switch)
                    Toggle(isOn: $settings.notifyOnClean) { settingLabel(L10n.t("settings.notify_clean"), "") }.toggleStyle(.switch)
                    Toggle(isOn: $settings.notifyLowDisk) { settingLabel(L10n.t("settings.notify_disk"), "") }.toggleStyle(.switch)
                    HStack {
                        settingLabel(L10n.t("settings.threshold"), L10n.tf("settings.threshold.sub", Int(settings.lowDiskThresholdGB)))
                        Spacer()
                        Slider(value: $settings.lowDiskThresholdGB, in: 5...50, step: 5).frame(width: 110)
                    }
                }

                settingsCard(L10n.t("settings.modules")) {
                    Text(L10n.t("settings.modules.roots"))
                        .font(.system(size: 11, design: .rounded)).foregroundStyle(.white.opacity(0.5))
                    TextEditor(text: $settings.moduleScanRoots)
                        .font(.system(size: 11, design: .monospaced))
                        .frame(height: 70)
                        .scrollContentBackground(.hidden)
                        .padding(6)
                        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
                        .foregroundStyle(.white)
                    HStack {
                        Text(L10n.t("settings.modules.min"))
                            .font(.system(size: 12, weight: .medium, design: .rounded)).foregroundStyle(.white)
                        Spacer()
                        Stepper("\(settings.moduleMinSizeMB) MB", value: $settings.moduleMinSizeMB, in: 20...2000, step: 20)
                            .foregroundStyle(.white.opacity(0.7))
                    }
                }

                settingsCard(L10n.t("settings.startup")) {
                    Toggle(isOn: $launchAtLogin) {
                        settingLabel(L10n.t("settings.login"), L10n.t("settings.login.sub"))
                    }
                    .toggleStyle(.switch)
                    .onChange(of: launchAtLogin) { enabled in
                        loginError = LoginItemManager.setEnabled(enabled)
                        launchAtLogin = LoginItemManager.isEnabled
                    }
                    if let loginError {
                        Text(loginError).font(.system(size: 10)).foregroundStyle(.red.opacity(0.8))
                    }
                }

                settingsCard(L10n.t("settings.custom")) {
                    TextField(L10n.t("settings.name"), text: $customName)
                        .textFieldStyle(.plain).padding(8)
                        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8)).foregroundStyle(.white)
                    TextField(L10n.t("settings.path"), text: $customPath)
                        .textFieldStyle(.plain).padding(8)
                        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8)).foregroundStyle(.white)
                    Button {
                        guard !customName.isEmpty, !customPath.isEmpty else { return }
                        settings.addCustomPath(name: customName, path: customPath)
                        customName = ""; customPath = ""
                        scanner.reloadCatalogPreservingState()
                        Task { await scanner.scanAll() }
                    } label: {
                        Text(L10n.t("btn.add")).font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white).padding(.horizontal, 14).padding(.vertical, 8)
                            .background(accentGradient, in: Capsule())
                    }.buttonStyle(.plain)
                    ForEach(settings.customPaths) { entry in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(entry.name).font(.system(size: 12, weight: .medium)).foregroundStyle(.white)
                                Text(entry.path).font(.system(size: 10)).foregroundStyle(.white.opacity(0.4)).lineLimit(1)
                            }
                            Spacer()
                            Button {
                                settings.removeCustomPath(entry.id)
                                scanner.reloadCatalogPreservingState()
                            } label: {
                                Image(systemName: "trash").foregroundStyle(.red.opacity(0.7))
                            }.buttonStyle(.plain)
                        }
                    }
                }

                settingsCard(L10n.t("settings.legend")) {
                    legend(.safe, L10n.t("risk.safe.desc"))
                    legend(.caution, L10n.t("risk.caution.desc"))
                    legend(.danger, L10n.t("risk.danger.desc"))
                    Text(L10n.t("risk.pnpm.note"))
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.5)).padding(.top, 4)
                }

                settingsCard(L10n.t("settings.updates")) {
                    Button {
                        versionTapCount += 1
                        if versionTapCount >= 5 {
                            showAuthorReveal = true
                            versionTapCount = 0
                        }
                    } label: {
                        HStack {
                            Text(L10n.tf("settings.version", AppVersion.display))
                                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.7))
                            Spacer()
                            Text(Authorship.shortCredit)
                                .font(.system(size: 10, weight: .medium, design: .rounded))
                                .foregroundStyle(.white.opacity(0.28))
                        }
                    }
                    .buttonStyle(.plain)
                    .help(L10n.t("app.credit.hint"))

                    if showAuthorReveal {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(Authorship.origin)
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .foregroundStyle(.white.opacity(0.85))
                            Text(Authorship.copyrightLine)
                                .font(.system(size: 10, design: .rounded))
                                .foregroundStyle(.white.opacity(0.45))
                            Text(Authorship.binaryMarker)
                                .font(.system(size: 8, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.22))
                                .lineLimit(2)
                        }
                        .padding(8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
                    }

                    TextField("owner/repo", text: $settings.updateSource)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12, design: .monospaced))
                        .padding(8)
                        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
                        .foregroundStyle(.white)
                    Text(L10n.t("settings.update_source.sub"))
                        .font(.system(size: 10, design: .rounded)).foregroundStyle(.white.opacity(0.4))

                    Toggle(isOn: $settings.autoCheckUpdates) {
                        settingLabel(L10n.t("settings.auto_update_check"), L10n.t("settings.auto_update_check.sub"))
                    }.toggleStyle(.switch)

                    Button {
                        Task {
                            if settings.updateSource.trimmingCharacters(in: .whitespaces).isEmpty {
                                updates.lastError = L10n.t("update.none_configured")
                                updates.lastResult = nil
                            } else {
                                await updates.check(source: settings.updateSource)
                            }
                        }
                    } label: {
                        HStack(spacing: 8) {
                            if updates.isChecking {
                                ProgressView().controlSize(.small).scaleEffect(0.7)
                                Text(L10n.t("update.checking"))
                            } else {
                                Image(systemName: "arrow.triangle.2.circlepath")
                                Text(L10n.t("settings.check_update"))
                            }
                        }
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .background(accentGradient, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(updates.isChecking)

                    if let result = updates.lastResult {
                        if result.isUpdateAvailable {
                            Text(L10n.tf("update.available", AppVersion.display, result.latestVersion))
                                .font(.system(size: 11, weight: .medium, design: .rounded))
                                .foregroundStyle(Color.orange)
                            Button {
                                QuickTools.openURL(result.releaseURL)
                            } label: {
                                Text(L10n.t("update.open"))
                                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 12).padding(.vertical, 6)
                                    .background(Color.orange.opacity(0.8), in: Capsule())
                            }.buttonStyle(.plain)
                        } else {
                            Text(L10n.tf("update.latest", AppVersion.display))
                                .font(.system(size: 11, design: .rounded))
                                .foregroundStyle(Color(red: 0.4, green: 0.9, blue: 0.75))
                        }
                    } else if let err = updates.lastError {
                        Text(L10n.tf("update.error", err))
                            .font(.system(size: 10, design: .rounded))
                            .foregroundStyle(.red.opacity(0.85))
                    }

                    Text(L10n.t("update.sparkle_note"))
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.4))
                        .padding(.top, 2)
                }

                Button { onQuit?() } label: {
                    HStack {
                        Image(systemName: "power")
                        Text(L10n.t("btn.quit"))
                    }
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.7))
                    .frame(maxWidth: .infinity).padding(.vertical, 10)
                    .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
                }.buttonStyle(.plain)

                VStack(spacing: 2) {
                    Text(L10n.t("app.tagline"))
                        .font(.system(size: 10, design: .rounded)).foregroundStyle(.white.opacity(0.32))
                    Text(Authorship.copyrightLine)
                        .font(.system(size: 9, design: .rounded)).foregroundStyle(.white.opacity(0.18))
                }
                .frame(maxWidth: .infinity).padding(.bottom, 8)
            }.padding(14)
        }
    }

    private func settingsCard<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.system(size: 11, weight: .semibold, design: .rounded)).foregroundStyle(.white.opacity(0.4))
            content()
        }.padding(12).background(cardBackground)
    }

    private func settingLabel(_ title: String, _ subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 12, weight: .medium, design: .rounded)).foregroundStyle(.white)
            if !subtitle.isEmpty {
                Text(subtitle).font(.system(size: 10, design: .rounded)).foregroundStyle(.white.opacity(0.4))
            }
        }
    }

    private func legend(_ risk: CacheRisk, _ text: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: risk.icon).foregroundStyle(risk.color).font(.system(size: 11))
            Text("\(risk.label) — \(text)").font(.system(size: 11, design: .rounded)).foregroundStyle(.white.opacity(0.7))
        }
    }

    private func toolCard<Content: View>(_ title: String, _ subtitle: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13, weight: .semibold, design: .rounded)).foregroundStyle(.white)
                Text(subtitle).font(.system(size: 10, design: .rounded)).foregroundStyle(.white.opacity(0.4))
            }
            content()
        }.padding(12).background(cardBackground)
    }

    private var cardBackground: some View {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
            .fill(Color.white.opacity(0.05))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.white.opacity(0.08), lineWidth: 1))
    }

    private var accentGradient: LinearGradient {
        LinearGradient(
            colors: [Color(red: 0.55, green: 0.35, blue: 1.0), Color(red: 0.25, green: 0.75, blue: 0.85)],
            startPoint: .leading, endPoint: .trailing
        )
    }
}

// MARK: - Row

struct CacheRow: View {
    let item: CacheItem
    let isExpanded: Bool
    let onToggle: () -> Void
    let onInfo: () -> Void
    let onExclude: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Button(action: onToggle) {
                    HStack(spacing: 10) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(item.isExcluded ? Color.white.opacity(0.04)
                                      : (item.isSelected ? item.risk.color.opacity(0.2) : Color.white.opacity(0.06)))
                                .frame(width: 28, height: 28)
                            Image(systemName: item.isExcluded ? "eye.slash" : (item.isSelected ? "checkmark.circle.fill" : "circle"))
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(item.isExcluded ? Color.white.opacity(0.25)
                                                 : (item.isSelected ? item.risk.color : Color.white.opacity(0.3)))
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 5) {
                                Text(item.name)
                                    .font(.system(size: 12, weight: .medium, design: .rounded))
                                    .foregroundStyle(item.isExcluded ? .white.opacity(0.35) : .white.opacity(0.92))
                                    .strikethrough(item.isExcluded)
                                if item.isRisky && !item.isExcluded {
                                    Image(systemName: item.risk.icon).font(.system(size: 9, weight: .bold)).foregroundStyle(item.risk.color)
                                }
                                if item.isCustom {
                                    Text(L10n.t("custom_badge")).font(.system(size: 8, weight: .bold))
                                        .foregroundStyle(.white.opacity(0.5))
                                        .padding(.horizontal, 4).padding(.vertical, 1)
                                        .background(Color.white.opacity(0.1), in: Capsule())
                                }
                            }
                            Text(item.localizedDetail)
                                .font(.system(size: 10, design: .rounded)).foregroundStyle(.white.opacity(0.35)).lineLimit(1)
                        }
                        Spacer(minLength: 4)
                        if !item.isExcluded {
                            Text(item.formattedSize)
                                .font(.system(size: 11, weight: .semibold, design: .monospaced)).foregroundStyle(.white.opacity(0.7))
                        }
                    }
                }
                .buttonStyle(.plain)
                .disabled(item.isExcluded)

                if item.localizedDisclaimer != nil {
                    Button(action: onInfo) {
                        Image(systemName: isExpanded ? "info.circle.fill" : "info.circle")
                            .font(.system(size: 12, weight: .semibold)).foregroundStyle(item.risk.color.opacity(0.9))
                    }
                    .buttonStyle(.plain)
                    .help(L10n.t("help.disclaimer"))
                }

                Button(action: onExclude) {
                    Image(systemName: item.isExcluded ? "eye" : "eye.slash")
                        .font(.system(size: 11, weight: .semibold)).foregroundStyle(.white.opacity(0.35))
                }
                .buttonStyle(.plain)
                .help(item.isExcluded ? L10n.t("help.include") : L10n.t("help.exclude"))
            }
            .padding(.horizontal, 10).padding(.vertical, 9)

            if isExpanded, let disclaimer = item.localizedDisclaimer {
                Text(disclaimer)
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.65))
                    .padding(.horizontal, 12).padding(.bottom, 10)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.white.opacity(item.isSelected && !item.isExcluded ? 0.07 : 0.035))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(item.isSelected && !item.isExcluded ? item.risk.color.opacity(0.4) : Color.white.opacity(0.05), lineWidth: 1)
                )
        )
        .opacity(item.isExcluded ? 0.65 : 1)
    }
}
