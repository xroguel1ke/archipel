#!/usr/bin/env bash
# Archipel for KDE Plasma 6 – installer
# Usage: ./install.sh            interactive
#        ./install.sh --defaults  accept the default answer for every question (no prompts)
set -uo pipefail

REPO="$(cd "$(dirname "$0")" && pwd)"
STATE="$HOME/.local/share/archipel-kde"
DATA="$HOME/.local/share/archipel"
DEFAULTS=0; [[ "${1:-}" == "--defaults" ]] && DEFAULTS=1
TODO=()          # things the user must do by hand afterwards
NEWPKGS=()       # packages installed by this script (for uninstall)

c_acc=$'\e[38;5;205m'; c_dim=$'\e[2m'; c_ok=$'\e[32m'; c_warn=$'\e[33m'; c_off=$'\e[0m'
say()  { printf '%s==>%s %s\n' "$c_acc" "$c_off" "$*"; }
ok()   { printf '  %s✓%s %s\n' "$c_ok" "$c_off" "$*"; }
warn() { printf '  %s!%s %s\n' "$c_warn" "$c_off" "$*"; }
have() { command -v "$1" >/dev/null 2>&1; }
# also counts the -bin/-git builds of a package (e.g. darkly-bin for darkly): they conflict with
# each other, so trying to install the plain AUR package next to them would only fail
installed() { local v; for v in "$1" "$1-bin" "$1-git"; do pacman -Q "$v" >/dev/null 2>&1 && return 0; done; return 1; }

# ask KEY "Question" default(y/n)  -> sets OPT_KEY=1/0
ask() {
    local key="$1" q="$2" def="$3" ans
    if (( DEFAULTS )); then ans="$def"
    else
        local hint="[Y/n]"; [[ "$def" == n ]] && hint="[y/N]"
        read -r -p "  $q $hint " ans; ans="${ans:-$def}"
    fi
    [[ "$ans" =~ ^[YyJj] ]] && printf -v "OPT_$key" 1 || printf -v "OPT_$key" 0
}

# ---------------------------------------------------------------- checks
say "Archipel for KDE Plasma 6"
[[ "$EUID" -eq 0 ]] && { echo "Please run as your normal user (not root)."; exit 1; }
have pacman || { echo "This installer supports Arch-based systems (pacman) only."; exit 1; }
have plasmashell || { echo "KDE Plasma is not installed."; exit 1; }
PLASMA_VER=$(plasmashell --version 2>/dev/null | awk '{print $2}')
[[ "${PLASMA_VER%%.*}" == 6 ]] || warn "Made for Plasma 6, found $PLASMA_VER – continuing anyway."
AUR=""; for h in paru yay; do have $h && { AUR=$h; break; }; done
[[ -z "$AUR" ]] && warn "No AUR helper (paru/yay) found – AUR parts (panel widgets, Klassy, Darkly, Equibop, Spicetify, Millennium) will be skipped."
# the theme was called "Kitty Neon" before; its files and backup use the old names
[[ -d "$HOME/.local/share/kitty-neon-kde" ]] && { echo "An install of the old version (Kitty Neon) was found. Remove it first with the old uninstaller:"; echo "  git -C \"$REPO\" checkout kitty-neon-final && \"$REPO/uninstall.sh\" && git -C \"$REPO\" checkout main"; exit 1; }
[[ -f "$STATE/installed" ]] && warn "Archipel seems to be installed already – re-running updates it (your original backup is kept)."

# ---------------------------------------------------------------- questions
echo; say "Choose what to install (Enter = default)"
ask PANEL    "Replace your panels with the Archipel island panel? (pinned apps are kept)" y
ask DESKTOP  "Add the desktop widgets (system info, clock, audio visualizers)?" y
ask SCREENS  "Lock screen and login screen always show your current wallpaper? (login screen: sudo once)" y
ask WALLS    "Copy the 66 Archipel wallpapers (6 scenes x 11 colors, light + dark) to your Pictures/Wallpapers folder?" y
ask STYLE    "Install the Klassy window decoration + Darkly application style (AUR)?" y
ask ICONS    "Install the Reversal icon theme with wallpaper-matched folder colors?" y
ask ROUNDED  "Install the rounded-corners KWin effect (AUR, rebuilt automatically after KDE updates)?" y
ask KITTY    "Use the Archipel kitty.conf (font, transparency, tabs)? (No = only add the color include)" y
ask STARSHIP "Install Starship prompt with the Archipel config?" y
ask FASTFETCH "Install fastfetch with the Archipel config?" y
ask FISH "Install the fish shell setup (Starship prompt, zoxide, fzf, bat, colored autosuggestions)?" y
OPT_DEFSHELL=0; (( OPT_FISH )) && [[ "$(getent passwd "$USER" | cut -d: -f7)" != */fish ]] && ask DEFSHELL "Make fish your default shell?" y
ask DEFTERM "Make kitty your default terminal (Ctrl+Alt+T, 'Open terminal here')?" y
OPT_EQUIBOP=0; OPT_DISCORD=0
if ls -d "$HOME/.config/"{vesktop,equibop,Vencord,Equicord,legcord} >/dev/null 2>&1 || installed vesktop || installed vesktop-bin; then
    ask DISCORD "Theme your Discord client (Vesktop/Equibop/Vencord) with the live Midnight theme?" y
