# 🖥️ BadAssKali Desktop: the VAPT workstation build

This is the full record of how a stock Kali XFCE VM was turned into an all-in-one
workstation for client VAPT projects and hacking labs, on top of the BadAssKali
terminal install. You can reproduce it with one script or do each step by hand.

<img src="../assets/desktop-wallpaper-preview.jpg" alt="BadAssKali desktop wallpaper" width="100%" />

- **Tested on:** Kali Rolling (2026), XFCE, VMware, 12 vCPU, 16 GB RAM
- **Look:** Catppuccin Mocha, **blue** accent (no purple), Papirus-Dark icons, Inter for the UI, JetBrainsMono Nerd Font for code

---

## TL;DR

On a new system, from a terminal **inside your XFCE desktop**:

```bash
git clone https://github.com/Madhav-Sai/BadAssKali.git
cd BadAssKali
./install.sh          # the default "full" profile includes the desktop (module 21)
# then log out and back in once
```

`./install.sh` also pins the Kali mirror to `kali.download` automatically, so the 403 problem below doesn't break a fresh install.
If you ran the installer over SSH (no display), the theme, panel and dock steps are skipped. Finish them later from inside XFCE with `./desktop/install-desktop.sh`.
Use `./install.sh --no-desktop` to leave the desktop alone.

Options:

```bash
./desktop/install-desktop.sh --only theme,wallpaper,panel   # just some steps
./desktop/install-desktop.sh --skip packages,firefox        # everything except these
./desktop/install-desktop.sh --https-mirror                 # if your network blocks some packages (see below)
```

Steps, in order: `mirror packages obsidian bloodhound fonts theme wallpaper login helpers shell tmux ghostty widgets shortcuts panel dock firefox groups`.
Each step backs up what it changes, either next to the file (`*.pre-badasskali`) or under `~/.config-backup-<timestamp>/`.

---

## What you get

### Look
| Item | Value |
|---|---|
| GTK / window theme | `catppuccin-mocha-blue-standard+default` (also linked into `~/.config/gtk-4.0` for Ghostty and other GTK4 apps) |
| Cursors | `catppuccin-mocha-blue-cursors`, size 24 |
| Icons | Papirus-Dark with Catppuccin blue folders |
| Fonts | Inter 10 (UI), Inter Bold 10 (titles), JetBrainsMono Nerd Font 10 (mono), installed system-wide |
| Wallpaper | 4K generated: glowing Kali dragon flowing into a network graph, on the desktop **and** the login screen |
| Login screen | LightDM GTK greeter using the same theme, icons, cursor, font and wallpaper |

### Top panel
- Dark, slightly transparent bar, 32 px.
- **Network widget** (`bak-panel-net` in a genmon plugin): `󰈀 LAN IP  󰖂 VPN IP  󰓾 target  󰉋 engagement`. Click it to copy the VPN IP, or the LAN IP when the VPN is off.
- Nerd-font clock `󰥔 HH:MM  󰃭 Day DD Mon` and a blue CPU graph.

### Bottom dock (auto-hides)
| Core | Offensive | Productivity |
|---|---|---|
| Ghostty, Firefox, Thunar | Burp, ZAP, Caido, BloodHound, Wireshark, Ghidra | Obsidian, CherryTree, Code-OSS, Flameshot, KeePassXC, Remmina |

### Desktop widget (Conky, top right)
Host and uptime, CPU, RAM and disk bars, LAN, VPN, target, engagement, network speed and top processes.

### Keyboard shortcuts
| Key | Action |
|---|---|
| `Super+Space` / `Super+D` | Rofi app launcher |
| `Super+Tab` | Rofi window switcher |
| `Super+V` | Clipboard history (CopyQ) |
| `Print` / `Super+S` | Flameshot screenshot |
| `Shift+Print` | Full screenshot to `~/Pictures/Screenshots` |
| `Super+Enter` / `Super+T` / `Ctrl+Alt+T` | Ghostty |
| `Super+B` | Burp Suite |
| `Super+K` | KeePassXC |
| `Super+N` | Obsidian |

Ghostty is also the XFCE default terminal.

