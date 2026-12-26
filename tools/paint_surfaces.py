#!/usr/bin/env python3
"""Paints the surfaces of the world (our own work, no outside art): assets/art/surfaces.png, sixteen square tiles
in a 4x4 sheet that Godot reads as one Texture2DArray. Every tile closes on itself. Channels:
  R  tone: .5 leaves the colour as it is, less is darker (joints, cracks, shade), more is lighter (worn edges)
  G  how the surface leans to the right, B how it leans upward (.5 = flat): the relief that the sun picks out
  A  who is who: each stone, tile, plank or leaf has its own number, to give each its own shade
Tiles: 0 dressed stone, 1 brick, 2 rubble, 3 roof tiles, 4 planks, 5 plaster, 6 thatch, 7 cobbles,
       8 bark, 9 rock, 10 earth, 11 turf, 12 cloth, 13 leather, 14 steel, 15 forest floor
Run from the repository root:  python3 tools/paint_surfaces.py"""
import numpy as np, cv2, sys
from scipy.ndimage import gaussian_filter, map_coordinates
from scipy.spatial import cKDTree
N = 512          # worked at this size, kept at half of it
OUT = 256
Y, X = np.mgrid[0:N, 0:N] / N          # X to the right, Y downward: the sheet's top is the wall's top
V = 1 - Y                               # upward


def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def blur(a, s):
    return gaussian_filter(a, s, mode="wrap")


def noise(fx, fy, seed, octaves=1, gain=.55):
    """value noise that closes on itself, fx by fy bumps to a tile, 0..1"""
    out, amp, tot = 0, 1., 0
    for o in range(octaves):
        r = np.random.default_rng(seed * 31 + o)
        g = r.random((fy, fx))
        g = np.pad(g, 3, mode="wrap")
        out = out + amp * map_coordinates(g, [Y * fy + 3, X * fx + 3], order=3, mode="nearest")
        tot += amp
        amp *= gain
        fx, fy = fx * 2, fy * 2
    out = out / tot
    lo, hi = np.percentile(out, 1), np.percentile(out, 99)
    return np.clip((out - lo) / (hi - lo), 0, 1)


def warp(a, dx, dy):
    return map_coordinates(a, [(Y + dy) * N, (X + dx) * N], order=1, mode="grid-wrap")


def stones(pts, x, y, sx=1., sy=1.):
    """the nearest and the next of some points on a tile that closes: who, how far from the border between them"""
    n = len(pts)
    off = np.array([(i, j) for i in (-1, 0, 1) for j in (-1, 0, 1)], float)
    P = (pts[None] + off[:, None]).reshape(-1, 2)
    S = np.array([sx, sy])
    d, i = cKDTree(P * S).query(np.stack([x, y], -1).reshape(-1, 2) * S, k=2)
    a, b = P[i[:, 0]] * S, P[i[:, 1]] * S
    q = np.stack([x, y], -1).reshape(-1, 2) * S
    edge = ((b - a) * ((a + b) / 2 - q)).sum(1) / np.linalg.norm(b - a, axis=1)
    return (i[:, 0] % n).reshape(N, N), edge.reshape(N, N), d[:, 0].reshape(N, N), (q - a).reshape(N, N, 2)


def spread(n, seed, sx=1., sy=1., rounds=6):
    """points that keep their distance from one another"""
    r = np.random.default_rng(seed)
    p = r.random((n, 2))
    for _ in range(rounds):
        who, _, _, q = stones(p, X[::4, ::4], Y[::4, ::4], sx, sy) if False else _low(p, sx, sy)
        for k in range(n):
            m = who == k
            if m.any():
                p[k] = (p[k] + q[m].mean(0) / [sx, sy]) % 1
    return p


def _low(p, sx, sy):
    g = (np.mgrid[0:96, 0:96] + .5) / 96
    y, x = g
    off = np.array([(i, j) for i in (-1, 0, 1) for j in (-1, 0, 1)], float)
    P = (p[None] + off[:, None]).reshape(-1, 2) * [sx, sy]
    q = np.stack([x, y], -1).reshape(-1, 2) * [sx, sy]
    _, i = cKDTree(P).query(q)
    return i % len(p), None, None, q - P[i]


