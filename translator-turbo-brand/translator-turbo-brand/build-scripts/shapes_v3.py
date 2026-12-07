"""Tolk/Translator Turbo v3 geometry: the 'intersection' mark of v1, leaning forward (turbo), + two-line wordmark."""
import math
from geom import *
import shapes as v1
import wm3
from shapes_v2 import max_radius, translate

K_LEAN = 0.18            # tan(10.2 deg): the whole brand leans forward by the same angle


def lean_mark(p, k=K_LEAN):
    """Shear around the vertical centre of the mark (y=256): x' = x + k*(256 - y)."""
    q = Path()
    pen = q.getPen()
    for v, pts in p.segments:
        pp = [(x + k * (256 - y), y) for x, y in pts]
        if v == "moveTo":
            pen.moveTo(pp[0])
        elif v == "lineTo":
            pen.lineTo(pp[0])
        elif v == "curveTo":
            pen.curveTo(*pp)
        elif v == "closePath":
            pen.closePath()
    return q


def mark3(thin=0.0):
    m = v1.mark_parts(thin=thin)
    out = {k: lean_mark(m[k]) for k in ("A", "B", "lens", "A_only", "B_only", "A_mono", "B_mono")}
    out["bbox"] = union(out["A"], out["B"]).bounds
    return out


def micro3():
    def lean32(p):
        q = Path()
        pen = q.getPen()
        for v, pts in p.segments:
            pp = [(x + K_LEAN * (32 - y), y) for x, y in pts]
            if v == "moveTo":
                pen.moveTo(pp[0])
            elif v == "lineTo":
                pen.lineTo(pp[0])
            elif v == "curveTo":
                pen.curveTo(*pp)
            elif v == "closePath":
                pen.closePath()
        return q
    tA = ((4, 33), (24, 43), (4, 57))
    A = union(rrect(4, 4, 42, 38, 12, 12, 12, 12), v1.tail(*tA, d=8))
    tB = [(64 - x, 64 - y) for x, y in tA]
    B = union(rrect(18, 22, 42, 38, 12, 12, 12, 12), v1.tail(*tB, d=8))
    lens = intersect(A, B)
    g = 3
    Lg = rrect(18 - g, 22 - g, 28 + 2 * g, 20 + 2 * g, 12 + g, g, 12 + g, g)
    return dict(A_only=lean32(diff(A, lens)), B_only=lean32(diff(B, lens)), lens=lean32(lens),
                A_mono=lean32(diff(A, Lg)), B_mono=lean32(diff(B, Lg)))


# ---------------- wordmark blocks ----------------
def _lean_y_up(p):
    return wm3.shear(p, K_LEAN)


def line_paths(text, w, lean=True):
    placed, _ = wm3.word(text, w=w)
    if lean:
        placed = [_lean_y_up(p) for p in placed]
    return placed, union(*placed).bounds


def word_block(w_big=26.0, w_small=28.0, gap=30.0):
    """Two lines: small 'translator' over big 'turbo', same width, left aligned. y-up, turbo baseline = 0.
    Returns dict(letters=[(char, path)], bounds=(x0,y0,x1,y1), scale_small)."""
    big, bb = line_paths("turbo", w_big)
    small, sb = line_paths("translator", w_small)
    s_small = (bb[2] - bb[0]) / (sb[2] - sb[0])
    # scale small line, then place above
    def xf(p, s, dx, dy):
        q = Path()
        pen = q.getPen()
        for v, pts in p.segments:
            pp = [(x * s + dx, y * s + dy) for x, y in pts]
            if v == "moveTo":
                pen.moveTo(pp[0])
            elif v == "lineTo":
                pen.lineTo(pp[0])
            elif v == "curveTo":
                pen.curveTo(*pp)
            elif v == "closePath":
                pen.closePath()
        return q
    base_small = wm3.ASC + gap
    small_t = [xf(p, s_small, bb[0] - sb[0] * s_small, base_small) for p in small]
    big_t = [xf(p, 1.0, 0, 0) for p in big]
    letters = list(zip("translator", small_t)) + list(zip("turbo", big_t))
    allb = union(*(small_t + big_t)).bounds
    return dict(letters=letters, bounds=allb, s_small=s_small)


def word_oneline(w=26.0, space=64.0):
    a, ab = line_paths("translator", w)
    b, bb = line_paths("turbo", w)
    dx = ab[2] + space - bb[0]
    b2 = [translate(p, dx, 0) for p in b]
    letters = list(zip("translator", a)) + list(zip("turbo", b2))
    return dict(letters=letters, bounds=union(*(a + b2)).bounds)
