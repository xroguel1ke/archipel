# Archipel for KDE Plasma 6

A wallpaper-driven theme for KDE Plasma 6 (Arch/CachyOS): pick a wallpaper and the whole desktop
follows – KDE colors (light **and** dark), panel, icons, kitty, Starship, fastfetch, Discord, Spotify,
Steam and more, Material-You style. Inspired by Caelestia.

## Install on a new PC

### 1. What you need

- An **Arch-based distro** (CachyOS, EndeavourOS, Arch …) with **KDE Plasma 6** on Wayland.
- An **AUR helper**: `paru` or `yay` (CachyOS ships `paru`). Without one, the AUR parts
  (panel widgets, Klassy, Darkly, Equibop, Spicetify, Millennium) are skipped.
- `git` – the repository is public, no GitHub account or login needed.
- Run everything as your **normal user inside your Plasma session** (not over SSH, not as root).
  The installer asks for your sudo password when it installs packages.

### 2. Download

```bash
sudo pacman -S --needed git
git clone https://github.com/xroguel1ke/archipel.git ~/Projects/archipel
cd ~/Projects/archipel
```

### 3. Run the installer

```bash
./install.sh
```

A handful of questions come first, then it runs on its own (a few minutes; AUR packages are
built). Press Enter for the recommended answer:

| Question | What it covers |
|---|---|
| **Desktop** | Island panel (replaces your panels, pinned apps are kept), desktop widgets, lock and login screen follow the wallpaper |
| **Look** | Klassy window decoration, Darkly application style, Reversal icons with matching folder colors, rounded window corners |
| **Terminal** | kitty, fish, Starship, fastfetch; kitty and fish become your defaults; Claude Code follows the terminal colors |
| **Apps** | Themes the apps it finds: Discord (Vesktop/Equibop/Vencord), Spotify (Spicetify), Steam (Millennium, kept to your user on shared PCs) |
| **Spotify** | Debug port for live color changes (see *Security notes*) |
| **Weather** | `auto`, a city name (if you prefer privacy) or `off` |

The 66 wallpapers are always copied to `~/Pictures/Wallpapers`, and the theme is re-applied after
every login. `./install.sh --defaults` skips the questions, `--equibop` also installs the Equibop
Discord client.

Before changing anything, the installer backs up every file it touches
(`~/.local/share/archipel-kde/backup.tar`). Running it again later is safe – the first,
original backup is kept.

### 4. Finish

At the end the installer prints a short list of what's left to do by hand:

1. **Log out and back in once.**
2. **Brave** (optional): Settings → Appearance → Theme **QT**, Mode **Device**.
3. **Equibop** (if installed with `--equibop`): log in once.
4. **Steam**: restart it once so Millennium loads the theme.

Then press **Meta+Space** and pick a wallpaper.

### Updating

```bash
cd ~/Projects/archipel && git pull && ./install.sh
```

The installer notices the existing install and offers a quick **Update** with your previous
choices: no questions, no sudo, and your panel layout stays as it is (about 20 seconds).
Choose **Change** there to answer the questions again.

## Uninstall

```bash
./uninstall.sh
```

Restores the backup the installer made of every file it touched (kept in
`~/.local/share/archipel-kde`), un-patches Spotify, removes the system files it added and,
if you want, the packages it installed. Log out and back in afterwards.

## What you get

| Part | Optional | Notes |
|---|---|---|
| `archipel` theme tool + wallpaper switcher (Meta+Space) | no | type to search, ← → or mouse wheel: wallpaper (live preview), ↑ ↓ or wheel over the style box: color style, click the middle card / double-click any card / Enter applies, mouse back/forward buttons work too, Esc clears search / closes |
| Island panel (Panel Colorizer) | yes | flat bar when a window is maximized; pinned apps are kept |
| Desktop widgets (system info, clock with date + weather, audio visualizers) | yes | toggle each one in the switcher (⚙) or with `archipel widget`; visualizers pause while windows cover them |
| Panel weather (icon, temperature, short outlook) | with the panel | takes the music slot while nothing plays; the music controls appear while a player shows a track |
| Lock + login screen follow the wallpaper | yes | also when the wallpaper is changed in the KDE settings; login screen: Plasma Login or SDDM (needs sudo once) |
| Plasma style with rounded, blurred flyouts | no | Wi-Fi, volume, Bluetooth … look the same with and without maximized windows |
| 66 wallpapers: 6 retro scenes (neon city, synth horizon, moon peaks, retro sea, orbit rise, dune planet) × 11 colors, light + dark | yes | drop your own into `~/Pictures/Wallpapers`; regenerate with `share/tools/wallgen.py` |
| Klassy decoration + Darkly app style | yes | AUR |
| Reversal icons with accent-matched folder colors | yes | tray icons recolorable (readable in light mode) |
| Rounded-corners KWin effect | yes | AUR; a login check offers a one-click rebuild after KDE updates |
| kitty config + live colors | yes | light mode uses swapped greys so "white" text stays readable |
| Starship + fastfetch configs | yes | palette/logo follow the theme |
| fish shell setup (zoxide, fzf, bat, autosuggestions) | yes | syntax + fzf colors follow the theme live; optional: fish as default shell, kitty as default terminal |
| Discord (Vesktop/Equibop/Vencord) Midnight theme | yes | Equibop install with `--equibop` (repo package where available, e.g. CachyOS) |
| Spotify via Spicetify | yes | installs `spotify-launcher` if Spotify is missing; live switching uses Spotify's debug port (on by default, see below) |
| Steam via Millennium + Adwaita for Steam | yes | beta software; hooks into the Steam client |
| Claude Code `dark-ansi` theme | yes | follows the terminal colors |