def brushed(t, r=3):
    """a Kuwahara pass: flat strokes with clean borders, as on a painted board"""
    t = np.pad(t.astype(np.float32), 16, mode="wrap")
    m = cv2.boxFilter(t, -1, (r + 1, r + 1), anchor=(0, 0))
    s = cv2.boxFilter(t * t, -1, (r + 1, r + 1), anchor=(0, 0)) - m * m
    best, val = None, None
    for dy, dx in ((0, 0), (0, r), (r, 0), (r, r)):
        mm, vv = np.roll(m, (dy, dx), (0, 1)), np.roll(s, (dy, dx), (0, 1))
        if best is None:
            best, val = vv.copy(), mm.copy()
        else:
            w = vv < best
            best[w], val[w] = vv[w], mm[w]
    return val[16:-16, 16:-16]


def finish(h, tone, who, deep=1., cavity=1.1, paint=3, light=.10, dark=.20):
    """height -> what the eye sees: hollows in shade, worn edges paler, and the lean of the surface"""
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * N / 2 * deep
    gy = -(np.roll(h, -1, 0) - np.roll(h, 1, 0)) * N / 2 * deep          # upward
    t = tone + cavity * (h - blur(h, 7)) + cavity * .6 * np.minimum(0, h - blur(h, 18)) - light * np.clip(gy * .12, -1, 1)
    t = np.where(t < dark + .08, dark + .08 * np.exp((t - dark - .08) / .08), t)          # shade, never a black line
    t = np.clip(t, .04, .98)
    if paint:
        t = .75 * brushed(t, paint) + .25 * t
    lean = lambda g: np.clip(.5 - .5 * np.tanh(blur(g, .8) * .10), 0, 1)
    a = np.stack([t, lean(gx), lean(gy), np.clip(who, 0, 1)], -1)
    return cv2.resize(a.astype(np.float32), (OUT, OUT), interpolation=cv2.INTER_AREA)


def courses(rows, wide, seed, joint, rough, wobble=.004):
    """blocks laid in rows; `wide` = (least, most) of the width, in tiles"""
    r = np.random.default_rng(seed)
    x = (X + (noise(9, 9, seed, 2) - .5) * wobble * 2) % 1
    y = (V + (noise(9, 9, seed + 1, 2) - .5) * wobble * 2) % 1
    row = np.minimum((y * rows).astype(int), rows - 1)
    fy = y * rows - row
    who, dx = np.zeros((N, N)), np.zeros((N, N))
    for k in range(rows):
        w = []
        while sum(w) < 1:
            w.append(r.uniform(*wide))
        w = np.array(w[:-1] if len(w) > 2 and w[-1] > 1.5 * (sum(w) - 1) and sum(w[:-1]) > .86 else w)
        w /= w.sum()
        e = np.r_[0, np.cumsum(w)]
        q = (x + r.random()) % 1
        i = np.clip(np.searchsorted(e, q, side="right") - 1, 0, len(w) - 1)
        m = row == k
        who = np.where(m, r.random(len(w))[i], who)
        dx = np.where(m, np.minimum(q - e[i], e[i + 1] - q), dx)
    dy = np.minimum(fy, 1 - fy) / rows
    d = np.minimum(dx, dy) - joint
    d = d + (noise(40, 40, seed + 2, 2) - .5) * rough          # broken edges
    # rounded corners
    c = joint * 2.2
    k = np.hypot(np.minimum(dx - joint - c, 0), np.minimum(dy - joint - c, 0))
    d = np.where((dx < joint + c) & (dy < joint + c), np.minimum(d, c - k), d)
    return who, d, fy


