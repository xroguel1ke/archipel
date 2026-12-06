<p align="center"><img src="share/logo/archipel.svg" width="110" alt="Archipel"></p>

# Archipel

A wallpaper-driven theme for KDE Plasma 6 on Arch/CachyOS. Pick a wallpaper and the whole desktop
follows, light and dark: KDE colors, an island panel, icons, kitty, fish, Starship, fastfetch,
Discord, Spotify and Steam.

<p align="center"><img src="share/screenshots/demo.gif" alt="Switching wallpapers recolors the whole desktop"></p>

| Light | Dark |
|---|---|
| ![Light desktop](share/screenshots/01-light.jpg) | ![Dark desktop](share/screenshots/02-dark.jpg) |
| ![Wallpaper switcher (Meta+Space)](share/screenshots/03-switcher.jpg) | ![kitty with fastfetch](share/screenshots/04-terminal.jpg) |

## Install

You need an Arch-based distro with KDE Plasma 6 (Wayland) and an AUR helper (`paru` or `yay`).
Run it as your normal user inside your Plasma session.

```bash
git clone https://github.com/xroguel1ke/archipel.git ~/Projects/archipel
cd ~/Projects/archipel
./install.sh
```

A few questions come first (Enter = yes), then it runs on its own:

| Question | Sets up |
|---|---|
| **Desktop** | Island panel (replaces your panels, pinned apps stay), desktop widgets, windows reopen where they were; lock screen, login screen, boot menu (Limine) and boot splash (Plymouth) follow the theme |
| **Look** | Klassy window decoration, Darkly application style, icons with matching folder colors, rounded corners |
| **Terminal** | kitty, fish, Starship, fastfetch; kitty and fish become the defaults, Alacritty gets the same colors |
| **Launcher** | [Walker](https://github.com/abenz1267/walker) in the theme colors: apps on **Meta+Alt+Space**, Arch and AUR packages with live search on **Ctrl+Meta+Alt+Space** |
| **Apps** | Themes what it finds: Discord (Vesktop/Equibop/Vencord), Spotify (Spicetify), Steam (Millennium) |
| **Spotify** | Debug port for live color changes (see *Security*) |
| **Weather** | `auto`, a city name, or `off` |

Every file it touches is backed up first. At the end it lists what is left to do by hand, usually
just logging out and in once. Then press **Meta+Space** and pick a wallpaper.

| Option | |
|---|---|
| `--defaults` | no questions |
| `--equibop` | also install the Equibop Discord client |
| `--no-packages` | install nothing with pacman/AUR; for other distros, untested there |

**Update:** `git pull && ./install.sh`. The installer offers a quick update with your previous
choices: no questions, no sudo, your panel layout stays as it is.

**Uninstall:** `./uninstall.sh` restores the backup, un-patches Spotify and offers to remove the
packages it installed.

## Using it

Meta+Space opens the switcher: scroll or ← → to browse with a live preview, type to search, Enter
or a click on a card applies. Esc, Meta+Space or a click outside close it and undo everything
changed while it was open. The chips below switch the color style, surface tint and the day/night
automatic; the gear holds the desktop widgets and the weather location.

**Meta+Alt+Space** opens the app launcher, **Ctrl+Meta+Alt+Space** the package search (official repos
and AUR, results while you type). Enter starts the app or installs the package in a terminal; an
installed package is removed instead. The same shortcut, Esc or a click outside close them.

```bash
archipel wallpaper <image>        # set a wallpaper (and its colors)
archipel style <name>             # neon, tonalspot, vibrant, expressive, fruitsalad, rainbow, neutral, monochrome
archipel mode light|dark|auto     # force light or dark; auto = the wallpaper decides
archipel daynight on|off          # light while the sun is up, dark at night (switches to the light/dark wallpaper pair)
archipel tint on|off              # tinted or neutral surfaces
archipel auto on|off              # colors from the wallpaper, or the fixed palette
archipel widget <name> on|off     # visualizer, sysinfo, clock
archipel weather auto|<city>|off
archipel apply                    # re-apply everything
archipel doctor                   # check what is active, missing or changed
```

## Good to know

- **Spotify** follows light and dark: with a light wallpaper it turns light. Text over a song's
  Canvas video and over cover-colored cards stays light; header rules are re-detected after Spotify
  updates (needs the debug port).
- **Live or on restart:** everything changes instantly except Steam, which picks up new colors when
  it starts. Without the debug port, Spotify restarts itself the next time playback is paused.
- **Light/dark switched in KDE:** a KDE global theme resets colors, styles and decoration. Archipel
  notices within seconds, follows the switch and restores the rest.
- **Desktop widgets that slid away:** Plasma sometimes re-arranges them on its own. Archipel puts
  them back; a widget you move yourself stays where you put it.
- **Brave:** set Settings → Appearance → Theme *QT*, Mode *Device*. The tab strip is darkened so
  the active tab stands out.
- **After updates:** Spotify updates remove the patch (`spicetify backup apply`); KDE updates can
  break the rounded corners (a login check offers a rebuild).
- **Own wallpapers:** drop them into `~/Pictures/Wallpapers`. Name a pair `name-light` / `name-dark`
  (or `-day` / `-night`) and the day/night automatic switches between them.
- **Boot menu and splash:** a small helper (`/usr/local/bin/archipel-boot-sync`, allowed via sudo)
  copies the colors into `limine.conf` (color lines only) and an Archipel splash theme. The splash
  lives in the initramfs, so it is rebuilt in the background 10 minutes after the colors settle.
- **MangoHud** (if you use it) picks up the theme colors when a game starts.
- **Languages:** the widgets follow the system language (en, de, es, fr, it, pt, ru). Translations
  live in `po/`; run `po/build.sh` after editing.

## Security

- **Spotify debug port:** listens on 127.0.0.1 only, but any local program can control Spotify
  through it. Answer *no* to leave it off.
- **Weather `auto`:** GeoClue asks beacondb.net for your position (nearby Wi-Fi networks, IP).
  Choose a city to avoid that.
- **Millennium** injects into the Steam client. On shared PCs it is limited to your user.

## Credits

Klassy, Darkly, Panel Colorizer, Remember Window Positions (rxappdev, GPL-3.0), Walker and Elephant (abenz1267), Kurve, PlasMusic Toolbar, Reversal icons, Spicetify, Midnight
Discord theme (refact0r), Millennium, Adwaita for Steam (tkashkin), Fluent-kde dialog frame
(vinceliuice, GPL-3.0), Open-Meteo, GeoClue/BeaconDB, Google Fonts. Third-party parts are downloaded
from their upstream sources during installation, except the modified dialog frame in
`share/plasma-style` and the modified Walker layout in `share/walker` (both GPL-3.0).
