#!/usr/bin/env python3
"""Retro-Wallpaper-Generator für kittyneon.

  wallgen.py ALLE ZIELORDNER   erzeugt alle Varianten als PNG (2560x1440)
"""
import random, subprocess, sys, os, tempfile

W, H = 2560, 1440

# Farbsets: sky (oben→Horizont), glow, planet (hell→dunkel), p2, p3, ring,
# layers (fern→nah), windows, haze (2 Paare), ship, stars (Deckkraft)
THEMES = {
    # ---------- dunkel
    "neon-city-pink":   dict(scene="city", sky=["#07060e", "#1a0f33", "#3a1450", "#5c1a5e"], glow="#ff2e97",
                             planet=["#ff6ec7", "#ff2e97", "#5a0f45"], p2=["#6ff8ff", "#00607a"], p3=["#b28cff", "#2a1a5a"],
                             ring="#00f0ff", layers=["#2b1b4d", "#1d1238", "#120b24"], windows=["#00f0ff", "#ff6ec7", "#f9f002"],
                             haze=[("#c04dbb", "#e070c8"), ("#ff6ec7", "#ffb3dd")], ship="#e6e1ff", stars=0.8),
    "neon-city-ozean":  dict(scene="city", sky=["#02080f", "#06223a", "#0a3b5c", "#0f5a7a"], glow="#00e5ff",
                             planet=["#7ff9ff", "#00c8e0", "#00405a"], p2=["#ffb3f0", "#a0307a"], p3=["#7aa8ff", "#1a2a6a"],
                             ring="#ff6ec7", layers=["#0e2c48", "#0a1f36", "#061424"], windows=["#00f0ff", "#7affd4", "#ff6ec7"],
                             haze=[("#1d6f9a", "#2a9cc4"), ("#3cc8e8", "#a8ecff")], ship="#dff9ff", stars=0.8),
    "neon-city-toxic":  dict(scene="city", sky=["#040a05", "#0c2410", "#163d1a", "#255a1f"], glow="#7dff2e",
                             planet=["#d4ff6e", "#7dff2e", "#1f5a0f"], p2=["#ff9ef0", "#902a80"], p3=["#5affc8", "#0f4a3a"],
                             ring="#f9f002", layers=["#163a1c", "#0f2a14", "#08190b"], windows=["#7dff2e", "#f9f002", "#00f0ff"],
                             haze=[("#3e8a2a", "#5cb83c"), ("#9de06a", "#d8ffb8")], ship="#efffe0", stars=0.7),
    "neon-city-gold":   dict(scene="city", sky=["#0e0705", "#2e1408", "#5a250c", "#8a3a10"], glow="#ff9a1f",
                             planet=["#ffe08a", "#ffb01f", "#7a3a05"], p2=["#ff7ab8", "#8a1f50"], p3=["#ffcf7a", "#5a2a0a"],
                             ring="#ff2e97", layers=["#4a2210", "#33160a", "#1f0d05"], windows=["#ffc21a", "#ff6e3c", "#ff2e97"],
                             haze=[("#b05a1a", "#d8782a"), ("#ffb050", "#ffe0b0")], ship="#fff2e0", stars=0.7),
    "synth-horizon-lila": dict(scene="horizon", sky=["#05030c", "#1a0838", "#4a1068", "#ff4f9a"], glow="#ff2e97",
                             planet=["#fff36a", "#ff9a3c", "#ff2e97"], ring="#b026ff", grid="#ff2e97", floor="#10061e",
                             mountains=["#2a0f4a", "#1a0832"], stars=0.9),
    "synth-horizon-cyan": dict(scene="horizon", sky=["#020610", "#061a38", "#0a3d6a", "#00c8ff"], glow="#00f0ff",
                             planet=["#e0ffff", "#5ff0ff", "#0080c0"], ring="#ff6ec7", grid="#00f0ff", floor="#03101c",
                             mountains=["#0a2a4a", "#061a30"], stars=0.9),
    "synth-horizon-rot": dict(scene="horizon", sky=["#0a0204", "#2a0610", "#5a0c1e", "#ff3a3a"], glow="#ff2a4a",
                             planet=["#ffe0a0", "#ff6a3a", "#c0102a"], ring="#ffb01f", grid="#ff2a4a", floor="#140306",
                             mountains=["#3a0a14", "#22060c"], stars=0.8),
    # ---------- hell
    "day-city-rosa":    dict(scene="city", sky=["#ffd9ec", "#ffe8f3", "#fff1f7", "#fff8fb"], glow="#ff6ec7",
                             planet=["#ff9ad5", "#ff5aa8", "#e0307e"], p2=["#8fe9ff", "#3ab0d8"], p3=["#c9b3ff", "#8a6ae0"],
                             ring="#3ab0d8", layers=["#e8b8d4", "#d49ac0", "#b878a6"], windows=["#ffffff", "#ffe0f0", "#8fe9ff"],
                             haze=[("#ffc6e3", "#ffd9ec"), ("#ffffff", "#fff4fa")], ship="#7a3a68", stars=0),
    "day-city-himmel":  dict(scene="city", sky=["#a8dcff", "#c8e9ff", "#e0f3ff", "#f4fbff"], glow="#5ac8ff",
                             planet=["#ffe08a", "#ffc23d", "#f08c00"], p2=["#ff9ad5", "#e0307e"], p3=["#9ad8ff", "#3a8ad0"],
                             ring="#ff6ec7", layers=["#9ac4e0", "#7aa8cc", "#5a88b0"], windows=["#ffffff", "#e0f3ff", "#ffe08a"],
                             haze=[("#d6eeff", "#e8f6ff"), ("#ffffff", "#f6fbff")], ship="#2a4a6a", stars=0),
    "day-city-mint":    dict(scene="city", sky=["#b8f5dc", "#d4fae9", "#e8fdf3", "#f6fffa"], glow="#2ee8a0",
                             planet=["#a8ffd8", "#3ee0a0", "#0aa070"], p2=["#ffc2e8", "#e05aa8"], p3=["#a8e8ff", "#3aa8d0"],
                             ring="#e05aa8", layers=["#a0dcc2", "#7ec4a6", "#5aa888"], windows=["#ffffff", "#e8fdf3", "#ffc2e8"],
                             haze=[("#cdf7e4", "#def9ed"), ("#ffffff", "#f4fff9")], ship="#1f5a44", stars=0),
    "day-horizon-pfirsich": dict(scene="horizon", sky=["#ffe6d2", "#ffd6c0", "#ffc0b0", "#ff9a9a"], glow="#ff7a7a",
                             planet=["#fff6d0", "#ffd27a", "#ff8a5a"], ring="#ff5aa8", grid="#ff7a8a", floor="#fff0e8",
                             mountains=["#f0b0b8", "#e09aa8"], stars=0),
    "day-horizon-flieder": dict(scene="horizon", sky=["#efe6ff", "#e2d4ff", "#d0bcff", "#b89cff"], glow="#a07aff",
                             planet=["#ffffff", "#e8d8ff", "#b090ff"], ring="#ff6ec7", grid="#9a70ff", floor="#f6f0ff",
                             mountains=["#c8b0f0", "#b49ae6"], stars=0),
}


