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

# boot menu + splash: put back the original colors and wallpaper (not the whole limine.conf: kernel
# updates rewrite its entries), the original splash theme, then rebuild the initramfs
if [[ -f /usr/local/bin/archipel-boot-sync ]]; then
    sudo python3 -I - <<'EOF'
import os, re, shutil
for f in ("/boot/limine.conf", "/boot/limine/limine.conf", "/efi/limine.conf"):
    o = f + ".archipel-orig"
    if os.path.isfile(f) and os.path.isfile(o):
        cur, orig = open(f).read(), open(o).read()
        for m in re.finditer(r"(?m)^((?:backdrop|term_\w+|interface_\w+_color(?:_bright)?):[ \t]*)(\S*)[ \t]*$", orig):
            cur = re.sub(rf"(?m)^{re.escape(m.group(1))}\S*[ \t]*$", lambda _: m.group(1) + m.group(2), cur)
        open(f, "w").write(cur); os.remove(o)
        w = re.search(r"(?m)^wallpaper:\s*boot\(\):(/\S+)$", cur)
        if w:
            dst = os.path.join(os.path.dirname(f), w.group(1).lstrip("/"))
            if os.path.exists(dst + ".archipel-orig"):
                shutil.move(dst + ".archipel-orig", dst)
EOF
    if [[ -f "$STATE/plymouthd.conf.orig" ]]; then
        sudo cp "$STATE/plymouthd.conf.orig" /etc/plymouth/plymouthd.conf
        sudo systemctl stop archipel-initramfs.timer 2>/dev/null
        if [[ -x /usr/bin/limine-mkinitcpio ]]; then sudo limine-mkinitcpio >/dev/null 2>&1; else sudo mkinitcpio -P >/dev/null 2>&1; fi
    fi
    ok "Boot menu + splash restored"
fi

# Remember Window Positions: only removed if the installer downloaded it
if [[ -f "$STATE/rwp-installed" ]]; then
    rm -rf "$HOME/.local/share/kwin/scripts/rememberwindowpositions"
    kwriteconfig6 --file kwinrc --group Plugins --key rememberwindowpositionsEnabled false
fi

# launcher (Walker): our theme, configs (only those still marked as ours), services, shortcuts
MARK="# written by archipel – remove this line to keep your own changes"
if [[ -f "$HOME/.config/systemd/user/archipel-walker.service" ]]; then
    systemctl --user disable --now archipel-walker.service >/dev/null 2>&1
    rm -f "$HOME/.config/systemd/user/archipel-walker.service"
    grep -qxF "$MARK" "$HOME/.config/elephant/archlinuxpkgs.toml" 2>/dev/null && elephant service disable >/dev/null 2>&1
    systemctl --user daemon-reload
fi
rm -rf "$HOME/.config/walker/themes/archipel" "$HOME/.config/walker/themes/archipel-packages"
rm -f "$HOME/.local/bin/archipel-packages"
for f in "$HOME/.config/walker/config.toml" "$HOME/.config/elephant/archlinuxpkgs.toml" "$HOME/.config/elephant/elephant.toml"; do
    grep -qxF "$MARK" "$f" 2>/dev/null && rm -f "$f"
done
if [[ -f "$HOME/.local/share/applications/archipel-launcher.desktop" ]]; then   # KRunner gets Alt+Space back
    gdbus call --session --dest org.kde.kglobalaccel --object-path /kglobalaccel \
        --method org.kde.KGlobalAccel.setShortcutKeys "['org.kde.krunner.desktop','_launch','KRunner','KRunner']" \
        "[([$((0x01000092)), 0, 0, 0],), ([$((0x08000000 | 0x01000031)), 0, 0, 0],), ([$((0x08000000 | 0x20)), 0, 0, 0],)]" 4 >/dev/null 2>&1
fi
for d in archipel-launcher archipel-packages; do
    [[ -f "$HOME/.local/share/applications/$d.desktop" ]] || continue
    rm -f "$HOME/.local/share/applications/$d.desktop"
    gdbus call --session --dest org.kde.kglobalaccel --object-path /kglobalaccel \
        --method org.kde.KGlobalAccel.unregister "$d.desktop" "_launch" >/dev/null 2>&1
done

# system files (pacman hook for Millennium, geoclue config, login image folder)
if [[ -f "$STATE/system-files.txt" ]]; then
    while read -r f; do
        case "$f" in
            /usr/local/share/archipel-login|/usr/share/plymouth/themes/archipel) sudo rm -rf -- "$f" ;;   # folders we create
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
