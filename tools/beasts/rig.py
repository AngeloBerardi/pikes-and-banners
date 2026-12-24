"""The skeleton of the four-legged beasts: where the joints are in every kind, and which bones move a
point of its skin. Used by make_horse.py and make_beasts.py (the skins) and by gaits.py (the movements).

31 bones: hips, loin, chest; two for the neck, the head, two ears; three for the tail; four for each leg
(fore: shoulder blade and arm, forearm, cannon, foot; hind: thigh, shin, cannon, foot); the last four are the
trunk of the elephant, or the four hanging quarters of a horse's long cloth.
Axes of the game: Y up, it faces -Z, its left is -X.
"""
import math

import numpy as np

BONES = ["hips", "loin", "chest", "neck1", "neck2", "head", "ear_l", "ear_r", "tail1", "tail2", "tail3",
         "arm_fl", "fore_fl", "can_fl", "foot_fl", "arm_fr", "fore_fr", "can_fr", "foot_fr",
         "arm_hl", "fore_hl", "can_hl", "foot_hl", "arm_hr", "fore_hr", "can_hr", "foot_hr", "x1", "x2", "x3", "x4"]
B = {n: i for i, n in enumerate(BONES)}
NB = len(BONES)
LEGS = ["fl", "fr", "hl", "hr"]
# the order is the number written in the skins (UV.x = -(1 + set)): add at the end only
SETS = ["horse", "deer", "elk", "reindeer", "gazelle", "goat", "sheep", "cow", "bison", "buffalo", "camel", "elephant",
        "wolf", "bear", "boar", "lion", "tiger"]
SAME = {"panther": "tiger"}
STATIONS = [1.0, 0.72, 0.34, 0.0, -0.36, -0.70, -1.0]
# the mounts are larger than their wild kin (scripts/battle/troop_models.gd)
SIZE = {"camel": 1.10, "buffalo": 1.13}


def smooth(e0, e1, x):
    t = min(1.0, max(0.0, (x - e0) / (e1 - e0)))
    return t * t * (3 - 2 * t)


def horse():
    J = np.zeros((NB, 3))
    J[B["hips"]] = 0, 1.32, .36
    J[B["loin"]] = 0, 1.26, .05
    J[B["chest"]] = 0, 1.26, -.26
    J[B["neck1"]] = 0, 1.32, -.60
    J[B["neck2"]] = 0, 1.68, -.84
    J[B["head"]] = 0, 2.00, -1.075
    for s, n in ((-1, "ear_l"), (1, "ear_r")):
        J[B[n]] = s * .058, 2.045, -1.07
    J[B["tail1"]], J[B["tail2"]], J[B["tail3"]] = (0, 1.43, .88), (0, 1.30, 1.10), (0, .95, 1.16)
    for s, n in ((-1, "l"), (1, "r")):
        J[B["arm_f" + n]] = s * .15, 1.33, -.50
        J[B["fore_f" + n]] = s * .15, .92, -.535
        J[B["can_f" + n]] = s * .15, .56, -.585
        J[B["foot_f" + n]] = s * .15, .185, -.575
        J[B["arm_h" + n]] = s * .165, 1.24, .53
        J[B["fore_h" + n]] = s * .165, .97, .47
        J[B["can_h" + n]] = s * .165, .665, .775
        J[B["foot_h" + n]] = s * .165, .20, .70
        # the quarters of the long cloth hinge at the widest point of the body
        J[B["x1" if n == "l" else "x2"]] = s * .30, 1.16, -.45
        J[B["x3" if n == "l" else "x4"]] = s * .30, 1.20, .50
    toe = {"fl": (-.15, 0, -.64), "fr": (.15, 0, -.64), "hl": (-.165, 0, .625), "hr": (.165, 0, .625)}
    return dict(kind="horse", J=J, toe=toe, h=1.20, L=.85, muzzle=(0, 1.62, -1.47), poll=(0, 2.0, -1.075), belly=.84, back=1.52, leg=.040)


