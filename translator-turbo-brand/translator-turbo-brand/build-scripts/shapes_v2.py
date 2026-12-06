"""Tolk v2 geometry: a bubble that carries a 'C' (copy), and its echo bubble behind it (the second press)."""
import math
from geom import *

R = 64
DX, DY = 116, 104        # offset of the echo bubble (the second 'copy')
GAP = 14                 # cut between front bubble and echo
CC = (210, 200)          # centre of the C glyph (slightly right of bubble centre: optical balance)
THETA = math.radians(46)


def translate(p, dx, dy):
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


def tail(p1, p2, tip, d=34):
    def toward(a, b, dist):
        L = math.hypot(b[0] - a[0], b[1] - a[1])
        return (a[0] + (b[0] - a[0]) * dist / L, a[1] + (b[1] - a[1]) * dist / L)
    q = Path()
    pen = q.getPen()
    e1, e2 = toward(tip, p1, d), toward(tip, p2, d)
    pen.moveTo(p1)
    pen.lineTo(e1)
    pen.curveTo((e1[0] + (tip[0] - e1[0]) * .55, e1[1] + (tip[1] - e1[1]) * .55),
                (e2[0] + (tip[0] - e2[0]) * .55, e2[1] + (tip[1] - e2[1]) * .55), e2)
    pen.lineTo(p2)
    pen.closePath()
    return q


def bubble(t=0.0):
    """Front bubble. t>0 insets (thin white versions), t<0 grows (for the cut around it)."""
    body = rrect(72 + t, 96 + t, 264 - 2 * t, 208 - 2 * t, R - t, R - t, R - t, R - t)
    tl = tail((72 + t, 236), (182 - 0.6 * t, 292), (72 + t, 370 - 0.8 * t))
    return union(body, tl)


def arc_c(cx, cy, r_out, w, theta=THETA):
    """C made of a ring with a radial opening on the right and round arm ends."""
    ring = diff(circle(cx, cy, r_out), circle(cx, cy, r_out - w))
    far = 3 * r_out
    wedge = Path()
    pen = wedge.getPen()
    pen.moveTo((cx, cy))
    pen.lineTo((cx + far * math.cos(theta), cy - far * math.sin(theta)))
    pen.lineTo((cx + far * math.cos(theta), cy + far * math.sin(theta)))
    pen.closePath()
    ring = diff(ring, wedge)
    rc = r_out - w / 2
    ex, ey = rc * math.cos(theta), rc * math.sin(theta)
    return union(ring, circle(cx + ex, cy - ey, w / 2), circle(cx + ex, cy + ey, w / 2))


def glyph(kind):
    cx, cy = CC
    if kind == "single":
        return arc_c(cx, cy, 66, 30)
    return union(arc_c(cx, cy, 70, 22), arc_c(cx, cy, 38, 22))   # double C = two quick presses


def mark2(kind="double", thin=0.0):
    F = bubble(thin)
    E_full = translate(bubble(thin), DX, DY)
    cut = bubble(-GAP)
    E = diff(E_full, cut)
    C = glyph(kind)
    F_mono = diff(F, C)
    bb = union(F, E).bounds
    return dict(F=F, E=E, C=C, F_mono=F_mono, bbox=bb)


def max_radius(paths, cx, cy):
    """Largest distance from (cx,cy) to the outline, by sampling the Beziers."""
    best = 0.0
    for p in paths:
        last = None
        for v, pts in p.segments:
            if v in ("moveTo", "lineTo"):
                for x, y in pts:
                    best = max(best, math.hypot(x - cx, y - cy))
                    if v == "lineTo" and last:
                        pass
                last = pts[-1]
            elif v == "curveTo":
                p0, (p1, p2, p3) = last, pts
                for i in range(1, 21):
                    t = i / 20
                    x = (1 - t) ** 3 * p0[0] + 3 * (1 - t) ** 2 * t * p1[0] + 3 * (1 - t) * t ** 2 * p2[0] + t ** 3 * p3[0]
                    y = (1 - t) ** 3 * p0[1] + 3 * (1 - t) ** 2 * t * p1[1] + 3 * (1 - t) * t ** 2 * p2[1] + t ** 3 * p3[1]
                    best = max(best, math.hypot(x - cx, y - cy))
                last = p3
    return best


# ---------------- micro mark (64 box), simplified: one bold C, bigger gap ----------------
def micro2():
    def b(t=0):
        body = rrect(3 + t, 3 + t, 40 - 2 * t, 32 - 2 * t, 10 - t, 10 - t, 10 - t, 10 - t)
        return union(body, tail((3 + t, 27), (20 - 0.6 * t, 34), (3 + t, 49 - 0.8 * t), d=6))
    F = b()
    E = diff(translate(b(), 17, 14), b(-2.5))
    C = arc_c(24, 19, 11, 6.5)
    return dict(F=F, E=E, C=C, F_mono=diff(F, C))