def svg_for(t, seed):
    rnd = random.Random(seed)
    o = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">', "<defs>"]
    a = o.append
    s = t["sky"]
    a(f'<linearGradient id="sky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{s[0]}"/>'
      f'<stop offset="0.45" stop-color="{s[1]}"/><stop offset="0.75" stop-color="{s[2]}"/><stop offset="1" stop-color="{s[3]}"/></linearGradient>')
    a(f'<radialGradient id="glow" cx="0.5" cy="0.82" r="0.6"><stop offset="0" stop-color="{t["glow"]}" stop-opacity="0.45"/>'
      f'<stop offset="1" stop-color="{t["glow"]}" stop-opacity="0"/></radialGradient>')
    p = t["planet"]
    a(f'<linearGradient id="pl" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="{p[0]}"/>'
      f'<stop offset="0.55" stop-color="{p[1]}"/><stop offset="1" stop-color="{p[2]}"/></linearGradient>')
    if t["scene"] == "city":
        a(f'<linearGradient id="p2" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="{t["p2"][0]}"/><stop offset="1" stop-color="{t["p2"][1]}"/></linearGradient>')
        a(f'<linearGradient id="p3" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="{t["p3"][0]}"/><stop offset="1" stop-color="{t["p3"][1]}"/></linearGradient>')
        for i, (c1, c2) in enumerate(t["haze"]):
            a(f'<linearGradient id="hz{i}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{c1}" stop-opacity="0.6"/>'
              f'<stop offset="1" stop-color="{c2}" stop-opacity="0.92"/></linearGradient>')
    else:
        a(f'<linearGradient id="sun" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{p[0]}"/>'
          f'<stop offset="0.5" stop-color="{p[1]}"/><stop offset="1" stop-color="{p[2]}"/></linearGradient>')
        a(f'<linearGradient id="floorfade" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{t["glow"]}" stop-opacity="0.35"/>'
          f'<stop offset="1" stop-color="{t["floor"]}" stop-opacity="0"/></linearGradient>')
    a("</defs>")
    a(f'<rect width="{W}" height="{H}" fill="url(#sky)"/><rect width="{W}" height="{H}" fill="url(#glow)"/>')
    if t["stars"]:
        for _ in range(260):
            x, y = rnd.uniform(0, W), rnd.uniform(0, H * 0.6)
            a(f'<circle cx="{x:.0f}" cy="{y:.0f}" r="{rnd.choice([1, 1, 1.4, 2])}" fill="#ffffff" opacity="{rnd.uniform(0.2, t["stars"]):.2f}"/>')
    if t["scene"] == "city":
        city(a, t, rnd)
    else:
        horizon(a, t, rnd)
    a("</svg>")
    return "\n".join(o)


