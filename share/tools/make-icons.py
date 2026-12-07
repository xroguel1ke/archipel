#!/usr/bin/env python3
"""Install the Reversal icon theme (pink base) and build the Archipel icon overlays.

- installs Reversal-pink + Reversal-pink-dark into ~/.local/share/icons (from the upstream git repo)
- makes tray/status icons recolorable (ColorScheme-Text + FollowsColorScheme), so they stay
  readable in light AND dark mode
- builds small overlay themes Archipel-<color>[-dark] that only swap the folder colors,
  so archipel can match folder colors to the wallpaper accent
"""
import collections, colorsys, json, os, re, shutil, subprocess, sys, tempfile

HOME = os.path.expanduser("~")
ICONS = f"{HOME}/.local/share/icons"
DATA = f"{HOME}/.local/share/archipel"
REPO = "https://github.com/yeyushengfan258/Reversal-icon-theme"


def fix_tag(m):
    tag = m.group(0)
    if "#f2f2f2" not in tag.lower():
        return tag
    tag = re.sub(r'fill="#f2f2f2"', 'fill="currentColor"', tag, flags=re.I)
    tag = re.sub(r'(fill:\s*)#f2f2f2', r'\1currentColor', tag, flags=re.I)
    tag = re.sub(r'(stroke:\s*)#f2f2f2', r'\1currentColor', tag, flags=re.I)
    tag = re.sub(r'stroke="#f2f2f2"', 'stroke="currentColor"', tag, flags=re.I)
    if re.search(r'\bclass="', tag):
        if "ColorScheme-Text" not in tag:
            tag = re.sub(r'\bclass="', 'class="ColorScheme-Text ', tag, count=1)
    else:
        tag = re.sub(r"^<(\w+)", r'<\1 class="ColorScheme-Text"', tag)
    return tag


def patch_theme(base):
    """Make hardcoded white status icons recolorable and declare FollowsColorScheme."""
    seen = set()
    for root, _, files in os.walk(base):
        for f in files:
            if not f.endswith(".svg"):
                continue
            path = os.path.join(root, f)
            if os.path.islink(path):
                continue
            rp = os.path.realpath(path)
            if rp in seen:
                continue
            seen.add(rp)
            s = open(rp, errors="ignore").read()
            s2 = s
            if "/status/" in rp and "#f2f2f2" in s.lower():
                s2 = re.sub(r"<(?!/|\?|!)[^>]+>", fix_tag, s2)
            if "ColorScheme-" in s2 and "current-color-scheme" not in s2:
                if re.search(r"<style(?![^>]*\bid=)", s2):
                    s2 = re.sub(r"<style(?![^>]*\bid=)([^>]*)>", r'<style id="current-color-scheme"\1>', s2, count=1)
                else:
                    s2 = re.sub(r"(<svg\b[^>]*>)",
                                r'\1<style id="current-color-scheme" type="text/css">.ColorScheme-Text { color:#f2f2f2; }</style>',
                                s2, count=1)
            if s2 != s:
                open(rp, "w").write(s2)
    idx = f"{base}/index.theme"
    s = open(idx).read()
    if "FollowsColorScheme" not in s:
        open(idx, "w").write(s.replace("[Icon Theme]\n", "[Icon Theme]\nFollowsColorScheme=true\n", 1))


def link_aliases(base_dir, overlay_dir):
    """Aliases like inode-directory -> folder.svg live in the base theme as symlinks; without them in
    the overlay, plain folders (mime icon inode-directory) fell through to the base theme's pink."""
    have = set(os.listdir(overlay_dir))
    for f in os.listdir(base_dir):
        p = f"{base_dir}/{f}"
        if f not in have and os.path.islink(p):
            tgt = os.readlink(p)
            if "/" not in tgt and tgt in have:
                os.symlink(tgt, f"{overlay_dir}/{f}")