def beast(kind, o):
    """the joints from the numbers a beast is sculpted from (KINDS in make_beasts.py)"""
    h, L, x = o["hip"], o["L"], o["fx"]
    fz, hz = -L * .66, L * .70
    col = bool(o.get("column"))

    def line(z, up):
        z = z / L
        zs = STATIONS[::-1]
        t, b = float(np.interp(z, zs, o["top"][::-1])), float(np.interp(z, zs, o["belly"][::-1]))
        return b + (t - b) * up
    J = np.zeros((NB, 3))
    J[B["hips"]] = 0, line(.42 * L, .62), .42 * L
    J[B["loin"]] = 0, line(.05 * L, .60), .05 * L
    J[B["chest"]] = 0, line(-.30 * L, .60), -.30 * L
    nk, hd = o["neck"], o["head"]
    J[B["neck1"]] = 0, nk[0][0], nk[0][1] + .04 * L
    if kind == "camel":
        J[B["neck2"]] = 0, 1.40, -1.10
    elif len(nk) > 2:
        J[B["neck2"]] = 0, nk[1][0], nk[1][1]
    else:
        J[B["neck2"]] = 0, (nk[0][0] + nk[1][0]) / 2, (nk[0][1] + nk[1][1]) / 2
    J[B["head"]] = 0, hd[0][0], hd[0][1] + .02
    for s, n in ((-1, "ear_l"), (1, "ear_r")):
        J[B[n]] = (s * hd[0][2] * .72, hd[0][0] + hd[0][3] * .72, hd[0][1] + .01) if not o.get("bigear") else (s * .36, 2.25, -1.52)
    y0, z0, t = o["top"][0] - .05, L * .97, o["tail"]
    J[B["tail1"]] = 0, y0, z0
    J[B["tail2"]] = 0, y0 - t * .30, z0 + .11
    J[B["tail3"]] = 0, y0 - t * .64, z0 + .13
    for s, n in ((-1, "l"), (1, "r")):
        if col:
            J[B["arm_f" + n]] = s * x, h * 1.12, fz + .02
            J[B["fore_f" + n]] = s * x, h * .80, fz + .03
            J[B["can_f" + n]] = s * x, h * .43, fz
            J[B["foot_f" + n]] = s * x, h * .11, fz
            J[B["arm_h" + n]] = s * x, h * 1.12, hz
            J[B["fore_h" + n]] = s * x, h * .62, hz - .03
            J[B["can_h" + n]] = s * x, h * .24, hz + .035
            J[B["foot_h" + n]] = s * x, h * .10, hz + .01
        else:
            J[B["arm_f" + n]] = s * x, h * 1.12, fz + .05 * h
            J[B["fore_f" + n]] = s * x, h * .79, fz + .035 * h
            J[B["can_f" + n]] = s * x, h * .495, fz - .008 * h
            J[B["foot_f" + n]] = s * x, h * .165, fz
            J[B["arm_h" + n]] = s * x, h * 1.06, hz - .02 * h
            J[B["fore_h" + n]] = s * x, h * .81, hz - .075 * h
            J[B["can_h" + n]] = s * x, h * .53, hz + .118 * h
            J[B["foot_h" + n]] = s * x, h * .165, hz + .02 * h
    r = o["leg"]
    paw = o.get("paw") or o.get("pad")
    fwd = r * 1.2 if col else ((r * 1.9 + .035 * h) if paw else (r * 1.1 + .04 * h))
    toe = {}
    for s, n in ((-1, "l"), (1, "r")):
        toe["f" + n] = (s * x, 0, fz - fwd)
        toe["h" + n] = (s * x, 0, hz - fwd + (0 if col else .01 * h))
    if col:
        for k, i in enumerate((3, 4, 5, 7)):
            J[B["x%d" % (k + 1)]] = 0, hd[i][0], hd[i][1]
    tip = hd[-1]
    m = dict(kind=kind, J=J, toe=toe, h=h, L=L, muzzle=(0, tip[0] - tip[3], tip[1]), poll=(0, hd[0][0], hd[0][1]),
             belly=min(o["belly"]), back=max(o["top"]), leg=r)
    k = SIZE.get(kind, 1.0)
    if k != 1.0:
        m["J"] = J * k
        m["toe"] = {a: tuple(q * k for q in b) for a, b in toe.items()}
        for a in ("muzzle", "poll"):
            m[a] = tuple(q * k for q in m[a])
        for a in ("h", "L", "belly", "back", "leg"):
            m[a] *= k
    m["size"] = k
    return m


