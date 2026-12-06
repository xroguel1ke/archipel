#!/usr/bin/env bash
# Archipel for KDE Plasma 6 – uninstaller: restores the backup made by install.sh
# Usage: ./uninstall.sh            interactive
#        ./uninstall.sh --defaults  restore config, keep packages (no prompts)
set -uo pipefail
STATE="$HOME/.local/share/archipel-kde"
DEFAULTS=0; [[ "${1:-}" == "--defaults" ]] && DEFAULTS=1
say() { printf '\e[38;5;205m==>\e[0m %s\n' "$*"; }
ok()  { printf '  \e[32m✓\e[0m %s\n' "$*"; }

[[ -f "$STATE/backup.tar" ]] || { echo "No Archipel backup found in $STATE – nothing to undo."; exit 1; }
say "Restoring your configuration from before Archipel"

# Spotify: remove Spicetify patches first (needs the spicetify config that we are about to restore)
command -v spicetify >/dev/null && { pkill -u "$USER" -x spotify; spicetify restore >/dev/null 2>&1 && ok "Spotify unpatched"; }

systemctl --user disable --now archipel-screens.path archipel-brave-tabs.path archipel-guard.path archipel-daynight.timer >/dev/null 2>&1
systemctl --user stop plasma-plasmashell.service 2>/dev/null || kquitapp6 plasmashell 2>/dev/null
sleep 1
while read -r p; do [[ -n "$p" ]] && rm -rf -- "${HOME:?}/$p"; done < "$STATE/missing.txt"
while read -r p; do [[ -n "$p" ]] && rm -rf -- "${HOME:?}/$p"; done < "$STATE/existed.txt"
tar -xpf "$STATE/backup.tar" -C "$HOME"
rm -rf "$HOME/.cache/plasma_theme_"*.kcache "$HOME/.cache/ksvg-elements"
rm -rf "$HOME/.local/share/icons/Archipel-"* "$HOME/.local/share/icons/hicolor/scalable/apps/cachyos-cyber-"*.svg
[[ -f "$STATE/vesktop-minimized.desktop.disabled" ]] && mv "$STATE/vesktop-minimized.desktop.disabled" "$HOME/.config/autostart/vesktop-minimized.desktop"
ok "Configuration restored"

# default shell
if [[ -f "$STATE/previous-shell" ]]; then
    PREV=$(cat "$STATE/previous-shell"); [[ -n "$PREV" ]] && sudo chsh -s "$PREV" "$USER" >/dev/null && ok "Default shell restored ($PREV)"
fi

# login screen background (Plasma Login / SDDM theme override)
if [[ -f "$STATE/greeter.conf.path" ]]; then
    G=$(cat "$STATE/greeter.conf.path")
    if [[ -f "$STATE/greeter.conf.orig" ]]; then sudo cp "$STATE/greeter.conf.orig" "$G"; else sudo rm -f "$G"; fi
    ok "Login screen background restored"
fi

# system files (pacman hook for Millennium, geoclue config, login image folder)
if [[ -f "$STATE/system-files.txt" ]]; then
    while read -r f; do
        case "$f" in
            /usr/local/share/archipel-login) sudo rm -rf -- "$f" ;;   # the only folder we create
            /*) sudo rm -f -- "$f" ;;
        esac
    done < <(sort -u "$STATE/system-files.txt"); ok "System files removed"
fi
systemctl --user daemon-reload 2>/dev/null

systemctl --user start plasma-plasmashell.service 2>/dev/null || (plasmashell >/dev/null 2>&1 &)
qdbus6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1
ok "Plasma restarted"

# packages
if [[ -s "$STATE/packages-installed.txt" ]]; then
    mapfile -t PK < <(sort -u "$STATE/packages-installed.txt" | while read -r p; do pacman -Q "$p" >/dev/null 2>&1 && echo "$p"; done)
    if (( ${#PK[@]} )); then
        echo; echo "  Packages installed by Archipel: ${PK[*]}"
        ans=n; (( DEFAULTS )) || read -r -p "  Remove them too? [y/N] " ans
        if [[ "$ans" =~ ^[YyJj] ]]; then
            sudo pacman -Rns --noconfirm "${PK[@]}" && ok "Packages removed"
        fi
    fi
fi

# keep the state dir only if the user wants to re-install with the same original backup
rm -rf "$STATE"
echo; say "Archipel removed. Log out and back in once so every app uses the restored look."
echo "  Generated wallpapers in your Pictures/Wallpapers folder were kept – delete them if you like."