def ashlar():
    who, d, fy = courses(8, (.17, .34), 3, .0034, .007)
    n = noise(24, 24, 5, 3)
    chips = ss(.66, .80, noise(14, 14, 8, 2)) * ss(.040, .006, d)
    tool = noise(70, 9, 7)          # the marks of the chisel
    tool = warp(tool, 0, X * .5 * 0)
    h = ss(-.002, .013, d) * (.80 + .20 * who) - .22 * chips + .05 * n + .03 * tool
    t = .50 + .16 * (who - .5) + .10 * (n - .5) + .06 * (tool - .5) + .10 * ss(.62, .92, fy) * ss(0, .01, d) - .08 * ss(.35, .05, fy)
    t = np.where(d < .001, .30 + .08 * n, t)
    return finish(h, t, who * ss(-.002, .004, d) + .5 * ss(.004, -.002, d), .075, .55, dark=.26)


def brick():
    who, d, fy = courses(16, (.150, .180), 21, .0032, .004, .003)
    n = noise(40, 40, 23, 2)
    h = ss(-.002, .009, d) * (.75 + .25 * who) + .08 * n - .25 * ss(.70, .84, noise(18, 18, 24, 2)) * ss(.02, .004, d)
    t = .50 + .22 * (who - .5) + .14 * (n - .5)
    t = np.where(d < .0005, .64 + .08 * n, t)
    return finish(h, t, who * ss(-.002, .003, d) + .5 * ss(.003, -.002, d), .045, .40, dark=.28)


def rubble():
    sx, sy = 1., 1.45
    p = spread(44, 31, sx, sy)
    wx, wy = (noise(7, 7, 33, 2) - .5) * .035, (noise(7, 7, 34, 2) - .5) * .035
    i, e, _, q = stones(p, (X + wx) % 1, (Y + wy) % 1, sx, sy)
    r = np.random.default_rng(35)
    who = r.random(len(p))[i]
    lean = r.uniform(-1, 1, (len(p), 2))[i]
    n = noise(22, 22, 36, 3)
    h = ss(.001, .034, e) ** .7 * (.7 + .3 * who) + (q * lean).sum(-1) * 1.6 * ss(.004, .03, e) + .08 * n
    t = .50 + .20 * (who - .5) + .14 * (n - .5)
    t = np.where(e < .004, .34 + .08 * n, t)
    return finish(h, t, who, .085, .60, dark=.25)


def coppi():
    cols, rows = 8, 5
    r = np.random.default_rng(41)
    who = r.random((rows, cols))
    skew = r.uniform(-1, 1, (rows, cols))
    cu = X * cols
    c = cu.astype(int) % cols
    f = cu - np.floor(cu)
    arch = np.sqrt(np.clip(1 - (f * 2 - 1) ** 2, 0, 1))
    lip = .15 * arch
    v = V * rows + lip + .035 * noise(cols, rows, 42)
    k = np.floor(v).astype(int) % rows
    g = v - np.floor(v)                         # 0 at the lower lip of the tile, 1 where the next one covers it
    w = who[k, c]
    s = skew[k, c]
    n = noise(30, 30, 43, 3)
    h = .62 * arch * (1 + .10 * s) + .42 * (1 - g) * (.9 + .1 * w) + .05 * n
    h -= .16 * ss(.70, .82, noise(12, 12, 44, 2)) * ss(.18, .0, g)
    t = .50 + .24 * (w - .5) + .13 * (n - .5) + .12 * (arch - .7) - .30 * ss(.80, 1., g) - .16 * ss(.45, .1, arch) + .14 * ss(.10, .03, g)
    return finish(h, t, w, .050, .55, dark=.24)


