#!/usr/bin/env bash
# BadAssKali desktop: turns a Kali XFCE desktop into a Catppuccin-blue VAPT workstation.
#
# Run as your normal user, from a terminal inside the XFCE session, AFTER ./install.sh:
#   ./desktop/install-desktop.sh            # everything
#   ./desktop/install-desktop.sh --help     # options
#
# Every step is idempotent and backs up what it changes. See docs/DESKTOP.md.

set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP="$HOME/.config-backup-$STAMP"
WP_DIR=/usr/share/backgrounds/badasskali
WALLPAPER="$WP_DIR/badasskali-network.png"
GTK_THEME="catppuccin-mocha-blue-standard+default"
CURSOR_THEME="catppuccin-mocha-blue-cursors"
CATPPUCCIN_GTK_URL="https://github.com/catppuccin/gtk/releases/download/v1.0.3/catppuccin-mocha-blue-standard%2Bdefault.zip"
CATPPUCCIN_CURSOR_URL="https://github.com/catppuccin/cursors/releases/download/v2.0.0/catppuccin-mocha-blue-cursors.zip"
FIREFOX_POLICY=/usr/lib/firefox-esr/distribution/policies.json
GREETER=/etc/lightdm/lightdm-gtk-greeter.conf

ALL_STEPS=(mirror packages obsidian bloodhound fonts theme wallpaper login helpers shell tmux ghostty widgets shortcuts panel dock firefox groups)
STEPS=()
SKIP=()
HTTPS_MIRROR=false

GREEN="\033[0;32m" YELLOW="\033[1;33m" RED="\033[0;31m" BLUE="\033[0;34m" NC="\033[0m"
log() { echo -e "${GREEN}[+]${NC} $*"; }
warn() { echo -e "${YELLOW}[!]${NC} $*"; }
fail() { echo -e "${RED}[-]${NC} $*"; }
step() { echo -e "\n${BLUE}==> $*${NC}"; }

usage() {
    cat <<EOF
BadAssKali desktop installer

Usage: $0 [options]

  --only a,b,c      Run only these steps
  --skip a,b,c      Skip these steps
  --https-mirror    Use https://kali.download for apt (helps when an office
                    proxy blocks/corrupts plain-HTTP .exe/.ps1 packages;
                    check your company allows it first)
  -h, --help        Show this help

Steps (in order):
  ${ALL_STEPS[*]}
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --only) IFS=, read -ra STEPS <<<"$2"; shift 2 ;;
        --skip) IFS=, read -ra SKIP <<<"$2"; shift 2 ;;
        --https-mirror) HTTPS_MIRROR=true; shift ;;
        -h | --help) usage; exit 0 ;;
        *) fail "Unknown option: $1"; usage; exit 1 ;;
    esac
