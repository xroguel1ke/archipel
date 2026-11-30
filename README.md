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
| `kittyneon` theme tool + wallpaper switcher (Meta+Space) | no | type to search, ← → wallpaper (live preview), ↑ ↓ color style, Enter applies, Esc clears search / closes |
| Island panel (Panel Colorizer) | yes | flat bar when a window is maximized; pinned apps are kept |
| Desktop widgets (system info, clock with date + weather, audio visualizers) | yes | toggle each one in the switcher (⚙) or with `kittyneon widget`; visualizers pause while windows cover them |
| Plasma style with rounded, blurred flyouts | no | Wi-Fi, volume, Bluetooth … look the same with and without maximized windows |
| 66 wallpapers: 6 retro scenes (neon city, synth horizon, moon peaks, retro sea, orbit rise, dune planet) × 11 colors, light + dark | yes | drop your own into `~/Pictures/Wallpapers`; regenerate with `share/tools/wallgen.py` |
| Klassy decoration + Darkly app style | yes | AUR |
| Reversal icons with accent-matched folder colors | yes | tray icons recolorable (readable in light mode) |
| Rounded-corners KWin effect | yes | AUR; a login check offers a one-click rebuild after KDE updates |
| kitty config + live colors | yes | light mode uses swapped greys so "white" text stays readable |
| Starship + fastfetch configs | yes | palette/logo follow the theme |
| fish shell setup (zoxide, fzf, bat, autosuggestions) | yes | syntax + fzf colors follow the theme live; optional: fish as default shell, kitty as default terminal |
| Discord (Vesktop/Equibop/Vencord) Midnight theme | yes | optional Equibop install |
| Spotify via Spicetify | yes | live switching needs Spotify's debug port (opt-in, see below) |
| Steam via Millennium + Adwaita for Steam | yes | beta software; hooks into the Steam client |
| Claude Code `dark-ansi` theme | yes | follows the terminal colors |

## Using it

```bash
kittyneon wallpaper ~/Pictures/Wallpapers/day-city-rosa.png   # set wallpaper (+ colors in auto mode)
kittyneon auto on|off        # colors from the wallpaper, or the fixed Kitty Neon palette
kittyneon tint on|off        # surfaces lightly tinted (Material-like) or neutral grey/cream
kittyneon style tonalspot    # color style (Material-You-like): neon, tonalspot, vibrant, expressive, fruitsalad, rainbow, neutral, monochrome
kittyneon apply              # re-apply the current state
kittyneon widget visualizer off   # desktop widgets: visualizer, sysinfo, clock
kittyneon weather auto       # weather location: auto (GeoClue) or e.g. `kittyneon weather Hamburg`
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
- *Weather 'auto'*: GeoClue asks beacondb.net for your position (nearby Wi-Fi networks / IP). Choose a city to avoid that.
- *Millennium* injects into the Steam client. On multi-user PCs the installer can limit it to your user.

## Credits

Klassy, Darkly, Panel Colorizer, Kurve, PlasMusic Toolbar, Reversal icons, Spicetify,
Midnight Discord theme (refact0r), Millennium, Adwaita for Steam (tkashkin), Fluent-kde dialog frame (vinceliuice, GPL-3.0),
Open-Meteo weather, GeoClue/BeaconDB, Google Fonts (Orbitron …).
Third-party parts are downloaded from their upstream sources during installation, except the modified Fluent-kde dialog frame in `share/plasma-style` (GPL-3.0).