def planks():
    cols = 8
    r = np.random.default_rng(51)
    c = (X * cols).astype(int) % cols
    f = X * cols - np.floor(X * cols)
    cutat = r.random(cols)[c]
    up = (V + cutat) % 1
    who = (r.random((cols, 2))[c, (up > .55).astype(int)])
    bend = (noise(3, 3, 52, 2) - .5)
    gx = (f + bend * .55 + who * 5) / cols
    ring = .5 + .5 * np.sin((gx * 210 + 5 * noise(4, 2, 53) + 3 * noise(24, 3, 54)))
    fibre = noise(128, 5, 55, 2)
    h = np.ones((N, N)) * (.72 + .28 * who)
    t = .50 + .22 * (who - .5) + .13 * (ring - .5) + .16 * (fibre - .5)
    # knots
    for q in range(9):
        kx, ky, kr = (r.integers(cols) + r.uniform(.3, .7)) / cols, r.random(), r.uniform(.010, .018)
        dx, dy = (X - kx + .5) % 1 - .5, ((V - ky + .5) % 1 - .5) * .55
        d = np.hypot(dx, dy) / kr
        t += -.22 * ss(1., .3, d) + .10 * np.cos(d * 7) * ss(2.6, .9, d)
        h -= .15 * ss(1., .4, d)
    gap = np.minimum(f, 1 - f) / cols
    end = np.minimum(np.abs(up - .55), np.minimum(up, 1 - up))
    m = np.minimum(gap - .0035, end - .002)
    h = h * ss(-.002, .006, m) + .10 * (fibre - .5) + .05 * ring
    t = np.where(m < 0, .22, t)
    for e0 in (.03, .52, .58, .97):          # nails, two at each end
        for s0 in (.25, .75):
            d = np.hypot((f - s0) / cols, (up - e0))
            t = np.where(d < .0048, .24, t)
            t += .10 * ss(.009, .006, np.hypot((f - s0) / cols, (up - e0 - .004))) * (d >= .0048)
    return finish(h, t, who, .040, .9)


def plaster():
    n = noise(5, 5, 61, 4)
    trowel = warp(noise(26, 7, 62, 2), (n - .5) * .22, (noise(4, 4, 63) - .5) * .22)
    p = spread(17, 64)
    i, e, _, _ = stones(p, (X + (noise(12, 12, 65, 3) - .5) * .10) % 1, (Y + (noise(12, 12, 66, 3) - .5) * .10) % 1)
    crack = ss(.0032, .0008, e) * ss(.55, .72, noise(5, 5, 67, 2))
    flake = ss(.80, .815, noise(9, 9, 68, 3))
    h = .5 + .14 * (trowel - .5) + .10 * (n - .5) - .35 * crack - .16 * flake
    t = .52 + .10 * (n - .5) + .08 * (trowel - .5) - .16 * crack - .05 * flake
    return finish(h, t, n, .060, .9, 4)


def thatch():
    rows = 3
    v = V * rows + .10 * (noise(26, 1, 71, 2) - .5)
    g = v - np.floor(v)
    strand = warp(noise(120, 3, 72, 2), (noise(6, 6, 73) - .5) * .04, 0)
    fine = noise(200, 9, 74)
    clump = noise(20, 3, 75, 2)
    h = .55 * (1 - g) + .30 * strand + .15 * clump
    t = .50 + .34 * (strand - .5) + .18 * (fine - .5) + .16 * (clump - .5) - .26 * ss(.84, 1., g) + .10 * ss(.10, .02, g)
    return finish(h, t, .5 * clump + .5 * strand, .035, .7, 2)


def cobbles():
    p = spread(74, 81, 1., 1.1, 9)
    i, e, d, q = stones(p, (X + (noise(9, 9, 82, 2) - .5) * .018) % 1, (Y + (noise(9, 9, 83, 2) - .5) * .018) % 1, 1., 1.1)
    r = np.random.default_rng(84)
    who = r.random(len(p))[i]
    n = noise(36, 36, 85, 3)
    h = np.sqrt(ss(.0, .042, e)) * (.72 + .28 * who) + .06 * n
    t = .50 + .20 * (who - .5) + .12 * (n - .5) + .10 * ss(.02, .05, e)
    t = np.where(e < .003, .34 + .10 * n, t)
    return finish(h, t, who, .060, .55, dark=.25)