def city(a, t, rnd):
    a(f'<ellipse cx="1280" cy="640" rx="560" ry="70" fill="none" stroke="{t["ring"]}" stroke-width="6" opacity="0.45" transform="rotate(-12 1280 640)"/>')
    a('<circle cx="1280" cy="640" r="330" fill="url(#pl)"/>')
    a(f'<path d="M720,640 A560,70 0 0 0 1840,640" fill="none" stroke="{t["ring"]}" stroke-width="6" opacity="0.65" transform="rotate(-12 1280 640)"/>')
    a('<circle cx="2120" cy="470" r="140" fill="url(#p2)" opacity="0.9"/>')
    a('<circle cx="480" cy="330" r="46" fill="url(#p3)" opacity="0.9"/>')
    a('<circle cx="300" cy="1050" r="260" fill="url(#p3)" opacity="0.55"/>')
    def ship(x, y, s):
        a(f'<g transform="translate({x} {y}) scale({s})"><polygon points="0,0 70,-6 110,0 70,6" fill="{t["ship"]}"/>'
          f'<rect x="20" y="-12" width="30" height="5" fill="{t["ship"]}"/><rect x="20" y="7" width="30" height="5" fill="{t["ship"]}"/>'
          f'<rect x="-40" y="-1.5" width="40" height="3" fill="{t["ring"]}" opacity="0.7"/></g>')
    ship(560, 760, 1.4); ship(1500, 300, 0.9); ship(1880, 690, 0.6); ship(900, 430, 0.5)
    for (base, hmin, hmax, wmin, wmax, wp, ap), fill in zip(
            [(1230, 90, 260, 50, 110, 0.35, 0.2), (1290, 110, 380, 60, 130, 0.35, 0.35), (1350, 60, 200, 70, 150, 0.25, 0.25)],
            t["layers"]):
        x = -20
        while x < W + 20:
            w, h = rnd.randint(wmin, wmax), rnd.randint(hmin, hmax)
            top = base - h
            a(f'<rect x="{x}" y="{top}" width="{w}" height="{h + 400}" fill="{fill}"/>')
            top2 = top
            if rnd.random() < 0.45:
                sw, sh = int(w * rnd.uniform(0.4, 0.7)), rnd.randint(20, 80)
                a(f'<rect x="{x + (w - sw) // 2}" y="{top - sh}" width="{sw}" height="{sh}" fill="{fill}"/>')
                top2 = top - sh
            if rnd.random() < ap:
                ah, ax = rnd.randint(40, 140), x + w // 2
                a(f'<rect x="{ax - 2}" y="{top2 - ah}" width="4" height="{ah}" fill="{fill}"/><circle cx="{ax}" cy="{top2 - ah}" r="4" fill="{t["glow"]}"/>')
            for yy in range(top + 14, base + 200, 18):
                if rnd.random() < wp:
                    a(f'<rect x="{x + 6}" y="{yy}" width="{w - 12}" height="5" fill="{rnd.choice(t["windows"])}" opacity="{rnd.uniform(0.5, 0.95):.2f}"/>')
            x += w + rnd.randint(0, 18)
    for i, (base, amp) in enumerate([(1330, 90), (1385, 70)]):
        r2 = random.Random(i * 7 + 3)
        d, x = f"M0,{H} L0,{base}", 0
        while x < W:
            w, h = r2.randint(140, 320), r2.randint(amp // 2, amp)
            d += f" Q{x + w / 2:.0f},{base - h} {x + w},{base}"
            x += w
        a(f'<path d="{d} L{W},{H} Z" fill="url(#hz{i})"/>')


def horizon(a, t, rnd):
    hy = 900
    # Sonne mit Streifen
    a('<clipPath id="sc"><rect x="0" y="0" width="2560" height="900"/></clipPath>')
    a('<g clip-path="url(#sc)">')
    a('<circle cx="1280" cy="760" r="380" fill="url(#sun)"/>')
    for i in range(9):
        y = 700 + i * 24
        a(f'<rect x="880" y="{y}" width="800" height="{4 + i * 2}" fill="{t["sky"][3]}"/>')
    a('</g>')
    # Berge
    for k, (col, base, amp) in enumerate([(t["mountains"][0], hy, 260), (t["mountains"][1], hy, 170)]):
        r2 = random.Random(k + 11)
        pts, x = [f"0,{H}", f"0,{base}"], 0
        while x < W:
            x += r2.randint(80, 220)
            pts.append(f"{x},{base - r2.randint(20, amp) * (0.4 if 900 < x < 1660 else 1)}")
        pts += [f"{W},{base}", f"{W},{H}"]
        a(f'<polygon points="{" ".join(pts)}" fill="{col}"/>')
    # Boden + Gitter
    a(f'<rect x="0" y="{hy}" width="{W}" height="{H - hy}" fill="{t["floor"]}"/>')
    a(f'<rect x="0" y="{hy}" width="{W}" height="{H - hy}" fill="url(#floorfade)"/>')
    for i in range(1, 16):
        y = hy + (H - hy) * (i / 15) ** 2.2
        a(f'<line x1="0" y1="{y:.1f}" x2="{W}" y2="{y:.1f}" stroke="{t["grid"]}" stroke-width="{1 + i * 0.25:.1f}" opacity="{0.25 + i * 0.04:.2f}"/>')
    for i in range(-20, 21):
        x2 = 1280 + i * 260
        a(f'<line x1="{1280 + i * 30}" y1="{hy}" x2="{x2}" y2="{H}" stroke="{t["grid"]}" stroke-width="2" opacity="0.55"/>')
    a(f'<line x1="0" y1="{hy}" x2="{W}" y2="{hy}" stroke="{t["glow"]}" stroke-width="4" opacity="0.9"/>')


def render(name, t, outdir):
    svg = svg_for(t, 7)
    with tempfile.NamedTemporaryFile("w", suffix=".svg", delete=False) as f:
        f.write(svg)
    out = os.path.join(outdir, name + ".png")
    subprocess.run(["rsvg-convert", "-w", str(W), "-h", str(H), f.name, "-o", out], check=True)
    os.unlink(f.name)
    return out


if __name__ == "__main__":
    outdir = sys.argv[1]
    os.makedirs(outdir, exist_ok=True)
    for n, t in THEMES.items():
        print(render(n, t, outdir))
