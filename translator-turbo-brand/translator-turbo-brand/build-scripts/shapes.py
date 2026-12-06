"""Tolk brand geometry (working name): the mark and the wordmark, in native units."""
from geom import *

# ---------------- MARK (native box 512, drawing area x72..440, y96..416) ----------------
R = 64      # big corner radius
RS = 10     # the 'pointed' corner stays slightly soft (Liquid Glass edge highlights, small sizes)
G = 12      # gap between the two bubbles in 1-colour versions
CX = CY = 256


def tail(p1, p2, tip, d=34):
    """Triangle p1-p2-tip with the tip softened (both Bezier controls at the tip)."""
    def toward(a, b, dist):
        L = math.hypot(b[0] - a[0], b[1] - a[1])
        return (a[0] + (b[0] - a[0]) * dist / L, a[1] + (b[1] - a[1]) * dist / L)
    q = Path(); pen = q.getPen()
    e1 = toward(tip, p1, d)   # on edge tip-p1
    e2 = toward(tip, p2, d)   # on edge tip-p2
    pen.moveTo(p1)
    pen.lineTo(e1)
    pen.curveTo((e1[0] + (tip[0] - e1[0]) * 0.55, e1[1] + (tip[1] - e1[1]) * 0.55), (e2[0] + (tip[0] - e2[0]) * 0.55, e2[1] + (tip[1] - e2[1]) * 0.55), e2)
    pen.lineTo(p2)
    pen.closePath()
    return q


# tail geometry for bubble A (bottom-left, pointing down/left); B uses the 180-degree rotated copy
TAIL_A = ((72, 236), (182, 292), (72, 370))


def rot180(pt):
    return (512 - pt[0], 512 - pt[1])


def mark_parts(thin=0.0, gap=G):
    """Return dict of shapes. thin = inset (units) for optically thinned white versions."""
    t = thin
    # bubble A: upper-left, pointed corner bottom-left
    A_body = rrect(72 + t, 96 + t, 264 - 2 * t, 208 - 2 * t, tl=R - t, tr=R - t, br=R - t, bl=R - t)
    ta = [((p[0] + t) if p[0] == 72 else p[0], p[1]) for p in TAIL_A]
    A = union(A_body, tail(ta[0], ta[1], ta[2]))
    # bubble B = A rotated 180 degrees around the centre of the mark: lower-right, pointed corner top-right
    B_body = rrect(176 + t, 208 + t, 264 - 2 * t, 208 - 2 * t, tl=R - t, tr=R - t, br=R - t, bl=R - t)
    tb = [rot180(((p[0] + t) if p[0] == 72 else p[0], p[1])) for p in TAIL_A]
    B = union(B_body, tail(tb[0], tb[1], tb[2]))
    lens = intersect(A, B)
    # colour version: three flat, non-overlapping pieces
    A_only = diff(A, lens)
    B_only = diff(B, lens)
    # one-colour version: both bubbles minus the (grown) lens -> lens becomes negative space
    g = gap + t
    Lg = rrect(176 - g, 208 - g, 160 + 2 * g, 96 + 2 * g, tl=R + g, tr=g, br=R + g, bl=g)
    A_mono = diff(A, Lg)
    B_mono = diff(B, Lg)
    return dict(A=A, B=B, lens=lens, A_only=A_only, B_only=B_only, A_mono=A_mono, B_mono=B_mono)


MARK_BBOX = (72, 96, 440, 416)   # xmin, ymin, xmax, ymax


# ---------------- WORDMARK "tolk" (y-up, baseline 0; converted on output) ----------------
def wordmark_letters(w=30.0):
    r = w / 2
    XH = 110.0       # x-height
    ASC = 176.0      # ascender
    # l
    l = stadium((r, r), (r, ASC - r), w)
    # t (shorter stem + crossbar at x-height)
    t = union(stadium((r, r), (r, XH + 40 - r), w),
              stadium((-13, XH - r), (45, XH - r), w))
    # o  (overshoot 2 units top and bottom)
    od = XH + 4
    o = diff(circle(od / 2, XH / 2, od / 2), circle(od / 2, XH / 2, od / 2 - w))
    # k
    k = union(stadium((r, r), (r, ASC - r), w),
              stadium((r, 50), (72, XH - r), w),
              stadium((37, 66), (77, r), w))
    return dict(t=t, o=o, l=l, k=k)


def wordmark(w=30.0, gaps=(8, 22, 38)):
    """Place letters left to right by bounding boxes. Returns (list of paths, bounds)."""
    L = wordmark_letters(w)
    order = ["t", "o", "l", "k"]
    x = 0.0
    placed = []
    for i, ch in enumerate(order):
        p = L[ch]
        xmin, ymin, xmax, ymax = p.bounds
        dx = x - xmin
        q = Path()
        pen = q.getPen()
        # translate by rebuilding via segments
        for verb, pts in p.segments:
            pp = [(px + dx, py) for px, py in pts]
            if verb == "moveTo":
                pen.moveTo(pp[0])
            elif verb == "lineTo":
                pen.lineTo(pp[0])
            elif verb == "curveTo":
                pen.curveTo(*pp)
            elif verb == "closePath":
                pen.closePath()
        placed.append(q)
        x = xmax + dx + (gaps[i] if i < len(gaps) else 0)
    allp = union(*placed)
    return placed, allp.bounds
