import os, re, base64
from shapes_v3 import *
from build_v3 import PALETTES
import cairosvg
from pypdf import PdfWriter, PdfReader

OUT = "/home/claude/translator-turbo-brand"
ALT = {"teal-sunset": "/home/claude/translator-turbo-brand-alt-teal-sunset", "neon-volt": "/home/claude/translator-turbo-brand-alt-neon-volt"}
PAL = PALETTES["violet-spark"]
LIGHT, DARK = PAL["light"], PAL["dark"]
NAVY = PAL["bg_dark"][1]
FONT = "Inter"
GREY, MID, LINE = "#6B6A8F", "#3F3D66", "#E4E2F2"
INK = LIGHT["ink"]


def rd(p):
    return open(p, encoding="utf-8").read()


def inner_of(comp, cw):
    t = rd(f"{OUT}/svg/{comp}/turbo-{comp}_{cw}.svg")
    vb = [float(x) for x in re.search(r'viewBox="([^"]+)"', t).group(1).split()]
    return vb[2], vb[3], t[t.index("</title>") + 8: t.rindex("</svg>")]


def place(comp, cw, x, y, w=None, h=None):
    W, H, inn = inner_of(comp, cw)
    s = (w / W) if w else (h / H)
    return f'<g transform="translate({x} {y}) scale({s:.4f})">{inn}</g>', W * s, H * s


def text(x, y, s, size=14, fill=INK, weight=400, anchor="start", lh=None):
    lines = s if isinstance(s, list) else [s]
    out = []
    for i, ln in enumerate(lines):
        ln = ln.replace("&", "&amp;").replace("<", "&lt;")
        out.append(f'<text x="{x}" y="{y + i * (lh or size * 1.4):.1f}" font-family="{FONT}" font-size="{size}" font-weight="{weight}" fill="{fill}" text-anchor="{anchor}">{ln}</text>')
    return "".join(out)


def wrap(t, n):
    words, line, lines = t.split(), "", []
    for w_ in words:
        if len(line) + len(w_) + 1 > n:
            lines.append(line); line = w_
        else:
            line = (line + " " + w_).strip()
    lines.append(line)
    return lines


def lum(h):
    h = h.lstrip("#")
    r, g, b = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    f = lambda c: c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4
    return 0.2126 * f(r) + 0.7152 * f(g) + 0.0722 * f(b)


def contrast(a, b):
    la, lb = lum(a), lum(b)
    if la < lb:
        la, lb = lb, la
    return (la + 0.05) / (lb + 0.05)


def rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def cmyk(h):
    r, g, b = [v / 255 for v in rgb(h)]
    k = 1 - max(r, g, b)
    if k >= 1:
        return (0, 0, 0, 100)
    c, m, y = [(1 - v - k) / (1 - k) for v in (r, g, b)]
    return tuple(round(v * 100) for v in (c, m, y, k))


def b64png(path):
    return "data:image/png;base64," + base64.b64encode(open(path, "rb").read()).decode()


W, H = 1123, 794


def page(body, bg="#FFFFFF"):
    return f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" viewBox="0 0 {W} {H}" width="{W}" height="{H}"><rect width="{W}" height="{H}" fill="{bg}"/>{body}</svg>'


def header(n, title):
    return (text(56, 64, title, 26, weight=700) + text(W - 56, 64, f"Translator Turbo · гид по знаку v3 · {n}/6", 12, GREY, anchor="end") +
            f'<rect x="56" y="82" width="{W - 112}" height="1.5" fill="{LINE}"/>')


pages = []

# ------------------------------------------------ 1
lock, lw, lh = place("01-primary-horizontal", "color-light-bg", 56, 130, w=620)
mk, mw, mh = place("03-brandmark-icon", "color-light-bg", 770, 112, w=280)
body = (text(56, 64, "Translator Turbo", 26, weight=700) + text(56, 92, "Гид по знаку · версия 3", 13, GREY) + lock + mk +
        text(56, 400, "Идея в одном предложении", 12, GREY, weight=600) +
        text(56, 430, ["Два пузыря смотрят друг на друга, их общая линза — это смысл, который не меняется;", "весь бренд наклонён вперёд на 10° — это «турбо»: движение без молнии и стрелок."], 17, weight=600, lh=26) +
        text(56, 516, "Бренд говорит так", 12, GREY, weight=600) +
        text(56, 544, "Ему принадлежат слова: мгновенно · сразу · ясно · тихо · точно", 14) +
        text(56, 570, "Он никогда не скажет: революционный · магия ИИ · бесшовный · экосистема · мощный", 14) +
        text(56, 608, "Био в одну строку (черновик):", 12, GREY, weight=600) +
        text(56, 634, "Translator Turbo — мгновенный перевод на macOS: выделил, нажал, понял.", 14) +
        text(56, 700, "Строка в био и подпись на превью ссылки («Мгновенный перевод на macOS») — мой черновик, замените на свою.", 12, GREY) +
        text(56, 720, "Правило наклона: знак и буквы наклонены на один и тот же угол — 10,2° (сдвиг 0,18). Не меняйте и не выпрямляйте.", 12, GREY) +
        text(56, 740, "Версии 1 (без наклона) и 2 (двойное C) лежат в отдельных папках. Названий в поиске по товарным знакам я не проверял.", 12, GREY))
