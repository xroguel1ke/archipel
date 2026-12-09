#!/usr/bin/env bash
# Archipel for KDE Plasma 6 – installer
# Usage: ./install.sh             a few questions, then everything runs on its own
#        ./install.sh --defaults  no questions (first run: defaults, later runs: your previous choices)
#        ./install.sh --equibop   additionally install the Equibop Discord client
#        ./install.sh --no-packages  install nothing with pacman/AUR (other distros: install the
#                                 packages listed in the README yourself first; untested there)
# Run again later to update: with the previous choices this is a quick run (no questions, no sudo,
# your panel layout stays untouched).
set -uo pipefail

REPO="$(cd "$(dirname "$0")" && pwd)"
STATE="$HOME/.local/share/archipel-kde"
DATA="$HOME/.local/share/archipel"
DEFAULTS=0; WANT_EQUIBOP=0; NOPKG=0
for a in "$@"; do case "$a" in
    --defaults) DEFAULTS=1 ;;
    --equibop)  WANT_EQUIBOP=1 ;;
    --no-packages) NOPKG=1 ;;
    -h|--help)  sed -n '2,9s/^# \{0,1\}//p' "$0"; exit 0 ;;
    *) echo "Unknown option: $a (try --help)"; exit 1 ;;
esac; done
QUICK=0          # update of an existing install with the saved choices
TODO=()          # things the user must do by hand afterwards
NEWPKGS=()       # packages installed by this script (for uninstall)
STEP=0; STEPS=6

c_acc=$'\e[38;5;205m'; c_b=$'\e[1m'; c_dim=$'\e[2m'; c_ok=$'\e[32m'; c_warn=$'\e[33m'; c_off=$'\e[0m'
step() { STEP=$((STEP+1)); printf '\n%s[%d/%d]%s %s%s%s\n' "$c_acc" "$STEP" "$STEPS" "$c_off" "$c_b" "$*" "$c_off"; }
ok()   { printf '   %s✓%s %s\n' "$c_ok" "$c_off" "$*"; }
warn() { printf '   %s!%s %s\n' "$c_warn" "$c_off" "$*"; }
info() { printf '   %s%s%s\n' "$c_dim" "$*" "$c_off"; }
die()  { printf '\n  %s✗%s %s\n' "$c_warn" "$c_off" "$*"; exit 1; }
have() { command -v "$1" >/dev/null 2>&1; }
# also counts the -bin/-git builds of a package (e.g. darkly-bin for darkly): they conflict with
# each other, so trying to install the plain AUR package next to them would only fail
installed() {
    local v
    if (( NOPKG )); then   # no package database to ask: look for what the package provides
        case "$1" in
            darkly)   compgen -G "/usr/lib*/qt6/plugins/styles/darkly*.so" >/dev/null || compgen -G "/usr/lib/*/qt6/plugins/styles/darkly*.so" >/dev/null ;;
            klassy)   have klassy-settings ;;
            kwin-effect-rounded-corners*) compgen -G "/usr/lib*/qt6/plugins/kwin/effects/plugins/kwin4_effect_shapecorners*" >/dev/null || compgen -G "/usr/lib/*/qt6/plugins/kwin/effects/plugins/kwin4_effect_shapecorners*" >/dev/null ;;
            spicetify-cli) have spicetify ;;
            millennium)    have millennium || [[ -d /usr/lib/millennium ]] ;;
            sddm)          have sddm ;;
            *)             have "$1" ;;
        esac
        return
    fi
    for v in "$1" "$1-bin" "$1-git"; do pacman -Q "$v" >/dev/null 2>&1 && return 0; done; return 1
}

# ask KEY "Label" "what it does" default(y/n)  -> sets OPT_KEY=1/0
ask() {
    local key="$1" label="$2" q="$3" def="$4" ans
    if (( DEFAULTS )); then ans="$def"
    else
        local hint="Y/n"; [[ "$def" == n ]] && hint="y/N"
        printf '  %s%-9s%s %s\n' "$c_acc" "$label" "$c_off" "$q"
        read -r -p "            [$hint] " ans; ans="${ans:-$def}"
    fi
    [[ "$ans" =~ ^[YyJj] ]] && printf -v "OPT_$key" 1 || printf -v "OPT_$key" 0
}

# ---------------------------------------------------------------- checks
printf '\n  %s╭────────────────────────────────────────────╮%s\n' "$c_acc" "$c_off"
printf   '  %s│%s  %sARCHIPEL%s  ·  wallpaper-driven KDE theme   %s│%s\n' "$c_acc" "$c_off" "$c_b" "$c_off" "$c_acc" "$c_off"
printf   '  %s╰────────────────────────────────────────────╯%s\n\n' "$c_acc" "$c_off"
[[ "$EUID" -eq 0 ]] && die "Please run as your normal user (not root)."
(( NOPKG )) || have pacman || die "No pacman found. On other distros install the packages from the README yourself and use --no-packages."
have plasmashell || die "KDE Plasma is not installed."
PLASMA_VER=$(plasmashell --version 2>/dev/null | awk '{print $2}')
[[ "${PLASMA_VER%%.*}" == 6 ]] || warn "Made for Plasma 6, found $PLASMA_VER – continuing anyway."
AUR=""; for h in paru yay; do have $h && { AUR=$h; break; }; done
(( NOPKG )) && AUR=""
(( ! NOPKG )) && [[ -z "$AUR" ]] && warn "No AUR helper (paru/yay): panel widgets, Klassy, Darkly, Spicetify and Millennium are skipped."
# the theme was called "Kitty Neon" before; its files and backup use the old names
[[ -d "$HOME/.local/share/kitty-neon-kde" ]] && die "Old version (Kitty Neon) found. Remove it first:
    git -C \"$REPO\" checkout kitty-neon-final && \"$REPO/uninstall.sh\" && git -C \"$REPO\" checkout main"

# ---------------------------------------------------------------- choices
OPTS=(OPT_PANEL OPT_DESKTOP OPT_SCREENS OPT_WALLS OPT_STYLE OPT_ICONS OPT_ROUNDED OPT_KITTY OPT_STARSHIP OPT_FASTFETCH
      OPT_FISH OPT_DEFSHELL OPT_DEFTERM OPT_DISCORD OPT_EQUIBOP OPT_EQUIBOPAUTO OPT_SPICE OPT_SPOTPORT OPT_STEAM
      OPT_MILLONLY OPT_CLAUDE OPT_AUTOSTART OPT_BOOT OPT_ALACRITTY OPT_LAUNCHER WEATHER)
