# Sweep

**macOS menu bar cache cleaner for developers** — free disk space from npm, pnpm, Yarn, Homebrew, Xcode DerivedData, Docker, Flutter, Cargo, Turbo, and more.

[![Platform](https://img.shields.io/badge/platform-macOS%2013%2B-black?logo=apple)](https://github.com/WalterVeriza/Sweep)
[![Swift](https://img.shields.io/badge/Swift-5.9-orange?logo=swift)](https://www.swift.org)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](./LICENSE)
[![Language](https://img.shields.io/badge/UI-FR%20%7C%20EN-blue)](https://github.com/WalterVeriza/Sweep)

> Created by **[Walter Veriza](https://github.com/WalterVeriza)** · © 2026

---

## Why Sweep?

Developer tools silently eat **tens of gigabytes**: package caches, Xcode DerivedData, Docker images, old `node_modules`. System Settings won’t show them. Sweep does.

- **Menu bar only** — no Dock icon, opens instantly  
- **40+ cache targets** scanned in parallel  
- **Risk levels** (safe / caution / danger) so you don’t nuke the wrong thing  
- **pnpm store protected** — `pnpm store prune` only, never a full wipe  
- **Bilingual** French & English  
- **Dry-run**, excludes, night auto-clean, `node_modules` finder  

---

## Features

| Feature | Description |
|--------|-------------|
| **Cache scanner** | npm, Yarn, pnpm, Bun, pip, Homebrew, CocoaPods, Gradle, Maven, Cargo, Go modules, NuGet… |
| **Build tools** | Next.js/SWC, Turborepo, Nx, Vite, Webpack, TypeScript, ESLint, Cypress, Electron, Flutter/Dart, Android |
| **Apple / Xcode** | DerivedData, Archives, DeviceSupport, CoreSimulator, Clang ModuleCache, SwiftPM, Carthage |
| **Containers** | Docker system prune (opt-in, marked dangerous) |
| **Editors** | VS Code, Cursor, Claude, JetBrains caches |
| **Safety** | Risk badges, disclaimers, safe-only select, dry-run mode |
| **pnpm hard-guard** | Store is **never** deleted whole — orphan prune only |
| **Excludes** | Hide caches from scan permanently |
| **Auto scan** | Every 15 min / 30 min / 1 h / 2 h |
| **Night clean** | Clean *safe* caches once after a chosen hour |
| **node_modules finder** | Locate large `node_modules` under your project folders |
| **Dev tools** | Kill port, open Finder/Terminal, export text report |
| **History** | Lifetime disk space freed |
| **Custom paths** | Add your own folders to clean |
| **Updates** | Optional free GitHub release check (no Apple Developer account) |
| **i18n** | Full **Français** / **English** UI |

---

## Screenshots / UX

- Dark glass menu-bar popover  
- Disk free space bar + reclaimable total  
- Category list with sizes & risk icons  
- Settings: language, dry-run, night clean, update source  

*(Run the app and click the sparkles icon in the menu bar.)*

---

## Requirements

- **macOS 13** Ventura or later  
- **Swift** toolchain (`xcode-select --install` or Xcode)  
- No Apple Developer Program required for local use  

---

## Install (build from source)

```bash
git clone https://github.com/WalterVeriza/Sweep.git
cd Sweep
chmod +x Scripts/*.sh
./Scripts/build.sh
open dist/Sweep.app
```

Optional DMG for sharing:

```bash
./Scripts/make-dmg.sh
open dist/Sweep-2.1.0.dmg
```

If macOS blocks the app (ad-hoc signature): **Right-click → Open**.

---

## Usage

1. Click the **sparkles** icon in the menu bar  
2. Wait for the scan (sizes appear per cache)  
3. Review selection — risky items start **unchecked**  
4. Prefer **Safe** then **Clean** (or enable dry-run first)  
5. **Right-click** the icon for: Scan now · Clean safe · Dry-run · Language · Quit  

### Language

**Settings → Language**: System / Français / English  

### Updates

**Settings → Updates** → set GitHub source to `WalterVeriza/Sweep` → Check for updates  

---

## Safety notes

| Item | Behavior |
|------|----------|
| **pnpm store** | Only `pnpm store prune` — hard-coded, never full wipe |
| **Docker** | `docker system prune -af --volumes` — unchecked by default |
| **Xcode Archives** | Destructive — unchecked by default |
| **Dry-run** | Simulate without deleting |

Always read disclaimers (info icon) before cleaning danger-tier items.

---

## Project structure

```
Sweep/
├── Sources/Sweep/          # SwiftUI + AppKit menu bar app
│   ├── Models/             # Settings, L10n, Authorship, cache types
│   ├── Services/           # Scanner, catalog, updates, tools
│   └── Views/              # Popover UI
├── Scripts/
│   ├── build.sh            # Release .app bundle
│   └── make-dmg.sh         # Distributable DMG
├── LICENSE
└── README.md
```

---

## Tech stack

- **Swift 5.9+** / **SwiftUI** / **AppKit** (`NSStatusItem`)  
- **UserDefaults** preferences  
- **UserNotifications** (clean done, low disk, updates)  
- **ServiceManagement** (launch at login)  
- **URLSession** (GitHub releases API for updates)  
- No Electron, no telemetry, runs offline for cleaning  

---

## Keywords (discoverability)

`macOS` `menu bar` `cache cleaner` `disk cleaner` `developer tools` `Xcode DerivedData` `npm cache` `pnpm store` `Homebrew cleanup` `Docker prune` `node_modules` `SwiftUI` `indie mac app` `free disk space` `dev cache` `macOS utility` `build cache` `Flutter pub-cache` `Cargo cache`

---

## Author

**Walter Veriza**  
- GitHub: [WalterVeriza](https://github.com/WalterVeriza)  
- Email: walterveriza@gmail.com  

Sweep origin marker (in binary):  
`SWEEP_ORIGIN::author=Walter_Veriza`

---

## License

Released under the [MIT License](./LICENSE).

Copyright (c) 2026 [Walter Veriza](https://github.com/WalterVeriza).

You are free to use, modify, and distribute this software, provided the copyright notice and permission notice are included.

---

## Contributing

Issues and pull requests are welcome. Please keep author credit and safety defaults (especially pnpm protection) intact.

```bash
# Dev loop
swift build
./Scripts/build.sh && open dist/Sweep.app
```

---

<p align="center">
  <b>Sweep</b> — reclaim your disk. Stay in flow.<br/>
  Made with care by <a href="https://github.com/WalterVeriza">Walter Veriza</a>
</p>
