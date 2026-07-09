import Foundation
import Combine

enum AppLanguage: String, CaseIterable, Identifiable {
    case system
    case french = "fr"
    case english = "en"

    var id: String { rawValue }

    func resolved() -> AppLanguage {
        if self != .system { return self }
        let code = Locale.preferredLanguages.first?.prefix(2).lowercased() ?? "en"
        return code == "fr" ? .french : .english
    }

    @MainActor
    var displayName: String {
        switch self {
        case .system: return L10n.t("lang.system")
        case .french: return "Français"
        case .english: return "English"
        }
    }
}

/// Lightweight bilingual strings (FR / EN). Call `L10n.t("key")`.
@MainActor
enum L10n {
    private static var lang: AppLanguage {
        AppSettings.shared.language.resolved()
    }

    static func t(_ key: String) -> String {
        let table = lang == .french ? fr : en
        return table[key] ?? en[key] ?? key
    }

    static func tf(_ key: String, _ args: CVarArg...) -> String {
        String(format: t(key), locale: lang == .french ? Locale(identifier: "fr_FR") : Locale(identifier: "en_US"), arguments: args)
    }

    // MARK: - English

    private static let en: [String: String] = [
        // General
        "app.name": "Sweep",
        "app.tagline": "Sweep · by Walter Veriza",
        "app.credit": "Created by Walter Veriza",
        "app.credit.hint": "Click version for credits",
        "lang.system": "System",
        "lang.section": "Language",
        "lang.picker": "App language",
        "lang.picker.sub": "UI switches instantly",
        "ready": "Ready",
        "scanning": "Scanning…",
        "cleaning": "Cleaning…",
        "simulating": "Simulating %@…",
        "cleaning_item": "Cleaning %@…",
        "nothing_to_clean": "Nothing to clean",
        "reclaimable": "%@ reclaimable",
        "freed": "+%@ freed",
        "dry_result": "Dry-run: %@",
        "nothing_removed": "Nothing removed",
        "dry_badge": "DRY",
        "custom_badge": "custom",
        "dry_label": "dry",

        // Tabs
        "tab.clean": "Clean",
        "tab.tools": "Tools",
        "tab.history": "History",
        "tab.settings": "Settings",
        "tab.modules": "Modules",

        // Disk
        "disk.space": "Disk space",
        "disk.free": "%@ free",
        "disk.reclaimable": "reclaimable",
        "disk.scan": "· scan %@",
        "disk.never": "Never",
        "disk.low": "Low disk space (< %d GB)",
        "disk.lifetime_help": "Lifetime total freed",

        // Banners
        "banner.risk": "pnpm protected (prune only). ⚠️/⛔ unchecked by default. Excluded items are skipped on scan.",
        "banner.risky_selection": "Risky selection — read the disclaimers",
        "banner.filter": "Filter…",
        "banner.show_excluded": "Show excluded",

        // Empty
        "empty.clean": "All clean",
        "empty.no_results": "No results",
        "empty.history": "No cleanups yet",

        // Buttons
        "btn.safe": "Safe",
        "btn.none": "None",
        "btn.clean": "Clean %@",
        "btn.simulate": "Simulate %@",
        "btn.understand": "I understand, clean",
        "btn.cancel": "Cancel",
        "btn.kill": "Kill",
        "btn.add": "Add",
        "btn.clear": "Clear",
        "btn.export": "Copy report",
        "btn.quit": "Quit Sweep",
        "btn.scan_modules": "Scan node_modules",
        "btn.delete_selected_modules": "Delete selected",
        "btn.open_finder": "Reveal",

        // Confirm
        "confirm.title": "Confirm cleanup?",
        "confirm.dry": "🧪 DRY-RUN — nothing will be deleted.",
        "confirm.estimate": "Estimate: %@.",
        "confirm.risky": "⚠️ Risky items:",
        "confirm.pnpm": "🔒 pnpm: orphan prune only (store protected).",

        // Risk
        "risk.safe": "Safe",
        "risk.caution": "Caution",
        "risk.danger": "Danger",
        "risk.safe.desc": "Cache rebuilds painlessly",
        "risk.caution.desc": "May re-download packages",
        "risk.danger.desc": "pnpm / Docker / Archives",
        "risk.pnpm.note": "pnpm: store prune only. Hard-coded protection even if forced.",

        // Categories
        "cat.packageManagers": "Package managers",
        "cat.buildTools": "Build & frameworks",
        "cat.appleDev": "Apple / Xcode",
        "cat.containers": "Containers",
        "cat.editors": "Editors & IDEs",
        "cat.custom": "Custom paths",
        "cat.system": "System",
        "cat.modules": "node_modules",

        // Tools
        "tools.kill.title": "Kill port",
        "tools.kill.sub": "Kill the process listening on a TCP port",
        "tools.paths.title": "Quick paths",
        "tools.paths.sub": "Copy / Finder / Terminal",
        "tools.export.title": "Export report",
        "tools.export.sub": "Copy a text report to the clipboard",
        "tools.export.done": "Report copied to clipboard",
        "tools.copied": "Copied: %@",
        "tools.terminal": "Terminal → %@",
        "tools.finder": "Finder → %@",
        "tools.port.invalid": "Invalid port",
        "tools.port.none": "Nothing listening on :%d",
        "tools.port.killed": "Port :%d freed (%d process)",
        "tools.port.fail": "Failed to kill :%d",

        // History
        "history.total": "Total freed",

        // Settings sections
        "settings.security": "Security",
        "settings.dry": "Dry-run mode",
        "settings.dry.sub": "Simulate without deleting",
        "settings.pnpm": "Protect pnpm store",
        "settings.pnpm.sub": "Force prune only, never wipe",
        "settings.safe_only": "“Safe” ignores risk",
        "settings.safe_only.sub": "Safe button = safe items only",
        "settings.scan": "Auto scan",
        "settings.interval": "Interval",
        "settings.interval.sub": "Background rescan",
        "settings.off": "Off",
        "settings.15m": "15 min",
        "settings.30m": "30 min",
        "settings.1h": "1 hour",
        "settings.2h": "2 hours",
        "settings.menubar": "Menu bar & alerts",
        "settings.show_size": "Size in menu bar",
        "settings.show_size.sub": "e.g. sparkles 12 GB",
        "settings.notify_clean": "Notify after clean",
        "settings.notify_disk": "Notify low disk",
        "settings.threshold": "Low disk threshold",
        "settings.threshold.sub": "%d GB",
        "settings.startup": "Startup",
        "settings.login": "Launch at login",
        "settings.login.sub": "Open Sweep when you sign in",
        "settings.custom": "Custom paths",
        "settings.name": "Name",
        "settings.path": "Path (~/…)",
        "settings.legend": "Risk legend",
        "settings.night": "Night auto-clean",
        "settings.night.enable": "Clean safe caches at night",
        "settings.night.sub": "Runs once after the chosen hour (local time)",
        "settings.night.hour": "After hour",
        "settings.modules": "node_modules finder",
        "settings.modules.roots": "Scan roots (one path per line)",
        "settings.modules.min": "Min size (MB)",
        "settings.updates": "Updates",
        "settings.check_update": "Check for updates",
        "settings.check_update.sub": "Free GitHub check — no Apple Developer account",
        "settings.version": "Version %@",
        "settings.update_source": "Update source",
        "settings.update_source.sub": "GitHub owner/repo (e.g. you/sweep) or empty to disable",
        "settings.auto_update_check": "Check on launch (daily)",
        "settings.auto_update_check.sub": "Silent check once per day",
        "update.checking": "Checking…",
        "update.available": "Update available: %@ → %@",
        "update.latest": "You’re up to date (%@)",
        "update.error": "Check failed: %@",
        "update.open": "Open download page",
        "update.none_configured": "Set a GitHub owner/repo in the field above to enable checks.",
        "update.sparkle_note": "Full auto-install (Sparkle) needs Apple code signing. Without a Developer account we only notify + open the download page.",

        // Modules
        "modules.title": "Large node_modules",
        "modules.sub": "Find heavy folders under your projects",
        "modules.scanning": "Searching…",
        "modules.empty": "No large node_modules found",
        "modules.hint": "Scan can take a minute on big disks. Results sorted by size.",
        "modules.selected": "%d selected · %@",
        "modules.confirm": "Delete selected node_modules?\n\nProjects will need npm/pnpm/yarn install again.",
        "modules.deleted": "Deleted %d folders · %@",
        "modules.danger": "Deleting node_modules requires reinstall. Safe for disk, costs time later.",

        // Context menu
        "menu.scan": "Scan now",
        "menu.clean_safe": "Clean safe caches",
        "menu.dry_on": "✓ Dry-run on",
        "menu.dry_off": "Enable dry-run",
        "menu.open": "Open Sweep",
        "menu.quit": "Quit Sweep",
        "menu.language": "Language",

        // Notifications
        "notif.clean.title": "Sweep — cleanup done",
        "notif.dry.title": "Sweep — dry-run",
        "notif.clean.body": "%@ freed · Lifetime: %@",
        "notif.dry.body": "Simulation: %@ would have been freed.",
        "notif.disk.title": "Sweep — low disk",
        "notif.disk.body": "Only %@ free. %@ reclaimable.",
        "notif.night.title": "Sweep — night clean",
        "notif.night.body": "Safe caches cleaned: %@",

        // Help
        "help.exclude": "Exclude from scan",
        "help.include": "Include again",
        "help.disclaimer": "View disclaimer",

        // Disclaimers (catalog)
        "d.npm": "npm download cache. Rebuilds on next install.",
        "d.pnpm": "IMPORTANT: Sweep NEVER deletes the whole store. Only runs “pnpm store prune” (unreferenced packages). A full wipe would re-download ALL deps. Unchecked + protected by default.",
        "d.homebrew": "Removes old brew downloads. Installed formulae stay.",
        "d.cocoapods": "Pods will re-download on next pod install.",
        "d.gradle": "Next Android/Gradle builds will be slower.",
        "d.maven": "Maven artifacts will re-download.",
        "d.cargo": "Crates re-download on next cargo build.",
        "d.go": "Go modules will re-download.",
        "d.turbo": "Turborepo monorepo cache — longer rebuilds.",
        "d.cypress": "Cypress binaries will re-download.",
        "d.flutter": "Dart/Flutter packages will re-download.",
        "d.derived": "First Xcode rebuilds will be longer.",
        "d.archives": "Deletes app archives (IPA history). Irreversible without backup.",
        "d.device": "Re-downloaded when reconnecting iPhone.",
        "d.docker": "Removes unused images, stopped containers and volumes.",
        "d.custom": "Custom path: folder contents will be deleted. Double-check first.",
        "d.pnpm.detail": "orphan prune only — shared store",
        "d.docker.detail": "unused images/containers/volumes",

        // Status report
        "report.header": "Sweep Report — %@",
        "report.free": "Free disk: %@",
        "report.reclaim": "Reclaimable: %@",
        "report.lifetime": "Lifetime freed: %@",
        "report.dry": "Dry-run: %@",
        "report.history": "History (last %d):",
        "report.yes": "yes",
        "report.no": "no",
    ]