fi
ask EQUIBOP "Install Equibop (Discord client with Equicord plugins)?" n
OPT_EQUIBOPAUTO=0; (( OPT_EQUIBOP )) && ask EQUIBOPAUTO "Start Equibop automatically (minimized) at login? (replaces a Vesktop autostart)" n
OPT_SPICE=0; OPT_SPOTPORT=0
if installed spotify-launcher || installed spotify || [[ -d "$HOME/.local/share/spotify-launcher" ]]; then
    ask SPICE "Theme Spotify with Spicetify (AUR)?" y
else
    ask SPICE "Install Spotify (official spotify-launcher) and theme it with Spicetify (AUR)?" y
fi
if (( OPT_SPICE )); then
    echo "  ${c_warn}Live color switching in Spotify needs its debug port on 127.0.0.1 (any local program could then control Spotify).${c_off}"
    ask SPOTPORT "Enable the Spotify debug port for live switching? (No = Spotify restarts when paused)" y
fi
OPT_STEAM=0
if installed steam || [[ -d "$HOME/.local/share/Steam" ]]; then
    ask STEAM "Theme Steam with Millennium + Adwaita for Steam (AUR, beta software, hooks into the Steam client)?" y
fi
OPT_MILLONLY=0; OTHERS=""
if (( OPT_STEAM )); then
    OTHERS=$(getent passwd | awk -F: -v me="$USER" '$3>=1000 && $3<60000 && $1!=me {print $6}' | while read -r h; do sudo test -e "$h/.local/share/Steam" 2>/dev/null && echo "$h"; done)
    if [[ -n "$OTHERS" ]]; then
        echo "  ${c_warn}Millennium would also hook into the Steam client of other users on this PC: $(echo $OTHERS)${c_off}"
        ask MILLONLY "Keep Millennium only for your user (adds a pacman hook)?" y
    fi
fi
OPT_CLAUDE=0; [[ -d "$HOME/.claude" ]] && ask CLAUDE "Set Claude Code to the 'dark-ansi' theme (follows the terminal colors)?" y
echo "  ${c_dim}Weather under the desktop clock: 'auto' finds your location via GeoClue + BeaconDB (sends nearby"
echo "  Wi-Fi networks / your IP to beacondb.net), or enter a fixed city (only the city name is looked up).${c_off}"
WEATHER="auto"
if (( ! DEFAULTS )); then read -r -p "  Weather location – 'auto', a city name, or 'off' [auto]: " WEATHER; WEATHER="${WEATHER:-auto}"; fi
ask AUTOSTART "Re-apply the theme after every login (recommended)?" y

# ---------------------------------------------------------------- backup
echo; say "Backing up your current configuration"
mkdir -p "$STATE"
PATHS=(
  .config/kdeglobals .config/kwinrc .config/plasma-org.kde.plasma.desktop-appletsrc .config/plasmashellrc
  .config/plasmarc .config/kscreenlockerrc .config/kglobalshortcutsrc .config/klassy .config/darklyrc
  .config/kitty/kitty.conf .config/kitty/archipel-colors.conf .config/starship.toml .config/fastfetch
  .config/fish/config.fish .config/fish/conf.d/archipel.fish .config/fish/fish_variables .config/fish/functions/fastfetch.fish
  .config/panel-colorizer .config/spicetify .config/spotify-launcher.conf .config/millennium
  .config/vesktop/settings/settings.json .config/equibop/settings/settings.json
  .config/vesktop/themes/archipel.theme.css .config/equibop/themes/archipel.theme.css
  .config/autostart/archipel.desktop .config/autostart/kde-plugin-check.desktop
  .config/autostart/equibop-minimized.desktop .config/autostart/vesktop-minimized.desktop
  .config/gtk-3.0/settings.ini .config/gtk-4.0/settings.ini .config/gtk-3.0/colors.css .config/gtk-4.0/colors.css
  .claude/settings.json
  .local/share/archipel .local/share/color-schemes/ArchipelA.colors .local/share/color-schemes/ArchipelB.colors
  .local/share/plasma/plasmoids/archipel.switcher .local/share/plasma/plasmoids/archipel.sysinfo
  .local/share/plasma/plasmoids/archipel.clock .local/share/plasma/plasmoids/archipel.weather .local/share/fonts/archipel
  .local/bin/archipel .local/bin/kde-plugin-check .local/state/kde-plugin-check.json
  .local/bin/archipel-screens .local/state/archipel-screens .config/systemd/user/archipel-screens.path
  .config/systemd/user/archipel-screens.service .config/systemd/user/default.target.wants/archipel-screens.path
  .local/bin/archipel-brave-tabs .config/systemd/user/archipel-brave-tabs.path
  .config/systemd/user/archipel-brave-tabs.service .config/systemd/user/default.target.wants/archipel-brave-tabs.path
  .local/share/Steam/millennium/themes/Adwaita-for-Steam .local/share/kwin/scripts/archipel-vizpause
  .cache/archipel .config/cava .config/dconf/user .local/share/plasma/desktoptheme/archipel
)
if [[ ! -f "$STATE/backup.tar" ]]; then
    : > "$STATE/existed.txt"; : > "$STATE/missing.txt"
    for p in "${PATHS[@]}"; do
        if [[ -e "$HOME/$p" ]]; then echo "$p" >> "$STATE/existed.txt"; else echo "$p" >> "$STATE/missing.txt"; fi
    done
    tar -cpf "$STATE/backup.tar" -C "$HOME" -T "$STATE/existed.txt" 2>/dev/null || true
    # icon themes are only removed if we created them
    for t in Reversal-pink Reversal-pink-dark; do [[ -e "$HOME/.local/share/icons/$t" ]] || echo ".local/share/icons/$t" >> "$STATE/missing.txt"; done
    pacman -Qq | sort > "$STATE/packages-before.txt"
    ok "Backup saved to $STATE"