## Using it

```bash
archipel wallpaper ~/Pictures/Wallpapers/neon-city-rosa.jpg   # set wallpaper (+ colors in auto mode)
archipel auto on|off        # colors from the wallpaper, or the fixed Archipel palette
archipel tint on|off        # surfaces lightly tinted (Material-like) or neutral grey/cream
archipel mode light|dark|auto  # force light or dark; auto = the wallpaper decides (a new wallpaper resets it)
archipel style tonalspot    # color style (Material-You-like): neon, tonalspot, vibrant, expressive, fruitsalad, rainbow, neutral, monochrome
archipel apply              # re-apply the current state
archipel widget visualizer off   # desktop widgets: visualizer, sysinfo, clock
archipel weather auto       # weather location: auto (GeoClue) or e.g. `archipel weather Hamburg`
```

## Good to know

- **Wallpaper switcher (Meta+Space):** type to search, ← → or mouse wheel / drag: wallpaper with live preview, ↑ ↓ or wheel over the style box: color
  style, Enter or a click on the middle card applies (double-click any card), Esc or ✕ closes. The ⚙ button toggles the desktop widgets and sets the weather city.
- **Live vs. on restart:** KDE, panel, widgets, kitty, fastfetch (logo too), Starship, fish, Discord
  and Spotify (with the debug port) change instantly. **Steam** only picks up new colors when Steam
  starts (Millennium does not allow live updates). Without the Spotify debug port, Spotify restarts
  itself the next time playback is paused.
- **Light/dark switched in KDE** (System Settings, quick settings, day/night): a KDE global theme
  resets colors, application style, window decoration and Plasma style. Archipel notices this within
  a few seconds, switches itself to light or dark accordingly and restores the rest.
- **Desktop widgets that slid away:** Plasma sometimes re-arranges desktop widgets on its own (after
  a restart or a screen change). Archipel remembers where they belong and puts them back within a
  few seconds; `archipel widgets-fix` does it by hand. A single widget you move yourself stays there.
- **Brave** can't be themed by a script; with Theme *QT* it follows the KDE colors on its own.
  With Darkly installed, `archipel-brave-tabs` darkens Brave's tab strip so the active tab stands
  out (strength: `FACTOR` in `~/.local/bin/archipel-brave-tabs`; restart Brave after a theme change).
- **Spotify updates** remove Spicetify – run `spicetify backup apply` afterwards.
- **KDE updates** can break the rounded-corners effect; a login check offers a one-click rebuild.
- **AUR packages that fail** are listed at the end of the package step; the full paru/yay output
  is in `~/.local/share/archipel-kde/aur-build.log`. Already installed `-bin`/`-git` builds
  (e.g. `darkly-bin`) count as installed and are not rebuilt.
- **Performance:** the audio visualizers run at 30 fps, hide when nothing plays and pause while
  windows cover them; the music title in the panel only scrolls on mouse-over. At login the theme
  is only re-applied when something changed since the last time (app themes that updates can
  reset – Spotify, Steam, Discord – are always refreshed).
- **Login screen image:** the login screen runs as its own user and cannot read your home folder,
  so the wallpaper is copied to `/usr/local/share/archipel-login/current.jpg` whenever it changes.

## Translations

The widgets (wallpaper switcher, weather, system info) follow the system language: English, German,
Spanish, French, Italian, Portuguese and Russian, anything else falls back to English. The clock date
also uses the system language, written the way that language writes a date (German "Donnerstag ·
3. Dezember", US English "Thursday · December 3"). To add or fix a language, edit or copy a file in
`po/<widget>/<lang>.po` and run `po/build.sh` (needs `gettext`); the compiled files are committed.

## Security notes

- *Spotify debug port* (on by default, answer *no* to turn it off): it only listens on 127.0.0.1, but any program on your PC could control Spotify through it.
- *Weather 'auto'*: GeoClue asks beacondb.net for your position (nearby Wi-Fi networks / IP). Choose a city to avoid that.
- *Millennium* injects into the Steam client. On multi-user PCs the installer can limit it to your user.

## Credits

Klassy, Darkly, Panel Colorizer, Kurve, PlasMusic Toolbar, Reversal icons, Spicetify,
Midnight Discord theme (refact0r), Millennium, Adwaita for Steam (tkashkin), Fluent-kde dialog frame (vinceliuice, GPL-3.0),
Open-Meteo weather, GeoClue/BeaconDB, Google Fonts (Orbitron …).
Third-party parts are downloaded from their upstream sources during installation, except the modified Fluent-kde dialog frame in `share/plasma-style` (GPL-3.0).