def bark():
    p = spread(34, 91, 2.6, .55, 5)
    x = (X + (noise(6, 4, 92, 3) - .5) * .10) % 1
    y = (Y + (noise(6, 6, 93, 2) - .5) * .06) % 1
    i, e, _, _ = stones(p, x, y, 2.6, .55)
    who = np.random.default_rng(94).random(len(p))[i]
    fib = warp(noise(64, 5, 95, 3), (noise(6, 4, 92, 3) - .5) * .10, 0)
    h = ss(.0, .075, e) ** .8 * (.7 + .3 * who) + .22 * fib
    t = .50 + .16 * (who - .5) + .22 * (fib - .5) - .10 * ss(.03, .0, e)
    return finish(h, t, who, .075, .75, dark=.22)


def rock():
    r = np.random.default_rng(101)
    H = np.full((N, N), -9.)
    who = np.zeros((N, N))
    x, y = X + (noise(5, 5, 102, 3) - .5) * .10, Y + (noise(5, 5, 103, 3) - .5) * .07
    # slabs that lean this way and that; what stands out farthest is what is seen
    for k in range(64):
        cx, cy = r.random(2)
        dx, dy = (x - cx + .5) % 1 - .5, (y - cy + .5) % 1 - .5
        a, b = r.uniform(-1.1, 1.1), r.uniform(-.9, 1.6)
        z = r.uniform(.0, .16) + a * dx + b * dy * .8 - 4.2 * np.maximum(np.abs(dx) - r.uniform(.05, .13), 0) - 7.5 * np.maximum(np.abs(dy) - r.uniform(.025, .07), 0)
        m = z > H
        H = np.where(m, z, H)
        who = np.where(m, r.random(), who)
    n = noise(26, 26, 104, 3)
    bed = noise(4, 40, 105, 2)
    p = spread(12, 106, .8, 1.)
    _, e, _, _ = stones(p, (X + (noise(9, 9, 107, 3) - .5) * .12) % 1, (Y + (noise(9, 9, 108, 3) - .5) * .12) % 1, .8, 1.)
    crack = ss(.006, .001, e)
    h = blur(H, .7) * 2.2 + .05 * n + .05 * bed - .22 * crack
    t = .50 + .16 * (who - .5) + .12 * (n - .5) + .10 * (bed - .5) - .16 * crack
    return finish(h, t, who, .090, .75, 4)


def pebbles(h, t, who, count, seed, least, most, up=.5, pale=.14):
    r = np.random.default_rng(seed)
    for k in range(count):
        cx, cy, rad, a, sq = r.random(), r.random(), least + (most - least) * r.random() ** 2.5, r.uniform(0, np.pi), r.uniform(.62, 1.)
        dx, dy = (X - cx + .5) % 1 - .5, (Y - cy + .5) % 1 - .5
        d = np.hypot(dx * np.cos(a) + dy * np.sin(a), (dy * np.cos(a) - dx * np.sin(a)) / sq) / rad
        m = d < 1
        g = r.random()
        h = np.where(m, h + up * np.sqrt(np.clip(1 - d * d, 0, 1)) * rad / most, h)
        t = np.where(m, .50 + pale + .22 * (g - .5), t)
        t = np.where((d >= 1) & (d < 1.35) & (dy > 0), t - .10, t)
        who = np.where(m, g, who)
    return h, t, who


def earth():
    n, w = noise(5, 5, 111, 4), noise(18, 18, 112, 3)
    p = spread(40, 113)
    _, e, _, _ = stones(p, (X + (noise(10, 10, 114, 2) - .5) * .05) % 1, (Y + (noise(10, 10, 115, 2) - .5) * .05) % 1)
    crack = ss(.005, .001, e) * ss(.5, .7, noise(4, 4, 116, 2))
    h = .30 * n + .22 * w - .16 * crack
    t = .47 + .16 * (n - .5) + .14 * (w - .5) - .14 * crack
    h, t, who = pebbles(h, t, .25 + .5 * n, 210, 117, .004, .020, .20)
    return finish(h, t, who, .085, .9)


