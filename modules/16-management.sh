#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BIN_DIR="$HOME/.local/bin"

mkdir -p "$BIN_DIR"
chmod +x "$ROOT_DIR/badasskali"
ln -sfn "$ROOT_DIR/badasskali" "$BIN_DIR/badasskali"
install -m 0755 "$ROOT_DIR/configs/bin/bak-upgrade" "$BIN_DIR/bak-upgrade"

echo "[+] Installed BadAssKali management CLI: $BIN_DIR/badasskali"
echo "    Run: badasskali help"
echo "[+] Installed the tool updater: badasskali upgrade (or bak-upgrade)"
