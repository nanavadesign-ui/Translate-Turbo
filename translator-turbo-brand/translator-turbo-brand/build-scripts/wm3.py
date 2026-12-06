"""Wordmark 'translator turbo': monoline rounded letters drawn from stadiums, rings and circular arcs (y-up, baseline 0)."""
import math
from geom import *

XH = 116.0     # x-height
ASC = 184.0    # ascender height


def _tr(p, dx, dy=0.0):
    q = Path()
    pen = q.getPen()
    for v, pts in p.segments:
        pp = [(x + dx, y + dy) for x, y in pts]
        if v == "moveTo":
            pen.moveTo(pp[0])
        elif v == "lineTo":
            pen.lineTo(pp[0])
        elif v == "curveTo":
            pen.curveTo(*pp)
        elif v == "closePath":
            pen.closePath()
    return q


def _rot180(p, cx, cy):
    q = Path()
    pen = q.getPen()
    for v, pts in p.segments:
        pp = [(2 * cx - x, 2 * cy - y) for x, y in pts]
        if v == "moveTo":
            pen.moveTo(pp[0])
        elif v == "lineTo":
            pen.lineTo(pp[0])
        elif v == "curveTo":
            pen.curveTo(*pp)
        elif v == "closePath":
            pen.closePath()
    return q


def shear(p, k):
    """Italic lean: x' = x + k*y (top moves right)."""
    q = Path()
    pen = q.getPen()
    for v, pts in p.segments:
        pp = [(x + k * y, y) for x, y in pts]
        if v == "moveTo":
            pen.moveTo(pp[0])
        elif v == "lineTo":
            pen.lineTo(pp[0])
        elif v == "curveTo":
            pen.curveTo(*pp)
        elif v == "closePath":
            pen.closePath()
    return q


def ring(cx, cy, ro, w):
    return diff(circle(cx, cy, ro), circle(cx, cy, ro - w))


def sector(cx, cy, rc, w, a0, a1):
    """Ring segment of centre-line radius rc between ccw angles a0..a1 (deg), with round ends."""
    ro = rc + w / 2
    far = 3 * ro
    pts = [(cx, cy)]
    n = max(2, int(abs(a1 - a0) / 8))
    for i in range(n + 1):
        a = math.radians(a0 + (a1 - a0) * i / n)
        pts.append((cx + far * math.cos(a), cy + far * math.sin(a)))
    fan = Path()
    pen = fan.getPen()
    pen.moveTo(pts[0])
    for pt in pts[1:]:
        pen.lineTo(pt)
    pen.closePath()
    seg = intersect(ring(cx, cy, ro, w), fan)
    caps = []
    for a in (a0, a1):
        ar = math.radians(a)
        caps.append(circle(cx + rc * math.cos(ar), cy + rc * math.sin(ar), w / 2))
    return union(seg, *caps)


def ellipse(cx, cy, rx, ry):
    p = Path()
    pen = p.getPen()
    pen.moveTo((cx + rx, cy))
    pen.curveTo((cx + rx, cy + K * ry), (cx + K * rx, cy + ry), (cx, cy + ry))
    pen.curveTo((cx - K * rx, cy + ry), (cx - rx, cy + K * ry), (cx - rx, cy))
    pen.curveTo((cx - rx, cy - K * ry), (cx - K * rx, cy - ry), (cx, cy - ry))
    pen.curveTo((cx + K * rx, cy - ry), (cx + rx, cy - K * ry), (cx + rx, cy))
    pen.closePath()
    return p


def sector_e(cx, cy, rx, ry, w, a0, a1):
    """Elliptical ring segment (centre-line semi-axes rx, ry) between polar angles a0..a1 (deg), round ends."""
    far = 3 * max(rx, ry) + 3 * w
    pts = [(cx, cy)]
    n = max(2, int(abs(a1 - a0) / 8))
    for i in range(n + 1):
        a = math.radians(a0 + (a1 - a0) * i / n)
        pts.append((cx + far * math.cos(a), cy + far * math.sin(a)))
    fan = Path()
    pen = fan.getPen()
    pen.moveTo(pts[0])
    for pt in pts[1:]:
        pen.lineTo(pt)
    pen.closePath()
    rg = diff(ellipse(cx, cy, rx + w / 2, ry + w / 2), ellipse(cx, cy, rx - w / 2, ry - w / 2))
    seg = intersect(rg, fan)
    caps = []
    for a in (a0, a1):
        t = math.radians(a)
        rr = 1 / math.sqrt((math.cos(t) / rx) ** 2 + (math.sin(t) / ry) ** 2)
        caps.append(circle(cx + rr * math.cos(t), cy + rr * math.sin(t), w / 2))
    return union(seg, *caps)


def letters(w=26.0):
    r = w / 2
    D = XH + 4                    # round letters: 2 units overshoot top and bottom
    L = {}
    L["l"] = stadium((r, r), (r, ASC - r), w)
    L["t"] = union(stadium((r, r), (r, XH + 42 - r), w), stadium((-11, XH - r), (40, XH - r), w))
    L["o"] = ring(D / 2, XH / 2, D / 2, w)
    L["a"] = union(L["o"], stadium((D - r, r), (D - r, XH - r), w))
    L["b"] = union(stadium((r, r), (r, ASC - r), w), ring(D / 2, XH / 2, D / 2, w))
    # n / u : stem + arch + short leg
    Wn = 86.0
    Ro = Wn / 2
    cy = XH + 2 - Ro
    half = intersect(ring(Ro, cy, Ro, w), rrect(-10, cy, Wn + 20, Ro + 10))
    n = union(stadium((r, r), (r, XH - r), w), half, stadium((Wn - r, r), (Wn - r, cy), w))
    L["n"] = n
    L["u"] = _rot180(n, Wn / 2, XH / 2)
    # r : stem + shoulder (upper-left quarter arch with a round end)
    q = intersect(ring(Ro, cy, Ro, w), rrect(-10, cy, Ro + 10, Ro + 10))
    L["r"] = union(stadium((r, r), (r, XH - r), w), q, circle(Ro, cy + Ro - r, r), stadium((Ro, cy + Ro - r), (Ro + 14, cy + Ro - r), w))
    # s : two elliptical arcs sharing a tangent point (S-spine)
    ry = (XH + 4 - w) / 4
    rx = ry + 7
    cx = rx + w / 2
    yt = XH + 2 - ry - w / 2
    yb = ry + w / 2 - 2
    L["s"] = union(sector_e(cx, yt, rx, ry, w, 28, 270), sector_e(cx, yb, rx, ry, w, -152, 90))
    return L


# gap between neighbouring glyph boxes (units at scale 1); default 15
GAPS = {("t", "r"): 10, ("r", "a"): 14, ("a", "n"): 17, ("n", "s"): 17, ("s", "l"): 20, ("l", "a"): 20,
        ("a", "t"): 12, ("t", "o"): 8, ("o", "r"): 16,
        ("t", "u"): 10, ("u", "r"): 17, ("r", "b"): 17, ("b", "o"): 15}


def word(text, w=26.0, track=0.0):
    """Return (list of placed glyph paths, union bounds)."""
    L = letters(w)
    x = 0.0
    placed = []
    prev = None
    for ch in text:
        p = L[ch]
        xmin, ymin, xmax, ymax = p.bounds
        if prev is not None:
            x += GAPS.get((prev, ch), 15) + track
        q = _tr(p, x - xmin)
        placed.append(q)
        x = xmax - xmin + x
        prev = ch
    allp = union(*placed)
    return placed, allp.bounds