# ---------------------------------------------------------------- the skin

def two(a, b, w):
    """bones a and b, `w` the share of b, the heavier one first"""
    if w > .5:
        a, b, w = b, a, 1.0 - w
    return (B[a], B[b] if w > .004 else B[a], w if w > .004 else 0.0)


def trunk(m, z):
    J, L = m["J"] / m.get("size", 1.0), m["L"] / m.get("size", 1.0)
    a, b = (J[B["hips"]][2] + J[B["loin"]][2]) / 2, (J[B["loin"]][2] + J[B["chest"]][2]) / 2
    r = .30 * L
    if z > (a + b) / 2:
        return ("loin", "hips", smooth(a - r, a + r, z))
    return ("loin", "chest", smooth(b + r, b - r, z))


def along(m, p, names):
    """a point beside a chain of joints: between which two bones it lies, and how far"""
    J = m["J"] / m.get("size", 1.0)
    pts = [J[B[n]][1:] for n in names]
    q = np.array(p[1:])
    best = None
    s0 = 0.0
    lens = [np.linalg.norm(pts[i + 1] - pts[i]) for i in range(len(pts) - 1)]
    for i in range(len(pts) - 1):
        d = pts[i + 1] - pts[i]
        t = float(np.dot(q - pts[i], d) / (lens[i] ** 2 + 1e-9))
        t = t if i == 0 else max(0.0, t)
        t = t if i == len(pts) - 2 else min(1.0, t)
        e = float(np.linalg.norm(q - pts[i] - d * min(1.0, max(0.0, t))))
        if best is None or e < best[0] - 1e-6:
            best = (e, s0 + t * lens[i])
        s0 += lens[i]
    return best[1], lens


def chain(m, p, names, first, soft=.42):
    """first the bone that holds the chain, then its bones, each blending into the next about its joint"""
    s, lens = along(m, p, names)
    at = 0.0
    r = soft * lens[0]
    out = two(first, names[0], smooth(-r, r * 1.2, s))
    for i in range(1, len(names)):
        at += lens[i - 1]
        r = soft * min(lens[i - 1], lens[i] if i < len(lens) else lens[i - 1])
        if s > at - r:
            out = two(names[i - 1], names[i], smooth(at - r, at + r, s))
    return out


def ring(rings, y):
    """a leg cut at height y: its middle (x, z) and its half widths"""
    r = sorted(rings, key=lambda q: q[1])
    ys = [q[1] for q in r]
    return [float(np.interp(y, ys, [q[k] for q in r])) for k in (0, 2, 3, 4)]


def leg_bones(m, p, n):
    """[(bone, share)...] down a leg: the joints take turns"""
    J = m["J"] / m.get("size", 1.0)
    y = p[1]
    A, E, K, F = (J[B[k + n]] for k in ("arm_", "fore_", "can_", "foot_"))
    r = .30 * (K[1] - F[1])
    ek = min(r, .45 * (E[1] - K[1]))
    if y < F[1] + r * .55:
        w = smooth(F[1] + r * .5, F[1] - r * .42, y)
        return [("can_" + n, 1 - w), ("foot_" + n, w)]
    if y < K[1] + ek * 1.2:
        w = smooth(K[1] + ek * .75, K[1] - ek * .75, y)
        return [("fore_" + n, 1 - w), ("can_" + n, w)]
    w = smooth(E[1] + ek * 1.1, E[1] - ek * .9, y)
    return [("arm_" + n, 1 - w), ("fore_" + n, w)]