def strokes(count, seed, length, width, lean, spread_, grid=None):
    """blades laid one over the other, each its own tone: a painter's brush, always the same way of the hand"""
    r = np.random.default_rng(seed)
    S = 2
    t = np.full((N * S, N * S), .30, np.float32)
    h = np.zeros((N * S, N * S), np.float32)
    w = np.full((N * S, N * S), .5, np.float32)
    clump = noise(6, 6, seed + 5, 2)
    for k in range(count):
        x, y = r.random(2)
        q = clump[int(y * N) % N, int(x * N) % N]
        L = length * r.uniform(.6, 1.35)
        a = lean + r.normal() * spread_ + (q - .5) * 1.1
        u = np.linspace(0, 1, 7)
        bend = r.normal() * .5
        px = x + L * np.cumsum(np.cos(a + bend * u)) / 7
        py = y - L * np.cumsum(np.sin(a + bend * u)) / 7
        nx, ny = -np.sin(-(a + bend * u)), np.cos(a + bend * u)
        wd = width * r.uniform(.6, 1.3) * np.sin(np.pi * np.clip(u * .82 + .16, 0, 1)) ** .8
        poly = np.concatenate([np.stack([px + nx * wd, py + ny * wd], 1), np.stack([px - nx * wd, py - ny * wd], 1)[::-1]])
        z = k / count
        tone = float(.36 + .22 * z + .16 * (q - .5) + r.normal() * .055)
        hue = float(np.clip(.5 + (q - .5) * .6 + r.normal() * .16, 0, 1))
        for ox in (-1, 0, 1):
            for oy in (-1, 0, 1):
                g = ((poly + [ox, oy]) * N * S * 16).round().astype(np.int32)
                if g.max() < 0 or g.min() > N * S * 16:
                    continue
                cv2.fillPoly(t, [g], tone, cv2.LINE_AA, 4)
                cv2.fillPoly(h, [g], float(z), cv2.LINE_AA, 4)
                cv2.fillPoly(w, [g], hue, cv2.LINE_AA, 4)
    f = lambda a: cv2.resize(a, (N, N), interpolation=cv2.INTER_AREA).astype(float)
    return f(t), f(h), f(w)


def turf():
    t, h, w = strokes(5200, 121, .060, .0042, np.pi / 2, .38)
    n = noise(5, 5, 126, 3)
    return finish(.5 * h + .25 * blur(h, 5), t + .10 * (n - .5), w, .030, .35, 0)


def cloth():
    k = 64
    a, b = X * k, Y * k
    over = ((np.floor(a) + np.floor(b)) % 4) < 2          # a twill
    ta, tb = np.abs(np.sin(np.pi * a)), np.abs(np.sin(np.pi * b))
    h = np.where(over, ta, tb) ** .6
    slub = noise(64, 6, 131, 2) * .5 + noise(6, 64, 132, 2) * .5
    n = noise(5, 5, 133, 3)
    t = .50 + .12 * (h - .7) + .16 * (slub - .5) + .10 * (n - .5)
    return finish(.3 * h + .3 * n, t, slub, .016, .3, 0, .0)


def leather():
    p = spread(420, 141, 1., 1., 3)
    i, e, _, _ = stones(p, (X + (noise(16, 16, 142) - .5) * .02) % 1, Y)
    who = np.random.default_rng(143).random(len(p))[i]
    n = noise(6, 6, 144, 4)
    scuff = ss(.62, .80, noise(40, 7, 145, 2))
    h = ss(.0, .014, e) * .3 + .3 * n
    t = .50 + .10 * (who - .5) + .20 * (n - .5) + .12 * scuff - .06 * ss(.004, .0, e)
    return finish(h, t, n, .030, .45, 2)