pages.append(page(body))

# ------------------------------------------------ 2 construction
m0 = mark3()
bx0, by0, bx1, by1 = m0["bbox"]
s = 1.0
gx, gy = 150, 190
ox, oy = gx - bx0 * s, gy - by0 * s
tf = (s, s, ox, oy)
pieces = (f'<path fill="{LIGHT["A"]}" d="{to_d(m0["A_only"], *tf)}"/><path fill="{LIGHT["B"]}" d="{to_d(m0["B_only"], *tf)}"/>'
          f'<path fill="{LIGHT["L"]}" d="{to_d(m0["lens"], *tf)}"/>')
bw, bh = (bx1 - bx0) * s, (by1 - by0) * s
X = 64 * s
cx_mid = ox + 256 * s
guides = (f'<rect x="{gx - X:.1f}" y="{gy - X:.1f}" width="{bw + 2 * X:.1f}" height="{bh + 2 * X:.1f}" fill="none" stroke="{LIGHT["A"]}" stroke-width="1.2" stroke-dasharray="6 5"/>'
          f'<rect x="{gx}" y="{gy}" width="{bw:.1f}" height="{bh:.1f}" fill="none" stroke="#B9B7D6" stroke-width="1"/>'
          f'<rect x="{gx - X:.1f}" y="{gy + bh / 2 - 8:.1f}" width="{X:.1f}" height="16" fill="{LIGHT["A"]}" opacity="0.16"/>' +
          text(gx - X / 2, gy + bh / 2 + 4, "X", 12, LIGHT["A"], 700, "middle") +
          f'<line x1="{cx_mid + 0.18 * 160:.1f}" y1="{gy - 4}" x2="{cx_mid - 0.18 * 160:.1f}" y2="{gy + bh + 4}" stroke="#FFFFFF" stroke-width="1.2" stroke-dasharray="4 4"/>'
          f'<line x1="{cx_mid:.1f}" y1="{gy - 4}" x2="{cx_mid:.1f}" y2="{gy + bh + 4}" stroke="{INK}" stroke-width="1" stroke-dasharray="2 4" opacity="0.5"/>' +
          text(cx_mid + 8, gy + bh + 26, "наклон 10,2°", 12, MID))
notes = [
    ("Пузырь A", "264 × 208, углы R64, хвост слева внизу касается стороны пузыря. Это исходный текст."),
    ("Пузырь B", "Тот же пузырь, повёрнутый на 180° вокруг центра знака. Это перевод. Знак симметричен при повороте."),
    ("Линза", "Пересечение A и B, 160 × 96. Цветной знак — три куска без наложений. В моно линза — пустое место с зазором 12."),
    ("Наклон «турбо»", "Сдвиг x' = x + 0,18·(256 − y) для знака и для всех букв. Угол 10,2°. Вращательная симметрия при этом сохраняется."),
    ("Охранное поле X", "X = радиус угла пузыря (64 ед., 20% высоты знака). Вокруг знака и лок-апа — не меньше X."),
    ("Минимальный размер", "Знак — 32 px, меньше (16–31 px) — микро-знак с упрощёнными хвостами. Картинки 16–64 px я смотрел глазами; на реальных экранах Retina не проверял."),
    ("Оптика", "Круглые буквы выше строки на 2 ед. Белые версии тоньше на 1,5 ед. (знак) и 0,6 ед. (буквы)."),
]
ty = 120
nt = ""
for h_, t_ in notes:
    ls = wrap(t_, 56)
    nt += text(620, ty, h_, 13, weight=700) + text(620, ty + 19, ls, 12.5, MID, lh=17)
    ty += 19 + 17 * len(ls) + 15
body = header(2, "Построение знака") + pieces + guides + nt
pages.append(page(body))