### Shell helpers
| Command | What it does |
|---|---|
| `settarget 10.10.11.5` (alias `t`) | Sets the target. It shows in the panel, Conky and tmux, and as `$TARGET` in zsh. |
| `cleartarget` | Clears it |
| `vpn` / `vpn up htb` / `vpn down` / `vpn status` / `vpn log` / `vpn ip` | Lab VPN helper. Put `.ovpn` (or WireGuard `.conf`) files in `~/vpn`. `$VPNIP` follows the tunnel. |
| `listen 443` | `rlwrap nc -lvnp 443` |
| `www` | Lists Windows binaries and serves the current folder on port 8000 |
| `myip` | LAN and VPN IPs |
| `bak-burp-cert` | Trusts Burp's CA **in Firefox only** (open Burp first) |
| `fix-clipboard` | Restarts host↔VM copy/paste (VMware Tools user daemon) and CopyQ |
| `bak-upgrade` (or `badasskali upgrade`) | Updates every installed tool: apt, pipx, cargo, Go, ProjectDiscovery, nuclei templates, Obsidian, oh-my-zsh/p10k and tmux plugins. `--list`, `--only a,b`, `--skip a,b`, `--dry-run` |
| `bak-obsidian` | Installs or updates Obsidian from its official releases, SHA-256 verified (`--check` to compare versions) |
| `bhstart` / `bhstop` / `bhstatus` | Start, stop or check BloodHound CE (`bak-bloodhound`). Web UI on http://127.0.0.1:9090, because 8080 is Burp's proxy. Another port: `BH_PORT=9191 bhstart` |
| `bhcollect` | `bloodhound-ce-python -c All --zip` (the CE collector; legacy `bloodhound-python` output won't import into CE) |

### tmux: Midnight Cyber (prefix stays `Ctrl+b`)
| Key | Action |
|---|---|
| `prefix \|` / `prefix -` | Split, keeping the current directory |
| `Alt+h/j/k/l` or `prefix h/j/k/l` | Move between panes |
| `prefix H/J/K/L` | Resize panes (repeatable) |
| `Alt+1..9` / `Alt+Left/Right` | Go to window / previous or next window |
| `prefix Tab` | Last window |
| `prefix z` / `prefix X` | Zoom pane / kill pane (asks first) |
| `prefix Alt+1/2/3` | Layout: side by side, stacked, tiled |
| `prefix S` | Synchronise typing across panes (asks first) |
| `prefix Enter` | Copy mode (vi keys: `v` select, `V` line, `Ctrl+v` block, `y` copy) |
| `prefix p` | Paste the tmux buffer |
| `prefix Shift+P` | Toggle recording of the pane |
| `prefix Alt+p` | Save the pane's whole scrollback to a file |
| `prefix t` | Set the target |
| `prefix f` / `prefix N` | fzf session switcher / new or existing session by name |
| `prefix g` | Popup shell |
| `prefix r` | Reload the config |

**Every pane is recorded** to `~/tmux-logs/pane-<id>-<date-time>.log` (mode 600, folder 700) from the moment it opens, for engagement evidence. `REC` on the status bar means the current pane is being recorded. Each pane keeps 1,000,000 lines of history.

Mouse: drag to select and copy, double-click for a word, triple-click for a line, wheel to scroll back. Copies reach the system clipboard through OSC 52, which Ghostty allows (`clipboard-write = allow`). Middle-click paste and dragging pane borders are turned off to avoid accidents.

The status bar sits at the bottom in charcoal, emerald and ice blue. The session name turns amber while the prefix is pressed. On the right: `REC`, `COPY` and `SYNC` flags, the target, the `tun0` VPN IP and the clock. Sessions are auto-saved every 15 minutes and restored by resurrect and continuum.

To start recording panes that were already open before you loaded this config, run once inside tmux:

```bash
tmux list-panes -a -F '#{pane_id}' | while read -r pane; do
    tmux pipe-pane -o -t "$pane" "umask 077; cat >> '$HOME/tmux-logs/pane-${pane#%}-$(date +%Y%m%d-%H%M%S).log'"
done
```

### Ghostty
Font size 12 with 12% taller cells, 0.93 opacity, 16 px padding, a 150×42 window, and 200 MB of scrollback. Copy on select is off: copy explicitly, or let tmux copy through OSC 52 (`clipboard-write = allow`). Programs must ask before reading the clipboard (`clipboard-read = ask`). You get a desktop notification when a command that ran over 30 s finishes while the window is unfocused.

| Key | Action |
|---|---|
| `Ctrl+Shift+S` | Save the whole scrollback to a file (evidence) |
| `Ctrl+Shift+Alt+S` | Copy the screen contents to a file |
| `Ctrl+Shift+F` | Search |
| `Ctrl+Shift+P` | Command palette |
| `Ctrl+Shift+arrows` | Resize splits |
| `Ctrl+Shift+R` | Reload the config |
| `Ctrl+=` / `Ctrl+-` / `Ctrl+0` | Font size |
| `Alt+1..9` | Passed through to tmux |

### Firefox ESR (policy-managed)
- Extensions that install on next launch: FoxyProxy, Wappalyzer, Cookie-Editor, HackTools, User-Agent Switcher, uBlock Origin, Dark Reader.
- A FoxyProxy **"Burp"** profile for `127.0.0.1:8080`. If it doesn't appear, import `~/foxyproxy-burp.json` yourself.
- Prefs: allow proxying localhost, no captive-portal pings, no about:config warning.
- Burp's CA goes into **Firefox only**, through `bak-burp-cert`. It is never added to the system store, so other tools don't silently trust intercepted traffic.

### Tools
Everything in [`desktop/packages.txt`](../desktop/packages.txt) is installed on top of the base modules. That includes the Kali web, passwords, RE, info-gathering, vuln, post-exploitation, reporting, database, exploitation and windows-resources collections. It also adds Burp, ZAP, Caido, BloodHound CE, Sliver, Havoc, Villain, Empire and Starkiller, ligolo-ng, chisel, evil-winrm, penelope, PEASS, nishang, powercat, Ghidra, jadx, apktool, Docker and Podman, Code-OSS, CherryTree, KeePassXC and Remmina. It also adds the newer AD tools Kali packages (SharpHound, mitm6, krbrelayx, ldeep, pypykatz, lsassy) and web-discovery tools (gowitness, arjun, dalfox, uro, trufflehog). About 54 main tools were spot-checked to run from zsh.

**Obsidian** comes from its official GitHub releases, not Kali, whose package is several versions behind. `bak-obsidian` checks the SHA-256 that GitHub publishes for the download. On amd64 it installs the official `.deb`. On arm64 it installs the tarball into `/opt/Obsidian` and removes Kali's old package so the menu doesn't show two entries. `bak-upgrade` keeps it current.

**BloodHound CE** is Kali's `bloodhound` package (it *is* the Community Edition). The `bloodhound` step runs Kali's `bloodhound-setup`, which creates the PostgreSQL database and gives Neo4j a random password (saved in `/etc/bhapi/bhapi.json`), moves the web UI from 8080 (Burp's proxy port) to `127.0.0.1:9090`, then stops Neo4j to save RAM. Use `bhstart` or the dock icon rather than Kali's `bloodhound-start`, which waits for 8080 and would open Burp instead. Run `bhstart`, log in as `admin` / `admin`, and set a new password when asked. Collect with `bhcollect -d DOMAIN -u USER -p PASS -ns DC_IP` and upload the zip.

---

## Step by step (manual version)

The commands match what `install-desktop.sh` does. Run them as your user from an XFCE terminal.

### 0. Base install and the fixes it needed

```bash
./install.sh --yes
```

The first run failed four modules (`01-packages`, `07-ghostty`, `10-yazi`, `18-autorecon`). The cause was `http.kali.org` redirecting to a mirror that returned **403 Forbidden**. Fix:

```bash
sudo cp /etc/apt/sources.list.d/kali.sources{,.bak}
sudo sed -i 's#http://http.kali.org/kali/#http://kali.download/kali/#' /etc/apt/sources.list.d/kali.sources
sudo apt-get update
./install.sh --yes --only 01,07,10,18
```

**Atuin not starting:** Atuin installs to `~/.atuin/bin`, which `.zshrc` never added to PATH, so its init line skipped itself. Add this near the top of `~/.zshrc`:

```bash
export PATH="$HOME/.atuin/bin:$PATH"
```

**False "missing" results from `verify.sh`:** `certipy` is installed by Kali as `certipy-ad`. The ProjectDiscovery tools (`subfinder`, `naabu`, `dnsx`, `katana`) live in `~/.pdtm/go/bin`, which only zsh adds to PATH, so they look missing when checked from bash.

### 1. Packages
```bash
grep -vE '^\s*(#|$)' desktop/packages.txt | xargs sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y
```

**Office network note:** a corporate proxy 403'd or corrupted plain-HTTP downloads of packages that contain Windows payloads (`windows-binaries`, `ncat-w32`, `powercat`, `nishang`, `dex2jar`, `villain`). Switching apt to HTTPS fixed it:
```bash
sudo sed -i 's#http://kali.download/kali/#https://kali.download/kali/#' /etc/apt/sources.list.d/kali.sources
sudo apt-get update && sudo apt-get install -y windows-binaries ncat-w32 powercat nishang dex2jar villain kali-tools-windows-resources
```
> ⚠️ That bypasses a filter your company may have put there on purpose. Check with IT first, or install those packages from another network.

Ghidra needs its JDK first. If it fails, run `sudo apt-get install -y openjdk-25-jdk ghidra`.

### 2. Fonts (fixes the hex boxes)
Nerd Font icons showed as hex boxes in the panel because the font was only installed per user. Install it system-wide:
```bash
sudo mkdir -p /usr/local/share/fonts/JetBrainsMonoNerd
sudo cp ~/.local/share/fonts/JetBrainsMono*NerdFont*.ttf /usr/local/share/fonts/JetBrainsMonoNerd/
sudo fc-cache -f && fc-cache -f
```

### 3. Theme, cursors and icons
```bash
cd "$(mktemp -d)"
curl -LO "https://github.com/catppuccin/gtk/releases/download/v1.0.3/catppuccin-mocha-blue-standard%2Bdefault.zip"
curl -LO https://github.com/catppuccin/cursors/releases/download/v2.0.0/catppuccin-mocha-blue-cursors.zip
unzip -q 'catppuccin-mocha-blue-standard+default.zip' && unzip -q catppuccin-mocha-blue-cursors.zip
sudo cp -r catppuccin-mocha-blue-standard+default /usr/share/themes/
sudo cp -r catppuccin-mocha-blue-cursors /usr/share/icons/

git clone --depth 1 https://github.com/catppuccin/papirus-folders.git
sudo cp -r papirus-folders/src/* /usr/share/icons/Papirus/
curl -LO https://raw.githubusercontent.com/PapirusDevelopmentTeam/papirus-folders/master/papirus-folders
sudo bash papirus-folders -C cat-mocha-blue --theme Papirus-Dark

T=catppuccin-mocha-blue-standard+default
xfconf-query -c xsettings -p /Net/ThemeName -s "$T"
xfconf-query -c xfwm4     -p /general/theme -s "$T"
xfconf-query -c xsettings -p /Gtk/CursorThemeName -s catppuccin-mocha-blue-cursors
xfconf-query -c xsettings -p /Net/IconThemeName -s Papirus-Dark
xfconf-query -c xsettings -p /Gtk/FontName -s 'Inter 10'
xfconf-query -c xfwm4     -p /general/title_font -s 'Inter Bold 10'
xfconf-query -c xsettings -p /Gtk/MonospaceFontName -s 'JetBrainsMono Nerd Font 10'

# GTK4 apps (Ghostty)
mkdir -p ~/.config/gtk-4.0
for f in gtk.css gtk-dark.css assets; do ln -sfn /usr/share/themes/$T/gtk-4.0/$f ~/.config/gtk-4.0/$f; done
```

### 4. Wallpaper
`desktop/wallpaper/gen-wallpaper.py` (Pillow + NumPy) draws the 3840×2160 image. It has a gradient base, blue, sapphire and teal glows, a faint hex grid, a 120-node network graph, the glowing Kali dragon, and the tagline *"authorized testing only · stay in scope · document everything"*. The dragon comes from Kali's own SVG with the solid background circle removed; otherwise recolouring turns it into a blob. A pre-rendered copy is at `desktop/wallpaper/badasskali-network.jpg`.

```bash
for p in $(xfconf-query -c xfce4-desktop -l | grep 'last-image$'); do
  xfconf-query -c xfce4-desktop -p "$p" -s /usr/share/backgrounds/badasskali/badasskali-network.png
done
```

### 5. Login screen
In `/etc/lightdm/lightdm-gtk-greeter.conf`, under `[greeter]`:
```ini
background = /usr/share/backgrounds/badasskali/badasskali-network.png
theme-name = catppuccin-mocha-blue-standard+default
icon-theme-name = Papirus-Dark
cursor-theme-name = catppuccin-mocha-blue-cursors
font-name = Inter 11
```

### 6. Helpers, shell, tmux and Ghostty
- Copy `desktop/bin/*` to `~/.local/bin/`.
- Append `desktop/configs/zsh/desktop.zsh` to `~/.zshrc`.
- Append `desktop/configs/tmux/desktop.conf` to `~/.tmux.conf`. Then install TPM with `git clone https://github.com/tmux-plugins/tpm ~/.tmux/plugins/tpm` and press `prefix I` for resurrect and continuum. Logging and clipboard are built in, so tmux-logging and tmux-yank are not needed.
- Append `desktop/configs/ghostty/desktop.conf` to `~/.config/ghostty/config`, then check it with `ghostty +validate-config`.

### 7. Conky, Rofi and autostart
- `desktop/configs/conky/badasskali.conf` → `~/.config/conky/`
- `desktop/configs/rofi/config.rasi` → `~/.config/rofi/`
- Autostart entries for Conky (5 s delay), CopyQ and Flameshot go in `~/.config/autostart/`.

### 8. Panel widget, the tricky part
The panel's Generic Monitor (genmon) plugin pointed at Kali's VPN-only script, so it showed nothing when no VPN was up. Two things kept undoing the change:
1. **`/etc/xdg/autostart/fix-old-genmon-config.desktop`** resets the widget on every login. Disable it by copying it to `~/.config/autostart/` and adding `Hidden=true`.
2. **genmon writes its in-memory settings back to xfconf on `xfce4-panel -r`**, which overwrites your change. Quit the panel first, then set the values, then start it again:
```bash
xfce4-panel --quit
ID=15   # find yours: xfconf-query -c xfce4-panel -lv | grep genmon
xfconf-query -c xfce4-panel -p /plugins/plugin-$ID/command -s ~/.local/bin/bak-panel-net
xfconf-query -c xfce4-panel -p /plugins/plugin-$ID/font -s 'JetBrainsMono Nerd Font 9'
xfconf-query -c xfce4-panel -p /plugins/plugin-$ID/update-period -s 3000
setsid -f xfce4-panel
```

### 9. Dock
The bottom dock is a second XFCE panel (`panel-2`): centred, 52 px tall with 40 px icons, auto-hiding when a window overlaps it, with separators between the three groups. See `do_dock` in the installer.
Gotcha: don't name a bash array `GROUPS`. It's a reserved variable, and the app list was silently ignored.

### 10. Firefox and Burp
The installer edits `/usr/lib/firefox-esr/distribution/policies.json`. No package owns that file, so updates don't overwrite it. Then:
1. Open Burp, choose **Temporary project**, then **Start Burp**.
2. Run `bak-burp-cert`.
3. Restart Firefox, then switch FoxyProxy to **Burp**.

### 11. Groups and logging in again
```bash
sudo usermod -aG docker,wireshark "$USER"
```
Log out and back in. This applies the theme to open apps, the dock, the autostart apps and the new groups.

---

## Troubleshooting

| Symptom | Fix |
|---|---|
| Hex boxes instead of icons | Do step 2, then run `xfce4-panel -r` |
| Panel widget empty or reverted | Step 8: disable `fix-old-genmon-config`, quit the panel, set the values, start it again |
| `E: Failed to fetch ... 403` | Do step 0 (pin `kali.download`). For Windows-payload packages behind a corporate proxy, use `--https-mirror` (with permission). |
| Atuin doesn't start | Add `~/.atuin/bin` to PATH (step 0) |
| Ghostty shortcut does nothing | The desktop session PATH may lack `~/.local/bin`. The installer uses Ghostty's full path. |
| Purple bits left over | Everything uses blue `#89b4fa`, with sapphire `#74c7ec` as the second accent. Run `grep -r cba6f7 ~/.config ~/.tmux.conf` to find any purple (`cba6f7`) left behind. |
| Copy/paste between host and VM stopped, or `Ctrl+Shift+V` pastes nothing in Ghostty | Run `fix-clipboard`. If it still fails, enable copy and paste in VMware on the host: VM → Settings → Options → Guest Isolation. |
| Obsidian missing from the dock after an update | Re-run `./desktop/install-desktop.sh --only dock`. It uses the official `md.obsidian.Obsidian` launcher (`/opt/Obsidian`). |
| BloodHound CE says the Neo4j credentials are wrong | Run `sudo bloodhound-setup` in a normal terminal; it asks for the Neo4j password and saves it. |
| `gh` or another Go tool says `no such host` while `curl` works | The VM's DNS server (VMware NAT) sends malformed replies that Go rejects. Use public DNS: `nmcli con mod "Wired connection 1" ipv4.dns "1.1.1.1 8.8.8.8" ipv4.ignore-auto-dns yes && nmcli con up "Wired connection 1"` |
| Burp HTTPS warnings in Firefox | Run `bak-burp-cert` while Burp is open, then restart Firefox |

## Undo

- XFCE settings: restore from `~/.config-backup-<timestamp>/`, then log out and back in.
- Login screen: `sudo cp /etc/lightdm/lightdm-gtk-greeter.conf.pre-badasskali /etc/lightdm/lightdm-gtk-greeter.conf`
- Firefox: `sudo cp /usr/lib/firefox-esr/distribution/policies.json.pre-badasskali /usr/lib/firefox-esr/distribution/policies.json`
- apt: `sudo cp /etc/apt/sources.list.d/kali.sources.pre-badasskali /etc/apt/sources.list.d/kali.sources`
- Shell, tmux and Ghostty: delete the `# >>> badasskali-desktop ... >>>` blocks.
