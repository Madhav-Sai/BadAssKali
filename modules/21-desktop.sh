#!/usr/bin/env bash
# Desktop workstation: Catppuccin-blue XFCE theme, wallpaper, login screen,
# panel widget, dock, Conky, Rofi, shortcuts, tmux/Ghostty tuning, Firefox
# policies and the extra tool collections. See docs/DESKTOP.md.

set -Eeuo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DESKTOP="$ROOT_DIR/desktop/install-desktop.sh"

if [[ "${BADASSKALI_DOWNLOAD_ONLY:-false}" == "true" || "${BADASSKALI_OFFLINE:-false}" == "true" ]]; then
    echo "[!] Offline/download-only run; skipping the desktop module."
    exit 0
fi

if ! command -v xfconf-query >/dev/null 2>&1; then
    echo "[!] XFCE not found; installing only the desktop tools, helpers and shell/tmux/Ghostty tuning."
    exec bash "$DESKTOP" --only mirror,packages,obsidian,bloodhound,fonts,helpers,shell,tmux,ghostty,firefox,groups
fi

if [[ -z "${DISPLAY:-}" ]]; then
    echo "[!] No graphical session (DISPLAY unset). Installing everything that doesn't need it."
    echo "    Afterwards, from a terminal inside XFCE, run: ./desktop/install-desktop.sh --only theme,wallpaper,widgets,shortcuts,panel,dock"
fi

exec bash "$DESKTOP"
