#!/usr/bin/env python3
"""Kitty Neon wallpaper generator: 6 retro scenes x 11 color variants (6 dark, 5 light).

  wallgen.py OUTDIR [--png]     render all wallpapers (2560x1440, JPEG by default)
  wallgen.py OUTDIR SCENE VARIANT
"""
import colorsys, math, os, random, subprocess, sys, tempfile

W, H = 2560, 1440


# ------------------------------------------------------------------ colors
def hsl(h, l, s):
    r, g, b = colorsys.hls_to_rgb(h % 1, max(0, min(1, l)), max(0, min(1, s)))
    return "#%02x%02x%02x" % (round(r * 255), round(g * 255), round(b * 255))


VARIANTS = {
    # name: (main hue, second hue, mode)
    "pink":    (0.92, 0.52, "dark"),
    "purple":  (0.76, 0.92, "dark"),
    "ocean":   (0.53, 0.88, "dark"),
    "toxic":   (0.27, 0.13, "dark"),
    "gold":    (0.10, 0.93, "dark"),
    "crimson": (0.985, 0.55, "dark"),
    "rosa":    (0.92, 0.52, "light"),
    "sky":     (0.57, 0.92, "light"),
    "mint":    (0.42, 0.92, "light"),
    "peach":   (0.06, 0.85, "light"),
    "lilac":   (0.74, 0.92, "light"),
}


def colors(h1, h2, mode):
    hb = h1 - 0.12                      # cooler hue for sky/background
    mid = (h1 + hb) / 2
    if mode == "dark":
        return dict(
            sky=[hsl(hb, .035, .45), hsl(hb, .12, .55), hsl(mid, .2, .6), hsl(h1, .28, .6)],
            glow=hsl(h1, .58, 1), planet=[hsl(h1, .72, 1), hsl(h1, .58, 1), hsl(h1, .22, .7)],
            p2=[hsl(h2, .72, 1), hsl(h2, .3, .9)], p3=[hsl(hb, .72, .8), hsl(hb, .25, .6)],
            ring=hsl(h2, .5, 1), layers=[hsl(hb, .19, .45), hsl(hb, .13, .5), hsl(hb, .075, .55)],
            windows=[hsl(h2, .55, 1), hsl(h1, .7, 1), hsl(h1 + .15, .55, 1)],
            haze=[(hsl(h1, .38, .55), hsl(h1, .5, .6)), (hsl(h1, .62, .85), hsl(h1, .8, .85))],
            ship=hsl(hb, .9, .5), stars=.85, grid=hsl(h1, .58, 1), floor=hsl(hb, .05, .6),
            mountains=[hsl(hb, .2, .45), hsl(hb, .14, .5), hsl(hb, .09, .55), hsl(hb, .05, .6)],
            text=hsl(hb, .9, .5), sea=[hsl(hb, .09, .55), hsl(hb, .03, .5)], palm=hsl(hb, .03, .4),
            dune=[hsl(h1, .3, .5), hsl(h1, .2, .5), hsl(mid, .12, .5), hsl(hb, .06, .5)])
    return dict(
        sky=[hsl(h1, .84, .9), hsl(h1, .9, .9), hsl(h1, .94, .9), hsl(h1, .975, .9)],
        glow=hsl(h1, .7, 1), planet=[hsl(h1, .8, 1), hsl(h1, .66, .95), hsl(h1, .5, .8)],
        p2=[hsl(h2, .8, 1), hsl(h2, .55, .7)], p3=[hsl(hb, .84, .8), hsl(hb, .62, .6)],
        ring=hsl(h2, .55, .7), layers=[hsl(h1, .8, .35), hsl(h1, .71, .3), hsl(h1, .6, .28)],
        windows=["#ffffff", hsl(h1, .94, .9), hsl(h2, .8, 1)],
        haze=[(hsl(h1, .88, .9), hsl(h1, .92, .9)), (hsl(h1, .985, .9), hsl(h1, .965, .9))],
        ship=hsl(h1, .3, .4), stars=0, grid=hsl(h1, .65, .9), floor=hsl(h1, .96, .8),
        mountains=[hsl(h1, .86, .5), hsl(h1, .79, .45), hsl(h1, .71, .4), hsl(h1, .62, .35)],
        text=hsl(h1, .3, .4), sea=[hsl(h1, .85, .55), hsl(h1, .75, .5)], palm=hsl(h1, .35, .3),
        dune=[hsl(h1, .86, .6), hsl(h1, .8, .55), hsl(h1, .72, .5), hsl(h1, .64, .45)])