def limb(m, p):
    """does a point of the skin belong to a leg? Judged on the shape of the leg itself. At the shoulder and
    the haunch it is shared with the trunk, the more the higher"""
    x, y, z = p
    J = m["J"] / m.get("size", 1.0)
    best = None
    for n in LEGS:
        if (n[1] == "l") != (x < 0):
            continue
        rg = m["rings"][n]
        A, E = J[B["arm_" + n]], J[B["fore_" + n]]
        top = max(q[1] for q in rg)
        if y > top + .12 * (top - E[1]):
            continue
        cx, cz, w, d = ring(rg, y)
        u = math.hypot((x - cx) / (w + 1e-6), (z - cz) / (d + 1e-6))
        # under the elbow there is only the leg, or the belly beside it
        s = smooth(1.75, 1.15, u) if y < E[1] else smooth(1.55, .70, u) * smooth(top + .10 * (top - E[1]), E[1] + .30 * (top - E[1]), y)
        if s > .01 and (best is None or s > best[1]):
            best = (n, s)
    return best


def flesh(m, p):
    """[(bone, share)...] for a point of trunk or legs"""
    a, b, w = trunk(m, p[2])
    out = [(a, 1 - w), (b, w)]
    g = limb(m, p)
    if g:
        out = [(k, q * (1 - g[1])) for k, q in out] + [(k, q * g[1]) for k, q in leg_bones(m, p, g[0])]
    return out


def shares(t):
    """a pair (two) as a list of shares"""
    return [(BONES[t[0]], 1 - t[2]), (BONES[t[1]], t[2])]


def best2(sh):
    r = np.zeros(NB)
    for k, q in sh:
        r[B[k]] += q
    return pick([r])[0]


def neck_bones(m, p, trunk_too=False):
    """the neck, the head and (for the elephant) the trunk: by the nearest stretch of the chain"""
    k = m.get("size", 1.0)
    J = m["J"] / k
    names = ["neck1", "neck2", "head"] + (["x1", "x2", "x3", "x4"] if trunk_too else [])
    end = np.array(m["muzzle"][1:]) / k
    if trunk_too:
        end = J[B["x4"]][1:] + np.array([-.12, -.10])
    pts = [J[B[n]][1:] for n in names] + [end]
    q = np.array(p[1:])
    lens = [float(np.linalg.norm(pts[i + 1] - pts[i])) for i in range(len(pts) - 1)]
    best, s0 = None, 0.0
    for i in range(len(lens)):
        d = pts[i + 1] - pts[i]
        t = float(np.dot(q - pts[i], d) / (lens[i] ** 2 + 1e-9))
        t = t if i == 0 else max(0.0, t)
        t = min(1.0, t)
        e = float(np.linalg.norm(q - pts[i] - d * max(0.0, t)))
        if best is None or e < best[0] - 1e-6:
            best = (e, s0 + t * lens[i])
        s0 += lens[i]
    s, at = best[1], 0.0
    r = .45 * lens[0]
    out = two("chest", "neck1", smooth(-r * .8, r * 1.1, s))
    for i in range(1, len(names)):
        at += lens[i - 1]
        r = .42 * min(lens[i - 1], lens[i])
        if s > at - r:
            out = two(names[i - 1], names[i], smooth(at - r, at + r, s))
    return out


def bind(m, o, p, tag=None):
    """the bones of a point of a beast (make_beasts.py), as shares; `tag` for what is set on top of its skin"""
    if tag in B:
        return [(tag, 1.0)]
    if tag in ("flap_l", "flap_r"):
        # the great ears hang from their front edge
        w = smooth(.34, .48, abs(p[0]))
        return [("head", 1 - w), ("ear_l" if tag == "flap_l" else "ear_r", w)]
    if tag == "tail":
        return shares(chain(m, p, ["tail1", "tail2", "tail3"], "hips"))
    x, y, z = p
    L, n0 = o["L"], o["neck"][0]
    if z < n0[1] + .06 * L and (z < -L * 1.02 or y > (n0[0] - n0[3] * .55)):
        return shares(neck_bones(m, p, bool(o.get("bigear"))))
    if o.get("brush") and z > L * .99 and abs(x) < .09:
        return shares(chain(m, p, ["tail1", "tail2", "tail3"], "hips"))
    return flesh(m, p)