# ------------------------------------------------ 3 colour
def swatch(x, y, name, hx, on, onname):
    r, g, b = rgb(hx)
    c, m, yy, k = cmyk(hx)
    return (f'<rect x="{x}" y="{y}" width="150" height="90" rx="10" fill="{hx}" stroke="#D8D6EA"/>' + text(x, y + 112, name, 13, weight=700) +
            text(x, y + 131, hx, 12.5) + text(x, y + 148, f"RGB {r} {g} {b}", 12, MID) + text(x, y + 164, f"CMYK ≈ {c} {m} {yy} {k}", 12, MID) +
            text(x, y + 182, f"контраст на {onname}: {contrast(hx, on):.1f}:1", 12, MID))


body = header(3, "Цвет и шрифт") + text(56, 118, "Светлый фон", 13, GREY, weight=600)
xs = [56, 246, 436, 626]
body += swatch(xs[0], 132, "Turbo Violet", LIGHT["A"], "#FFFFFF", "белом")
body += swatch(xs[1], 132, "Turbo Pink", LIGHT["B"], "#FFFFFF", "белом")
body += swatch(xs[2], 132, "Turbo Spark (линза)", LIGHT["L"], LIGHT["A"], "фиолет.")
body += swatch(xs[3], 132, "Turbo Ink (буквы)", INK, "#FFFFFF", "белом")
body += f'<rect x="56" y="350" width="{W - 112}" height="196" rx="14" fill="{NAVY}"/>' + text(76, 378, "Тёмный фон", 13, "#BDB6EE", weight=600)
for xx, (n, k) in zip(xs, [("Violet (тёмная)", "A"), ("Pink (тёмная)", "B"), ("Spark (линза)", "L"), ("Ink (буквы)", "ink")]):
    hx = DARK[k]
    r, g, b = rgb(hx)
    body += (f'<rect x="{xx + 20}" y="392" width="150" height="44" rx="8" fill="{hx}"/>' + text(xx + 20, 456, n, 12.5, "#FFFFFF", 700) +
             text(xx + 20, 473, f"{hx} · контраст {contrast(hx, NAVY):.1f}:1", 12, "#BDB6EE") + text(xx + 20, 490, f"RGB {r} {g} {b}", 12, "#BDB6EE"))
body += text(76, 528, "Контраст посчитан по формуле WCAG на самом тёмном цвете фона иконки.", 11.5, "#BDB6EE")
body += text(836, 132, "Фон иконки", 13, GREY, weight=600)
body += (f'<defs><linearGradient id="gl" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{PAL["bg_light"][0]}"/><stop offset="1" stop-color="{PAL["bg_light"][1]}"/></linearGradient>'
         f'<linearGradient id="gd" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{PAL["bg_dark"][0]}"/><stop offset="1" stop-color="{PAL["bg_dark"][1]}"/></linearGradient></defs>'
         '<rect x="836" y="146" width="100" height="70" rx="10" fill="url(#gl)" stroke="#E4E2F2"/><rect x="952" y="146" width="100" height="70" rx="10" fill="url(#gd)"/>' +
         text(836, 236, PAL["bg_light"][0] + " →", 11.5, MID) + text(836, 252, PAL["bg_light"][1], 11.5, MID) + text(952, 236, PAL["bg_dark"][0] + " →", 11.5, MID) + text(952, 252, PAL["bg_dark"][1], 11.5, MID))
body += text(56, 580, "Запасные палитры (те же знак и форма, меняются только цвета)", 13, GREY, weight=600)
alt_names = {"teal-sunset": "Бирюза + закат", "neon-volt": "Неон-вольт"}
for i, (k, d) in enumerate(ALT.items()):
    xx = 56 + i * 440
    p_ = PALETTES[k]["light"]
    body += (f'<image x="{xx}" y="592" width="96" height="96" xlink:href="{b64png(d + "/preview/icon-preview-default.png")}"/>'
             f'<image x="{xx + 106}" y="592" width="96" height="96" xlink:href="{b64png(d + "/preview/icon-preview-dark.png")}"/>' +
             text(xx + 216, 616, alt_names[k], 13, weight=700) + text(xx + 216, 636, f'{p_["A"]} · {p_["B"]} · {p_["L"]}', 12, MID) +
             text(xx + 216, 654, "папка alt-" + k, 11.5, GREY))
