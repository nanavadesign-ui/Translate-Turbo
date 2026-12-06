import os, re, shutil, io
from shapes_v3 import *
import cairosvg
from PIL import Image

PALETTES = {
    "violet-spark": dict(
        light=dict(A="#6C3BFF", B="#FF3D8B", L="#FFC93C", ink="#1B1250"),
        dark=dict(A="#8F6BFF", B="#FF5FA0", L="#FFD25E", ink="#F5F2FF"),
        bg_light=("#F8F6FF", "#E6E0FA"), bg_dark=("#26174F", "#0B0620"),
        tint_dark=dict(A="#FFFFFF", B="#8C8C8C", L="#2B2B2F"), tint_light=dict(A="#2B2B2F", B="#8C8C90", L="#FFFFFF")),
    "teal-sunset": dict(
        light=dict(A="#00A89D", B="#FF7A1A", L="#14204A", ink="#14204A"),
        dark=dict(A="#19D3C5", B="#FF9340", L="#FFFFFF", ink="#F3F6FF"),
        bg_light=("#F6FAFB", "#DDE9EE"), bg_dark=("#17234F", "#070B1F"),
        tint_dark=dict(A="#FFFFFF", B="#8C8C8C", L="#2B2B2F"), tint_light=dict(A="#2B2B2F", B="#8C8C90", L="#FFFFFF")),
    "neon-volt": dict(
        light=dict(A="#3A35E8", B="#BDEB1F", L="#FFFFFF", ink="#16144F"),
        dark=dict(A="#6B66FF", B="#D2F73B", L="#FFFFFF", ink="#F3F6FF"),
        bg_light=("#F7F9FF", "#E2E7FA"), bg_dark=("#1B1A5C", "#08082A"),
        tint_dark=dict(A="#FFFFFF", B="#8C8C8C", L="#2B2B2F"), tint_light=dict(A="#2B2B2F", B="#8C8C90", L="#FFFFFF")),
}
WORD_BIG, WORD_SMALL = 26.0, 28.0
PAD = 16


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as fh:
        fh.write(text)


def read(p):
    return open(p, encoding="utf-8").read()