for v in "${OPTS[@]}"; do printf -v "$v" 0; done
WEATHER="auto"; OTHERS=""

if [[ -f "$STATE/installed" && -f "$STATE/options" ]]; then
    m=u
    if (( ! DEFAULTS )); then
        printf '  Archipel is already installed.\n\n'
        printf '  %sU%s  Update      previous choices, no questions %s(default)%s\n' "$c_acc" "$c_off" "$c_dim" "$c_off"
        printf '  %sC%s  Change      choose again what to install\n' "$c_acc" "$c_off"
        printf '  %sQ%s  Quit\n\n' "$c_acc" "$c_off"
        read -r -p "  > " m; m="${m:-u}"
    fi
    case "$m" in [Qq]*) exit 0 ;; [Cc]*) echo ;; *) QUICK=1 ;; esac
fi

if (( QUICK )); then
    # shellcheck disable=SC1091
    source "$STATE/options"
    (( WANT_EQUIBOP )) && OPT_EQUIBOP=1
    info "Quick update with your previous choices"
else
    HAS_DISCORD=0; HAS_SPOTIFY=0; HAS_STEAM=0; APPS=()
    { ls -d "$HOME/.config/"{vesktop,equibop,Vencord,Equicord,legcord} >/dev/null 2>&1 || installed vesktop || (( WANT_EQUIBOP )); } && { HAS_DISCORD=1; APPS+=(Discord); }
    { installed spotify-launcher || installed spotify || [[ -d "$HOME/.local/share/spotify-launcher" ]]; } && { HAS_SPOTIFY=1; APPS+=(Spotify); }
    { installed steam || [[ -d "$HOME/.local/share/Steam" ]]; } && { HAS_STEAM=1; APPS+=(Steam); }

    (( DEFAULTS )) || printf '  %sWhat should be set up?%s  %s(Enter = yes)%s\n\n' "$c_b" "$c_off" "$c_dim" "$c_off"
    ask DESK "Desktop"  "island panel + widgets – replaces your panels, pinned apps stay" y
    ask LOOK "Look"     "window decoration, app style, icons, rounded corners" y
    ask TERM "Terminal" "kitty, fish, Starship, fastfetch – kitty and fish become your defaults" y
    ask LAUNCHER "Launcher" "app launcher (Meta+Alt+Space) and Arch/AUR package search (Ctrl+Meta+Alt+Space), both Walker" y
    OPT_APPS=0; (( ${#APPS[@]} )) && { al=$(printf ', %s' "${APPS[@]}"); ask APPS "Apps" "theme ${al:2}" y; }
    OPT_PANEL=$OPT_DESK; OPT_DESKTOP=$OPT_DESK; OPT_SCREENS=$OPT_DESK; OPT_WALLS=1; OPT_AUTOSTART=1
    OPT_BOOT=$OPT_DESK                                              # boot menu + splash follow the theme
    (( OPT_TERM )) && have alacritty && OPT_ALACRITTY=1             # distro tools that always open Alacritty
    OPT_STYLE=$OPT_LOOK; OPT_ICONS=$OPT_LOOK; OPT_ROUNDED=$OPT_LOOK
    OPT_KITTY=$OPT_TERM; OPT_STARSHIP=$OPT_TERM; OPT_FASTFETCH=$OPT_TERM; OPT_FISH=$OPT_TERM; OPT_DEFTERM=$OPT_TERM
    (( OPT_TERM )) && [[ "$(getent passwd "$USER" | cut -d: -f7)" != */fish ]] && OPT_DEFSHELL=1
    (( OPT_TERM )) && [[ -d "$HOME/.claude" ]] && OPT_CLAUDE=1       # Claude Code follows the terminal colors
    (( OPT_APPS && HAS_DISCORD )) && OPT_DISCORD=1
    (( OPT_APPS && HAS_SPOTIFY )) && OPT_SPICE=1
    (( OPT_APPS && HAS_STEAM ))   && OPT_STEAM=1
    OPT_EQUIBOP=$WANT_EQUIBOP
    (( OPT_SPICE )) && ask SPOTPORT "Spotify" "live color changes via its local debug port (lets local programs control Spotify)" y
    if (( OPT_DESK && ! DEFAULTS )); then
        printf '  %s%-9s%s %s\n' "$c_acc" "Weather" "$c_off" "under the clock: auto (location via beacondb.net), a city name, or off"
        read -r -p "            [auto] " WEATHER; WEATHER="${WEATHER:-auto}"
    fi
    if (( OPT_STEAM )); then
        # Millennium hooks into the Steam client of every user: keep it to this user
        OTHERS=$(getent passwd | awk -F: -v me="$USER" '$3>=1000 && $3<60000 && $1!=me {print $6}' | while read -r h; do sudo test -e "$h/.local/share/Steam" 2>/dev/null && echo "$h"; done)
        [[ -n "$OTHERS" ]] && OPT_MILLONLY=1
    fi
fi

# ---------------------------------------------------------------- backup
step "Backup"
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
  .config/equibop/userAssets/tray .config/equibop/userAssets/trayUnread
  .config/vesktop/userAssets/tray .config/vesktop/userAssets/trayUnread
  .config/gtk-3.0/settings.ini .config/gtk-4.0/settings.ini .config/gtk-3.0/colors.css .config/gtk-4.0/colors.css
  .claude/settings.json
  .local/share/archipel .local/share/color-schemes/ArchipelA.colors .local/share/color-schemes/ArchipelB.colors
  .local/share/plasma/plasmoids/archipel.switcher .local/share/plasma/plasmoids/archipel.sysinfo
  .local/share/plasma/plasmoids/archipel.clock .local/share/plasma/plasmoids/archipel.weather .local/share/fonts/archipel
  .local/share/plasma/plasmoids/archipel.panelclock
  .local/bin/archipel .local/bin/archipel-packages .local/bin/kde-plugin-check .local/state/kde-plugin-check.json
  .local/bin/archipel-screens .local/state/archipel-screens .config/systemd/user/archipel-screens.path
  .config/systemd/user/archipel-screens.service .config/systemd/user/default.target.wants/archipel-screens.path
  .config/systemd/user/archipel-guard.path .config/systemd/user/archipel-guard.service
  .config/systemd/user/default.target.wants/archipel-guard.path
  .local/share/icons/hicolor/scalable/apps/archipel.svg
  .config/xdg-terminals.list .config/environment.d/50-archipel.conf
  .config/alacritty/alacritty.toml .config/alacritty/archipel.toml .config/MangoHud/MangoHud.conf
  .config/systemd/user/archipel-daynight.timer .config/systemd/user/archipel-daynight.service
  .config/systemd/user/timers.target.wants/archipel-daynight.timer
  .local/bin/archipel-brave-tabs .config/systemd/user/archipel-brave-tabs.path
  .config/systemd/user/archipel-brave-tabs.service .config/systemd/user/default.target.wants/archipel-brave-tabs.path
  .local/share/Steam/millennium/themes/Adwaita-for-Steam .local/share/kwin/scripts/archipel-vizpause
  .cache/archipel .config/cava .config/dconf/user .local/share/plasma/desktoptheme/archipel
  .config/walker .config/elephant .config/systemd/user/archipel-walker.service
  .local/share/applications/archipel-launcher.desktop .local/share/applications/archipel-packages.desktop
)
if [[ ! -f "$STATE/backup.tar" ]]; then
    : > "$STATE/existed.txt"; : > "$STATE/missing.txt"
    for p in "${PATHS[@]}"; do
        if [[ -e "$HOME/$p" ]]; then echo "$p" >> "$STATE/existed.txt"; else echo "$p" >> "$STATE/missing.txt"; fi
    done
    tar -cpf "$STATE/backup.tar" -C "$HOME" -T "$STATE/existed.txt" 2>/dev/null || true
    # icon themes are only removed if we created them
    for t in Reversal-pink Reversal-pink-dark; do [[ -e "$HOME/.local/share/icons/$t" ]] || echo ".local/share/icons/$t" >> "$STATE/missing.txt"; done
    have pacman && pacman -Qq | sort > "$STATE/packages-before.txt"
    ok "Saved to $STATE"
else
    ok "Keeping the backup from the first install"
fi
for v in "${OPTS[@]}"; do printf '%s=%q\n' "$v" "${!v}"; done > "$STATE/options"

# ---------------------------------------------------------------- packages
pkg_repo() {  # install repo packages if missing
    (( NOPKG )) && return 0
    local need=(); for p in "$@"; do installed "$p" || need+=("$p"); done
    (( ${#need[@]} )) || return 0
    sudo pacman -S --needed --noconfirm "${need[@]}" >/dev/null && NEWPKGS+=("${need[@]}") && ok "Installed ${need[*]}" \
        || warn "Could not install ${need[*]}"
}
AURLOG="$STATE/aur-build.log"   # full paru/yay output, so failures can be diagnosed
pkg_aur() {
    (( NOPKG )) && return 0
    [[ -n "$AUR" ]] || { warn "Skipped (no AUR helper): $*"; return 1; }
    local need=(); for p in "$@"; do installed "$p" || need+=("$p"); done
    (( ${#need[@]} )) || return 0
    mkdir -p "$STATE"
    # one package at a time: a single failing package must not take the others down with it
    local p okp=() bad=()
    for p in "${need[@]}"; do
        printf '\n===== %s  %s -S %s\n' "$(date '+%F %T')" "$AUR" "$p" >> "$AURLOG"
        info "building $p (AUR, can take a while)"
        $AUR -S --needed --noconfirm --skipreview "$p" >> "$AURLOG" 2>&1 \
            || $AUR -S --needed --noconfirm "$p" >> "$AURLOG" 2>&1
        if installed "$p"; then okp+=("$p"); else bad+=("$p"); fi
    done
    (( ${#okp[@]} )) && { NEWPKGS+=("${okp[@]}"); ok "Installed ${okp[*]}"; }
    (( ${#bad[@]} )) && { warn "AUR packages failed: ${bad[*]} – see $AURLOG"; return 1; }
    return 0
}

step "Packages"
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
(( OPT_DEFTERM ))   && pkg_repo kitty xdg-terminal-exec   # without it gio ignores xdg-terminals.list and picks Konsole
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
if (( OPT_LAUNCHER )); then   # Walker + its Elephant backend with the app and package providers
    if installed walker || pacman -Si walker >/dev/null 2>&1; then pkg_repo walker; else pkg_aur walker; fi
    pkg_aur elephant elephant-desktopapplications elephant-archlinuxpkgs
fi
if (( NOPKG )); then info "Skipped (--no-packages)"; else (( ${#NEWPKGS[@]} )) || ok "Nothing new to install"; fi

# ---------------------------------------------------------------- files
step "Files"
PICS=$(xdg-user-dir PICTURES 2>/dev/null); [[ -z "$PICS" || "$PICS" == "$HOME" ]] && PICS="$HOME/Pictures"
WALLDIR="$PICS/Wallpapers"
mkdir -p "$HOME/.local/bin" "$DATA"/{palettes,tools,templates} "$HOME/.local/share/plasma/plasmoids" "$HOME/.config/panel-colorizer/presets" "$WALLDIR"
install -m755 "$REPO/bin/archipel" "$REPO/bin/kde-plugin-check" "$REPO/bin/archipel-screens" "$HOME/.local/bin/"
cp "$REPO/share/palettes/"*.json "$DATA/palettes/"
cp "$REPO/share/tools/"*.py "$DATA/tools/"
# widgets: Plasma only has to restart when one of them actually changed
STAGE=$(mktemp -d); WIDGETS_CHANGED=0
cp -r "$REPO/plasmoids/"archipel.* "$STAGE/"
sed -i "s|@HOME@|$HOME|g; s|@WALLDIR@|$WALLDIR|g" "$STAGE/archipel.switcher/contents/ui/main.qml"
for d in "$STAGE"/archipel.*; do   # every widget in plasmoids/, so a new one is never left out
    pl=${d##*/}
    diff -rq "$STAGE/$pl" "$HOME/.local/share/plasma/plasmoids/$pl" >/dev/null 2>&1 && continue
    WIDGETS_CHANGED=1; rm -rf "$HOME/.local/share/plasma/plasmoids/$pl"; cp -r "$STAGE/$pl" "$HOME/.local/share/plasma/plasmoids/"
done
rm -rf "$STAGE"
for pr in "Archipel Islands" "Archipel Flat"; do
    rm -rf "$HOME/.config/panel-colorizer/presets/$pr"; cp -r "$REPO/share/panel-colorizer/$pr" "$HOME/.config/panel-colorizer/presets/"
done
# start menu logo template (CachyOS logo recolored per palette; only on CachyOS)
CL=/usr/share/icons/hicolor/scalable/apps/org.cachyos.hello.svg
[[ -f $CL ]] && sed -e 's/#0a8/@PURPLE@/g; s/#0cf/@ACCENT@/g; s/#0fc/@ACCENT2@/g; s/#008066/@BLUE@/g' "$CL" > "$DATA/templates/cachyos-cyber.svg"
mkdir -p "$HOME/.local/share/icons/hicolor/scalable/apps"; cp "$REPO/share/logo/archipel.svg" "$HOME/.local/share/icons/hicolor/scalable/apps/"
ok "Theme tool, widgets, presets"

# fonts (OFL, from the Google Fonts repository)
FD="$HOME/.local/share/fonts/archipel"; mkdir -p "$FD"
for u in "orbitron/Orbitron%5Bwght%5D.ttf" "audiowide/Audiowide-Regular.ttf" "oxanium/Oxanium%5Bwght%5D.ttf" "sharetechmono/ShareTechMono-Regular.ttf"; do
    n=$(basename "$u" | sed 's/%5B/[/;s/%5D/]/'); [[ -f "$FD/$n" ]] || curl -sfL "https://github.com/google/fonts/raw/main/ofl/$u" -o "$FD/$n"
done
fc-cache -f "$FD" >/dev/null; ok "Fonts"

(( OPT_WALLS )) && { cp -n "$REPO/wallpapers/"*.jpg "$WALLDIR/" && ok "Wallpapers in $WALLDIR"; }
(( OPT_ICONS )) && { python3 -I "$DATA/tools/make-icons.py" >/dev/null 2>&1 && ok "Icon theme"; }

# ---------------------------------------------------------------- KDE look
step "KDE"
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
        # window outline like the panel islands: accent (active), contrast (inactive), 1.5 px like the popups and panel islands
        "WindowOutlineStyleActive": "WindowOutlineAccentWithContrast", "WindowOutlineStyleInactive": "WindowOutlineContrast",
        "WindowOutlineAccentWithContrastOpacityActive": "100", "WindowOutlineContrastOpacityInactive": "45",
        "ShadowStrengthInactive": "200",
        "WindowOutlineThickness": "1.5", "DrawTitleBarSeparator": "true"}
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
    # translucent + blurred everywhere, opaque enough that stacked windows stay apart (Dolphin: file view too, so the window looks uniform)
    for k in MenuBarOpacity ToolBarOpacity TabBarOpacity DolphinSidebarOpacity DolphinViewOpacity; do kwriteconfig6 --file darklyrc --group Style --key $k 82; done
    kwriteconfig6 --file darklyrc --group Style --key TransparentDolphinView true
    kwriteconfig6 --file darklyrc --group Style --key MenuOpacity 90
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
    # Remember Window Positions (rxappdev, GPL-3.0): windows reopen where they were. Pinned release,
    # checked by hash. Not the minimized state: an app closed while minimized would reopen minimized
    # (it flashes up and vanishes).
    RWP=rememberwindowpositions; RWP_VER=v7.0.1
    RWP_SHA=92f4f340108f5849bee04ef7278c8ca1353bf997b0997111980725e251b5d25e
    if [[ ! -d /usr/share/kwin/scripts/$RWP && ! -d "$HOME/.local/share/kwin/scripts/$RWP" ]]; then
        T=$(mktemp -d)
        if curl -sfL "https://github.com/rxappdev/RememberWindowPositions/releases/download/$RWP_VER/$RWP.kwinscript" -o "$T/r.zip" \
                && echo "$RWP_SHA  $T/r.zip" | sha256sum -c --status && bsdtar -xf "$T/r.zip" -C "$T" src; then
            mv "$T/src" "$HOME/.local/share/kwin/scripts/$RWP"; touch "$STATE/rwp-installed"
        else
            warn "Remember Window Positions: download failed – skipped"
        fi
        rm -rf "$T"
    fi
    if [[ -d /usr/share/kwin/scripts/$RWP || -d "$HOME/.local/share/kwin/scripts/$RWP" ]]; then
        kwriteconfig6 --file kwinrc --group Plugins --key ${RWP}Enabled true
        kwriteconfig6 --file kwinrc --group Script-$RWP --key restoreMinimized false
        ok "Windows reopen where they were"
    fi
fi
# ---- launcher (Walker): Meta+Alt+Space apps, Ctrl+Meta+Alt+Space Arch/AUR packages
if (( OPT_LAUNCHER )) && have walker && have elephant; then
    WC="$HOME/.config/walker"; EC="$HOME/.config/elephant"
    install -m755 "$REPO/bin/archipel-packages" "$HOME/.local/bin/"
    mkdir -p "$WC/themes/archipel" "$WC/themes/archipel-packages" "$EC" "$HOME/.local/share/applications" "$HOME/.config/systemd/user"
    # bottom center above the panel; the package search gets its own theme and with it its own window
    # (bin/archipel-packages runs it as its own process; sharing the service, it showed the app list first)
    cp "$REPO/share/walker/layout.xml" "$WC/themes/archipel/"
    cp "$REPO/share/walker/layout-packages.xml" "$WC/themes/archipel-packages/layout.xml"
    MARK="# written by archipel – remove this line to keep your own changes"
    if [[ ! -f "$WC/config.toml" ]] || grep -qxF "$MARK" "$WC/config.toml"; then
        if [[ "${LANG:-}" == de* ]]; then
            PH_APPS="Apps durchsuchen"; PH_NONE="Nichts gefunden"; PH_PKG="Pakete suchen (Arch + AUR)"; PH_PKGNONE="Keine Pakete gefunden"
        else
            PH_APPS="Search apps"; PH_NONE="No results"; PH_PKG="Search packages (Arch + AUR)"; PH_PKGNONE="No packages found"
        fi
        cat > "$WC/config.toml" <<EOF
$MARK
theme = "archipel"
close_when_open = true     # the same shortcut closes it again
click_to_close = true      # so does a click outside
hide_quick_activation = true
hide_action_hints = true   # no key hints at the bottom
ext_background_effect_blur = true   # KWin blurs behind the window, like the popups (translucent background)
selection_wrap = true

[providers]
default = ["desktopapplications"]
empty = ["desktopapplications"]

[placeholders]
"default" = { input = "$PH_APPS", list = "$PH_NONE" }
"archlinuxpkgs" = { input = "$PH_PKG", list = "$PH_PKGNONE" }
EOF
    fi
    # packages open in a terminal that stays open until Enter, so the result can be read
    if [[ ! -f "$EC/archlinuxpkgs.toml" ]] || grep -qxF "$MARK" "$EC/archlinuxpkgs.toml"; then
        H=${AUR:-sudo pacman}
        cat > "$EC/archlinuxpkgs.toml" <<EOF
$MARK
command_install = "sh -c '$H -S %VALUE%; echo; read -r -p \"Enter = close \" _'"
command_remove = "sh -c '$H -Rns %VALUE%; echo; read -r -p \"Enter = close \" _'"
EOF
    fi
    if have kitty && { [[ ! -f "$EC/elephant.toml" ]] || grep -qxF "$MARK" "$EC/elephant.toml"; }; then
        printf '%s\nterminal_cmd = "kitty -e"\n' "$MARK" > "$EC/elephant.toml"
    fi
    # Elephant (backend) and Walker as resident services: the launcher opens instantly
    mkdir -p "${XDG_CACHE_HOME:-$HOME/.cache}/elephant"   # Elephant does not create it: the package list would never be stored
    elephant service enable >/dev/null 2>&1 || true
    printf '[Unit]\nDescription=Walker launcher service (Archipel)\nAfter=graphical-session.target elephant.service\nPartOf=graphical-session.target\n\n[Service]\nExecStart=/usr/bin/walker --gapplication-service\nRestart=on-failure\n\n[Install]\nWantedBy=graphical-session.target\n' \
        > "$HOME/.config/systemd/user/archipel-walker.service"
    systemctl --user daemon-reload
    systemctl --user enable --now elephant.service archipel-walker.service >/dev/null 2>&1 || true
    systemctl --user restart elephant.service archipel-walker.service >/dev/null 2>&1 || true
    # global shortcuts: hidden .desktop entries, registered with KDE's shortcut daemon
    printf '[Desktop Entry]\nType=Application\nName=Archipel Launcher\nExec=walker -t archipel\nIcon=search\nNoDisplay=true\nStartupNotify=false\nX-KDE-Shortcuts=Meta+Alt+Space\n' \
        > "$HOME/.local/share/applications/archipel-launcher.desktop"
    printf '[Desktop Entry]\nType=Application\nName=Archipel Packages\nExec=%s/.local/bin/archipel-packages\nIcon=package-x-generic\nNoDisplay=true\nStartupNotify=false\nX-KDE-Shortcuts=Ctrl+Meta+Alt+Space\n' "$HOME" \
        > "$HOME/.local/share/applications/archipel-packages.desktop"
    kbuildsycoca6 >/dev/null 2>&1 || true
    reg_shortcut() {  # desktop-file name, label, Qt key code
        local id="['$1','_launch','$2','$2']" comp="/component/${1//[.-]/_}"
        # kglobalaccel keeps the Exec line it read first; drop the component so a changed one counts
        gdbus call --session --dest org.kde.kglobalaccel --object-path /kglobalaccel \
            --method org.kde.KGlobalAccel.unregister "$1" _launch >/dev/null 2>&1
        gdbus call --session --dest org.kde.kglobalaccel --object-path "$comp" \
            --method org.kde.kglobalaccel.Component.cleanUp >/dev/null 2>&1
        gdbus call --session --dest org.kde.kglobalaccel --object-path /kglobalaccel \
            --method org.kde.KGlobalAccel.doRegister "$id" >/dev/null 2>&1
        gdbus call --session --dest org.kde.kglobalaccel --object-path /kglobalaccel \
            --method org.kde.KGlobalAccel.setShortcutKeys "$id" "[([$3, 0, 0, 0],)]" 6 >/dev/null 2>&1
    }
    reg_shortcut archipel-launcher.desktop "Archipel Launcher" $((0x10000000 | 0x08000000 | 0x20))
    reg_shortcut archipel-packages.desktop "Archipel Packages" $((0x04000000 | 0x10000000 | 0x08000000 | 0x20))
    # KRunner: drop its Alt+Space (a second launcher next to Meta+Alt+Space); Search key and Alt+F2 stay
    gdbus call --session --dest org.kde.kglobalaccel --object-path /kglobalaccel \
        --method org.kde.KGlobalAccel.setShortcutKeys "['org.kde.krunner.desktop','_launch','KRunner','KRunner']" \
        "[([$((0x01000092)), 0, 0, 0],), ([$((0x08000000 | 0x01000031)), 0, 0, 0],)]" 4 >/dev/null 2>&1
    ok "Launcher: Meta+Alt+Space apps, Ctrl+Meta+Alt+Space packages"
elif (( OPT_LAUNCHER )); then
    warn "Launcher: Walker/Elephant are not installed – skipped"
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
plasma-apply-desktoptheme archipel >/dev/null 2>&1 && ok "Plasma style"
if (( OPT_ROUNDED )) && installed kwin-effect-rounded-corners-git; then
    kwriteconfig6 --file kwinrc --group Plugins --key kwin4_effect_shapecornersEnabled true
    # Same radius as Klassy, no outline lines of its own (the active ones are OutlineThickness, SecondOutlineThickness,
    # OuterOutlineThickness – without them the effect draws a black and a grey line inside every active window).
    # Klassy rounds its windows itself, outline included; the effect on top of it would cut that outline off in the
    # corners, so with Klassy it only rounds apps that draw their own title bar (Steam). Without Klassy: every window.
    ALL=true; [[ "$(kreadconfig6 --file kwinrc --group org.kde.kdecoration2 --key library)" == org.kde.klassy ]] && ALL=false
    for kv in Size=12 InactiveCornerRadius=12 Inclusions=steam IncludeNormalWindows=$ALL IncludeDialogs=$ALL \
              OutlineThickness=0 InactiveOutlineThickness=0 SecondOutlineThickness=0 InactiveSecondOutlineThickness=0 \
              OuterOutlineThickness=0 InactiveOuterOutlineThickness=0; do
        kwriteconfig6 --file kwinrc --group Round-Corners --key "${kv%%=*}" "${kv#*=}"; done
    "$HOME/.local/bin/kde-plugin-check" --mark >/dev/null
    ok "Rounded corners"
fi
qdbus6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1

# ---------------------------------------------------------------- apps
step "Apps"
mkdir -p "$HOME/.config/kitty"
if (( OPT_KITTY )); then
    cp "$REPO/config/kitty/kitty.conf" "$HOME/.config/kitty/kitty.conf"
elif [[ -f "$HOME/.config/kitty/kitty.conf" ]] && ! grep -q 'archipel-colors.conf' "$HOME/.config/kitty/kitty.conf"; then
    printf '\n# Archipel colors\ninclude archipel-colors.conf\n' >> "$HOME/.config/kitty/kitty.conf"; ok "Kitty color include"
fi
(( OPT_STARSHIP )) && cp "$REPO/config/starship.toml" "$HOME/.config/starship.toml"
(( OPT_FASTFETCH )) && { mkdir -p "$HOME/.config/fastfetch"; cp "$REPO/config/fastfetch/config.jsonc" "$HOME/.config/fastfetch/config.jsonc"; }

if (( OPT_FISH )); then
    mkdir -p "$HOME/.config/fish"; cp "$REPO/config/fish/config.fish" "$HOME/.config/fish/config.fish"; ok "kitty, fish, Starship, fastfetch"
fi
if (( OPT_DEFSHELL )) && [[ "$(getent passwd "$USER" | cut -d: -f7)" != */fish ]]; then
    getent passwd "$USER" | cut -d: -f7 > "$STATE/previous-shell"
    sudo chsh -s /usr/bin/fish "$USER" >/dev/null && ok "fish is the default shell" \
        || TODO+=("Default shell: run 'chsh -s /usr/bin/fish'")
fi
if (( OPT_DEFTERM )) && have kitty; then
    kwriteconfig6 --file kdeglobals --group General --key TerminalApplication kitty
    kwriteconfig6 --file kdeglobals --group General --key TerminalService kitty.desktop
    # the same for everything outside KDE's own launchers: xdg-terminal-exec ("Terminal=true" entries
    # started via gio, e.g. the update tray) and $TERMINAL (distro tools such as CachyOS Hello)
    XT="$HOME/.config/xdg-terminals.list"
    { echo kitty.desktop; grep -vxs 'kitty.desktop' "$XT"; } > "$XT.new"; mv "$XT.new" "$XT"
    mkdir -p "$HOME/.config/environment.d"; echo 'TERMINAL=kitty' > "$HOME/.config/environment.d/50-archipel.conf"
    ok "kitty is the default terminal"
fi

# Discord
discord_enable() {  # client dir name
    local d="$HOME/.config/$1"; mkdir -p "$d/themes" "$d/settings"
    local f="$d/settings/settings.json"
    grep -qs 'archipel.theme.css' "$f" && return 0
    if pgrep -u "$USER" -f "/$1" >/dev/null 2>&1 && [[ -f "$f" ]]; then
        TODO+=("Discord ($1): enable 'archipel.theme.css' in Settings → Themes.")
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
discord_tray() {  # client dir name: the tray shows a pixmap, not a theme icon -> the theme's Discord icon as user asset
    local svg="$HOME/.local/share/icons/Reversal-pink/apps/scalable/discord.svg" u="$HOME/.config/$1/userAssets"
    [[ -f "$svg" ]] && have rsvg-convert || return 0
    mkdir -p "$u"
    [[ -e "$u/tray" ]] || rsvg-convert -w 256 -h 256 "$svg" -o "$u/tray"
    [[ -e "$u/trayUnread" ]] || { have magick && magick "$u/tray" -fill '#f23f43' -draw 'circle 206,206 206,166' "png:$u/trayUnread"; } \
        || cp "$u/tray" "$u/trayUnread"
}
if (( OPT_EQUIBOP )) && installed equibop; then
    discord_enable equibop; discord_tray equibop
    if (( OPT_EQUIBOPAUTO )); then
        mkdir -p "$HOME/.config/autostart"
        printf '[Desktop Entry]\nType=Application\nName=Equibop (minimized)\nExec=equibop --start-minimized\nX-KDE-autostart-phase=2\n' > "$HOME/.config/autostart/equibop-minimized.desktop"
        [[ -f "$HOME/.config/autostart/vesktop-minimized.desktop" ]] && mv "$HOME/.config/autostart/vesktop-minimized.desktop" "$STATE/vesktop-minimized.desktop.disabled"
        ok "Equibop (autostart minimized)"
    else
        ok "Equibop"
    fi
    (( QUICK )) || TODO+=("Equibop: start it once and log in.")
fi
if (( OPT_DISCORD )); then
    DC=(); for c in vesktop equibop Vencord Equicord; do [[ -d "$HOME/.config/$c" ]] && { discord_enable "$c"; [[ $c == equibop || $c == vesktop ]] && discord_tray "$c"; DC+=("$c"); }; done
    (( ${#DC[@]} )) && ok "Discord theme (${DC[*]})" || warn "No Discord client config found – start your client once and re-run the installer."
fi

# Spotify
SPL="$HOME/.local/share/spotify-launcher/install/usr/share/spotify"
spotify_first_run() {  # spotify-launcher downloads Spotify on its first start; Spotify writes its prefs on start
    [[ -d "$SPL/Apps" && -f "$HOME/.config/spotify/prefs" ]] && return 0
    info "Starting Spotify once so it downloads itself (up to a few minutes) …"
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
elif (( OPT_SPICE && QUICK )) && grep -qs '^current_theme *= *Archipel' "$HOME/.config/spicetify/config-xpui.ini"; then
    ok "Spotify (already patched)"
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
        TODO+=("Spotify: after a Spotify update run 'spicetify backup apply'.")
        [[ ! -f "$HOME/.config/spotify/prefs" ]] && TODO+=("Spotify: start Spotify once, then run 'spicetify backup apply'.")
    else
        warn "Spotify install not writable/found – run 'spicetify backup apply' manually (see Spicetify docs)."
        TODO+=("Spotify: start Spotify once, then re-run ./install.sh (or set up Spicetify manually).")
    fi
fi

# Steam
T="$HOME/.local/share/Steam/millennium/themes/Adwaita-for-Steam"
if (( OPT_STEAM && QUICK )) && [[ -d "$T" ]]; then
    ok "Steam (already set up)"
elif (( OPT_STEAM )) && installed millennium; then
    rm -rf "$T"; mkdir -p "$(dirname "$T")"
    git clone -q --depth 1 https://github.com/tkashkin/Adwaita-for-Steam "$T" && rm -rf "$T/.git" "$T/screenshots"
    if pgrep -u "$USER" -x steam >/dev/null; then
        STEAM_RUNNING=1
        TODO+=("Steam: restart it and select 'Adwaita for Steam' in Steam → Millennium → Themes.")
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
    ok "Steam (Millennium + Adwaita for Steam)"
    if [[ -n "$OTHERS" ]]; then
        if (( OPT_MILLONLY )) && have pacman; then
            RM=""; for h in $OTHERS; do RM+=" $h/.local/share/Steam/ubuntu12_64/libXtst.so.6 $h/.local/share/Steam/steamrt64/libXtst.so.6"; done
            printf '[Trigger]\nOperation = Install\nOperation = Upgrade\nType = Package\nTarget = millennium\n\n[Action]\nDescription = Millennium: only for %s\nWhen = PostTransaction\nExec = /usr/bin/rm -f%s\n' "$USER" "$RM" \
                | sudo tee /etc/pacman.d/hooks/zz-archipel-millennium.hook >/dev/null
            sudo rm -f $RM; echo "/etc/pacman.d/hooks/zz-archipel-millennium.hook" >> "$STATE/system-files.txt"
            ok "Millennium limited to $USER"
        fi
    fi
    (( ${STEAM_RUNNING:-0} )) || TODO+=("Steam: restart it once so the theme loads.")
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
    ok "Claude Code"
fi

# Lock + login screen follow the desktop wallpaper
if (( OPT_SCREENS )); then
    mkdir -p "$HOME/.config/systemd/user"
    cp "$REPO/share/systemd/archipel-screens."{path,service} "$HOME/.config/systemd/user/"
    systemctl --user daemon-reload && systemctl --user enable --now archipel-screens.path >/dev/null 2>&1
    LOGINDIR=/usr/local/share/archipel-login; LOGINIMG="$LOGINDIR/current.jpg"; GREETER=""
    if (( QUICK )) && [[ -f "$STATE/greeter.conf.path" ]]; then   # already configured (would need sudo)
        ok "Lock + login screen"
    elif getent passwd plasmalogin >/dev/null; then        # Plasma Login Manager
        GREETER=/etc/plasmalogin.conf
    elif installed sddm; then                              # SDDM: per-theme background override
        T=$(grep -hs '^Current=' /etc/sddm.conf /etc/sddm.conf.d/*.conf | tail -1 | cut -d= -f2); T=${T:-breeze}
        [[ -d "/usr/share/sddm/themes/$T" ]] && GREETER="/usr/share/sddm/themes/$T/theme.conf.user"
    fi
    if (( QUICK )) && [[ -f "$STATE/greeter.conf.path" ]]; then :
    elif [[ -n "$GREETER" ]]; then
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
        ok "Lock + login screen"
    else
        warn "No Plasma Login / SDDM theme found – only the lock screen follows the wallpaper"
    fi
    "$HOME/.local/bin/archipel-screens" --force >/dev/null 2>&1 || true
fi

# Light/dark switched in KDE itself (System Settings, quick settings): follow it, restore the look
mkdir -p "$HOME/.config/systemd/user"
cp "$REPO/share/systemd/archipel-guard."{path,service} "$REPO/share/systemd/archipel-daynight."{timer,service} "$HOME/.config/systemd/user/"
systemctl --user daemon-reload && systemctl --user enable archipel-guard.path >/dev/null 2>&1 && systemctl --user restart archipel-guard.path

# Alacritty: same colors as kitty (CachyOS Hello and some tools always open Alacritty)
if (( OPT_ALACRITTY )); then
    python3 - <<'EOF'
import os, re
f = os.path.expanduser("~/.config/alacritty/alacritty.toml")
os.makedirs(os.path.dirname(f), exist_ok=True)
s = open(f).read() if os.path.exists(f) else ""
if "archipel.toml" not in s:
    out, skip = [], False
    for line in s.split("\n"):
        if re.match(r"^\s*\[", line):
            skip = bool(re.match(r"^\s*\[colors", line))   # own color tables would override the import
        if not skip:
            out.append(line)
    s = "\n".join(out)
    imp = 'import = ["~/.config/alacritty/archipel.toml"]'
    if re.search(r"(?m)^\[general\]\s*$", s):
        s = re.sub(r"(?m)^\[general\]\s*$", "[general]\n" + imp, s, count=1)
    else:
        s = "[general]\n" + imp + "\n\n" + s
    open(f, "w").write(s.rstrip("\n") + "\n")
EOF
    ok "Alacritty"
fi

# Boot menu (Limine) + boot splash (Plymouth) follow the theme: a small root helper, allowed via sudo
if (( OPT_BOOT )); then
    HELPER=/usr/local/bin/archipel-boot-sync
    if (( QUICK )) && cmp -s "$REPO/share/system/archipel-boot-sync" "$HELPER" && [[ -f /etc/sudoers.d/archipel-boot ]]; then
        ok "Boot menu + splash"
    elif sudo test -f /boot/limine.conf -o -f /boot/limine/limine.conf -o -d /usr/share/plymouth/themes/cachyos; then
        sudo install -m755 -o root -g root "$REPO/share/system/archipel-boot-sync" "$HELPER"
        SR=$(mktemp); echo "$USER ALL=(root) NOPASSWD: $HELPER" > "$SR"
        if sudo visudo -cqf "$SR"; then sudo install -m440 -o root -g root "$SR" /etc/sudoers.d/archipel-boot; fi
        rm -f "$SR"
        printf '%s\n' "$HELPER" /etc/sudoers.d/archipel-boot >> "$STATE/system-files.txt"
        if [[ -d /usr/share/plymouth/themes/cachyos && -f /etc/plymouth/plymouthd.conf ]]; then
            [[ -f "$STATE/plymouthd.conf.orig" ]] || sudo cat /etc/plymouth/plymouthd.conf > "$STATE/plymouthd.conf.orig"
            sudo kwriteconfig6 --file /etc/plymouth/plymouthd.conf --group Daemon --key Theme archipel
            echo /usr/share/plymouth/themes/archipel >> "$STATE/system-files.txt"
        fi
        ok "Boot menu + splash (the splash changes with the next boot after a short rebuild)"
    else
        warn "No Limine boot menu or CachyOS splash found – skipped"
    fi
fi

# Autostart
mkdir -p "$HOME/.config/autostart"
if (( OPT_AUTOSTART )); then
    printf '[Desktop Entry]\nType=Application\nName=Archipel Theme\nComment=Restores colors and wallpaper theme after login\nExec=sh -c '"'"'sleep 6; ARCHIPEL_LOGIN=1 %s/.local/bin/archipel apply'"'"'\nX-KDE-autostart-phase=2\nNoDisplay=true\n' "$HOME" > "$HOME/.config/autostart/archipel.desktop"
fi
if (( OPT_ROUNDED || OPT_STYLE )); then
    printf '[Desktop Entry]\nType=Application\nName=KDE plugin rebuild check\nExec=sh -c '"'"'sleep 20; %s/.local/bin/kde-plugin-check'"'"'\nX-KDE-autostart-phase=2\nNoDisplay=true\n' "$HOME" > "$HOME/.config/autostart/kde-plugin-check.desktop"
    "$HOME/.local/bin/kde-plugin-check" --mark >/dev/null
fi

# ---------------------------------------------------------------- Plasma layout + first apply
step "Apply"
[[ -f "$DATA/state.json" ]] || python3 - "$WALLDIR" <<'EOF'
import json, os, sys, glob
walls = sorted(glob.glob(sys.argv[1] + "/neon-city-pink.jpg")) or sorted(glob.glob(sys.argv[1] + "/*.[jp][pn]g"))
json.dump({"auto": True, "tint": True, "palette": "archipel", "wallpaper": walls[0] if walls else ""},
          open(os.path.expanduser("~/.local/share/archipel/state.json"), "w"), indent=1)
EOF
if pgrep -u "$USER" -x plasmashell >/dev/null; then
    if (( ! QUICK || WIDGETS_CHANGED )); then
        systemctl --user restart plasma-plasmashell.service 2>/dev/null || { kquitapp6 plasmashell; (plasmashell >/dev/null 2>&1 &); }
        for _ in $(seq 1 30); do qdbus6 org.kde.plasmashell /PlasmaShell >/dev/null 2>&1 && break; sleep 1; done; sleep 4
        ok "Plasma restarted"
    fi
    # the layout is only set up on a (re)install: an update keeps your panels as they are
    if (( ! QUICK )) && (( OPT_PANEL || OPT_DESKTOP )); then
        JS=$(sed -e "s|@PRESETS@|$HOME/.config/panel-colorizer/presets/|" -e "s|@WANT_PANEL@|$([[ $OPT_PANEL == 1 ]] && echo true || echo false)|" \
                 -e "s|@WANT_DESKTOP@|$([[ $OPT_DESKTOP == 1 ]] && echo true || echo false)|" "$REPO/share/layout.js")
        qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$JS" >/dev/null && ok "Panel and desktop layout"
    fi
    # older installs: KDE's clock with a fixed size (tiny on large 4K screens) -> archipel.panelclock
    # (only once the widget is installed: the script removes the old clock only if the new one could be added)
    (( OPT_PANEL )) && [[ -f "$HOME/.local/share/plasma/plasmoids/archipel.panelclock/metadata.json" ]] \
        && qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$(cat "$REPO/share/panelclock-migrate.js")" >/dev/null 2>&1
    "$HOME/.local/bin/archipel" apply >/dev/null 2>&1 && ok "Colors"
    if (( ! QUICK )); then
        W=$(python3 -c "import json,os;print(json.load(open(os.path.expanduser('~/.local/share/archipel/state.json'))).get('wallpaper',''))")
        [[ -n "$W" ]] && "$HOME/.local/bin/archipel" wallpaper "$W" >/dev/null 2>&1
        if [[ "$WEATHER" == off ]]; then "$HOME/.local/bin/archipel" weather off >/dev/null 2>&1
        elif [[ "$WEATHER" == auto ]]; then
            if [[ ! -f /etc/geoclue/conf.d/90-archipel.conf ]]; then
                printf '# Archipel: location for the weather line\n[wifi]\nenable=true\nurl=https://api.beacondb.net/v1/geolocate\nsubmit-data=false\n\n[where-am-i]\nallowed=true\nsystem=false\nusers=\n' \
                    | sudo tee /etc/geoclue/conf.d/90-archipel.conf >/dev/null && echo "/etc/geoclue/conf.d/90-archipel.conf" >> "$STATE/system-files.txt"
                sudo systemctl restart geoclue 2>/dev/null
            fi
            "$HOME/.local/bin/archipel" weather auto >/dev/null 2>&1 && ok "Weather: automatic location" \
                || TODO+=("Weather: no automatic location – set a city with 'archipel weather <city>'.")
        else
            "$HOME/.local/bin/archipel" weather "$WEATHER" >/dev/null 2>&1 && ok "Weather: $WEATHER" \
                || TODO+=("Weather: '$WEATHER' not found – set it with 'archipel weather <city>'.")
        fi
    fi
else
    TODO+=("Log in to Plasma and run 'archipel apply'.")
fi

# ---------------------------------------------------------------- finish
(( ${#NEWPKGS[@]} )) && printf '%s\n' "${NEWPKGS[@]}" >> "$STATE/packages-installed.txt"
date -Is > "$STATE/installed"
if (( ! QUICK )); then
    TODO+=("Brave: Settings → Appearance → Theme 'QT', Mode 'Device'.")
    TODO+=("Log out and back in once.")
fi
# Klassy reads its preset only on a reconfigure after everything else is written
qdbus6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1
printf '\n  %s✓ %s%s in %d s  ·  wallpapers: %sMeta+Space%s  ·  undo: ./uninstall.sh\n' "$c_ok" "$( (( QUICK )) && echo Updated || echo Installed )" "$c_off" "$SECONDS" "$c_acc" "$c_off"
if (( ${#TODO[@]} )); then
    printf '\n  %sLeft to do%s\n' "$c_b" "$c_off"
    for t in "${TODO[@]}"; do printf '   %s•%s %s\n' "$c_acc" "$c_off" "$t"; done
fi
echo