body += text(56, 716, wrap("Шрифт: вордмарк нарисован под знак (одна толщина штриха, круглые концы), переведён в контуры. Для текста — SF Pro в приложении, Inter на сайте (лицензия OFL).", 150), 12, MID, lh=17)
body += text(56, 752, wrap("CMYK посчитан по простой формуле как ориентир; для печати нужна цветопроба. Pantone не подбирал. Spark на белом даёт низкий контраст — он всегда стоит между фиолетовым и розовым.", 150), 12, GREY, lh=17)
pages.append(page(body))

# ------------------------------------------------ 4 lockups
comps = [("01-primary-horizontal", "Основной, горизонтальный"), ("02-stacked-vertical", "Вертикальный"), ("06-horizontal-oneline", "В одну строку"),
         ("03-brandmark-icon", "Знак"), ("04-wordmark", "Вордмарк"), ("05-micro-favicon", "Микро-знак (16–31 px)")]
cws = [("color-light-bg", "#FFFFFF", "цвет, светлый фон"), ("color-dark-bg", NAVY, "цвет, тёмный фон"), ("mono-black", "#FFFFFF", "моно чёрный"), ("mono-white", NAVY, "моно белый")]
body = header(4, "Лок-апы и цветовые версии")
ch_ = 98
for ci, (cn, label) in enumerate(comps):
    yy = 116 + ci * 110
    body += text(56, yy + 52, label, 12.5, weight=700)
    for ki, (kw, bg, kl) in enumerate(cws):
        xx = 250 + ki * 208
        body += f'<rect x="{xx}" y="{yy}" width="200" height="{ch_}" rx="8" fill="{bg}" stroke="{LINE}"/>'
        if cn == "05-micro-favicon":
            g, gw, gh = place(cn, kw, xx + 100 - 26, yy + 49 - 26, w=52)
        else:
            Wc, Hc, _ = inner_of(cn, kw)
            g, gw, gh = place(cn, kw, 0, 0, w=172) if Wc / Hc > 1.6 else place(cn, kw, 0, 0, h=(60 if cn == '04-wordmark' else 72))
            g, gw, gh = place(cn, kw, xx + (200 - gw) / 2, yy + (ch_ - gh) / 2, w=gw)
        body += g
        if ci == 0:
            body += text(xx, yy - 6, kl, 11, GREY)
pages.append(page(body))

# ------------------------------------------------ 5 icon
body = header(5, "Иконка приложения (macOS / iOS / Android)")
layers = [("bg", "Фон: градиент сверху вниз"), ("layer-1-base-bubble-b", "Слой 1: пузырь B"), ("layer-2-bubble-a", "Слой 2: пузырь A"), ("layer-3-accent-lens", "Слой 3: линза")]
for i, (fn, lab) in enumerate(layers):
    xx = 56 + i * 170
    t = rd(f"{OUT}/app-icon/ios-macos/layers/{fn}.svg")
    ib = t[t.index("</title>") + 8: t.rindex("</svg>")]
    body += (f'<g transform="translate({xx} 118) scale(0.15)"><rect width="1024" height="1024" rx="229" fill="#8A88AE"/>{ib}</g>' + text(xx, 290, lab, 11.5, MID))
body += text(56, 330, "Режимы (макет по тем же слоям; финальный вид рисует сам Icon Composer)", 13, GREY, weight=600)
for i, (m, lab) in enumerate([("default", "Default"), ("dark", "Dark"), ("tinted-dark", "Tinted · тёмный"), ("tinted-light", "Tinted · светлый")]):
    xx = 56 + i * 170
    body += f'<image x="{xx - 8}" y="334" width="170" height="170" xlink:href="{b64png(f"{OUT}/preview/icon-preview-{m}.png")}"/>' + text(xx + 4, 520, lab, 11.5, MID)
rules = [
    "Icon Composer: фон + 3 слоя из папки layers/, фон — градиентом. Линза остаётся жёлтой.",
    "Dark: цвета из layers/dark/. Tinted: макет сделан серыми цветами, финал красит система.",
    "Clear Light / Clear Dark: проверить в самом Icon Composer — я их не эмулировал.",
    "В 1024-экспорте нет скруглений, теней и прозрачности — их добавит система.",
    "Android: слои фон / передний план / монохром, 432 px, знак внутри круга 66 dp.",
    "Знак в иконке стоит с наклоном — не выпрямляйте его ради «аккуратности».",
]
yy = 560
for r_ in rules:
    body += text(56, yy, "•  " + r_, 12.5, MID)
    yy += 20
body += f'<image x="780" y="118" width="280" height="280" xlink:href="{b64png(f"{OUT}/app-icon/android/play-store-512.png")}"/>' + text(780, 418, "Google Play, 512 px (маску добавит Google)", 11.5, MID)
pages.append(page(body))