def build(pal_name, OUT, full=True):
    PAL = PALETTES[pal_name]
    LIGHT, DARK = PAL["light"], PAL["dark"]
    if os.path.exists(OUT):
        shutil.rmtree(OUT)
    COLORWAYS = {
        "color-light-bg": dict(kind="color", pal=LIGHT, thin=0.0, wthin=0.0),
        "color-dark-bg": dict(kind="color", pal=DARK, thin=0.0, wthin=0.6),
        "mono-black": dict(kind="mono", fill="#000000", thin=0.0, wthin=0.0),
        "mono-white": dict(kind="mono", fill="#FFFFFF", thin=1.5, wthin=0.6),
    }
    cache = {}

    def parts(thin):
        if ("m", thin) not in cache:
            cache[("m", thin)] = mark3(thin)
        return cache[("m", thin)]

    def block(wthin):
        if ("b", wthin) not in cache:
            cache[("b", wthin)] = word_block(WORD_BIG - wthin, WORD_SMALL - wthin)
        return cache[("b", wthin)]

    def oneline(wthin):
        if ("o", wthin) not in cache:
            cache[("o", wthin)] = word_oneline(WORD_BIG - wthin)
        return cache[("o", wthin)]

    m0 = parts(0.0)
    bx0, by0, bx1, by1 = m0["bbox"]
    MW, MH = bx1 - bx0, by1 - by0
    CXM, CYM = (bx0 + bx1) / 2, (by0 + by1) / 2
    MAXR = max_radius([m0["A"], m0["B"]], CXM, CYM)
    BB = block(0)["bounds"]
    BW, BH = BB[2] - BB[0], BB[3] - BB[1]
    OB = oneline(0)["bounds"]
    OW, OH = OB[2] - OB[0], OB[3] - OB[1]

    def P(d, fill, pid):
        return f'<path id="{pid}" fill="{fill}" d="{d}"/>'

    def mark_group(cw, tf):
        a, dd, e, f = tf
        c = COLORWAYS[cw]
        m = parts(c["thin"])
        if c["kind"] == "color":
            pal = c["pal"]
            body = (P(to_d(m["A_only"], a, dd, e, f), pal["A"], "bubble-a") + P(to_d(m["B_only"], a, dd, e, f), pal["B"], "bubble-b") +
                    P(to_d(m["lens"], a, dd, e, f), pal["L"], "lens"))
        else:
            body = P(to_d(m["A_mono"], a, dd, e, f), c["fill"], "bubble-a") + P(to_d(m["B_mono"], a, dd, e, f), c["fill"], "bubble-b")
        return f'<g id="brandmark">{body}</g>'

    def fillof(cw):
        c = COLORWAYS[cw]
        return c["pal"]["ink"] if c["kind"] == "color" else c["fill"]

    def block_group(cw, s, x, y_top):
        """Place the two-line block so that its top-left corner is at (x, y_top) in y-down space, scale s."""
        wb = block(COLORWAYS[cw]["wthin"])
        x0, y0, x1, y1 = wb["bounds"]
        ox = x - x0 * s
        oy = y_top + y1 * s          # y-up -> y-down: baseline y = y_top + y1*s
        body = "".join(P(to_d(p, s, -s, ox, oy), fillof(cw), f"letter-{i}-{ch}") for i, (ch, p) in enumerate(wb["letters"]))
        return f'<g id="wordmark">{body}</g>'

    def line_group(cw, s, x, y_top):
        wo = oneline(COLORWAYS[cw]["wthin"])
        x0, y0, x1, y1 = wo["bounds"]
        ox = x - x0 * s
        oy = y_top + y1 * s
        body = "".join(P(to_d(p, s, -s, ox, oy), fillof(cw), f"letter-{i}-{ch}") for i, (ch, p) in enumerate(wo["letters"]))
        return f'<g id="wordmark">{body}</g>'

    def svg_wrap(W, H, inner, title="Translator Turbo"):
        W, H = round(W, 1), round(H, 1)
        return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W:g} {H:g}" width="{W:g}" height="{H:g}" role="img" aria-labelledby="t">'
                f'<title id="t">{title}</title>{inner}</svg>')

    mtf = lambda dx=0, dy=0: (1, 1, -bx0 + PAD + dx, -by0 + PAD + dy)

    def comp_horizontal(cw):
        s, gap = MH / BH, 100
        bw = BW * s
        return svg_wrap(PAD * 2 + MW + gap + bw, PAD * 2 + MH, mark_group(cw, mtf()) + block_group(cw, s, PAD + MW + gap, PAD))

    def comp_stacked(cw):
        s, gap = (MW * 1.1) / BW, 60
        W0 = max(MW, BW * s)
        H = MH + gap + BH * s
        return svg_wrap(PAD * 2 + W0, PAD * 2 + H, mark_group(cw, mtf((W0 - MW) / 2)) + block_group(cw, s, PAD + (W0 - BW * s) / 2, PAD + MH + gap))

    def comp_oneline(cw):
        s, gap = 0.62, 90
        return svg_wrap(PAD * 2 + MW + gap + OW * s, PAD * 2 + MH,
                        mark_group(cw, mtf()) + line_group(cw, s, PAD + MW + gap, PAD + (MH - OH * s) / 2))

    def comp_brandmark(cw):
        return svg_wrap(MW + 2 * PAD, MH + 2 * PAD, mark_group(cw, mtf()))

    def comp_wordmark(cw):
        return svg_wrap(BW + 2 * PAD, BH + 2 * PAD, block_group(cw, 1.0, PAD, PAD))

    COMPS = {"01-primary-horizontal": comp_horizontal, "02-stacked-vertical": comp_stacked, "03-brandmark-icon": comp_brandmark,
             "04-wordmark": comp_wordmark, "06-horizontal-oneline": comp_oneline}
    if not full:
        COMPS = {"03-brandmark-icon": comp_brandmark}

    mp = micro3()

    def micro_svg(cw):
        if cw == "css":
            style = ("<style>.a{fill:%s}.b{fill:%s}.l{fill:%s}@media (prefers-color-scheme:dark){.a{fill:%s}.b{fill:%s}.l{fill:%s}}</style>"
                     % (LIGHT["A"], LIGHT["B"], LIGHT["L"], DARK["A"], DARK["B"], DARK["L"]))
            body = (f'<path class="a" d="{to_d(mp["A_only"])}"/><path class="b" d="{to_d(mp["B_only"])}"/><path class="l" d="{to_d(mp["lens"])}"/>')
            return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" width="64" height="64"><title>Translator Turbo</title>{style}{body}</svg>'
        c = COLORWAYS[cw]
        if c["kind"] == "color":
            pal = c["pal"]
            body = P(to_d(mp["A_only"]), pal["A"], "bubble-a") + P(to_d(mp["B_only"]), pal["B"], "bubble-b") + P(to_d(mp["lens"]), pal["L"], "lens")
        else:
            body = P(to_d(mp["A_mono"]), c["fill"], "bubble-a") + P(to_d(mp["B_mono"]), c["fill"], "bubble-b")
        return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" width="64" height="64"><title>Translator Turbo</title><g id="micro-mark">{body}</g></svg>'

    for comp, fn in COMPS.items():
        for cw in COLORWAYS:
            write(f"{OUT}/svg/{comp}/tolk-{comp}_{cw}.svg".replace("tolk-", "turbo-"), fn(cw))
    for cw in COLORWAYS:
        write(f"{OUT}/svg/05-micro-favicon/turbo-05-micro-favicon_{cw}.svg", micro_svg(cw))

    # ---------------- app icon
    S = 676 / MW
    ITF = (S, S, 512 - CXM * S, 512 - CYM * S)

    def layer(shape, fill, lid):
        a, dd, e, f = ITF
        return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024"><title>{lid}</title>'
                f'<path id="{lid}" fill="{fill}" d="{to_d(shape, a, dd, e, f)}"/></svg>')

    def bg(c1, c2):
        return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024"><title>bg</title>'
                f'<defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{c1}"/><stop offset="1" stop-color="{c2}"/></linearGradient></defs>'
                f'<rect id="bg" width="1024" height="1024" fill="url(#g)"/></svg>')

    LAY = f"{OUT}/app-icon/ios-macos/layers"
    for sub, pl, bgc in (("", LIGHT, PAL["bg_light"]), ("dark/", DARK, PAL["bg_dark"])):
        write(f"{LAY}/{sub}bg.svg", bg(*bgc))
        write(f"{LAY}/{sub}layer-1-base-bubble-b.svg", layer(m0["B"], pl["B"], "layer-1-base"))
        write(f"{LAY}/{sub}layer-2-bubble-a.svg", layer(m0["A"], pl["A"], "layer-2-bubble-a"))
        write(f"{LAY}/{sub}layer-3-accent-lens.svg", layer(m0["lens"], pl["L"], "layer-3-accent"))

    def flat(mode):
        a, dd, e, f = ITF
        bgc, pl = {"default": (PAL["bg_light"], LIGHT), "dark": (PAL["bg_dark"], DARK),
                   "tinted-dark": (("#2A2A2E", "#0E0E10"), PAL["tint_dark"]), "tinted-light": (("#FFFFFF", "#E6E6EA"), PAL["tint_light"])}[mode]
        return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024"><title>Translator Turbo icon {mode}</title>'
                f'<defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{bgc[0]}"/><stop offset="1" stop-color="{bgc[1]}"/></linearGradient></defs>'
                f'<rect id="bg" width="1024" height="1024" fill="url(#g)"/>'
                f'<path id="layer-1-base" fill="{pl["B"]}" d="{to_d(m0["B"], a, dd, e, f)}"/>'
                f'<path id="layer-2-bubble-a" fill="{pl["A"]}" d="{to_d(m0["A"], a, dd, e, f)}"/>'
                f'<path id="layer-3-accent" fill="{pl["L"]}" d="{to_d(m0["lens"], a, dd, e, f)}"/></svg>')

    IC = f"{OUT}/app-icon/ios-macos"
    for mode in ["default", "dark", "tinted-dark", "tinted-light"]:
        write(f"{IC}/turbo-icon-flat-{mode}.svg", flat(mode))

    def png(svg_text, path, w=None, h=None):
        os.makedirs(os.path.dirname(path), exist_ok=True)
        kw = {}
        if w:
            kw["output_width"] = w
        if h:
            kw["output_height"] = h
        cairosvg.svg2png(bytestring=svg_text.encode("utf-8"), write_to=path, **kw)

    png(read(f"{IC}/turbo-icon-flat-default.svg"), f"{IC}/turbo-icon-1024-opaque.png", w=1024)
    Image.open(f"{IC}/turbo-icon-1024-opaque.png").convert("RGB").save(f"{IC}/turbo-icon-1024-opaque.png")

    def squircle(mode):
        svg = flat(mode)
        inner = svg[svg.index("<defs>"):svg.rindex("</svg>")]
        r = 229
        return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024"><defs>'
                f'<clipPath id="m"><rect width="1024" height="1024" rx="{r}" ry="{r}"/></clipPath>'
                f'<filter id="s" x="-10%" y="-10%" width="120%" height="130%"><feDropShadow dx="0" dy="14" stdDeviation="22" flood-color="#000" flood-opacity="0.22"/></filter></defs>'
                f'<g transform="translate(64 40) scale(0.875)"><g filter="url(#s)"><rect width="1024" height="1024" rx="{r}" ry="{r}" fill="#fff"/></g>'
                f'<g clip-path="url(#m)">{inner}</g></g></svg>')

    for mode in ["default", "dark", "tinted-dark", "tinted-light"]:
        png(squircle(mode), f"{OUT}/preview/icon-preview-{mode}.png", w=512)

    if not full:
        for cw in COLORWAYS:
            png(read(f"{OUT}/svg/03-brandmark-icon/turbo-03-brandmark-icon_{cw}.svg"), f"{OUT}/png/turbo-03-brandmark-icon_{cw}_1024px.png", w=1024)
        return dict(MW=MW, MH=MH, CXM=CXM, CYM=CYM, MAXR=MAXR)

    # ---------------- android
    SA = 130 / MAXR
    atf = (SA, SA, 216 - CXM * SA, 216 - CYM * SA)

    def and_svg(k):
        a, dd, e, f = atf
        head = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 432 432" width="432" height="432">'
        if k == "background":
            return head + f'<title>background</title><rect id="background" width="432" height="432" fill="{PAL["bg_light"][1]}"/></svg>'
        if k == "foreground":
            return (head + '<title>foreground</title><g id="foreground">' + P(to_d(m0["B"], a, dd, e, f), LIGHT["B"], "bubble-b") +
                    P(to_d(m0["A"], a, dd, e, f), LIGHT["A"], "bubble-a") + P(to_d(m0["lens"], a, dd, e, f), LIGHT["L"], "lens") + '</g></svg>')
        return (head + '<title>monochrome</title><g id="monochrome">' + P(to_d(m0["A_mono"], a, dd, e, f), "#000000", "bubble-a") +
                P(to_d(m0["B_mono"], a, dd, e, f), "#000000", "bubble-b") + '</g></svg>')

    for k in ["background", "foreground", "monochrome"]:
        write(f"{OUT}/app-icon/android/ic_launcher_{k}.svg", and_svg(k))
        png(and_svg(k), f"{OUT}/app-icon/android/ic_launcher_{k}_432.png", w=432)
    play = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 432 432" width="432" height="432"><rect width="432" height="432" fill="{PAL["bg_light"][1]}"/>'
            + and_svg("foreground").split("</title>")[1].replace("</svg>", "") + "</svg>")
    png(play, f"{OUT}/app-icon/android/play-store-512.png", w=512)
    Image.open(f"{OUT}/app-icon/android/play-store-512.png").convert("RGBA").save(f"{OUT}/app-icon/android/play-store-512.png")

    # ---------------- raster + pdf/eps
    for comp in list(COMPS) + ["05-micro-favicon"]:
        for cw in COLORWAYS:
            base = f"turbo-{comp}_{cw}"
            txt = read(f"{OUT}/svg/{comp}/{base}.svg")
            vb = [float(x) for x in re.search(r'viewBox="([^"]+)"', txt).group(1).split()]
            for sz in (512, 1024, 2048):
                png(txt, f"{OUT}/png/{base}_{sz}px.png", **(dict(w=sz) if vb[2] >= vb[3] else dict(h=sz)))
            os.makedirs(f"{OUT}/pdf", exist_ok=True)
            os.makedirs(f"{OUT}/eps", exist_ok=True)
            cairosvg.svg2pdf(bytestring=txt.encode(), write_to=f"{OUT}/pdf/{base}.pdf")
            cairosvg.svg2eps(bytestring=txt.encode(), write_to=f"{OUT}/eps/{base}.eps")

    # ---------------- web
    write(f"{OUT}/web/favicon.svg", micro_svg("css"))
    mic = micro_svg("color-light-bg")
    imgs = []
    for sz in (16, 32, 48):
        cairosvg.svg2png(bytestring=mic.encode(), write_to=f"/tmp/_f{sz}.png", output_width=sz)
        imgs.append(Image.open(f"/tmp/_f{sz}.png").convert("RGBA"))
    imgs[-1].save(f"{OUT}/web/favicon.ico", format="ICO", sizes=[(16, 16), (32, 32), (48, 48)], append_images=imgs[:-1][::-1])
    for n, sz in (("apple-touch-icon", 180), ("pwa-192", 192), ("pwa-512", 512)):
        png(read(f"{IC}/turbo-icon-flat-default.svg"), f"{OUT}/web/{n}.png", w=sz)
    Image.open(f"{OUT}/web/apple-touch-icon.png").convert("RGB").save(f"{OUT}/web/apple-touch-icon.png")

    def square(size, s, pl, bgc):
        a, dd, e, f = (s, s, size / 2 - CXM * s, size / 2 - CYM * s)
        return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {size} {size}" width="{size}" height="{size}">'
                f'<defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{bgc[0]}"/><stop offset="1" stop-color="{bgc[1]}"/></linearGradient></defs>'
                f'<rect width="{size}" height="{size}" fill="url(#g)"/><path fill="{pl["B"]}" d="{to_d(m0["B"], a, dd, e, f)}"/>'
                f'<path fill="{pl["A"]}" d="{to_d(m0["A"], a, dd, e, f)}"/><path fill="{pl["L"]}" d="{to_d(m0["lens"], a, dd, e, f)}"/></svg>')

    png(square(512, 0.40 * 512 / MAXR * 0.95, LIGHT, PAL["bg_light"]), f"{OUT}/web/pwa-maskable-512.png", w=512)
    hz = read(f"{OUT}/svg/01-primary-horizontal/turbo-01-primary-horizontal_color-dark-bg.svg")
    vb = [float(x) for x in re.search(r'viewBox="([^"]+)"', hz).group(1).split()]
    inn = hz[hz.index("</title>") + 8: hz.rindex("</svg>")]
    sc = min(760 / vb[2], 0.9)
    lw, lh = vb[2] * sc, vb[3] * sc
    og = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1200 630" width="1200" height="630"><defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1">'
          f'<stop offset="0" stop-color="{PAL["bg_dark"][0]}"/><stop offset="1" stop-color="{PAL["bg_dark"][1]}"/></linearGradient></defs><rect width="1200" height="630" fill="url(#g)"/>'
          f'<g transform="translate({(1200 - lw) / 2:.1f} {(630 - lh) / 2 - 26:.1f}) scale({sc})">{inn}</g>'
          f'<text x="600" y="{(630 + lh) / 2 + 40:.0f}" text-anchor="middle" font-family="Inter" font-size="34" fill="#AEB6E6">Мгновенный перевод на macOS</text></svg>')
    png(og, f"{OUT}/web/og-image.png", w=1200)
    av = square(1080, 0.34 * 1080 / MAXR * 0.95, DARK, PAL["bg_dark"])
    write(f"{OUT}/social/turbo-avatar-1080.svg", av)
    png(av, f"{OUT}/social/turbo-avatar-1080.png", w=1080)
    return dict(MW=MW, MH=MH, CXM=CXM, CYM=CYM, MAXR=MAXR)


if __name__ == "__main__":
    print(build("violet-spark", "/home/claude/translator-turbo-brand", True))
    build("teal-sunset", "/home/claude/translator-turbo-brand-alt-teal-sunset", False)
    build("neon-volt", "/home/claude/translator-turbo-brand-alt-neon-volt", False)
    print("built")
