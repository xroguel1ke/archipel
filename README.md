# Kitty Neon for KDE Plasma 6

A wallpaper-driven theme for KDE Plasma 6 (Arch/CachyOS): pick a wallpaper and the whole desktop
follows – KDE colors (light **and** dark), panel, icons, kitty, Starship, fastfetch, Discord, Spotify,
Steam and more, Material-You style. Inspired by Caelestia.

## Install

```bash
git clone https://github.com/xroguel1ke/kitty-neon-kde.git
cd kitty-neon-kde
./install.sh
```

All questions come first; then it installs everything and prints a short list of the few things you
still have to do by hand. Run as your normal user – it asks for sudo when packages are installed.

**Requirements:** Arch-based distro, KDE Plasma 6, an AUR helper (`paru` or `yay`) for the AUR parts.

## Uninstall

```bash
./uninstall.sh
```

Restores the backup the installer made of every file it touched (kept in
`~/.local/share/kitty-neon-kde`), un-patches Spotify, removes the system hook and optionally the
packages it installed.

## What you get

| Part | Optional | Notes |
|---|---|---|
| `kittyneon` theme tool + wallpaper switcher (Meta+Space) | no | live preview with ← → , Enter applies, Esc cancels |
| Island panel (Panel Colorizer) | yes | flat bar when a window is maximized; pinned apps are kept |
| Desktop widgets (system info, clock, audio visualizers) | yes | |
| Generated wallpapers (city / synthwave, light + dark) | yes | drop your own into `~/Pictures/Wallpapers` |
| Klassy decoration + Darkly app style | yes | AUR |
| Reversal icons with accent-matched folder colors | yes | tray icons recolorable (readable in light mode) |
| Rounded-corners KWin effect | yes | AUR; a login check offers a one-click rebuild after KDE updates |
| kitty config + live colors | yes | light mode uses swapped greys so "white" text stays readable |
| Starship + fastfetch configs | yes | palette/logo follow the theme |
| Discord (Vesktop/Equibop/Vencord) Midnight theme | yes | optional Equibop install |
| Spotify via Spicetify | yes | live switching needs Spotify's debug port (opt-in, see below) |
| Steam via Millennium + Adwaita for Steam | yes | beta software; hooks into the Steam client |
| Claude Code `dark-ansi` theme | yes | follows the terminal colors |

## Using it

```bash
kittyneon wallpaper ~/Pictures/Wallpapers/day-city-rosa.png   # set wallpaper (+ colors in auto mode)
kittyneon auto on|off        # colors from the wallpaper, or the fixed Kitty Neon palette
kittyneon tint on|off        # surfaces lightly tinted (Material-like) or neutral grey/cream
kittyneon apply              # re-apply the current state
```

## Manual steps (the installer reminds you)

- **Brave:** Settings → Appearance → Theme **QT**, Mode **Device** (Brave cannot be themed by a script
  for a single user; with QT it follows the KDE colors and light/dark mode live).
- **Equibop:** log in once.
- **Steam:** restart once so Millennium loads the theme.
- **Spotify:** after Spotify updates itself, run `spicetify backup apply`.
- Log out and back in once after installing.

## Security notes

- *Spotify debug port* (opt-in): any program on your PC could control Spotify through it.
- *Millennium* injects into the Steam client. On multi-user PCs the installer can limit it to your user.

## Credits

Klassy, Darkly, Panel Colorizer, Kurve, PlasMusic Toolbar, Reversal icons, Spicetify,
Midnight Discord theme (refact0r), Millennium, Adwaita for Steam (tkashkin), Google Fonts (Orbitron …).
All third-party parts are downloaded from their upstream sources during installation.