# ------------------------------------------------ 6 files + misuse
body = header(6, "Какой файл куда · как нельзя")
rows = [
    ("Сайт, интерфейс, Figma, SwiftUI/React", "svg/…  (цвет на светлом/тёмном фоне)"),
    ("Печать, вышивка, плоттер", "pdf/ и eps/ — RGB→CMYK делается в макете; моно-версии для одного цвета"),
    ("Презентации, документы, соцсети", "png/…_1024px.png (прозрачный фон)"),
    ("Вкладка браузера и всё мельче 32 px", "web/favicon.svg (тёмный режим есть), web/favicon.ico, svg/05-micro-favicon"),
    ("Сайт на iPhone / PWA", "web/apple-touch-icon.png, pwa-192, pwa-512, pwa-maskable-512"),
    ("Превью ссылки", "web/og-image.png (1200×630)"),
    ("Аватар в соцсетях", "social/turbo-avatar-1080.png"),
    ("macOS / iOS", "app-icon/ios-macos/layers/ + turbo-icon-1024-opaque.png"),
    ("Android / Google Play", "app-icon/android/"),
]
yy = 118
for a_, b_ in rows:
    body += text(56, yy, a_, 12.5, weight=700) + text(330, yy, b_, 12.5, MID)
    yy += 24
body += text(56, 360, "Так нельзя", 13, GREY, weight=600)
W1, H1, inn = inner_of("03-brandmark-icon", "color-light-bg")
T = "translate(22 18) scale(0.3)"
swap = inn.replace(LIGHT["A"], "@").replace(LIGHT["B"], LIGHT["A"]).replace("@", LIGHT["B"])
bad = [
    ("Растягивать", f'<g transform="translate(5 35) scale(0.4 0.2)">{inn}</g>'),
    ("Менять цвета местами", f'<g transform="{T}">{swap}</g>'),
    ("Наклонять в другую сторону", f'<g transform="translate({22 + W1 * 0.3:.1f} 18) scale(-0.3 0.3)">{inn}</g>'),
    ("Добавлять тень и обводку", f'<defs><filter id="sh"><feDropShadow dx="3" dy="5" stdDeviation="3" flood-opacity="0.5"/></filter></defs><g filter="url(#sh)" transform="{T}" stroke="#000" stroke-width="10">{inn}</g>'),
    ("Ставить на пёстрый фон", f'<rect x="-10" y="-14" width="190" height="170" fill="{LIGHT["B"]}"/><g transform="{T}">{inn}</g>'),
    ("Писать слова в иконке", f'<g transform="{T}">{inn}</g><text x="95" y="112" text-anchor="middle" font-family="Inter" font-size="16" font-weight="700" fill="{INK}">Turbo</text>'),
]
labels2 = {"Менять цвета местами": ["Менять цвета", "местами"], "Наклонять в другую сторону": ["Наклонять в другую", "сторону"], "Добавлять тень и обводку": ["Добавлять тень", "и обводку"], "Ставить на пёстрый фон": ["Ставить на", "пёстрый фон"], "Писать слова в иконке": ["Писать слова", "в иконке"]}
for i, (lab, g) in enumerate(bad):
    xx = 56 + (i % 3) * 340
    yy = 380 + (i // 3) * 190
    body += (f'<g transform="translate({xx} {yy})"><clipPath id="c{i}"><rect width="170" height="140" rx="10"/></clipPath><rect width="170" height="140" rx="10" fill="#F4F3FA"/><g clip-path="url(#c{i})">{g}</g>'
             f'<line x1="0" y1="0" x2="170" y2="140" stroke="#E5484D" stroke-width="2" opacity="0.8"/></g>' + text(xx + 186, yy + 70, labels2.get(lab, lab), 13, MID, 600, lh=18))
pages.append(page(body))

w = PdfWriter()
for i, p in enumerate(pages):
    open(f"/tmp/t3page{i}.svg", "w", encoding="utf-8").write(p)
    cairosvg.svg2pdf(bytestring=p.encode("utf-8"), write_to=f"/tmp/t3page{i}.pdf")
    for pg in PdfReader(f"/tmp/t3page{i}.pdf").pages:
        w.add_page(pg)
    cairosvg.svg2png(bytestring=p.encode("utf-8"), write_to=f"/tmp/t3page{i}.png", output_width=1400)
w.write(f"{OUT}/Brand-Sheet.pdf")
print("sheet ok", len(pages))