done
[[ ${#STEPS[@]} -eq 0 ]] && STEPS=("${ALL_STEPS[@]}")

want() {
    local s
    for s in "${SKIP[@]}"; do [[ $s == "$1" ]] && return 1; done
    for s in "${STEPS[@]}"; do [[ $s == "$1" ]] && return 0; done
    return 1
}

[[ $EUID -eq 0 ]] && { fail "Run as your normal user, not root (sudo is used where needed)."; exit 1; }
sudo -v || { fail "sudo is required."; exit 1; }
command -v xfconf-query >/dev/null || warn "xfconf-query not found: XFCE steps will be skipped."
[[ -n ${DISPLAY:-} ]] || warn "No DISPLAY: run this from a terminal inside your XFCE session for the panel/theme steps."

have_xfce() { command -v xfconf-query >/dev/null && [[ -n ${DISPLAY:-} ]]; }
xq() { xfconf-query "$@"; }
# set or create a property: xset CHANNEL PROP TYPE VALUE
xset() { xq -c "$1" -p "$2" -s "$4" 2>/dev/null || xq -c "$1" -p "$2" -n -t "$3" -s "$4"; }

backup() {
    local f
    for f in "$@"; do
        [[ -e $f ]] || continue
        mkdir -p "$BACKUP$(dirname "$f")"
        cp -a "$f" "$BACKUP$f"
    done
}

# Replace (or append) a "# >>> NAME >>>" ... "# <<< NAME <<<" block in a file.
put_block() {
    local file="$1" name="$2" src="$3" tmp
    mkdir -p "$(dirname "$file")"
    touch "$file"
    backup "$file"
    tmp="$(mktemp)"
    awk -v s="# >>> $name >>>" -v e="# <<< $name" '
        index($0, s) == 1 { skip = 1; next }
        skip && index($0, e) == 1 { skip = 0; next }
        !skip { print }' "$file" >"$tmp"
    { cat "$tmp"; echo; cat "$src"; } >"$file"
    rm -f "$tmp"
}

find_desktop_file() {
    local n d
    for n in "$@"; do
        for d in "$HOME/.local/share/applications" /usr/share/applications; do
            [[ -f "$d/$n.desktop" ]] && { echo "$d/$n.desktop"; return 0; }
        done
    done
    return 1
}

# first panel plugin id of a given type (e.g. genmon, clock, cpugraph)
plugin_id() {
    xq -c xfce4-panel -lv 2>/dev/null | awk -v t="$1" '$1 ~ /^\/plugins\/plugin-[0-9]+$/ && $2 == t { sub(/.*plugin-/, "", $1); print $1; exit }'
}

GHOSTTY_BIN="$(command -v ghostty || echo "$HOME/.local/bin/ghostty")"

# ---------------------------------------------------------------- steps

do_mirror() {
    step "apt mirror"
    local f=/etc/apt/sources.list.d/kali.sources
    [[ -f $f ]] || { warn "No $f (not Kali?), skipping."; return; }
    sudo cp -n "$f" "$f.pre-badasskali"
    # http.kali.org can redirect to a broken mirror (we hit 403s); pin the official CDN.
    sudo sed -i 's#http://http.kali.org/kali/\?#http://kali.download/kali/#' "$f"
    $HTTPS_MIRROR && sudo sed -i 's#http://kali.download/kali/\?#https://kali.download/kali/#' "$f"
    grep URIs "$f"
    sudo apt-get update -qq || warn "apt-get update reported errors"
}

do_packages() {
    step "packages"
    local list=() p
    while read -r p; do
        p="${p%%#*}"; p="${p//[[:space:]]/}"
        [[ -z $p ]] && continue
        apt-cache show "$p" >/dev/null 2>&1 && list+=("$p") || warn "not available, skipping: $p"
    done <"$ROOT/packages.txt"
    # host<->VM clipboard and drag-and-drop on VMware
    [[ "$(systemd-detect-virt 2>/dev/null)" == "vmware" ]] && list+=(open-vm-tools open-vm-tools-desktop)
    log "Installing ${#list[@]} packages (several GB on a fresh Kali)..."
    if ! sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y \
        -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold "${list[@]}"; then
        warn "Bulk install failed. Retrying one by one so one blocked package doesn't stop the rest."
        for p in "${list[@]}"; do
            sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq "$p" >/dev/null 2>&1 || fail "failed: $p"
        done
        warn "If .exe/.ps1 packages (windows-binaries, nishang, powercat, villain, dex2jar) failed, your network"
        warn "may be filtering plain HTTP. Re-run with --https-mirror --only mirror,packages (if allowed)."
    fi
}

do_obsidian() {
    step "Obsidian (latest official release, SHA-256 verified)"
    bash "$ROOT/bin/bak-obsidian" || warn "Obsidian install failed; retry later with: bak-obsidian"
}

do_bloodhound() {
    step "BloodHound CE (Kali package: PostgreSQL + Neo4j + web UI on 127.0.0.1:9090)"
    if ! dpkg-query -W -f='${Status}' bloodhound 2>/dev/null | grep -q 'ok installed'; then
        sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y bloodhound bloodhound-ce-python ||
            { warn "BloodHound CE install failed."; return; }
    fi
    command -v bloodhound-setup >/dev/null || { warn "bloodhound-setup not found; skipping."; return; }
    # Creates the database and gives Neo4j a random password saved in
    # /etc/bhapi/bhapi.json. Safe to re-run: it only fixes what is missing.
    sudo bloodhound-setup </dev/null || { warn "bloodhound-setup failed; run 'sudo bloodhound-setup' to see why."; return; }
    # Kali serves it on 8080, the same port as Burp's proxy: move it to 9090.
    bash "$ROOT/bin/bak-bloodhound" port || warn "Could not set the BloodHound port; run: bak-bloodhound port"
    # Menu and dock launcher that uses that port (Kali's waits for 8080).
    mkdir -p "$HOME/.local/share/applications"
    cat >"$HOME/.local/share/applications/bak-bloodhound.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=BloodHound CE
Comment=Start BloodHound CE on http://127.0.0.1:9090
Exec=$HOME/.local/bin/bak-bloodhound start
Icon=kali-bloodhound
Terminal=true
Categories=Security;
EOF
    # Neo4j and PostgreSQL stay running after setup; stop them so they don't
    # hold ~1.5 GB of RAM until you need BloodHound.
    sudo neo4j stop >/dev/null 2>&1 || true
    log "BloodHound CE is set up. Start: bhstart (opens http://127.0.0.1:9090), stop: bhstop"
    log "First login: admin / admin, then BloodHound asks you to set a new password."
}

do_fonts() {
    step "fonts (system-wide Nerd Font: fixes hex boxes in the panel)"
    shopt -s nullglob
    local ttf=("$HOME"/.local/share/fonts/JetBrainsMono*NerdFont*.ttf)
    shopt -u nullglob
    if [[ ${#ttf[@]} -eq 0 ]]; then
        warn "JetBrainsMono Nerd Font not in ~/.local/share/fonts. Run ./install.sh --only 05 first."
        return
    fi
    sudo mkdir -p /usr/local/share/fonts/JetBrainsMonoNerd
    sudo cp "${ttf[@]}" /usr/local/share/fonts/JetBrainsMonoNerd/
    sudo fc-cache -f >/dev/null
    fc-cache -f >/dev/null
    log "$(fc-list | grep -c 'JetBrainsMono Nerd Font') Nerd Font faces available"
}

do_theme() {
    step "theme: Catppuccin Mocha blue GTK + cursors + Papirus-Dark icons"
    local dl
    dl="$(mktemp -d)"
    if [[ ! -d /usr/share/themes/$GTK_THEME ]]; then
        curl -fsSLo "$dl/gtk.zip" "$CATPPUCCIN_GTK_URL" && unzip -q "$dl/gtk.zip" -d "$dl/g" &&
            sudo cp -r "$dl/g/$GTK_THEME" /usr/share/themes/ || fail "GTK theme download failed"
    fi
    if [[ ! -d /usr/share/icons/$CURSOR_THEME ]]; then
        curl -fsSLo "$dl/cur.zip" "$CATPPUCCIN_CURSOR_URL" && unzip -q "$dl/cur.zip" -d "$dl/c" &&
            sudo cp -r "$dl/c/$CURSOR_THEME" /usr/share/icons/ || fail "cursor download failed"
    fi
    # Catppuccin-coloured Papirus folders
    if [[ -d /usr/share/icons/Papirus ]] && git clone -q --depth 1 https://github.com/catppuccin/papirus-folders.git "$dl/pf"; then
        sudo cp -r "$dl/pf/src/"* /usr/share/icons/Papirus/
        curl -fsSLo "$dl/papirus-folders" https://raw.githubusercontent.com/PapirusDevelopmentTeam/papirus-folders/master/papirus-folders &&
            sudo bash "$dl/papirus-folders" -C cat-mocha-blue --theme Papirus-Dark >/dev/null || warn "papirus-folders failed"
    fi
    rm -rf "$dl"

    # GTK4 / libadwaita apps (Ghostty) read ~/.config/gtk-4.0
    local t="/usr/share/themes/$GTK_THEME/gtk-4.0" f
    if [[ -d $t ]]; then
        mkdir -p "$HOME/.config/gtk-4.0"
        backup "$HOME/.config/gtk-4.0"
        for f in gtk.css gtk-dark.css assets; do ln -sfn "$t/$f" "$HOME/.config/gtk-4.0/$f"; done
    fi

    have_xfce || return
    backup "$HOME/.config/xfce4"
    xset xsettings /Net/ThemeName string "$GTK_THEME"
    xset xfwm4 /general/theme string "$GTK_THEME"
    xset xsettings /Gtk/CursorThemeName string "$CURSOR_THEME"
    xset xsettings /Gtk/CursorThemeSize int 24
    xset xsettings /Net/IconThemeName string Papirus-Dark
    fc-list | grep -qi 'Inter' && {
        xset xsettings /Gtk/FontName string 'Inter 10'
        xset xfwm4 /general/title_font string 'Inter Bold 10'
    }
    xset xsettings /Gtk/MonospaceFontName string 'JetBrainsMono Nerd Font 10'
}

do_wallpaper() {
    step "wallpaper (4K, generated)"
    local dl
    dl="$(mktemp -d)"
    sudo mkdir -p "$WP_DIR"
    local svg=/usr/share/kali-defaults/web/images/kali-dragon-icon.svg
    if [[ -f $svg ]] && command -v magick >/dev/null && python3 -c 'import PIL, numpy' 2>/dev/null; then
        # strip the solid circle + background paths so only the dragon remains
        perl -0pe 's/<circle[^>]*\/>//g; s/<path d="m407\.61[^>]*\/>//g; s/<path d="m282\.31 137\.34[^>]*\/>//g' "$svg" >"$dl/dragon.svg"
        magick -background none -density 900 "$dl/dragon.svg" -trim -resize 1100x1100 "$dl/dragon.png" &&
            python3 -I "$ROOT/wallpaper/gen-wallpaper.py" "$dl/wall.png" "$dl/dragon.png" &&
            sudo install -m 644 "$dl/wall.png" "$WALLPAPER"
    fi
    if [[ ! -f $WALLPAPER ]]; then
        warn "Generator unavailable, using the bundled copy."
        WALLPAPER="$WP_DIR/badasskali-network.jpg"
        sudo install -m 644 "$ROOT/wallpaper/badasskali-network.jpg" "$WALLPAPER"
    fi
    rm -rf "$dl"
    have_xfce || return
    local p
    for p in $(xq -c xfce4-desktop -l | grep -E 'last-image$'); do
        xq -c xfce4-desktop -p "$p" -s "$WALLPAPER"
        xq -c xfce4-desktop -p "${p%last-image}image-style" -s 5 2>/dev/null
    done
}

do_login() {
    step "login screen (LightDM GTK greeter)"
    [[ -f $GREETER ]] || { warn "No $GREETER, skipping."; return; }
    [[ -f $WALLPAPER ]] || WALLPAPER="$WP_DIR/badasskali-network.jpg"
    sudo cp -n "$GREETER" "$GREETER.pre-badasskali"
    local k v
    while IFS='|' read -r k v; do
        if grep -qE "^#?\s*$k\s*=" "$GREETER"; then
            sudo sed -i -E "s#^\#?\s*$k\s*=.*#$k = $v#" "$GREETER"
        else
            sudo sed -i "/^\[greeter\]/a $k = $v" "$GREETER"
        fi
    done <<EOF
background|$WALLPAPER
theme-name|$GTK_THEME
icon-theme-name|Papirus-Dark
cursor-theme-name|$CURSOR_THEME
font-name|Inter 11
EOF
    grep -E '^(background|theme-name|icon-theme-name|cursor-theme-name|font-name)' "$GREETER"
}

do_helpers() {
    step "helper commands -> ~/.local/bin"
    mkdir -p "$HOME/.local/bin" "$HOME/vpn" "$HOME/tmux-logs" "$HOME/Pictures/Screenshots"
    install -m 755 "$ROOT"/bin/* "$HOME/.local/bin/"
    install -m 755 "$ROOT/../configs/bin/bak-upgrade" "$HOME/.local/bin/"
    log "settarget, cleartarget, vpn, bak-panel-net, bak-burp-cert, fix-clipboard, bak-obsidian, bak-bloodhound, bak-upgrade installed"
}

do_shell() {
    step "zsh: \$TARGET/\$VPNIP + aliases, atuin on PATH"
    put_block "$HOME/.zshrc" badasskali-desktop "$ROOT/configs/zsh/desktop.zsh"
    # Atuin installs to ~/.atuin/bin, which the stock .zshrc never adds to PATH
    if [[ -d $HOME/.atuin/bin ]] && ! grep -q '\.atuin/bin' "$HOME/.zshrc"; then
        sed -i '1i export PATH="$HOME/.atuin/bin:$PATH"' "$HOME/.zshrc"
    fi
    zsh -n "$HOME/.zshrc" && log ".zshrc syntax OK"
}

do_tmux() {
    step "tmux: Midnight Cyber bar, pentest keys, pane logging, resurrect/continuum"
    put_block "$HOME/.tmux.conf" "badasskali-desktop: tmux" "$ROOT/configs/tmux/desktop.conf"
    local tpm="$HOME/.tmux/plugins"
    [[ -d $tpm/tpm ]] || git clone -q --depth 1 https://github.com/tmux-plugins/tpm "$tpm/tpm"
    local p
    for p in tmux-resurrect tmux-continuum; do
        [[ -d $tpm/$p ]] || git clone -q --depth 1 "https://github.com/tmux-plugins/$p" "$tpm/$p"
    done
    tmux -L bakchk -f "$HOME/.tmux.conf" new-session -d -s c 2>&1 && tmux -L bakchk kill-server && log "tmux config loads"
}

do_ghostty() {
    step "Ghostty tuning"
    local c="$HOME/.config/ghostty/config"
    put_block "$c" "badasskali-desktop: ghostty" "$ROOT/configs/ghostty/desktop.conf"
    [[ -x $GHOSTTY_BIN ]] && { "$GHOSTTY_BIN" +validate-config && log "Ghostty config valid"; }
}

do_widgets() {
    step "Conky HUD, Rofi launcher, autostart apps"
    mkdir -p "$HOME/.config/conky" "$HOME/.config/rofi" "$HOME/.config/autostart"
    backup "$HOME/.config/conky/badasskali.conf" "$HOME/.config/rofi/config.rasi"
    cp "$ROOT/configs/conky/badasskali.conf" "$HOME/.config/conky/"
    cp "$ROOT/configs/rofi/config.rasi" "$HOME/.config/rofi/"
    local a="$HOME/.config/autostart"
    mk() { printf '[Desktop Entry]\nType=Application\nName=%s\nExec=%s\nX-GNOME-Autostart-enabled=true\nHidden=false\n' "$1" "$2" >"$a/$3.desktop"; }
    mk "BadAssKali HUD" "sh -c 'sleep 5; conky -c $HOME/.config/conky/badasskali.conf'" bak-conky
    mk "CopyQ" "copyq" bak-copyq
    mk "Flameshot" "flameshot" bak-flameshot
    # Kali's autostart resets the genmon widget to its VPN-only script on every login
    local fix="$a/fix-old-genmon-config.desktop"
    [[ -f /etc/xdg/autostart/fix-old-genmon-config.desktop && ! -f $fix ]] && cp /etc/xdg/autostart/fix-old-genmon-config.desktop "$fix"
    [[ -f $fix ]] && { grep -q '^Hidden=true' "$fix" || echo 'Hidden=true' >>"$fix"; }
    if [[ -n ${DISPLAY:-} ]]; then
        pgrep -x conky >/dev/null || setsid -f conky -c "$HOME/.config/conky/badasskali.conf" >/dev/null 2>&1
        pgrep -x copyq >/dev/null || setsid -f copyq >/dev/null 2>&1
        pgrep -x flameshot >/dev/null || setsid -f flameshot >/dev/null 2>&1
    fi
}

do_shortcuts() {
    step "keyboard shortcuts + Ghostty as default terminal"
    have_xfce || return
    local P=/commands/custom k
    sk() { xset xfce4-keyboard-shortcuts "$P/$1" string "$2"; }
    sk '<Super>space' 'rofi -show drun'
    sk '<Super>d' 'rofi -show drun'
    sk '<Super>Tab' 'rofi -show window'
    sk '<Super>v' 'copyq toggle'
    sk '<Super>Return' "$GHOSTTY_BIN"
    sk '<Super>t' "$GHOSTTY_BIN"
    sk '<Primary><Alt>t' "$GHOSTTY_BIN"
    sk 'Print' 'flameshot gui'
    sk '<Shift>Print' "flameshot full -p $HOME/Pictures/Screenshots"
    sk '<Super>s' 'flameshot gui'
    sk '<Super>k' 'keepassxc'
    sk '<Super>b' 'burpsuite'
    sk '<Super>n' 'obsidian'
    # these window-manager defaults clash with the ones above
    for k in '<Super>d' '<Super>Tab'; do xq -c xfce4-keyboard-shortcuts -p "/xfwm4/custom/$k" -r 2>/dev/null; done

    mkdir -p "$HOME/.local/share/xfce4/helpers"
    sed -E "s#^(X-XFCE-Commands(WithParameter)?=)ghostty#\\1$GHOSTTY_BIN#" \
        "$ROOT/configs/xfce/ghostty-helper.desktop" >"$HOME/.local/share/xfce4/helpers/ghostty.desktop"
    local h="$HOME/.config/xfce4/helpers.rc"
    touch "$h"
    if grep -q '^TerminalEmulator=' "$h"; then sed -i 's/^TerminalEmulator=.*/TerminalEmulator=ghostty/' "$h"; else echo 'TerminalEmulator=ghostty' >>"$h"; fi
}

do_panel() {
    step "top panel: dark bar, network/VPN/target widget, clock, CPU graph"
    have_xfce || return
    backup "$HOME/.config/xfce4"
    local genmon clock cpu
    genmon="$(plugin_id genmon)"; clock="$(plugin_id clock)"; cpu="$(plugin_id cpugraph)"
    # genmon writes its in-memory settings back on `xfce4-panel -r`, so quit first.
    xfce4-panel --quit 2>/dev/null; sleep 2
    xq -c xfce4-panel -p /panels/panel-1/background-style -s 1 2>/dev/null || xq -c xfce4-panel -p /panels/panel-1/background-style -n -t uint -s 1
    xq -c xfce4-panel -p /panels/panel-1/background-rgba -n -t double -s 0.067 -t double -s 0.067 -t double -s 0.106 -t double -s 0.94 2>/dev/null ||
        xq -c xfce4-panel -p /panels/panel-1/background-rgba -t double -s 0.067 -t double -s 0.067 -t double -s 0.106 -t double -s 0.94
    xq -c xfce4-panel -p /panels/panel-1/size -s 32 2>/dev/null
    if [[ -n $genmon ]]; then
        xset xfce4-panel "/plugins/plugin-$genmon/command" string "$HOME/.local/bin/bak-panel-net"
        xset xfce4-panel "/plugins/plugin-$genmon/font" string 'JetBrainsMono Nerd Font 9'
        xset xfce4-panel "/plugins/plugin-$genmon/update-period" int 3000
        xset xfce4-panel "/plugins/plugin-$genmon/text" string ''
        printf 'Command=%s\nUseLabel=0\nText=\nUpdatePeriod=3000\nFont=JetBrainsMono Nerd Font 9\n' "$HOME/.local/bin/bak-panel-net" \
            >"$HOME/.config/xfce4/panel/genmon-$genmon.rc"
    else
        warn "No genmon plugin on the panel. Add 'Generic Monitor' and point it at ~/.local/bin/bak-panel-net."
    fi
    if [[ -n $clock ]]; then
        xset xfce4-panel "/plugins/plugin-$clock/digital-time-font" string 'JetBrainsMono Nerd Font Bold 10'
        xset xfce4-panel "/plugins/plugin-$clock/digital-time-format" string '󰥔 %H:%M  󰃭 %a %d %b'
        xset xfce4-panel "/plugins/plugin-$clock/digital-layout" uint 3
    fi
    [[ -n $cpu ]] && xq -c xfce4-panel -p "/plugins/plugin-$cpu/bars-color" -t double -s 0.537 -t double -s 0.706 -t double -s 0.980 -t double -s 1.0 2>/dev/null
    setsid -f xfce4-panel >/dev/null 2>&1; sleep 3
}

do_dock() {
    step "bottom dock (panel-2): auto-hide, 3 groups of launchers"
    have_xfce || return
    local L="$HOME/.config/xfce4/panel" id=101 ids=() gi app f i
    local DOCK_GROUPS=(
        "com.mitchellh.ghostty|ghostty firefox-esr thunar|org.xfce.Thunar"
        "kali-burpsuite|burpsuite kali-zaproxy|zaproxy|org.zaproxy.ZAP caido|kali-caido bak-bloodhound|kali-bloodhound-start|kali-bloodhound kali-wireshark|org.wireshark.Wireshark|wireshark kali-ghidra|ghidra"
        "md.obsidian.Obsidian|obsidian cherrytree|kali-cherrytree kali-code-oss|code-oss org.flameshot.Flameshot|flameshot org.keepassxc.KeePassXC|keepassxc org.remmina.Remmina|remmina"
    )
    xfce4-panel --quit 2>/dev/null; sleep 2
    for gi in "${!DOCK_GROUPS[@]}"; do
        if [[ $gi -gt 0 ]]; then
            xset xfce4-panel "/plugins/plugin-$id" string separator
            xset xfce4-panel "/plugins/plugin-$id/style" uint 1
            ids+=("$id"); id=$((id + 1))
        fi
        for app in ${DOCK_GROUPS[$gi]}; do
            # shellcheck disable=SC2086
            f="$(find_desktop_file ${app//|/ })" || { warn "dock: skip $app (not installed)"; continue; }
            rm -rf "$L/launcher-$id"; mkdir -p "$L/launcher-$id"
            cp "$f" "$L/launcher-$id/$id.desktop"
            xset xfce4-panel "/plugins/plugin-$id" string launcher
            xq -c xfce4-panel -p "/plugins/plugin-$id/items" -r 2>/dev/null
            xq -c xfce4-panel -p "/plugins/plugin-$id/items" -n -a -t string -s "$id.desktop"
            ids+=("$id"); id=$((id + 1))
        done
    done
    local args=()
    for i in "${ids[@]}"; do args+=(-t int -s "$i"); done
    xq -c xfce4-panel -p /panels/panel-2/plugin-ids -r 2>/dev/null
    xq -c xfce4-panel -p /panels/panel-2/plugin-ids -n -a "${args[@]}"
    xq -c xfce4-panel -p /panels -r 2>/dev/null
    xq -c xfce4-panel -p /panels -n -a -t int -s 1 -t int -s 2
    xset xfce4-panel /panels/panel-2/position string 'p=10;x=0;y=0'
    xset xfce4-panel /panels/panel-2/position-locked bool true
    xset xfce4-panel /panels/panel-2/length double 1
    xset xfce4-panel /panels/panel-2/length-adjust bool true
    xset xfce4-panel /panels/panel-2/size uint 52
    xset xfce4-panel /panels/panel-2/icon-size uint 40
    xset xfce4-panel /panels/panel-2/autohide-behavior uint 1
    xset xfce4-panel /panels/panel-2/background-style uint 1
    xset xfce4-panel /panels/panel-2/border-width uint 6
    xq -c xfce4-panel -p /panels/panel-2/background-rgba -r 2>/dev/null
    xq -c xfce4-panel -p /panels/panel-2/background-rgba -n -t double -s 0.094 -t double -s 0.094 -t double -s 0.145 -t double -s 0.88
    setsid -f xfce4-panel >/dev/null 2>&1; sleep 3
    log "dock: ${#ids[@]} items"
}

do_firefox() {
    step "Firefox ESR: pentest extensions, prefs, FoxyProxy 'Burp' profile"
    [[ -f $FIREFOX_POLICY ]] || { sudo mkdir -p "$(dirname "$FIREFOX_POLICY")"; echo '{"policies":{}}' | sudo tee "$FIREFOX_POLICY" >/dev/null; }
    sudo cp -n "$FIREFOX_POLICY" "$FIREFOX_POLICY.pre-badasskali"
    cp "$ROOT/configs/firefox/foxyproxy-burp.json" "$HOME/foxyproxy-burp.json"
    sudo python3 -I - "$FIREFOX_POLICY" "$HOME/foxyproxy-burp.json" <<'PY'
import json, sys
f, fp = sys.argv[1], sys.argv[2]
d = json.load(open(f)); p = d.setdefault("policies", {})
amo = "https://addons.mozilla.org/firefox/downloads/latest/{}/latest.xpi"
exts = {  # IDs verified against addons.mozilla.org
    "foxyproxy@eric.h.jung": "foxyproxy-standard",
    "wappalyzer@crunchlabz.com": "wappalyzer",
    "{c3c10168-4186-445c-9c5b-63f12b8e2c87}": "cookie-editor",
    "{f1423c11-a4e2-4709-a0f8-6d6a68c83d08}": "hacktools",
    "{a6c4a591-f1b2-4f03-b3ff-767e5bedf4e7}": "user-agent-string-switcher",
    "uBlock0@raymondhill.net": "ublock-origin",
    "addon@darkreader.org": "darkreader",
}
es = p.setdefault("ExtensionSettings", {})
for eid, slug in exts.items():
    es[eid] = {"installation_mode": "normal_installed", "install_url": amo.format(slug)}
p.setdefault("Preferences", {}).update({
    "browser.theme.content-theme": {"Value": 0, "Status": "default"},
    "browser.theme.toolbar-theme": {"Value": 0, "Status": "default"},
    "network.proxy.allow_hijacking_localhost": {"Value": True, "Status": "default"},
    "network.captive-portal-service.enabled": {"Value": False, "Status": "default"},
    "browser.aboutConfig.showWarning": {"Value": False, "Status": "default"},
})
p.setdefault("3rdparty", {}).setdefault("Extensions", {})["foxyproxy@eric.h.jung"] = json.load(open(fp))
json.dump(d, open(f, "w"), indent=2)
print("policies.json updated:", len(es), "extensions")
PY
    log "Restart Firefox to apply. For Burp's CA: open Burp, then run 'bak-burp-cert'."
}

do_groups() {
    step "groups"
    getent group docker >/dev/null && { sudo usermod -aG docker "$USER" && log "added $USER to docker (log out/in)"; }
    getent group wireshark >/dev/null && sudo usermod -aG wireshark "$USER"
}

for s in "${ALL_STEPS[@]}"; do
    want "$s" && "do_$s"
done

echo
log "Desktop setup finished. Backups (if any): $BACKUP"
log "Log out and back in once to apply theme, dock, autostart apps and group changes."