else
    ok "Keeping the backup from the first installation"
fi

# ---------------------------------------------------------------- packages
pkg_repo() {  # install repo packages if missing
    local need=(); for p in "$@"; do installed "$p" || need+=("$p"); done
    (( ${#need[@]} )) || return 0
    sudo pacman -S --needed --noconfirm "${need[@]}" >/dev/null && NEWPKGS+=("${need[@]}") && ok "Installed ${need[*]}" \
        || warn "Could not install ${need[*]}"
}
AURLOG="$STATE/aur-build.log"   # full paru/yay output, so failures can be diagnosed
pkg_aur() {
    [[ -n "$AUR" ]] || { warn "Skipped (no AUR helper): $*"; return 1; }
    local need=(); for p in "$@"; do installed "$p" || need+=("$p"); done
    (( ${#need[@]} )) || return 0
    mkdir -p "$STATE"
    # one package at a time: a single failing package must not take the others down with it
    local p okp=() bad=()
    for p in "${need[@]}"; do
        printf '\n===== %s  %s -S %s\n' "$(date '+%F %T')" "$AUR" "$p" >> "$AURLOG"
        printf '  %s…%s building %s (AUR, can take a while – log: %s)\n' "$c_dim" "$c_off" "$p" "$AURLOG"
        $AUR -S --needed --noconfirm --skipreview "$p" >> "$AURLOG" 2>&1 \
            || $AUR -S --needed --noconfirm "$p" >> "$AURLOG" 2>&1
        if installed "$p"; then okp+=("$p"); else bad+=("$p"); fi
    done
    (( ${#okp[@]} )) && { NEWPKGS+=("${okp[@]}"); ok "Installed ${okp[*]}"; }
    (( ${#bad[@]} )) && { warn "AUR packages failed: ${bad[*]} – see $AURLOG"; return 1; }
    return 0
}

echo; say "Installing packages (you may be asked for your password)"
pkg_repo python python-pillow python-websockets librsvg imagemagick xdg-user-dirs cava ttf-jetbrains-mono-nerd git
[[ "$WEATHER" == auto ]] && pkg_repo geoclue
pkg_aur plasma6-applets-panel-colorizer plasma6-applets-plasmusic-toolbar plasma6-applets-kurve-git
(( OPT_STYLE ))     && pkg_aur klassy darkly
# the repo package is often built for an older KWin and then never loads -> replace with the AUR build
(( OPT_ROUNDED ))   && { [[ "$(pacman -Q kwin-effect-rounded-corners 2>/dev/null | cut -d' ' -f1)" == kwin-effect-rounded-corners ]] \
                           && sudo pacman -R --noconfirm kwin-effect-rounded-corners >/dev/null; pkg_aur kwin-effect-rounded-corners-git; }
(( OPT_KITTY ))     && pkg_repo kitty
(( OPT_STARSHIP ))  && pkg_repo starship
(( OPT_FASTFETCH )) && pkg_repo fastfetch
(( OPT_FISH ))      && pkg_repo fish starship zoxide fzf fd bat
(( OPT_DEFTERM ))   && pkg_repo kitty
if (( OPT_EQUIBOP )); then   # prebuilt repo package where available (CachyOS), else the AUR binary
    if installed equibop; then :; elif pacman -Si equibop >/dev/null 2>&1; then pkg_repo equibop; else pkg_aur equibop-bin; fi
fi
if (( OPT_SPICE )); then
    installed spotify-launcher || installed spotify || pkg_repo spotify-launcher
    # spicetify-cli's build runs esbuild's node install script, but the PKGBUILD does not
    # list nodejs as a makedepend (and pnpm does not pull it in everywhere, e.g. CachyOS)
    installed spicetify-cli || pkg_repo nodejs
    pkg_aur spicetify-cli
fi
(( OPT_STEAM ))     && pkg_aur millennium

# ---------------------------------------------------------------- files
echo; say "Installing Archipel files"
PICS=$(xdg-user-dir PICTURES 2>/dev/null); [[ -z "$PICS" || "$PICS" == "$HOME" ]] && PICS="$HOME/Pictures"
WALLDIR="$PICS/Wallpapers"
mkdir -p "$HOME/.local/bin" "$DATA"/{palettes,tools,templates} "$HOME/.local/share/plasma/plasmoids" "$HOME/.config/panel-colorizer/presets" "$WALLDIR"
install -m755 "$REPO/bin/archipel" "$REPO/bin/kde-plugin-check" "$REPO/bin/archipel-screens" "$HOME/.local/bin/"
cp "$REPO/share/palettes/"*.json "$DATA/palettes/"
cp "$REPO/share/tools/"*.py "$DATA/tools/"
for pl in archipel.switcher archipel.sysinfo archipel.clock archipel.weather; do
    rm -rf "$HOME/.local/share/plasma/plasmoids/$pl"; cp -r "$REPO/plasmoids/$pl" "$HOME/.local/share/plasma/plasmoids/"
done
sed -i "s|@HOME@|$HOME|g; s|@WALLDIR@|$WALLDIR|g" "$HOME/.local/share/plasma/plasmoids/archipel.switcher/contents/ui/main.qml"
for pr in "Archipel Islands" "Archipel Flat"; do
    rm -rf "$HOME/.config/panel-colorizer/presets/$pr"; cp -r "$REPO/share/panel-colorizer/$pr" "$HOME/.config/panel-colorizer/presets/"
done
# start menu logo template (CachyOS logo recolored per palette; only on CachyOS)
CL=/usr/share/icons/hicolor/scalable/apps/org.cachyos.hello.svg
[[ -f $CL ]] && sed -e 's/#0a8/@PURPLE@/g; s/#0cf/@ACCENT@/g; s/#0fc/@ACCENT2@/g; s/#008066/@BLUE@/g' "$CL" > "$DATA/templates/cachyos-cyber.svg"
ok "Theme tool, widgets and presets"

# fonts (OFL, from the Google Fonts repository)
FD="$HOME/.local/share/fonts/archipel"; mkdir -p "$FD"
for u in "orbitron/Orbitron%5Bwght%5D.ttf" "audiowide/Audiowide-Regular.ttf" "oxanium/Oxanium%5Bwght%5D.ttf" "sharetechmono/ShareTechMono-Regular.ttf"; do
    n=$(basename "$u" | sed 's/%5B/[/;s/%5D/]/'); [[ -f "$FD/$n" ]] || curl -sfL "https://github.com/google/fonts/raw/main/ofl/$u" -o "$FD/$n"
done
fc-cache -f "$FD" >/dev/null; ok "Fonts (Orbitron & co.)"

(( OPT_WALLS )) && { cp -n "$REPO/wallpapers/"*.jpg "$WALLDIR/" && ok "66 wallpapers in $WALLDIR"; }
(( OPT_ICONS )) && { python3 -I "$DATA/tools/make-icons.py" && ok "Icon theme"; }

# ---------------------------------------------------------------- KDE look
echo; say "Configuring KDE"
if (( OPT_STYLE )) && installed klassy; then
    kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key library org.kde.klassy
    kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key theme Klassy
    # Klassy only picks up button settings reliably when loaded as a preset via klassy-settings,
    # so build a "Archipel" preset from the default preset of the installed Klassy version.
    K=(--file klassy/klassyrc)
    KP=$(ls /usr/lib/qt6/plugins/org.kde.kdecoration3.kcm/klassydecoration/presets/Klassy.klpw 2>/dev/null)
    if [[ -n "$KP" ]] && have klassy-settings; then
        python3 - "$KP" "$DATA/Archipel.klpw" <<'EOF2'
import re, sys
src = open(sys.argv[1]).read()
src = re.sub(r"^\[Windeco Preset [^\]]+\]$", "[Windeco Preset Archipel]", src, flags=re.M)
want = {"WindowCornerRadius": "12", "TitleBarOpacityActive": "88", "TitleBarOpacityInactive": "88",
        "BlurTransparentTitleBars": "true", "ApplyOpacityToHeader": "true", "ColorizeWindowOutlineWithButton": "false",
        # thin window outline so title bars stand out: subtle accent shimmer (active), soft contrast (inactive)
        "WindowOutlineStyleActive": "WindowOutlineAccentWithContrast", "WindowOutlineStyleInactive": "WindowOutlineContrast",
        "WindowOutlineAccentWithContrastOpacityActive": "40", "WindowOutlineContrastOpacityInactive": "15",
        "WindowOutlineThickness": "1", "DrawTitleBarSeparator": "true"}
for a in ("Active", "Inactive"):
    for k in ("ShowOutlineOnHover", "ShowOutlineOnPress", "ShowCloseOutlineOnHover", "ShowCloseOutlineOnPress",
              "ShowOutlineNormally", "ShowCloseOutlineNormally"):
        want[k + a] = "false"          # no frames around buttons
    for k in ("ShowBackgroundOnHover", "ShowBackgroundOnPress"):
        want[k + a] = "true"           # accent fill on hover (close: red)
    want["VaryColorIcon" + a] = "LightestHover"
lines = src.split("\n"); seen = set()
for i, l in enumerate(lines):
    k = l.split("=", 1)[0]
    if k in want:
        lines[i] = f"{k}={want[k]}"; seen.add(k)
lines += [f"{k}={v}" for k, v in want.items() if k not in seen]
open(sys.argv[2], "w").write("\n".join(lines).rstrip("\n") + "\n")
EOF2
        klassy-settings -i "$DATA/Archipel.klpw" >/dev/null 2>&1 && klassy-settings -w "Archipel" >/dev/null 2>&1 \
            || warn "Could not load the Klassy preset – select 'Archipel' in System Settings → Window Decorations → Klassy."
    else
        warn "Klassy preset tools not found – using Klassy defaults."
    fi
    # Electron apps (e.g. Signal) flicker with translucent title bars
    for kv in Enabled=true ExceptionWindowPropertyType=0 ExceptionWindowPropertyPattern=signal OpaqueTitleBar=true PreventApplyOpacityToHeader=true; do
        kwriteconfig6 "${K[@]}" --group "Windeco Exception 0" --key "${kv%%=*}" "${kv#*=}"; done
    ok "Klassy window decoration"
fi
if (( OPT_STYLE )) && installed darkly; then
    kwriteconfig6 --file kdeglobals --group KDE --key widgetStyle Darkly
    # translucent + blurred everywhere (Dolphin: file view too, so the window looks uniform)
    for k in MenuBarOpacity ToolBarOpacity TabBarOpacity DolphinSidebarOpacity DolphinViewOpacity; do kwriteconfig6 --file darklyrc --group Style --key $k 70; done
    kwriteconfig6 --file darklyrc --group Style --key TransparentDolphinView true
    kwriteconfig6 --file darklyrc --group Style --key MenuOpacity 80
    # Brave/Chromium (Qt theme): darker tab strip so the active tab stands out; follows the color scheme
    install -m755 "$REPO/bin/archipel-brave-tabs" "$HOME/.local/bin/"
    mkdir -p "$HOME/.config/systemd/user"
    cp "$REPO/share/systemd/archipel-brave-tabs."{path,service} "$HOME/.config/systemd/user/"
    systemctl --user daemon-reload && systemctl --user enable --now archipel-brave-tabs.path >/dev/null 2>&1
    "$HOME/.local/bin/archipel-brave-tabs" || true
    ok "Darkly application style"
fi
kwriteconfig6 --file kwinrc --group Plugins --key blurEnabled true
if (( OPT_DESKTOP )); then
    # stop the audio visualizers while windows cover them (saves CPU)
    mkdir -p "$HOME/.local/share/kwin/scripts"; rm -rf "$HOME/.local/share/kwin/scripts/archipel-vizpause"
    cp -r "$REPO/share/kwin/archipel-vizpause" "$HOME/.local/share/kwin/scripts/"
    kwriteconfig6 --file kwinrc --group Plugins --key archipel-vizpauseEnabled true
fi
kwriteconfig6 --file kwinrc --group Effect-blur --key BlurStrength 8
kwriteconfig6 --file kwinrc --group Effect-blur --key NoiseStrength 0
# Plasma style: rounded, blurred flyouts (same look with and without maximized windows)
PS="$HOME/.local/share/plasma/desktoptheme/archipel"; rm -rf "$PS"; mkdir -p "$PS"
cp "$REPO/share/plasma-style/metadata.json" "$REPO/share/plasma-style/plasmarc" "$PS/"
for sub in dialogs translucent/dialogs solid/dialogs opaque/dialogs; do
    mkdir -p "$PS/$sub"; cp "$REPO/share/plasma-style/dialogs/background.svgz" "$PS/$sub/"; done
[[ -d /usr/share/plasma/desktoptheme/darkly/widgets ]] && cp -r /usr/share/plasma/desktoptheme/darkly/widgets "$PS/widgets"
rm -rf "$HOME/.cache/plasma_theme_"*.kcache "$HOME/.cache/ksvg-elements"
plasma-apply-desktoptheme archipel >/dev/null 2>&1 && ok "Plasma style (rounded, blurred flyouts)"
if (( OPT_ROUNDED )) && installed kwin-effect-rounded-corners-git; then
    kwriteconfig6 --file kwinrc --group Plugins --key kwin4_effect_shapecornersEnabled true
    # rounds every window, also apps that draw their own title bar (Brave, Steam …); same radius as Klassy, no outline lines
    for kv in Size=12 InactiveCornerRadius=12 Inclusions=steam IncludeNormalWindows=true IncludeDialogs=true \
              ActiveOutlineThickness=0 InactiveOutlineThickness=0 ActiveSecondOutlineThickness=0 InactiveSecondOutlineThickness=0 \
              ActiveOuterOutlineThickness=0 InactiveOuterOutlineThickness=0; do
        kwriteconfig6 --file kwinrc --group Round-Corners --key "${kv%%=*}" "${kv#*=}"; done
    "$HOME/.local/bin/kde-plugin-check" --mark >/dev/null
    ok "Rounded corners effect"
fi
qdbus6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1

# ---------------------------------------------------------------- apps
echo; say "Configuring apps"
mkdir -p "$HOME/.config/kitty"
if (( OPT_KITTY )); then
    cp "$REPO/config/kitty/kitty.conf" "$HOME/.config/kitty/kitty.conf"; ok "kitty.conf"
elif [[ -f "$HOME/.config/kitty/kitty.conf" ]] && ! grep -q 'archipel-colors.conf' "$HOME/.config/kitty/kitty.conf"; then
    printf '\n# Archipel colors\ninclude archipel-colors.conf\n' >> "$HOME/.config/kitty/kitty.conf"; ok "Kitty color include"
fi
(( OPT_STARSHIP )) && { cp "$REPO/config/starship.toml" "$HOME/.config/starship.toml"; ok "starship.toml";
    (( OPT_FISH )) || TODO+=("Starship: add 'starship init fish | source' (fish) or 'eval \"\$(starship init bash)\"' (bash) to your shell config if it is not there yet."); }
(( OPT_FASTFETCH )) && { mkdir -p "$HOME/.config/fastfetch"; cp "$REPO/config/fastfetch/config.jsonc" "$HOME/.config/fastfetch/config.jsonc"; ok "fastfetch config"; }

if (( OPT_FISH )); then
    mkdir -p "$HOME/.config/fish"; cp "$REPO/config/fish/config.fish" "$HOME/.config/fish/config.fish"; ok "fish config"
fi
if (( OPT_DEFSHELL )); then
    getent passwd "$USER" | cut -d: -f7 > "$STATE/previous-shell"
    sudo chsh -s /usr/bin/fish "$USER" >/dev/null && ok "fish is now your default shell" \
        || TODO+=("Default shell: run 'chsh -s /usr/bin/fish'")
fi
if (( OPT_DEFTERM )) && have kitty; then
    kwriteconfig6 --file kdeglobals --group General --key TerminalApplication kitty
    kwriteconfig6 --file kdeglobals --group General --key TerminalService kitty.desktop
    ok "kitty is now the default terminal"
fi

# Discord
discord_enable() {  # client dir name
    local d="$HOME/.config/$1"; mkdir -p "$d/themes" "$d/settings"
    local f="$d/settings/settings.json"
    if pgrep -u "$USER" -f "/$1" >/dev/null 2>&1 && [[ -f "$f" ]]; then
        TODO+=("Discord ($1): open Settings → Themes and enable 'archipel.theme.css' (the client was running during install).")
    else
        python3 - "$f" <<'EOF'
import json, os, sys
f = sys.argv[1]
d = json.load(open(f)) if os.path.exists(f) else {}
t = d.setdefault("enabledThemes", [])
if "archipel.theme.css" not in t:
    t.append("archipel.theme.css")
json.dump(d, open(f, "w"), indent=2)
EOF
    fi
}
if (( OPT_EQUIBOP )) && installed equibop; then
    discord_enable equibop
    if (( OPT_EQUIBOPAUTO )); then
        mkdir -p "$HOME/.config/autostart"
        printf '[Desktop Entry]\nType=Application\nName=Equibop (minimized)\nExec=equibop --start-minimized\nX-KDE-autostart-phase=2\n' > "$HOME/.config/autostart/equibop-minimized.desktop"
        [[ -f "$HOME/.config/autostart/vesktop-minimized.desktop" ]] && mv "$HOME/.config/autostart/vesktop-minimized.desktop" "$STATE/vesktop-minimized.desktop.disabled"
        ok "Equibop (autostart minimized)"
    else
        ok "Equibop"
    fi
    TODO+=("Equibop: start it once and log in to Discord.")
fi
if (( OPT_DISCORD )); then
    DC=(); for c in vesktop equibop Vencord Equicord; do [[ -d "$HOME/.config/$c" ]] && { discord_enable "$c"; DC+=("$c"); }; done
    (( ${#DC[@]} )) && ok "Discord theme (${DC[*]})" || warn "No Discord client config found – start your client once and re-run the installer."
fi

# Spotify
SPL="$HOME/.local/share/spotify-launcher/install/usr/share/spotify"
spotify_first_run() {  # spotify-launcher downloads Spotify on its first start; Spotify writes its prefs on start
    [[ -d "$SPL/Apps" && -f "$HOME/.config/spotify/prefs" ]] && return 0
    say "Starting Spotify once so it downloads itself (up to a few minutes) …"
    spotify-launcher >/dev/null 2>&1 &
    local i
    for ((i = 0; i < 300; i++)); do [[ -d "$SPL/Apps" ]] && break; sleep 1; done
    for ((i = 0; i < 30; i++)); do [[ -f "$HOME/.config/spotify/prefs" ]] && break; sleep 1; done
    sleep 2
    pkill -u "$USER" -x spotify; pkill -u "$USER" -f '^spotify-launcher'; sleep 2
    [[ -d "$SPL/Apps" ]]
}
if (( OPT_SPICE )) && ! have spicetify; then
    warn "Spicetify could not be installed (AUR) – Spotify stays unthemed. Install spicetify-cli and re-run the installer."
    TODO+=("Spotify: install spicetify-cli (AUR) and re-run ./install.sh.")
elif (( OPT_SPICE )); then
    # debug port first, so Spotify already starts with it (live switching)
    if (( OPT_SPOTPORT )); then
        if installed spotify-launcher; then
            printf '[spotify]\nextra_arguments = ["--remote-debugging-port=9222", "--remote-allow-origins=*"]\n' > "$HOME/.config/spotify-launcher.conf"; ok "Spotify debug port (live switching)"
        else TODO+=("Spotify live switching: start Spotify with --remote-debugging-port=9222 --remote-allow-origins=*"); fi
    fi
    installed spotify-launcher && { spotify_first_run || warn "Spotify did not finish downloading."; }
    SP=""; for d in "$SPL" /opt/spotify /usr/share/spotify; do [[ -d "$d/Apps" ]] && { SP="$d"; break; }; done
    # system-wide installs (AUR 'spotify') are root-owned – Spicetify docs: make them writable
    if [[ -n "$SP" && ! -w "$SP/Apps" && "$SP" != "$HOME"/* ]]; then
        sudo chmod a+wr "$SP" && sudo chmod -R a+wr "$SP/Apps" && ok "Made $SP writable for Spicetify"
    fi
    if [[ -n "$SP" && -w "$SP/Apps" ]]; then
        mkdir -p "$HOME/.config/spicetify/Themes/Archipel"
        spicetify config spotify_path "$SP" current_theme Archipel color_scheme Base inject_css 1 replace_colors 1 >/dev/null 2>&1
        [[ -f "$HOME/.config/spotify/prefs" ]] && spicetify config prefs_path "$HOME/.config/spotify/prefs" >/dev/null 2>&1
        "$HOME/.local/bin/archipel" apply >/dev/null 2>&1   # writes color.ini
        pkill -u "$USER" -x spotify
        if spicetify backup apply >/dev/null 2>&1 || spicetify apply >/dev/null 2>&1; then ok "Spicetify"
        else warn "Spicetify apply failed – run 'spicetify backup apply' by hand."; TODO+=("Spotify: run 'spicetify backup apply' once."); fi
        pkill -u "$USER" -x spotify
        TODO+=("Spotify: after Spotify updates itself, run 'spicetify backup apply' once.")
        [[ ! -f "$HOME/.config/spotify/prefs" ]] && TODO+=("Spotify: start Spotify once, then run 'spicetify backup apply'.")
    else
        warn "Spotify install not writable/found – run 'spicetify backup apply' manually (see Spicetify docs)."
        TODO+=("Spotify: start Spotify once, then re-run ./install.sh (or set up Spicetify manually).")
    fi
fi

# Steam
if (( OPT_STEAM )) && installed millennium; then
    T="$HOME/.local/share/Steam/millennium/themes/Adwaita-for-Steam"
    rm -rf "$T"; mkdir -p "$(dirname "$T")"
    git clone -q --depth 1 https://github.com/tkashkin/Adwaita-for-Steam "$T" && rm -rf "$T/.git" "$T/screenshots"
    if pgrep -u "$USER" -x steam >/dev/null; then
        STEAM_RUNNING=1
        TODO+=("Steam: quit Steam completely (Steam → Exit), start it again and select 'Adwaita for Steam' in Steam → Millennium → Themes.")
    else
        mkdir -p "$HOME/.config/millennium"
        python3 - <<'EOF'
import json, os
f = os.path.expanduser("~/.config/millennium/config.json")
c = json.load(open(f)) if os.path.exists(f) else {}
th = c.setdefault("themes", {})
th["activeTheme"] = "Adwaita-for-Steam"
th.setdefault("conditions", {})["Adwaita-for-Steam"] = {"Color scheme": "System", "Accent color": "System",
    "Window controls theme": "Breeze (KDE)", "Window controls layout": "Windows", "Font": "System", "Color theme": "Adwaita"}
json.dump(c, open(f, "w"), indent=2)
EOF
    fi
    ok "Steam theme (Millennium + Adwaita for Steam)"
    if [[ -n "$OTHERS" ]]; then
        if (( OPT_MILLONLY )); then
            RM=""; for h in $OTHERS; do RM+=" $h/.local/share/Steam/ubuntu12_64/libXtst.so.6 $h/.local/share/Steam/steamrt64/libXtst.so.6"; done
            printf '[Trigger]\nOperation = Install\nOperation = Upgrade\nType = Package\nTarget = millennium\n\n[Action]\nDescription = Millennium: only for %s\nWhen = PostTransaction\nExec = /usr/bin/rm -f%s\n' "$USER" "$RM" \
                | sudo tee /etc/pacman.d/hooks/zz-archipel-millennium.hook >/dev/null
            sudo rm -f $RM; echo "/etc/pacman.d/hooks/zz-archipel-millennium.hook" >> "$STATE/system-files.txt"
            ok "Millennium limited to $USER"
        fi
    fi
    (( ${STEAM_RUNNING:-0} )) || TODO+=("Steam: start Steam once so Millennium loads the theme.")
fi

# Claude Code
if (( OPT_CLAUDE )); then
    python3 - <<'EOF'
import json, os
f = os.path.expanduser("~/.claude/settings.json")
d = json.load(open(f)) if os.path.exists(f) else {}
d["theme"] = "dark-ansi"
json.dump(d, open(f, "w"), indent=2)
EOF
    ok "Claude Code theme dark-ansi"
fi

# Lock + login screen follow the desktop wallpaper
if (( OPT_SCREENS )); then
    mkdir -p "$HOME/.config/systemd/user"
    cp "$REPO/share/systemd/archipel-screens."{path,service} "$HOME/.config/systemd/user/"
    systemctl --user daemon-reload && systemctl --user enable --now archipel-screens.path >/dev/null 2>&1
    LOGINDIR=/usr/local/share/archipel-login; LOGINIMG="$LOGINDIR/current.jpg"; GREETER=""
    if getent passwd plasmalogin >/dev/null; then          # Plasma Login Manager
        GREETER=/etc/plasmalogin.conf
    elif installed sddm; then                              # SDDM: per-theme background override
        T=$(grep -hs '^Current=' /etc/sddm.conf /etc/sddm.conf.d/*.conf | tail -1 | cut -d= -f2); T=${T:-breeze}
        [[ -d "/usr/share/sddm/themes/$T" ]] && GREETER="/usr/share/sddm/themes/$T/theme.conf.user"
    fi
    if [[ -n "$GREETER" ]]; then
        sudo install -d -m755 -o "$USER" -g "$(id -gn)" "$LOGINDIR"
        echo "$LOGINDIR" >> "$STATE/system-files.txt"
        if [[ ! -e "$STATE/greeter.conf.orig" && ! -e "$STATE/greeter.conf.none" ]]; then
            if [[ -f "$GREETER" ]]; then cp "$GREETER" "$STATE/greeter.conf.orig"; else touch "$STATE/greeter.conf.none"; fi
            echo "$GREETER" > "$STATE/greeter.conf.path"
        fi
        if [[ "$GREETER" == /etc/plasmalogin.conf ]]; then
            sudo kwriteconfig6 --file "$GREETER" --group Greeter --key WallpaperPluginId org.kde.image
            sudo kwriteconfig6 --file "$GREETER" --group Greeter --group Wallpaper --group org.kde.image --group General --key Image "file://$LOGINIMG"
        else
            sudo kwriteconfig6 --file "$GREETER" --group General --key type image
            sudo kwriteconfig6 --file "$GREETER" --group General --key background "$LOGINIMG"
        fi
        sudo chmod 644 "$GREETER"
        echo "$LOGINIMG" > "$DATA/login-image"
        ok "Lock + login screen follow the wallpaper"
    else
        warn "Login screen: no Plasma Login / SDDM theme found – only the lock screen follows the wallpaper"
    fi
    "$HOME/.local/bin/archipel-screens" --force >/dev/null 2>&1 || true
fi

# Autostart
mkdir -p "$HOME/.config/autostart"
if (( OPT_AUTOSTART )); then
    printf '[Desktop Entry]\nType=Application\nName=Archipel Theme\nComment=Restores colors and wallpaper theme after login\nExec=sh -c '"'"'sleep 6; ARCHIPEL_LOGIN=1 %s/.local/bin/archipel apply'"'"'\nX-KDE-autostart-phase=2\nNoDisplay=true\n' "$HOME" > "$HOME/.config/autostart/archipel.desktop"
    ok "Re-apply after login"
fi
if (( OPT_ROUNDED || OPT_STYLE )); then
    printf '[Desktop Entry]\nType=Application\nName=KDE plugin rebuild check\nExec=sh -c '"'"'sleep 20; %s/.local/bin/kde-plugin-check'"'"'\nX-KDE-autostart-phase=2\nNoDisplay=true\n' "$HOME" > "$HOME/.config/autostart/kde-plugin-check.desktop"
    "$HOME/.local/bin/kde-plugin-check" --mark >/dev/null
fi

# ---------------------------------------------------------------- Plasma layout + first apply
echo; say "Applying the theme"
[[ -f "$DATA/state.json" ]] || python3 - "$WALLDIR" <<'EOF'
import json, os, sys, glob
walls = sorted(glob.glob(sys.argv[1] + "/neon-city-pink.jpg")) or sorted(glob.glob(sys.argv[1] + "/*.[jp][pn]g"))
json.dump({"auto": True, "tint": True, "palette": "archipel", "wallpaper": walls[0] if walls else ""},
          open(os.path.expanduser("~/.local/share/archipel/state.json"), "w"), indent=1)
EOF
if pgrep -u "$USER" -x plasmashell >/dev/null; then
    systemctl --user restart plasma-plasmashell.service 2>/dev/null || { kquitapp6 plasmashell; (plasmashell >/dev/null 2>&1 &); }
    for _ in $(seq 1 30); do qdbus6 org.kde.plasmashell /PlasmaShell >/dev/null 2>&1 && break; sleep 1; done; sleep 4
    if (( OPT_PANEL || OPT_DESKTOP )); then
        JS=$(sed -e "s|@PRESETS@|$HOME/.config/panel-colorizer/presets/|" -e "s|@WANT_PANEL@|$([[ $OPT_PANEL == 1 ]] && echo true || echo false)|" \
                 -e "s|@WANT_DESKTOP@|$([[ $OPT_DESKTOP == 1 ]] && echo true || echo false)|" "$REPO/share/layout.js")
        qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$JS" >/dev/null && ok "Panel and desktop layout"
    fi
    "$HOME/.local/bin/archipel" apply >/dev/null 2>&1 && ok "Colors applied"
    W=$(python3 -c "import json,os;print(json.load(open(os.path.expanduser('~/.local/share/archipel/state.json'))).get('wallpaper',''))")
    [[ -n "$W" ]] && "$HOME/.local/bin/archipel" wallpaper "$W" >/dev/null 2>&1
    if [[ "$WEATHER" == off ]]; then "$HOME/.local/bin/archipel" weather off >/dev/null 2>&1
    elif [[ "$WEATHER" == auto ]]; then
        if [[ ! -f /etc/geoclue/conf.d/90-archipel.conf ]]; then
            printf '# Archipel: location for the weather line\n[wifi]\nenable=true\nurl=https://api.beacondb.net/v1/geolocate\nsubmit-data=false\n\n[where-am-i]\nallowed=true\nsystem=false\nusers=\n' \
                | sudo tee /etc/geoclue/conf.d/90-archipel.conf >/dev/null && echo "/etc/geoclue/conf.d/90-archipel.conf" >> "$STATE/system-files.txt"
            sudo systemctl restart geoclue 2>/dev/null
        fi
        "$HOME/.local/bin/archipel" weather auto >/dev/null 2>&1 && ok "Weather location: automatic" \
            || TODO+=("Weather: automatic location failed – set a city with: archipel weather <city>")
    else
        "$HOME/.local/bin/archipel" weather "$WEATHER" >/dev/null 2>&1 && ok "Weather location: $WEATHER" \
            || TODO+=("Weather: city '$WEATHER' not found – set it with: archipel weather <city>")
    fi
else
    TODO+=("Log in to Plasma and run: ~/.local/bin/archipel apply")
fi

# ---------------------------------------------------------------- finish
printf '%s\n' "${NEWPKGS[@]}" >> "$STATE/packages-installed.txt"
date -Is > "$STATE/installed"
echo; say "Done!"
echo "  Wallpaper switcher: ${c_acc}Meta+Space${c_off}  ·  CLI: archipel wallpaper|auto|tint|apply"
TODO+=("Brave (optional): Settings → Appearance → Theme 'QT' and Mode 'Device' – then Brave and web apps follow the theme and light/dark mode.")
TODO+=("Log out and back in once so every app picks up the new style and icons.")
echo; say "Things you still have to do yourself:"
i=1; for t in "${TODO[@]}"; do echo "  $i. $t"; i=$((i+1)); done
echo; echo "  ${c_dim}Undo everything with: $REPO/uninstall.sh${c_off}"
