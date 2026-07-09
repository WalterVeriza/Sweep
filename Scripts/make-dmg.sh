#!/bin/zsh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="$ROOT/dist/Sweep.app"
VERSION="2.1.0"
DMG_NAME="Sweep-${VERSION}"
STAGE="$ROOT/dist/dmg-stage"
DMG_PATH="$ROOT/dist/${DMG_NAME}.dmg"

if [[ ! -d "$APP" ]]; then
  echo "App missing — run Scripts/build.sh first"
  exit 1
fi

echo "→ Staging DMG…"
rm -rf "$STAGE" "$DMG_PATH"
mkdir -p "$STAGE"
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"

# Optional README in DMG
cat > "$STAGE/Lisez-moi.txt" <<'EOF'
Sweep — menu bar cache cleaner pour devs macOS

Installation
1. Glisse Sweep.app dans Applications
2. Ouvre Sweep (clic droit → Ouvrir si Gatekeeper bloque)
3. L’icône sparkles apparaît dans la barre de menu

Sécurité
- pnpm store : prune only (jamais de wipe total)
- Docker / Archives : décochés par défaut + disclaimer
- Mode dry-run dans Réglages

Raccourcis menu (clic droit sur l’icône)
- Scanner
- Nettoyer les caches sûrs
- Dry-run
- Quitter
EOF

echo "→ Creating DMG…"
hdiutil create \
  -volname "Sweep" \
  -srcfolder "$STAGE" \
  -ov \
  -format UDZO \
  "$DMG_PATH"

rm -rf "$STAGE"
echo "✓ DMG ready: $DMG_PATH"
ls -lh "$DMG_PATH"