    // MARK: - French

    private static let fr: [String: String] = [
        "app.name": "Sweep",
        "app.tagline": "Sweep · par Walter Veriza",
        "app.credit": "Créé par Walter Veriza",
        "app.credit.hint": "Clique la version pour les crédits",
        "lang.system": "Système",
        "lang.section": "Langue",
        "lang.picker": "Langue de l’app",
        "lang.picker.sub": "L’interface change immédiatement",
        "ready": "Prêt",
        "scanning": "Scan en cours…",
        "cleaning": "Nettoyage…",
        "simulating": "Simule %@…",
        "cleaning_item": "Nettoyage de %@…",
        "nothing_to_clean": "Rien à nettoyer",
        "reclaimable": "%@ récupérables",
        "freed": "+%@ libérés",
        "dry_result": "Dry-run : %@",
        "nothing_removed": "Rien supprimé",
        "dry_badge": "DRY",
        "custom_badge": "custom",
        "dry_label": "dry",

        "tab.clean": "Clean",
        "tab.tools": "Outils",
        "tab.history": "Historique",
        "tab.settings": "Réglages",
        "tab.modules": "Modules",

        "disk.space": "Espace disque",
        "disk.free": "%@ libres",
        "disk.reclaimable": "récupérables",
        "disk.scan": "· scan %@",
        "disk.never": "Jamais",
        "disk.low": "Espace disque bas (< %d Go)",
        "disk.lifetime_help": "Total libéré (lifetime)",

        "banner.risk": "pnpm protégé (prune only). ⚠️/⛔ décochés par défaut. Exclus = ignorés au scan.",
        "banner.risky_selection": "Sélection à risque — lis les disclaimers",
        "banner.filter": "Filtrer…",
        "banner.show_excluded": "Afficher exclus",

        "empty.clean": "Tout est propre",
        "empty.no_results": "Aucun résultat",
        "empty.history": "Aucun nettoyage pour l’instant",

        "btn.safe": "Sûrs",
        "btn.none": "Aucun",
        "btn.clean": "Nettoyer %@",
        "btn.simulate": "Simuler %@",
        "btn.understand": "Je comprends, nettoyer",
        "btn.cancel": "Annuler",
        "btn.kill": "Kill",
        "btn.add": "Ajouter",
        "btn.clear": "Effacer",
        "btn.export": "Copier le rapport",
        "btn.quit": "Quitter Sweep",
        "btn.scan_modules": "Scanner node_modules",
        "btn.delete_selected_modules": "Supprimer la sélection",
        "btn.open_finder": "Afficher",

        "confirm.title": "Confirmer le nettoyage ?",
        "confirm.dry": "🧪 MODE DRY-RUN — rien ne sera réellement supprimé.",
        "confirm.estimate": "Estimation : %@.",
        "confirm.risky": "⚠️ Éléments à risque :",
        "confirm.pnpm": "🔒 pnpm : prune orphelins uniquement (store protégé).",

        "risk.safe": "Sûr",
        "risk.caution": "Attention",
        "risk.danger": "Risqué",
        "risk.safe.desc": "Cache reconstruit sans douleur",
        "risk.caution.desc": "Re-téléchargements possibles",
        "risk.danger.desc": "pnpm / Docker / Archives",
        "risk.pnpm.note": "pnpm : uniquement store prune. Protection hardcodée même si tu forces.",

        "cat.packageManagers": "Package managers",
        "cat.buildTools": "Build & frameworks",
        "cat.appleDev": "Apple / Xcode",
        "cat.containers": "Containers",
        "cat.editors": "Editors & IDEs",
        "cat.custom": "Chemins custom",
        "cat.system": "Système",
        "cat.modules": "node_modules",

        "tools.kill.title": "Kill port",
        "tools.kill.sub": "Tue le process qui écoute sur un port TCP",
        "tools.paths.title": "Chemins rapides",
        "tools.paths.sub": "Copier / Finder / Terminal",
        "tools.export.title": "Export rapport",
        "tools.export.sub": "Copie un rapport texte dans le presse-papiers",
        "tools.export.done": "Rapport copié dans le presse-papiers",
        "tools.copied": "Copié : %@",
        "tools.terminal": "Terminal → %@",
        "tools.finder": "Finder → %@",
        "tools.port.invalid": "Port invalide",
        "tools.port.none": "Rien n’écoute sur :%d",
        "tools.port.killed": "Port :%d libéré (%d process)",
        "tools.port.fail": "Échec kill sur :%d",

        "history.total": "Total libéré",

        "settings.security": "Sécurité",
        "settings.dry": "Mode dry-run",
        "settings.dry.sub": "Simule sans supprimer",
        "settings.pnpm": "Protéger pnpm store",
        "settings.pnpm.sub": "Force prune only, jamais de wipe",
        "settings.safe_only": "« Sûrs » ignore le risque",
        "settings.safe_only.sub": "Bouton Sûrs = safe only",
        "settings.scan": "Scan auto",
        "settings.interval": "Intervalle",
        "settings.interval.sub": "Rescan en arrière-plan",
        "settings.off": "Off",
        "settings.15m": "15 min",
        "settings.30m": "30 min",
        "settings.1h": "1 h",
        "settings.2h": "2 h",
        "settings.menubar": "Menu bar & alertes",
        "settings.show_size": "Taille dans la menu bar",
        "settings.show_size.sub": "ex. sparkles 12 GB",
        "settings.notify_clean": "Notif après clean",
        "settings.notify_disk": "Notif disque bas",
        "settings.threshold": "Seuil disque bas",
        "settings.threshold.sub": "%d Go",
        "settings.startup": "Démarrage",
        "settings.login": "Lancer au login",
        "settings.login.sub": "Ouvre Sweep à la connexion",
        "settings.custom": "Chemins custom",
        "settings.name": "Nom",
        "settings.path": "Chemin (~/…)",
        "settings.legend": "Légende risques",
        "settings.night": "Clean auto de nuit",
        "settings.night.enable": "Nettoyer les caches sûrs la nuit",
        "settings.night.sub": "Une fois après l’heure choisie (heure locale)",
        "settings.night.hour": "Après l’heure",
        "settings.modules": "Finder node_modules",
        "settings.modules.roots": "Racines de scan (un chemin par ligne)",
        "settings.modules.min": "Taille min (Mo)",
        "settings.updates": "Mises à jour",
        "settings.check_update": "Vérifier les mises à jour",
        "settings.check_update.sub": "Check gratuit via GitHub — pas de compte Apple Developer",
        "settings.version": "Version %@",
        "settings.update_source": "Source des updates",
        "settings.update_source.sub": "GitHub owner/repo (ex. toi/sweep) ou vide pour désactiver",
        "settings.auto_update_check": "Vérifier au lancement (1×/jour)",
        "settings.auto_update_check.sub": "Check silencieux une fois par jour",
        "update.checking": "Vérification…",
        "update.available": "Mise à jour dispo : %@ → %@",
        "update.latest": "À jour (%@)",
        "update.error": "Échec : %@",
        "update.open": "Ouvrir la page de téléchargement",
        "update.none_configured": "Indique un repo GitHub owner/repo ci-dessus pour activer les checks.",
        "update.sparkle_note": "L’install auto (Sparkle) exige une signature Apple. Sans compte Developer, on notifie + ouvre la page de download.",

        "modules.title": "Gros node_modules",
        "modules.sub": "Trouve les dossiers lourds sous tes projets",
        "modules.scanning": "Recherche…",
        "modules.empty": "Aucun gros node_modules trouvé",
        "modules.hint": "Le scan peut prendre une minute. Résultats triés par taille.",
        "modules.selected": "%d sélectionnés · %@",
        "modules.confirm": "Supprimer les node_modules sélectionnés ?\n\nIl faudra relancer npm/pnpm/yarn install.",
        "modules.deleted": "%d dossiers supprimés · %@",
        "modules.danger": "Supprimer node_modules impose un reinstall. OK pour le disque, coûte du temps après.",

        "menu.scan": "Scanner maintenant",
        "menu.clean_safe": "Nettoyer les caches sûrs",
        "menu.dry_on": "✓ Dry-run activé",
        "menu.dry_off": "Activer dry-run",
        "menu.open": "Ouvrir Sweep",
        "menu.quit": "Quitter Sweep",
        "menu.language": "Langue",

        "notif.clean.title": "Sweep — nettoyage terminé",
        "notif.dry.title": "Sweep — dry-run",
        "notif.clean.body": "%@ libérés · Total vie : %@",
        "notif.dry.body": "Simulation : %@ auraient été libérés.",
        "notif.disk.title": "Sweep — disque bas",
        "notif.disk.body": "Plus que %@ libres. %@ récupérables.",
        "notif.night.title": "Sweep — clean de nuit",
        "notif.night.body": "Caches sûrs nettoyés : %@",

        "help.exclude": "Exclure du scan",
        "help.include": "Réinclure",
        "help.disclaimer": "Voir le disclaimer",

        "d.npm": "Cache téléchargements npm. Se reconstruit au prochain install.",
        "d.pnpm": "IMPORTANT : Sweep ne supprime JAMAIS le store entier. Uniquement « pnpm store prune » (paquets non référencés). Un wipe total re-téléchargerait TOUTES tes deps. Décoché + protégé par défaut.",
        "d.homebrew": "Supprime les vieux downloads brew. Les formules installées restent.",
        "d.cocoapods": "Les pods seront re-téléchargés au prochain pod install.",
        "d.gradle": "Prochains builds Android/Gradle plus lents.",
        "d.maven": "Re-télécharge les artefacts Maven.",
        "d.cargo": "Crates re-téléchargés au prochain cargo build.",
        "d.go": "Modules Go re-téléchargés.",
        "d.turbo": "Cache monorepo turbo — rebuilds plus longs.",
        "d.cypress": "Binaires Cypress re-téléchargés.",
        "d.flutter": "Packages Dart/Flutter re-téléchargés.",
        "d.derived": "Rebuilds Xcode plus longs la première fois.",
        "d.archives": "Supprime tes archives d’apps (historique IPA). Irrécupérable sans backup.",
        "d.device": "Re-téléchargés à la reconnexion iPhone.",
        "d.docker": "Supprime images, containers arrêtés et volumes non utilisés.",
        "d.custom": "Chemin custom : le contenu du dossier sera supprimé. Vérifie avant.",
        "d.pnpm.detail": "prune orphelins uniquement — store partagé",
        "d.docker.detail": "images/containers/volumes inutilisés",

        "report.header": "Rapport Sweep — %@",
        "report.free": "Disque libre : %@",
        "report.reclaim": "Récupérable : %@",
        "report.lifetime": "Total libéré : %@",
        "report.dry": "Dry-run : %@",
        "report.history": "Historique (derniers %d) :",
        "report.yes": "oui",
        "report.no": "non",
    ]
}