# ------------------------------------------------------------------ helpers
def head(c):
    s = c["sky"]
    return [f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}"><defs>',
            f'<linearGradient id="sky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{s[0]}"/>'
            f'<stop offset="0.45" stop-color="{s[1]}"/><stop offset="0.75" stop-color="{s[2]}"/><stop offset="1" stop-color="{s[3]}"/></linearGradient>',
            f'<radialGradient id="glow" cx="0.5" cy="0.82" r="0.6"><stop offset="0" stop-color="{c["glow"]}" stop-opacity="0.45"/>'
            f'<stop offset="1" stop-color="{c["glow"]}" stop-opacity="0"/></radialGradient>',
            f'<linearGradient id="pl" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="{c["planet"][0]}"/>'
            f'<stop offset="0.55" stop-color="{c["planet"][1]}"/><stop offset="1" stop-color="{c["planet"][2]}"/></linearGradient>',
            f'<linearGradient id="sun" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{c["planet"][0]}"/>'
            f'<stop offset="0.5" stop-color="{c["planet"][1]}"/><stop offset="1" stop-color="{c["glow"]}"/></linearGradient>',
            f'<linearGradient id="p2" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="{c["p2"][0]}"/><stop offset="1" stop-color="{c["p2"][1]}"/></linearGradient>',
            f'<linearGradient id="p3" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="{c["p3"][0]}"/><stop offset="1" stop-color="{c["p3"][1]}"/></linearGradient>']


def stars(a, c, rnd, top=0.6, n=260):
    if not c["stars"]:
        return
    for _ in range(n):
        x, y = rnd.uniform(0, W), rnd.uniform(0, H * top)
        a(f'<circle cx="{x:.0f}" cy="{y:.0f}" r="{rnd.choice([1, 1, 1.4, 2])}" fill="#ffffff" opacity="{rnd.uniform(0.2, c["stars"]):.2f}"/>')


def ridge(a, rnd, base, amp, fill, step=(70, 200), opacity=1.0, smooth=False, flat_mid=False):
    pts, x = [(0, base)], 0
    while x < W:
        x += rnd.randint(*step)
        k = 0.45 if flat_mid and 900 < x < 1660 else 1
        pts.append((x, base - rnd.randint(int(amp * 0.25), amp) * k))
    if smooth:
        d = f"M0,{H} L0,{pts[0][1]}"
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            d += f" Q{x0 + (x1 - x0) / 2:.0f},{y0 - (y1 - y0) * 0.3:.0f} {x1},{y1:.0f}"
        a(f'<path d="{d} L{W},{H} Z" fill="{fill}" opacity="{opacity}"/>')
    else:
        a('<polygon points="' + " ".join(f"{x},{y:.0f}" for x, y in [(0, H)] + pts + [(W, pts[-1][1]), (W, H)]) +
          f'" fill="{fill}" opacity="{opacity}"/>')