def main():
    os.makedirs(ICONS, exist_ok=True)
    tmp = tempfile.mkdtemp(prefix="reversal-")
    try:
        subprocess.run(["git", "clone", "-q", "--depth", "1", REPO, tmp], check=True)
        subprocess.run(["bash", "./install.sh", "-d", ICONS, "-t", "pink"], cwd=tmp, check=True,
                       stdout=subprocess.DEVNULL)
        for t in ("Reversal-pink", "Reversal-pink-dark"):
            patch_theme(f"{ICONS}/{t}")

        # Discord clients without their own icon in Reversal (Equibop, Vesktop) get the normal Discord icon
        apps = f"{ICONS}/Reversal-pink/apps/scalable"
        if os.path.exists(f"{apps}/discord.svg"):
            for name in ("equibop", "vesktop", "dev.vencord.Vesktop", "io.github.equicord.equibop"):
                if not os.path.lexists(f"{apps}/{name}.svg"):
                    os.symlink("discord.svg", f"{apps}/{name}.svg")

        # recolorable Steam tray icon
        steam_src = f"{ICONS}/Reversal-pink/status/16/steam_tray_mono.svg"
        steam_svg = None
        if os.path.exists(steam_src):
            m = re.search(r'<path d="([^"]+)"', open(steam_src).read())
            if m:
                steam_svg = ('<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16" viewBox="0 0 16 16">\n'
                             ' <style id="current-color-scheme" type="text/css">.ColorScheme-Text { color:#363636; }</style>\n'
                             f' <path class="ColorScheme-Text" fill="currentColor" d="{m.group(1)}"/>\n</svg>\n')

        info = {}
        for d in sorted(os.listdir(f"{tmp}/colors")):
            c = d.replace("color-", "")
            src = f"{tmp}/colors/{d}"
            cnt = collections.Counter()
            for f in os.listdir(src):
                cnt.update(x.lower() for x in re.findall(r"#[0-9a-fA-F]{6}", open(f"{src}/{f}").read()))

            def score(h):
                r, g, b = (int(h[i:i + 2], 16) / 255 for i in (1, 3, 5))
                _, l, s = colorsys.rgb_to_hls(r, g, b)
                return s * (1 - abs(l - .5))
            info[c] = max((h for h, _ in cnt.most_common(8)), key=score)
            for suf, base in (("", "Reversal-pink"), ("-dark", "Reversal-pink-dark")):
                t = f"{ICONS}/Archipel-{c}{suf}"
                shutil.rmtree(t, ignore_errors=True)
                os.makedirs(f"{t}/places/scalable")
                os.makedirs(f"{t}/status/scalable")
                for f in os.listdir(src):
                    shutil.copy(f"{src}/{f}", f"{t}/places/scalable/{f}")
                link_aliases(f"{ICONS}/{base}/places/scalable", f"{t}/places/scalable")
                if steam_svg:
                    open(f"{t}/status/scalable/steam_tray_mono.svg", "w").write(steam_svg)
                open(f"{t}/index.theme", "w").write(
                    f"[Icon Theme]\nName=Archipel-{c}{suf}\nComment=Reversal {c} (Archipel overlay)\n"
                    f"Inherits={base},hicolor,breeze\nFollowsColorScheme=true\n"
                    "Directories=places/scalable,status/scalable\n\n"
                    "[places/scalable]\nSize=64\nContext=Places\nMinSize=16\nMaxSize=512\nType=Scalable\n\n"
                    "[status/scalable]\nSize=16\nContext=Status\nMinSize=8\nMaxSize=512\nType=Scalable\n")
        os.makedirs(f"{DATA}/iconcolors", exist_ok=True)
        json.dump(info, open(f"{DATA}/iconcolors/colors.json", "w"), indent=1)
        for t in os.listdir(ICONS):
            if t.startswith(("Reversal-pink", "Archipel-")):
                subprocess.run(["gtk-update-icon-cache", "-f", "-q", f"{ICONS}/{t}"], stderr=subprocess.DEVNULL)
        print(f"Icons installed ({len(info)} color overlays).")
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


if __name__ == "__main__":
    sys.exit(main())