def bind_horse(m, p, tag):
    """the same for the horse of the game and its tack (make_horse.py)"""
    x, y, z = p
    if tag in B:
        return [(tag, 1.0)]
    if tag == "neck":
        return shares(neck_bones(m, p))
    if tag == "rein":
        # from the bit to the rider's hand, which goes with the saddle
        w = smooth(-.50, -1.36, z)
        return [("loin", 1 - w), ("head", w)]
    if tag == "tail":
        return shares(chain(m, p, ["tail1", "tail2", "tail3"], "hips"))
    if tag == "seat":
        return [("loin", 1.0)]
    if tag == "caparison":
        a, b, w = trunk(m, z)
        q = smooth(1.24, .74, y) * smooth(.0, .30, abs(z - .02)) * smooth(.01, .13, abs(x)) * .94
        return [(a, (1 - w) * (1 - q)), (b, w * (1 - q)), (("x1" if x < 0 else "x2") if z < .02 else ("x3" if x < 0 else "x4"), q)]
    if isinstance(tag, tuple):
        return leg_bones(m, p, ("f" if tag[0] == "fore" else "h") + ("l" if tag[1] < 0 else "r"))
    if z < -.56 and (y > 1.40 or z < -.90):
        return shares(neck_bones(m, p))
    return flesh(m, p)


def soften(verts, tris, binds, rounds, keep=None):
    """the shares spread from point to point along the skin, so that nothing tears where one bone gives way
    to another; then the two that count most are kept"""
    n = len(verts)
    W = np.zeros((n, NB))
    for i, sh in enumerate(binds):
        for k, q in sh:
            W[i, B[k]] += q
    key = {}
    same = np.zeros(n, int)
    for i, p in enumerate(verts):
        same[i] = key.setdefault(tuple(round(q * 4000) for q in p), len(key))
    m = len(key)
    S = np.zeros((m, NB))
    cnt = np.zeros(m)
    np.add.at(S, same, W)
    np.add.at(cnt, same, 1)
    S /= cnt[:, None]
    e = set()
    for t in tris:
        for a, b in ((0, 1), (1, 2), (2, 0)):
            i, j = same[t[a]], same[t[b]]
            if i != j:
                e.add((min(i, j), max(i, j)))
    e = np.array(sorted(e))
    deg = np.zeros(m)
    np.add.at(deg, e[:, 0], 1)
    np.add.at(deg, e[:, 1], 1)
    for _ in range(rounds):
        N = np.zeros_like(S)
        np.add.at(N, e[:, 0], S[e[:, 1]])
        np.add.at(N, e[:, 1], S[e[:, 0]])
        S = np.where(deg[:, None] > 0, .4 * S + .6 * N / np.maximum(deg, 1)[:, None], S)
    return S[same]


def pick(W):
    """the two heaviest bones of every row"""
    out = []
    for r in W:
        o = np.argsort(-r)[:2]
        a, b = int(o[0]), int(o[1])
        w = float(r[b] / max(r[a] + r[b], 1e-9))
        out.append((a, b, w) if w > .012 else (a, a, 0.0))
    return out


class Hide:
    """the shares of a finished skin, to be lent to what lies on it"""
    def __init__(s, verts, W):
        from scipy.spatial import cKDTree
        s.tree, s.W = cKDTree(np.array(verts)), W

    def at(s, p):
        d, i = s.tree.query(np.array(p), k=5)
        w = 1 / (d + .012) ** 2
        return pick([(s.W[i] * w[:, None]).sum(0) / w.sum()])[0]