def sun_stripes(a, c, cx, cy, r, cut_y, bg):
    a(f'<clipPath id="sc"><rect x="0" y="0" width="{W}" height="{cut_y}"/></clipPath><g clip-path="url(#sc)">')
    a(f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="url(#sun)"/>')
    for i in range(9):
        y = cy - r * 0.15 + i * r * 0.065
        a(f'<rect x="{cx - r}" y="{y:.0f}" width="{2 * r}" height="{4 + i * 2}" fill="{bg}"/>')
    a('</g>')


# ------------------------------------------------------------------ scenes
def scene_city(c, rnd):
    o = head(c); a = o.append
    for i, (c1, c2) in enumerate(c["haze"]):
        a(f'<linearGradient id="hz{i}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{c1}" stop-opacity="0.6"/>'
          f'<stop offset="1" stop-color="{c2}" stop-opacity="0.92"/></linearGradient>')
    a('</defs>'); a(f'<rect width="{W}" height="{H}" fill="url(#sky)"/><rect width="{W}" height="{H}" fill="url(#glow)"/>')
    stars(a, c, rnd)
    a(f'<ellipse cx="1280" cy="640" rx="560" ry="70" fill="none" stroke="{c["ring"]}" stroke-width="6" opacity="0.45" transform="rotate(-12 1280 640)"/>')
    a('<circle cx="1280" cy="640" r="330" fill="url(#pl)"/>')
    a(f'<path d="M720,640 A560,70 0 0 0 1840,640" fill="none" stroke="{c["ring"]}" stroke-width="6" opacity="0.65" transform="rotate(-12 1280 640)"/>')
    a('<circle cx="2120" cy="470" r="140" fill="url(#p2)" opacity="0.9"/><circle cx="480" cy="330" r="46" fill="url(#p3)" opacity="0.9"/>'
      '<circle cx="300" cy="1050" r="260" fill="url(#p3)" opacity="0.55"/>')
    for x, y, s in ((560, 760, 1.4), (1500, 300, 0.9), (1880, 690, 0.6), (900, 430, 0.5)):
        a(f'<g transform="translate({x} {y}) scale({s})"><polygon points="0,0 70,-6 110,0 70,6" fill="{c["ship"]}"/>'
          f'<rect x="20" y="-12" width="30" height="5" fill="{c["ship"]}"/><rect x="20" y="7" width="30" height="5" fill="{c["ship"]}"/>'
          f'<rect x="-40" y="-1.5" width="40" height="3" fill="{c["ring"]}" opacity="0.7"/></g>')
    for (base, hmin, hmax, wmin, wmax, wp, ap), fill in zip(
            [(1230, 90, 260, 50, 110, .35, .2), (1290, 110, 380, 60, 130, .35, .35), (1350, 60, 200, 70, 150, .25, .25)], c["layers"]):
        x = -20
        while x < W + 20:
            w, h = rnd.randint(wmin, wmax), rnd.randint(hmin, hmax)
            top = base - h
            a(f'<rect x="{x}" y="{top}" width="{w}" height="{h + 400}" fill="{fill}"/>')
            t2 = top
            if rnd.random() < 0.45:
                sw, sh = int(w * rnd.uniform(0.4, 0.7)), rnd.randint(20, 80)
                a(f'<rect x="{x + (w - sw) // 2}" y="{top - sh}" width="{sw}" height="{sh}" fill="{fill}"/>'); t2 = top - sh
            if rnd.random() < ap:
                ah, ax = rnd.randint(40, 140), x + w // 2
                a(f'<rect x="{ax - 2}" y="{t2 - ah}" width="4" height="{ah}" fill="{fill}"/><circle cx="{ax}" cy="{t2 - ah}" r="4" fill="{c["glow"]}"/>')
            for yy in range(top + 14, base + 200, 18):
                if rnd.random() < wp:
                    a(f'<rect x="{x + 6}" y="{yy}" width="{w - 12}" height="5" fill="{rnd.choice(c["windows"])}" opacity="{rnd.uniform(.5, .95):.2f}"/>')
            x += w + rnd.randint(0, 18)
    for i, (base, amp) in enumerate([(1330, 90), (1385, 70)]):
        r2 = random.Random(i * 7 + 3); d, x = f"M0,{H} L0,{base}", 0
        while x < W:
            w, h = r2.randint(140, 320), r2.randint(amp // 2, amp)
            d += f" Q{x + w / 2:.0f},{base - h} {x + w},{base}"; x += w
        a(f'<path d="{d} L{W},{H} Z" fill="url(#hz{i})"/>')
    a('</svg>'); return o


def scene_horizon(c, rnd):
    o = head(c); a = o.append
    a(f'<linearGradient id="ff" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{c["glow"]}" stop-opacity="0.35"/>'
      f'<stop offset="1" stop-color="{c["floor"]}" stop-opacity="0"/></linearGradient></defs>')
    a(f'<rect width="{W}" height="{H}" fill="url(#sky)"/><rect width="{W}" height="{H}" fill="url(#glow)"/>')
    stars(a, c, rnd); hy = 900
    sun_stripes(a, c, 1280, 760, 380, hy, c["sky"][3])
    ridge(a, random.Random(11), hy, 260, c["mountains"][0], flat_mid=True)
    ridge(a, random.Random(12), hy, 170, c["mountains"][1], flat_mid=True)
    a(f'<rect x="0" y="{hy}" width="{W}" height="{H - hy}" fill="{c["floor"]}"/><rect x="0" y="{hy}" width="{W}" height="{H - hy}" fill="url(#ff)"/>')
    for i in range(1, 16):
        y = hy + (H - hy) * (i / 15) ** 2.2
        a(f'<line x1="0" y1="{y:.1f}" x2="{W}" y2="{y:.1f}" stroke="{c["grid"]}" stroke-width="{1 + i * .25:.1f}" opacity="{.25 + i * .04:.2f}"/>')
    for i in range(-20, 21):
        a(f'<line x1="{1280 + i * 30}" y1="{hy}" x2="{1280 + i * 260}" y2="{H}" stroke="{c["grid"]}" stroke-width="2" opacity="0.55"/>')
    a(f'<line x1="0" y1="{hy}" x2="{W}" y2="{hy}" stroke="{c["glow"]}" stroke-width="4" opacity="0.9"/></svg>')
    return o


def scene_peaks(c, rnd):
    o = head(c); a = o.append
    a(f'<linearGradient id="au" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="{c["ring"]}" stop-opacity="0"/>'
      f'<stop offset="0.5" stop-color="{c["ring"]}" stop-opacity="0.55"/><stop offset="1" stop-color="{c["glow"]}" stop-opacity="0"/></linearGradient>'
      f'<filter id="bl"><feGaussianBlur stdDeviation="18"/></filter></defs>')
    a(f'<rect width="{W}" height="{H}" fill="url(#sky)"/>'); stars(a, c, rnd, 0.55)
    for k in range(3):                                   # aurora bands
        d = f"M-100,{330 + k * 70}"
        for x in range(0, W + 300, 320):
            d += f" Q{x + 160},{250 + k * 70 + rnd.randint(-90, 90)} {x + 320},{330 + k * 70 + rnd.randint(-40, 40)}"
        a(f'<path d="{d}" fill="none" stroke="url(#au)" stroke-width="{60 - k * 15}" filter="url(#bl)" opacity="{0.8 - k * 0.2:.1f}"/>')
    a(f'<circle cx="1820" cy="420" r="210" fill="url(#pl)"/><circle cx="1820" cy="420" r="260" fill="{c["glow"]}" opacity="0.12"/>')
    for i, (base, amp, fill) in enumerate([(980, 420, c["mountains"][0]), (1090, 380, c["mountains"][1]),
                                           (1200, 300, c["mountains"][2]), (1320, 220, c["mountains"][3])]):
        ridge(a, random.Random(30 + i), base, amp, fill, step=(90, 240))
        a(f'<rect x="0" y="{base - 60}" width="{W}" height="140" fill="{c["glow"]}" opacity="0.05"/>')
    a('</svg>'); return o


def scene_sea(c, rnd):
    o = head(c); a = o.append
    a(f'<linearGradient id="sea" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{c["sea"][0]}"/><stop offset="1" stop-color="{c["sea"][1]}"/></linearGradient></defs>')
    a(f'<rect width="{W}" height="{H}" fill="url(#sky)"/><rect width="{W}" height="{H}" fill="url(#glow)"/>')
    stars(a, c, rnd, 0.5); hy = 920
    sun_stripes(a, c, 1280, 820, 360, hy, c["sky"][3])
    a(f'<rect x="0" y="{hy}" width="{W}" height="{H - hy}" fill="url(#sea)"/>')
    for i in range(26):                                  # reflection lines
        y = hy + 12 + i * 19; wdt = 700 - i * 18 + rnd.randint(-40, 40)
        a(f'<rect x="{1280 - wdt / 2:.0f}" y="{y}" width="{wdt:.0f}" height="{3 + i * 0.3:.1f}" rx="2" fill="{c["glow"]}" opacity="{0.75 - i * 0.025:.2f}"/>')
    a(f'<line x1="0" y1="{hy}" x2="{W}" y2="{hy}" stroke="{c["glow"]}" stroke-width="3" opacity="0.8"/>')

    def palm(x, base, h, lean):
        tx, ty = x + lean, base - h
        a(f'<path d="M{x},{base} Q{x + lean * 0.2},{base - h * 0.5} {tx},{ty}" stroke="{c["palm"]}" stroke-width="22" fill="none" stroke-linecap="round"/>')
        for ang in (-160, -125, -90, -55, -20, 15, 200):
            r = math.radians(ang); ex, ey = tx + math.cos(r) * 240, ty + math.sin(r) * 120 + 60
            a(f'<path d="M{tx},{ty} Q{(tx + ex) / 2:.0f},{ty - 70} {ex:.0f},{ey:.0f}" stroke="{c["palm"]}" stroke-width="16" fill="none" stroke-linecap="round"/>')
    a(f'<path d="M0,{H} L0,{H - 170} Q420,{H - 260} 760,{H - 120} L760,{H} Z" fill="{c["palm"]}"/>')
    a(f'<path d="M{W},{H} L{W},{H - 150} Q{W - 380},{H - 240} {W - 700},{H - 110} L{W - 700},{H} Z" fill="{c["palm"]}"/>')
    palm(250, H - 200, 640, 120); palm(470, H - 160, 470, -80); palm(W - 300, H - 180, 600, -130)
    a('</svg>'); return o


def scene_orbit(c, rnd):
    """View from orbit: huge planet limb with glowing atmosphere, moon, nebula, small station."""
    o = head(c); a = o.append
    a(f'<radialGradient id="pg" cx="0.5" cy="0" r="1"><stop offset="0" stop-color="{c["planet"][1]}"/>'
      f'<stop offset="0.35" stop-color="{c["planet"][2]}"/><stop offset="1" stop-color="{c["sky"][0]}"/></radialGradient>'
      f'<filter id="nb"><feGaussianBlur stdDeviation="70"/></filter><filter id="at"><feGaussianBlur stdDeviation="22"/></filter></defs>')
    a(f'<rect width="{W}" height="{H}" fill="url(#sky)"/>')
    for _ in range(7):                                   # nebula clouds
        x, y, r = rnd.uniform(200, W - 200), rnd.uniform(80, 650), rnd.uniform(160, 380)
        col = rnd.choice([c["glow"], c["ring"], c["p3"][0]])
        a(f'<ellipse cx="{x:.0f}" cy="{y:.0f}" rx="{r * 1.6:.0f}" ry="{r:.0f}" fill="{col}" opacity="0.16" filter="url(#nb)"/>')
    stars(a, c, rnd, 0.75, 340)
    a(f'<circle cx="1960" cy="330" r="95" fill="url(#p2)"/><circle cx="1960" cy="330" r="130" fill="{c["p2"][0]}" opacity="0.10"/>')
    a(f'<circle cx="560" cy="420" r="28" fill="url(#p3)"/>')
    cx, cy, R = 1280, 3150, 2300                          # planet limb
    a(f'<circle cx="{cx}" cy="{cy}" r="{R + 50}" fill="{c["glow"]}" opacity="0.55" filter="url(#at)"/>')
    a(f'<circle cx="{cx}" cy="{cy}" r="{R + 14}" fill="{c["ring"]}" opacity="0.65" filter="url(#at)"/>')
    a(f'<circle cx="{cx}" cy="{cy}" r="{R}" fill="url(#pg)"/>')
    a(f'<clipPath id="pc"><circle cx="{cx}" cy="{cy}" r="{R}"/></clipPath><g clip-path="url(#pc)">')
    for k in range(5):                                   # cloud bands on the surface
        a(f'<ellipse cx="{cx + rnd.randint(-300, 300)}" cy="{cy - R + 160 + k * 90}" rx="{1300 - k * 120}" ry="{18 + k * 6}" '
          f'fill="{c["planet"][0]}" opacity="{0.18 - k * 0.025:.3f}"/>')
    a('</g>')
    sx, sy = 1580, 620                                   # space station
    a(f'<g transform="translate({sx} {sy}) rotate(-14)"><rect x="-90" y="-6" width="180" height="12" fill="{c["ship"]}"/>'
      f'<rect x="-150" y="-30" width="55" height="60" fill="{c["ship"]}" opacity="0.85"/><rect x="95" y="-30" width="55" height="60" fill="{c["ship"]}" opacity="0.85"/>'
      f'<circle cx="0" cy="0" r="20" fill="{c["ship"]}"/><circle cx="0" cy="0" r="7" fill="{c["glow"]}"/></g>')
    a('</svg>'); return o


def scene_dunes(c, rnd):
    o = head(c); a = o.append
    a('</defs>'); a(f'<rect width="{W}" height="{H}" fill="url(#sky)"/><rect width="{W}" height="{H}" fill="url(#glow)"/>')
    stars(a, c, rnd, 0.55)
    a(f'<ellipse cx="1280" cy="900" rx="1050" ry="120" fill="none" stroke="{c["ring"]}" stroke-width="10" opacity="0.45" transform="rotate(-8 1280 900)"/>')
    a('<circle cx="1280" cy="900" r="620" fill="url(#pl)"/>')
    a(f'<path d="M230,900 A1050,120 0 0 0 2330,900" fill="none" stroke="{c["ring"]}" stroke-width="10" opacity="0.7" transform="rotate(-8 1280 900)"/>')
    a('<circle cx="420" cy="300" r="60" fill="url(#p2)" opacity="0.9"/><circle cx="2200" cy="220" r="34" fill="url(#p3)" opacity="0.9"/>')
    for i, (base, amp) in enumerate([(1040, 140), (1140, 160), (1250, 130), (1350, 110)]):
        ridge(a, random.Random(50 + i), base, amp, c["dune"][i], step=(260, 520), smooth=True)
    a('</svg>'); return o


SCENES = {"neon-city": scene_city, "synth-horizon": scene_horizon, "moon-peaks": scene_peaks,
          "retro-sea": scene_sea, "orbit-rise": scene_orbit, "dune-planet": scene_dunes}


def render(scene, variant, outdir, png=False):
    h1, h2, mode = VARIANTS[variant]
    svg = "\n".join(SCENES[scene](colors(h1, h2, mode), random.Random(7)))
    with tempfile.NamedTemporaryFile("w", suffix=".svg", delete=False) as f:
        f.write(svg)
    out = os.path.join(outdir, f"{scene}-{variant}.{'png' if png else 'jpg'}")
    tmp = f.name + ".png"
    subprocess.run(["rsvg-convert", "-w", str(W), "-h", str(H), f.name, "-o", tmp], check=True)
    if png:
        os.replace(tmp, out)
    else:
        subprocess.run(["magick", tmp, "-quality", "90", "-sampling-factor", "4:4:4", out], check=True)
        os.unlink(tmp)
    os.unlink(f.name)
    return out


if __name__ == "__main__":
    outdir = sys.argv[1]
    os.makedirs(outdir, exist_ok=True)
    png = "--png" in sys.argv
    args = [x for x in sys.argv[2:] if not x.startswith("--")]
    if len(args) == 2:
        print(render(args[0], args[1], outdir, png))
    else:
        for sc in SCENES:
            for v in VARIANTS:
                print(render(sc, v, outdir, png))