def steel():
    p = spread(110, 151, 1., 1., 4)
    i, e, d, _ = stones(p, X, Y)
    n = noise(6, 6, 152, 4)
    h = (d / .06) ** 2 * .35 + .15 * n
    t = .52 + .16 * (n - .5) + .05 * ss(.0, .02, e)
    r = np.random.default_rng(153)
    c = np.zeros((N * 2, N * 2), np.float32)
    for k in range(240):
        x, y = r.random(2) * N * 2
        a, L = r.normal(.5, .5), r.uniform(.02, .16) * N * 2
        for ox in (-1, 0, 1):
            for oy in (-1, 0, 1):
                cv2.line(c, (int(x + ox * N * 2), int(y + oy * N * 2)), (int(x + ox * N * 2 + L * np.cos(a)), int(y + oy * N * 2 + L * np.sin(a))), float(r.uniform(.3, 1.)), 1, cv2.LINE_AA)
    c = cv2.resize(c, (N, N), interpolation=cv2.INTER_AREA)
    rust = ss(.66, .82, noise(12, 12, 154, 3))
    return finish(h, t + .20 * c - .16 * rust, 1 - rust, .030, .4, 0)


def litter():
    r = np.random.default_rng(161)
    S = 2
    n = noise(8, 8, 162, 4)
    t = cv2.resize((.34 + .16 * n).astype(np.float32), (N * S, N * S))
    h = np.zeros_like(t)
    w = np.full_like(t, .1)
    u = np.linspace(0, 1, 9)
    for k in range(900):
        x, y = r.random(2)
        L, a = r.uniform(.028, .055), r.uniform(0, 2 * np.pi)
        wd = L * r.uniform(.20, .34) * np.sin(np.pi * u) ** .7
        px, py = (u - .5) * L, wd
        poly = np.concatenate([np.stack([px, py], 1), np.stack([px, -py], 1)[::-1]])
        c, s = np.cos(a), np.sin(a)
        poly = poly @ np.array([[c, s], [-s, c]]) + [x, y]
        z = k / 900
        tone, hue = float(.40 + .22 * z + r.normal() * .07), float(r.random())
        for ox in (-1, 0, 1):
            for oy in (-1, 0, 1):
                g = ((poly + [ox, oy]) * N * S * 16).round().astype(np.int32)
                if g.max() < 0 or g.min() > N * S * 16:
                    continue
                cv2.fillPoly(t, [g], tone, cv2.LINE_AA, 4)
                cv2.fillPoly(h, [g], .3 + .7 * float(z), cv2.LINE_AA, 4)
                cv2.fillPoly(w, [g], .2 + .8 * hue, cv2.LINE_AA, 4)
                e0, e1 = g[0], g[8]
                cv2.line(t, tuple(int(q) for q in e0), tuple(int(q) for q in e1), tone - .09, 1, cv2.LINE_AA, 4)
    f = lambda a: cv2.resize(a, (N, N), interpolation=cv2.INTER_AREA).astype(float)
    return finish(.5 * f(h), f(t), f(w), .030, .5, 0)


TILES = [ashlar, brick, rubble, coppi, planks, plaster, thatch, cobbles, bark, rock, earth, turf, cloth, leather, steel, litter]


def main(out="assets/art/surfaces.png"):
    sheet = np.zeros((OUT * 4, OUT * 4, 4), np.uint8)
    for k, f in enumerate(TILES):
        a = f()
        # the middle tone of every tile is the colour it is laid on
        a[..., 0] = np.clip(a[..., 0] - np.median(a[..., 0]) + .5, 0, 1)
        sheet[(k // 4) * OUT:(k // 4 + 1) * OUT, (k % 4) * OUT:(k % 4 + 1) * OUT] = np.clip(a * 255 + .5, 0, 255).astype(np.uint8)
        print(k, f.__name__, "tone %.2f..%.2f" % (np.percentile(a[..., 0], 2), np.percentile(a[..., 0], 98)), "lean %.2f" % np.abs(a[..., 1:3] - .5).mean(), flush=True)
    cv2.imwrite(out, cv2.cvtColor(sheet, cv2.COLOR_RGBA2BGRA), [cv2.IMWRITE_PNG_COMPRESSION, 9])


if __name__ == "__main__":
    main(*sys.argv[1:])
