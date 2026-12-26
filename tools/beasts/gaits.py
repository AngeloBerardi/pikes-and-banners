"""How the beasts move. Hooves and paws are told first: where each one stands, how long, how high it passes;
the back rises, falls, arches and rolls with them; then the legs are solved between the two, each joint
bending only the way it does in a living animal (the elbow back, the knee of the foreleg folding back,
stifle and hock together, as the tendons of a horse oblige them to). Nothing slides on the ground.

Slots: 0 stand, 1 look about, 2 graze, 3 walk, 4 trot, 5 gallop, 6 strike (rear, gore, pounce), 7 flinch,
8 stumble and up again, 9 and 10 two deaths (the flank it falls on is the game's affair), 11 lie at rest.
"""
import math

import numpy as np

from beasts.rig import B, BONES, LEGS, NB

SLOTS = ["stand", "look", "graze", "walk", "trot", "gallop", "strike", "flinch", "stumble", "death_a", "death_b", "rest"]
PI2 = 2 * math.pi
R = math.radians


def rx(a):
    a = np.asarray(a, float)
    c, s, o, i = np.cos(a), np.sin(a), np.zeros_like(a), np.ones_like(a)
    return np.stack([np.stack([i, o, o], -1), np.stack([o, c, -s], -1), np.stack([o, s, c], -1)], -2)


def ry(a):
    a = np.asarray(a, float)
    c, s, o, i = np.cos(a), np.sin(a), np.zeros_like(a), np.ones_like(a)
    return np.stack([np.stack([c, o, s], -1), np.stack([o, i, o], -1), np.stack([-s, o, c], -1)], -2)


def rz(a):
    a = np.asarray(a, float)
    c, s, o, i = np.cos(a), np.sin(a), np.zeros_like(a), np.ones_like(a)
    return np.stack([np.stack([c, -s, o], -1), np.stack([s, c, o], -1), np.stack([o, o, i], -1)], -2)


def mv(M, v):
    return np.einsum("...ij,...j->...i", M, np.broadcast_to(v, M.shape[:-1]))


def ang(v):
    """the lean of a hanging vector: 0 straight down, positive forward"""
    return np.arctan2(-v[..., 2], -v[..., 1])


def dirv(a, n=1.0):
    a = np.asarray(a, float)
    return np.stack([np.zeros_like(a), -np.cos(a) * n, -np.sin(a) * n], -1)


def ss(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def bell(x, c, w):
    """a bump on a circle of length one"""
    d = np.abs((np.asarray(x) - c + .5) % 1.0 - .5)
    return np.where(d < w, .5 + .5 * np.cos(math.pi * np.minimum(d / w, 1.0)), 0.0)


def smooth(x, s, loop):
    from scipy.ndimage import gaussian_filter1d
    return gaussian_filter1d(x, s, axis=0, mode="wrap" if loop else "nearest")


def keys(u, ks):
    """one smooth way through [(when, value)...]: at rest at the two ends, never stopping at what lies between"""
    from scipy.interpolate import Akima1DInterpolator
    from scipy.ndimage import gaussian_filter1d
    k = np.array([q[0] for q in ks], float)
    v = np.array([q[1] for q in ks], float)
    g = np.linspace(0, 1, 481)
    y = Akima1DInterpolator(np.r_[k[0] - .2, k[0] - .1, k, k[-1] + .1, k[-1] + .2], np.concatenate([v[:1], v[:1], v, v[-1:], v[-1:]]), method="makima")(g)
    y = gaussian_filter1d(y, 11, axis=0, mode="nearest")
    u = np.asarray(u, float)
    return np.interp(u, g, y) if v.ndim == 1 else np.stack([np.interp(u, g, y[:, i]) for i in range(v.shape[1])], 1)


def after(x, n, loop):
    """the same, `n` frames later and a little softer: what hangs follows what carries it"""
    from scipy.ndimage import shift
    x = np.asarray(x, float)
    if x.ndim == 0 or n <= 0:
        return x
    return smooth(shift(x, n, order=1, mode="grid-wrap" if loop else "nearest"), .5 + .25 * n, loop)


# ---------------------------------------------------------------- temper
# lam: length of a stride in heights of the hip; duty: how much of it the foot stands; beat: when each foot
# comes down (fore left, fore right, hind left, hind right); lift: how high it passes; fold: how far the
# foreleg folds; bob, pitch, flex: the back; secs: how long a stride lasts when nobody hurries it
WALK = dict(lam=1.36, duty=.61, beat=(.25, .75, 0, .5), lift=(.13, .10), fold=62, bob=.012, pitch=1.2, flex=1.5, bend=3.0, roll=2.0, nod=5.0, secs=1.1)
TROT = dict(lam=2.2, duty=.42, beat=(0, .5, .5, 0), lift=(.24, .17), fold=88, bob=.045, pitch=.8, flex=1.5, bend=1.5, roll=1.0, nod=2.0, secs=.69)
GALLOP = dict(lam=4.0, duty=.25, beat=(.32, .46, 0, .12), lift=(.33, .22), fold=112, bob=.075, pitch=6.5, flex=9.0, bend=0, roll=2.0, nod=9.0, secs=.55)


def T(base, **k):
    d = dict(base)
    d.update(k)
    return d


HOOF = dict(walk=WALK, trot=TROT, gallop=GALLOP, neck=dict(walk=-3, trot=5, gallop=-20), tail=dict(walk=8, trot=22, gallop=58), swish=1.0, strike="rear", crouch=0.0)
LIGHT = T(HOOF, walk=T(WALK, lam=1.5, lift=(.16, .12), fold=74, nod=6.5), trot=T(TROT, lam=2.4, lift=(.28, .2), fold=96, bob=.07),
          gallop=T(GALLOP, lam=5.0, duty=.17, beat=(.42, .55, 0, .11), lift=(.42, .32), fold=122, bob=.15, pitch=9, flex=16), neck=dict(walk=-2, trot=6, gallop=-12), tail=dict(walk=5, trot=20, gallop=70), swish=.6)
HEAVY = T(HOOF, walk=T(WALK, lam=1.3, duty=.66, lift=(.10, .08), fold=52, roll=3.0, nod=3.5), trot=T(TROT, lam=1.9, duty=.48, lift=(.18, .13), fold=74, bob=.035),
          gallop=T(GALLOP, lam=3.1, duty=.33, lift=(.28, .2), fold=98, bob=.07, pitch=8.5, flex=6, nod=10), neck=dict(walk=-4, trot=-4, gallop=-10), strike="gore")
CAT = T(HOOF, walk=T(WALK, lam=1.55, duty=.64, lift=(.10, .09), fold=58, bend=6, roll=3.5, nod=2.0, bob=.010, flex=3), trot=T(TROT, lam=2.3, lift=(.2, .16), fold=80, bob=.03, bend=4, flex=4),
        gallop=T(GALLOP, lam=5.0, duty=.18, beat=(.52, .40, 0, .10), lift=(.34, .3), fold=104, bob=.10, pitch=9, flex=30, nod=9), neck=dict(walk=-14, trot=-14, gallop=-16),
        tail=dict(walk=10, trot=24, gallop=52), swish=1.4, strike="pounce", crouch=.045)
MANNERS = {
    "horse": T(HOOF, trot=T(TROT, lam=2.5, duty=.38, lift=(.27, .18), fold=92, bob=.055, secs=.60), walk=T(WALK, secs=.98), gallop=T(GALLOP, lam=4.4, duty=.235, lift=(.36, .24), fold=116, secs=.60)),
    "deer": LIGHT, "gazelle": T(LIGHT, gallop=T(LIGHT["gallop"], bob=.20, lam=5.4)), "goat": T(LIGHT, strike="gore", gallop=T(LIGHT["gallop"], lam=4.0, bob=.12)),
    "elk": T(HOOF, walk=T(WALK, lam=1.45, lift=(.17, .13), fold=76), swish=.3), "reindeer": T(HOOF, walk=T(WALK, lift=(.15, .12), fold=70), swish=.3),
    "sheep": T(LIGHT, walk=T(WALK, lam=1.2, duty=.66), trot=T(TROT, lam=1.8), gallop=T(LIGHT["gallop"], lam=3.6, bob=.13), swish=.3, strike="gore"),
    "cow": HEAVY, "bison": T(HEAVY, neck=dict(walk=-3, trot=-3, gallop=-6)), "buffalo": HEAVY,
    # the camel moves the two legs of a side together, and sways
    "camel": T(HOOF, walk=T(WALK, lam=1.45, duty=.64, beat=(.14, .64, 0, .5), roll=3.5, bend=2.5, nod=7, lift=(.12, .10)), trot=T(TROT, lam=2.2, duty=.46, beat=(.05, .55, 0, .5), roll=5, bend=2, bob=.05, nod=5, lift=(.18, .15), fold=76),
               gallop=T(GALLOP, lam=3.6, duty=.30, bob=.09, pitch=7), neck=dict(walk=0, trot=-3, gallop=-14), swish=.5),
    # the elephant never leaves the ground: faster and faster steps of the same walk
    "elephant": T(HOOF, walk=T(WALK, lam=1.25, duty=.70, lift=(.09, .07), fold=34, roll=2.2, bend=1.5, nod=3.5, pitch=.8, flex=0), trot=T(WALK, lam=1.75, duty=.58, lift=(.12, .09), fold=44, bob=.016, roll=3, bend=2, nod=4, flex=0, secs=.8),
                  gallop=T(WALK, lam=2.2, duty=.50, lift=(.15, .12), fold=54, bob=.024, roll=3.5, bend=2, nod=5, flex=0, secs=.62), neck=dict(walk=0, trot=2, gallop=5), tail=dict(walk=4, trot=12, gallop=26), swish=1.0, strike="trunk"),
    "wolf": T(CAT, walk=T(CAT["walk"], lam=1.5, bend=4, roll=2, lift=(.13, .11)), trot=T(CAT["trot"], lam=2.2, bob=.035, bend=2), gallop=T(CAT["gallop"], lam=5.0, flex=26), neck=dict(walk=-10, trot=-6, gallop=-10), tail=dict(walk=6, trot=20, gallop=48), swish=.6, crouch=.02),
    "bear": T(CAT, walk=T(CAT["walk"], lam=1.35, duty=.66, bend=5, roll=5, lift=(.10, .08), fold=50, nod=4), trot=T(CAT["trot"], lam=1.8, duty=.5, roll=4), gallop=T(GALLOP, lam=3.4, duty=.30, lift=(.26, .2), fold=84, bob=.09, pitch=11, flex=16, nod=11), neck=dict(walk=-12, trot=-10, gallop=-8), strike="swipe", crouch=.0, swish=.2),
    "boar": T(HEAVY, walk=T(WALK, lam=1.4, lift=(.13, .10), fold=62, nod=3), trot=T(TROT, lam=2.3, bob=.05), gallop=T(GALLOP, lam=4.2, bob=.12, pitch=9, flex=12), neck=dict(walk=-4, trot=-2, gallop=0), swish=1.0),
    "lion": CAT, "tiger": CAT,
}


class Beast:
    def __init__(s, m):
        s.m, s.J, s.h = m, m["J"], m["h"]
        s.man = MANNERS[m["kind"]]
        J = s.J
        s.toe = {k: np.array(v, float) for k, v in m["toe"].items()}
        s.g = {}
        for n in LEGS:
            A, E, K, F = (J[B[k + n]] for k in ("arm_", "fore_", "can_", "foot_"))
            fore = n[0] == "f"
            d = dict(A=A, E=E, K=K, F=F, fore=fore, a=E - A, b=K - E, c=F - K, side=-1 if n[1] == "l" else 1)
            for q in "abc":
                v = d[q] * np.array([0, 1, 1])
                d["l" + q], d["r" + q] = np.linalg.norm(v), float(ang(v))
            if fore:
                d["m1"], d["mu0"] = d["la"], d["ra"]
                d["m2"] = np.linalg.norm((d["b"] + d["c"])[1:])
            else:
                M = dirv(d["ra"], d["la"]) + dirv(d["rc"], d["lc"])
                d["m1"], d["mu0"] = np.linalg.norm(M), float(ang(M))
                d["m2"] = d["lb"]
            d["reach"] = (d["m1"] + d["m2"]) * .9985
            d["up"] = F - s.toe[n]          # from the toe to the fetlock
            s.g[n] = d

    # ---------------------------------------------------------- the whole beast from its orders
    def pose(s, F, dy=0.0, dyf=0.0, dyh=0.0, pitch=0.0, flex=0.0, bend=0.0, roll=0.0, yaw=0.0, x=0.0, z=0.0, feet=None, psi=None, fold=None, legs=None,
             n1=0.0, n2=0.0, hd=0.0, ny=0.0, nr=0.0, ears=0.0, eary=0.0, tail=0.0, tcurl=0.0, tside=0.0, trunk=None, loop=True, plant=None, settle=1.2):
        """angles in degrees, lengths in metres; `dyf`, `dyh` raise shoulders and hips. feet: leg -> toe (F,3)"""
        J, o = s.J, np.zeros(F)

        def f(v):
            return o + v
        zs, zh = J[B["arm_fl"]][2], J[B["arm_hl"]][2]
        dyf, dyh = f(dyf) + f(dy), f(dyh) + f(dy)
        plant = plant or {}
        feet = feet or {}
        for it in range(7):
            p = f(R(1) * f(pitch)) + np.arcsin(np.clip((dyf - dyh) / (zh - zs), -.9, .9))
            y0 = dyh + (dyf - dyh) * (zh - J[B["loin"]][2]) / (zh - zs)
            Rt = ry(R(1) * f(yaw)) @ rx(p) @ rz(R(1) * f(roll))
            M, P = np.zeros((F, NB, 3, 3)), np.zeros((F, NB, 3))
            P[:, 1] = J[1] + np.stack([f(x), y0, f(z)], 1)
            M[:, 1] = Rt

            def hang(b, par, turn):
                P[:, b] = P[:, par] + mv(M[:, par], J[b] - J[par])
                M[:, b] = M[:, par] @ turn if turn is not None else M[:, par]
            hang(0, 1, ry(R(.5) * f(bend)) @ rx(R(1) * f(flex)))
            hang(2, 1, ry(R(-.5) * f(bend)) @ rx(R(-.55) * f(flex)))
            worst = 0.0
            for n in LEGS:
                if n not in feet:
                    continue
                d = s.g[n]
                par = 2 if d["fore"] else 0
                A = P[:, par] + mv(M[:, par], d["A"] - J[par])
                tgt = feet[n] + mv(rx(R(1) * f((psi or {}).get(n, 0.0))), d["up"])
                D = tgt - A
                over = np.sqrt((D ** 2).sum(1)) - d["reach"]
                need = np.where(over > 0, over * 1.02 + .0006, 0.0) * f(plant.get(n, 1.0))
                worst = max(worst, need.max())
                need = np.maximum(smooth(need, settle, loop), need * .75)
                if d["fore"]:
                    dyf = dyf - need
                else:
                    dyh = dyh - need
            if worst < .0012:
                break
        # one thing after the other: the neck after the shoulders, the head after the neck, the tail link by link
        if not loop:
            n2, hd, nr = after(n2, 1.0, loop), after(hd, 1.8, loop), after(nr, 1.4, loop)
            if isinstance(tail, (tuple, list)):
                tail = tuple(after(v, 1.0 + 1.4 * k, loop) for k, v in enumerate(tail))
        # neck and head: told in the world, so that the eyes stay on the horizon while the back goes up and down
        tilt = np.degrees(np.arctan2(M[:, 2, 2, 1], M[:, 2, 1, 1]))
        lateral = ry(R(1) * f(ny) * .4)
        hang(3, 2, lateral @ rx(R(1) * (f(n1) - .45 * tilt)) @ rz(R(1) * f(nr) * .3))
        hang(4, 3, lateral @ rx(R(1) * (f(n2) - .25 * tilt)) @ rz(R(1) * f(nr) * .3))
        hang(5, 4, ry(R(1) * f(ny) * .35) @ rx(R(1) * (f(hd) - .2 * tilt)) @ rz(R(1) * f(nr) * .4))
        for k, b in enumerate((6, 7)):
            sd = -1 if k == 0 else 1
            e = ears[k] if isinstance(ears, (tuple, list)) else ears
            hang(b, 5, ry(R(1) * sd * f(eary)) @ rx(R(1) * f(e)))
        t = tail if isinstance(tail, (tuple, list)) else (tail, 0.0, 0.0)
        ts = tside if isinstance(tside, (tuple, list)) else (tside, f(tside) * .8, f(tside) * .8)
        world = rx(-(p + R(1) * f(flex)))
        M_t = M[:, 0] @ world
        for k in range(3):
            b = 8 + k
            par = 0 if k == 0 else b - 1
            P[:, b] = P[:, par] + mv(M[:, par], J[b] - J[par])
            turn = rz(R(1) * f(ts[k])) @ rx(R(1) * -(f(t[k]) + (f(tcurl) if k else 0)))
            M[:, b] = (M_t if k == 0 else M[:, par]) @ turn
        for n in LEGS:
            s.leg(P, M, n, F, None if feet is None else feet.get(n), f((psi or {}).get(n, 0.0)), f((fold or {}).get(n, 0.0)), (legs or {}).get(n))
        for k in range(4):
            b = 27 + k
            if s.m["kind"] == "elephant":
                tr = trunk[k] if trunk is not None else 0.0
                tx = 0.0
                if isinstance(tr, tuple):
                    tr, tx = tr
                hang(b, 5 if k == 0 else b - 1, rx(R(1) * f(tr)) @ rz(R(1) * f(tx)))
            elif s.m["kind"] == "horse":
                n = LEGS[k]
                par = 2 if k < 2 else 0
                P[:, b] = P[:, par] + mv(M[:, par], J[b] - J[par])
                M[:, b] = M[:, par] @ s.cloth(P, M, n, par, loop)
            else:
                P[:, b], M[:, b] = P[:, 5] + mv(M[:, 5], J[b] - J[5]), M[:, 5]
        return M, P

    def cloth(s, P, M, n, par, loop):
        """a quarter of the long cloth: pushed by the knee, it swings back late"""
        d = s.g[n]
        knee = P[:, B["can_" + n]]
        rel = np.einsum("fji,fj->fi", M[:, par], knee - P[:, par]) - (d["K"] - s.J[par])
        drop = s.J[B["x1"]][1] - d["K"][1]
        a = np.arctan2(-rel[:, 2], drop + 1e-6)
        a = np.where(a > 0, a, a * .45) if d["fore"] else np.where(a < 0, a, a * .45)
        a = smooth(np.clip(a, -.5, .6) * .8, 1.3, loop)
        out = np.maximum(0, rel[:, 0] * d["side"]) / drop + np.abs(a) * .10
        return rz(d["side"] * smooth(out, 1.0, loop)) @ rx(a)

    def leg(s, P, M, n, F, toe, psi, fold, told):
        d = s.g[n]
        J = s.J
        ia, ie, ik, jf = (B[k + n] for k in ("arm_", "fore_", "can_", "foot_"))
        par = 2 if d["fore"] else 0
        A = P[:, par] + mv(M[:, par], d["A"] - J[par])
        P[:, ia] = A
        o = np.zeros(F)
        if told is not None and toe is None:
            # angles told one by one, on top of the trunk: (blade, forearm, cannon, foot), degrees; and a spread
            w = told
            base = M[:, par] @ rz(R(1) * d["side"] * (o + (w[4] if len(w) > 4 else 0.0)))
            r = [R(1) * (o + w[k]) for k in range(4)]
            M[:, ia] = base @ rx(r[0]); M[:, ie] = base @ rx(r[1]); M[:, ik] = base @ rx(r[2]); M[:, jf] = base @ rx(r[3])
        else:
            T_ = toe + mv(rx(R(1) * psi), d["up"])
            D = T_ - A
            side = np.arctan2(D[:, 0], -D[:, 1])
            v = np.stack([o, -np.sqrt(D[:, 0] ** 2 + D[:, 1] ** 2), D[:, 2]], 1)
            r = R(1) * fold
            if d["fore"]:
                w = dirv(d["rb"] + o, d["lb"]) + dirv(d["rc"] - r, d["lc"])
                m2, om = np.linalg.norm(w, axis=1), ang(w)
                m1 = d["m1"]
                L = np.clip(np.linalg.norm(v, axis=1), np.abs(m1 - m2) * 1.02 + .002, (m1 + m2) * .9995)
                b = np.arccos(np.clip((m1 ** 2 + L ** 2 - m2 ** 2) / (2 * m1 * L), -1, 1))
                up = ang(v) - b
                E = dirv(up, m1)
                ra = up - d["mu0"]
                rb = ang(dirv(ang(v), L) - E) - om
                rc = rb - r
            else:
                m1, m2 = d["m1"], d["m2"]
                L = np.clip(np.linalg.norm(v, axis=1), np.abs(m1 - m2) * 1.02 + .002, (m1 + m2) * .9995)
                b = np.arccos(np.clip((m1 ** 2 + L ** 2 - m2 ** 2) / (2 * m1 * L), -1, 1))
                up = ang(v) + b
                ra = up - d["mu0"]
                rb = ang(dirv(ang(v), L) - dirv(up, m1)) - d["rb"]
                rc = ra
            roll = rz(side)
            M[:, ia], M[:, ie], M[:, ik] = roll @ rx(ra), roll @ rx(rb), roll @ rx(rc)
            M[:, jf] = rx(R(1) * psi)
        P[:, ie] = A + mv(M[:, ia], d["a"])
        P[:, ik] = P[:, ie] + mv(M[:, ie], d["b"])
        P[:, jf] = P[:, ik] + mv(M[:, ik], d["c"])

    # ---------------------------------------------------------- steps
    def gait(s, name, F):
        g, h, man = s.man[name], s.h, s.man
        t = np.arange(F) / F
        lam, duty = g["lam"] * h, g["duty"]
        feet, psi, fold = {}, {}, {}
        fast = {"walk": 0, "trot": 1, "gallop": 2}[name]
        hoof = man["strike"] in ("rear", "gore")
        for i, n in enumerate(LEGS):
            d = s.g[n]
            u = (t - g["beat"][i]) % 1.0
            half = lam * duty / 2
            on = u < duty
            q = np.clip((u - duty) / (1 - duty), 0, 1)
            v = lam * (1 - duty) * (.55 if fast < 2 else .45)
            h00, h10, h01, h11 = 2 * q ** 3 - 3 * q ** 2 + 1, q ** 3 - 2 * q ** 2 + q, -2 * q ** 3 + 3 * q ** 2, q ** 3 - q ** 2
            fwd = np.where(on, half - lam * u, -half * h00 - v * h10 + half * h01 - v * h11)
            if d["fore"]:
                centre = .02 * h if fast < 2 else .05 * h
                peak = q ** .85
                lift = g["lift"][0]
            else:
                centre = -.03 * h if fast < 2 else .06 * h
                peak = q ** .75
                lift = g["lift"][1]
            y = np.where(on, 0, lift * h * np.sin(math.pi * peak) ** 1.35)
            c = s.toe[n].copy()
            c[0] *= [.82, .70, .62][fast] if man["strike"] != "trunk" else .9
            feet[n] = np.stack([c[0] + 0 * t, y, c[2] - centre - fwd], 1)
            sink = (7 if hoof else 4) * (1 + .5 * fast) * np.sin(math.pi * np.clip(u / duty, 0, 1))
            off = -(34 if hoof else 46) * ss(duty * .74, duty, u) * (u < duty)
            curl = [58, 74, 86][fast] if man["strike"] != "trunk" else 24
            sw = -(34 if hoof else 46) * (1 - ss(0, .3, q)) - curl * np.sin(math.pi * np.clip(q * 1.12, 0, 1)) ** 1.2 + 9 * ss(.80, .97, q) * (1 - ss(.985, 1.0, q))
            a = np.where(on, sink + off, sw)
            if man["strike"] == "trunk":
                a = a * .3
            psi[n] = smooth(a, .6 * F / 24, True)
            fold[n] = np.where(on, 0, g["fold"] * np.sin(math.pi * np.clip(q, 0, 1) ** .82) ** 1.15) if d["fore"] else 0 * t
        w = PI2 * t
        bh = g["bob"] * h
        base = -(.012 + man["crouch"]) * h
        if fast == 0:
            # shoulders and hips each rise over their own standing leg
            tf, th = g["beat"][0] + duty / 2, g["beat"][2] + duty / 2
            dyf, dyh = base + bh * np.cos(2 * (w - PI2 * tf)), base + bh * np.cos(2 * (w - PI2 * th))
            pitch = 0 * t
            nod = g["nod"] * np.cos(2 * (w - PI2 * (tf + .08)))      # highest as he passes over the foreleg, lowest with the forelegs apart
        elif fast == 1:
            tm = duty / 2
            dyf = dyh = base - bh * np.cos(2 * (w - PI2 * tm)) - bh * .3
            pitch = g["pitch"] * np.cos(2 * w)
            nod = g["nod"] * np.cos(2 * (w - PI2 * .1))
            if man["strike"] == "trunk":
                nod = g["nod"] * np.cos(2 * w)
        else:
            # lowest over the feet, highest when all four have left the ground
            air = (max(g["beat"][:2]) + duty + 1) / 2
            tm = air - .5
            dyf = dyh = base - bh * (np.cos(w - PI2 * tm) + .22 * np.cos(2 * (w - PI2 * tm)))
            pitch = g["pitch"] * (np.cos(w - PI2 * .07) + .12 * np.cos(2 * (w - PI2 * .07)))
            # the head goes out and down as the forelegs strike, and comes up as the hind ones do
            nod = g["nod"] * np.cos(w - PI2 * .06)
            if man["strike"] == "trunk":
                pitch = 0 * t
                nod = g["nod"] * np.cos(2 * w)
                dyf = dyh = base + bh * np.cos(2 * (w - PI2 * (g["beat"][0] + duty / 2)))
        flex = g["flex"] * (np.cos(w - PI2 * (max(g["beat"][:2]) + duty + 1.04) / 2) if fast == 2 else np.cos(2 * w))
        side = np.cos(w - PI2 * (g["beat"][2] + duty * .5))
        bend, roll = g["bend"] * np.cos(w - PI2 * g["beat"][2]), -g["roll"] * side
        lead = man["neck"][name]
        n1, n2, hd = lead * .8 + nod * .6, lead * .3 + nod * .3, -lead * .75 - nod * .55
        tl = man["tail"][name]
        sway = PI2 * (2 if fast == 0 else 1)
        lag = [tl + (3 + 5 * (fast == 2)) * np.cos(w * (1 if fast == 2 else 2) - 1.0), tl * .25 + (4 + 6 * fast) * np.cos(w * (1 if fast == 2 else 2) - 1.9), -tl * .2 + (5 + 6 * fast) * np.cos(w * (1 if fast == 2 else 2) - 2.8)]
        ts = [q * man["swish"] * np.sin(w - k) for k, q in enumerate((6, 8, 9))]
        ear = [0, -8, -34][fast] if man["strike"] != "trunk" else 0
        trunk = None
        if man["strike"] == "trunk":
            trunk = [(6 * np.sin(w * 2 - .6 * k) + 3 * fast, 5 * np.sin(w - .5 * k)) for k in range(4)]
        M, P = s.pose(F, dyf=dyf, dyh=dyh, pitch=pitch, flex=flex, bend=bend, roll=roll, feet=feet, psi=psi, fold=fold, n1=n1, n2=n2, hd=hd,
                      nr=0, ears=(-ear * -1 + 5 * np.cos(2 * w), -ear * -1 + 5 * np.cos(2 * w + .6)), eary=10 * np.sin(w * 2) if man["strike"] == "trunk" else 0,
                      tail=lag, tside=ts, trunk=trunk, plant={n: np.where(((t - g["beat"][i]) % 1.0) < duty, 1.0, .35) for i, n in enumerate(LEGS)})
        return M, P, g["secs"]

    # ---------------------------------------------------------- in his place
    def stood(s, F, **k):
        """feet where they stand"""
        o = np.zeros((F, 3))
        feet = {n: s.toe[n] + o for n in LEGS}
        feet.update(k.pop("feet", {}))
        return s.pose(F, feet=feet, **k)

    def quiet(s, F, seed, lively=1.0):
        """breath, a shift of weight, ears and tail that never keep quite still"""
        t = np.arange(F) / F
        w = PI2 * t
        r = np.random.RandomState(seed + len(s.m["kind"]) * 7)
        h = s.h
        ears = []
        for k in range(2):
            e = 6 * np.sin(w * 2 + k)
            for q in range(3):
                e = e - 38 * bell(t, r.rand(), .035)
            ears.append(e)
        sw = s.man["swish"]
        flick = bell(t, r.rand(), .13) - bell(t, r.rand(), .13)
        big = 26 * sw * flick
        ts = [6 * sw * np.sin(w - .4) + big * .5, 8 * sw * np.sin(w - 1.1) + np.roll(big, max(1, F // 28)), 8 * sw * np.sin(w - 1.9) + np.roll(big, max(2, F // 14)) * 1.2]
        shift = np.sin(w + .4)
        return dict(dy=-(.010 + s.man["crouch"] * .6) * h + .004 * h * np.sin(w * 3), x=.022 * h * shift * lively, roll=1.6 * shift * lively, bend=1.5 * np.sin(w - .5) * lively,
                    ears=tuple(ears), tside=ts, tail=(2.0 + 2 * np.sin(w * 2), 2 * np.sin(w * 2 - .8), 2 * np.sin(w * 2 - 1.6)))

    def tired(s, F, n, a, b):
        """a hind leg let go: the toe on the ground, the knee forward, between a and b of the loop"""
        t = np.arange(F) / F
        k = ss(a, a + .10, t) * (1 - ss(b - .10, b, t))
        up = np.sin(math.pi * np.clip((t - a) / .10, 0, 1)) + np.sin(math.pi * np.clip((t - b + .10) / .10, 0, 1))
        foot = s.toe[n] + np.stack([0 * t, .035 * s.h * up, -.10 * s.h * k], 1)
        return foot, -36 * k - 24 * up * .5, k

    def stand(s, F):
        t = np.arange(F) / F
        w = PI2 * t
        q = s.quiet(F, 1)
        look = 14 * np.sin(w) + 8 * np.sin(2 * w + .7)
        feet, psi = {}, {}
        k = 0 * t
        if s.man["strike"] in ("rear", "gore"):
            feet["hr"], psi["hr"], k = s.tired(F, "hr", .18, .82)
        q["roll"] = q["roll"] + 3.0 * k
        q["dyh"] = -.018 * s.h * k
        nk = s.man["neck"]["walk"] * .5
        tr = None
        if s.man["strike"] == "trunk":
            tr = [(5 * np.sin(w * 2 - .7 * j) + (0, 0, 8, 22)[j], 9 * np.sin(w - .6 * j)) for j in range(4)]
            q["eary"] = 16 * np.sin(w * 3) + 8
        return s.stood(F, feet=feet, psi=psi, n1=nk + 3 * np.sin(w * 2) - 4 * k, n2=2 * np.sin(w * 2 - .5) - 3 * k, hd=-nk * .6 - 2 * np.sin(w * 2 - 1) + 4 * k, ny=look, trunk=tr, **q) + (F / 9.0,)

    def look(s, F):
        """head up: he looks to one side, then to the other; the horse tosses his head and paws the ground"""
        t = np.arange(F) / F
        w = PI2 * t
        q = s.quiet(F, 2)
        turn = 52 * (ss(.04, .14, t) - ss(.34, .46, t)) - 48 * (ss(.52, .62, t) - ss(.86, .97, t))
        alert = bell(t, .25, .25) + bell(t, .74, .25)
        up = 9 * alert
        feet, psi, fold = {}, {}, {}
        toss = 0 * t
        strike = s.man["strike"]
        if strike == "rear":
            toss = 20 * np.sin(PI2 * 3 * (t - .40)) * bell(t, .49, .09)
            n = "fl"
            c = np.zeros((F, 3))
            fo, ps = 0 * t, 0 * t
            for at in (.60, .70, .80):
                k = np.clip((t - at) / .10, 0, 1)
                c[:, 1] += .20 * s.h * np.sin(math.pi * np.clip(k * 1.5, 0, 1)) ** 1.3
                c[:, 2] += -.26 * s.h * np.sin(math.pi * k) + .0
                fo += 52 * np.sin(math.pi * np.clip(k * 1.4, 0, 1))
                ps += -34 * np.sin(math.pi * np.clip(k * 1.3, 0, 1))
            feet[n], fold[n], psi[n] = s.toe[n] + c, fo, ps
        tr = None
        if strike == "trunk":
            # up goes the trunk to taste the wind
            k = bell(t, .5, .34)
            tr = [(a * k + 4 * np.sin(w * 2 - j), 0.0) for j, a in enumerate((38, 52, 40, 30))]
            q["eary"] = 42 * bell(t, .5, .38) + 6 * np.sin(w * 3)
        q["ears"] = tuple(e * (1 - .8 * alert) + 10 * alert for e in q["ears"])
        return s.stood(F, feet=feet, psi=psi, fold=fold, n1=up * .5 + toss * .5, n2=up * .5 + toss * .4, hd=-up * .5 + toss * .6, ny=turn, nr=0, trunk=tr, plant={"fl": 1.0 - (fold.get("fl", 0 * t) > 4)}, **q) + (F / 9.0,)

    def reach_down(s, low, lean, headpitch):
        """angles of the neck that bring the muzzle to `low` metres from the ground, the shoulders lowered by `lean`"""
        from scipy.optimize import minimize
        J = s.J
        mz = np.array(s.m["muzzle"], float)
        face0 = math.degrees(ang(mz - J[B["head"]]))

        def end(a):
            Mx, Px = [rx(R(q)) for q in (a[0], a[0] + a[1], a[0] + a[1] + a[2])], None
            p = J[B["neck1"]] - np.array([0, lean, 0])
            p = p + Mx[0] @ (J[B["neck2"]] - J[B["neck1"]])
            p = p + Mx[1] @ (J[B["head"]] - J[B["neck2"]])
            return p + Mx[2] @ (mz - J[B["head"]]), a[0] + a[1] + a[2]

        def cost(a):
            p, tot = end(a)
            return 900 * (p[1] - low) ** 2 / s.h ** 2 + ((face0 + tot - headpitch) / 60) ** 2 + (a[0] / 90) ** 2 * .25 + (a[1] / 60) ** 2 * .3 + (a[2] / 80) ** 2 * .2 + 9 * max(0, -a[0] - 105) ** 2 / 900 + 9 * max(0, abs(a[1]) - 60) ** 2 / 900 + 9 * max(0, abs(a[2]) - 75) ** 2 / 900
        best = min((minimize(cost, g, method="Nelder-Mead", options=dict(maxiter=900, xatol=.05, fatol=1e-6)) for g in ((-60, -15, 10), (-80, 10, 30), (-40, -30, -10))), key=lambda q: q.fun)
        return best.x, end(best.x)[0]

    def graze(s, F):
        t = np.arange(F) / F
        w = PI2 * t
        q = s.quiet(F, 3, .6)
        h = s.h
        strike = s.man["strike"]
        feet, psi = {}, {}
        if strike == "trunk":
            # he gathers grass with the trunk and carries it to his mouth
            k = ss(.38, .52, t) * (1 - ss(.78, .92, t))
            pull = np.sin(w * 6) * (1 - k) * 4
            tr = [(lerp(a, b, k) + pull, lerp(6, 0, k) * np.sin(w * 2 - j)) for j, (a, b) in enumerate(((-4, -22), (2, -58), (12, -70), (34, -52)))]
            q["eary"] = 14 * np.sin(w * 3) + 6
            return s.stood(F, n1=-5 + 3 * k, hd=-3 + 7 * k, ny=8 * np.sin(w), trunk=tr, **q) + (F / 9.0,)
        eats = strike in ("rear", "gore")
        need = 0.0
        for lean in np.arange(0, .19, .02) * h:
            a, end = s.reach_down(.03 * h if eats else .07 * h, lean, 14 if eats else 38)
            need = lean
            if end[1] < (.075 if eats else .11) * h:
                break
        # one forefoot ahead and one behind, wider as he must go lower
        st = .10 + need / h * 1.3
        k = {"fl": -1, "fr": 1}
        for n in k:
            feet[n] = s.toe[n] + np.array([(.25 * need) * (-1 if n == "fl" else 1), 0, k[n] * st * h]) * np.ones((F, 3))
            psi[n] = (-16 if n == "fr" else 5) * min(1.0, st / .16)
        chew = 3.2 * np.sin(w * 12) * (.6 + .4 * np.sin(w * 2))
        lift = 9 * bell(t, .55, .10) if eats else 16 * bell(t, .45, .16)
        q["dyf"] = -need
        turn = 10 * np.sin(w) + 5 * np.sin(2 * w + 1)
        return s.stood(F, feet=feet, psi=psi, n1=a[0] + lift, n2=a[1] + .4 * chew, hd=a[2] - chew - lift * .4, ny=turn, **q) + (F / 9.0,)

    def rest(s, F):
        """on the ground, legs folded under him, the head up"""
        t = np.arange(F) / F
        w = PI2 * t
        q = s.quiet(F, 4, .0)
        h, m = s.h, s.m
        q["dy"] = -(m["belly"] - .045 * h) + .004 * h * np.sin(w * 2)
        cat = s.man["strike"] in ("pounce", "swipe")
        legs = {}
        for n in LEGS:
            d = s.g[n]
            room = d["A"][1] - (m["belly"] - .045 * h)      # how high the shoulder is now
            if d["fore"]:
                drop = d["la"] * .97 if cat else d["la"] * .80
                a = math.acos(min(1, max(-1, min(room - .09 * h, drop) / d["la"])))
                if cat:
                    # like a sphinx: elbows down, forearms and paws flat ahead
                    legs[n] = (-math.degrees(a) - math.degrees(d["ra"]), 84 - math.degrees(d["rb"]), 88 - math.degrees(d["rc"]), 78, 3)
                else:
                    legs[n] = (-math.degrees(a) - math.degrees(d["ra"]), 82 - math.degrees(d["rb"]), -84 - math.degrees(d["rc"]), -92, 5)
            else:
                a = math.acos(min(1, max(-1, (room - .12 * h) / d["la"])))
                legs[n] = (min(74, math.degrees(a)) - math.degrees(d["ra"]), -74 - math.degrees(d["rb"]), 82 - math.degrees(d["rc"]), 74, 14)
        look = 24 * np.sin(w) + 12 * np.sin(2 * w + .5)
        tl = [6, 22, 26] if not cat else [10, 34, 34]
        q["tail"] = tuple(k + 2 * np.sin(w * 2 - j) for j, k in enumerate(tl))
        q["tside"] = [v + c for v, c in zip(q["tside"], (12, 16, 14))]
        tr = [(4 * np.sin(w * 2 - j) + v, 0.0) for j, v in enumerate((14, 30, 38, 34))] if s.man["strike"] == "trunk" else None
        doze = 7 * bell(t, .7, .25)
        return s.pose(F, legs=legs, n1=4 - doze + 2 * np.sin(w * 2), n2=-doze * .5, hd=-2 - doze * .4, ny=look, trunk=tr, **q) + (F / 7.0,)

    # ---------------------------------------------------------- deeds
    def strike(s, F):
        u = np.arange(F) / (F - 1)
        h = s.h
        way = s.man["strike"]
        o = np.zeros(F)
        zero = np.zeros((F, 3))
        feet, psi, fold = {n: s.toe[n] + zero for n in LEGS}, {n: o for n in LEGS}, {n: o for n in LEGS}
        J = s.J
        if way in ("rear", "trunk"):
            # half a rear: he gathers himself on his haunches and strikes out, he does not stand up at every blow
            top = 21 if way == "rear" else 13
            a = keys(u, [(0, 0), (.08, -3), (.30, top), (.44, top * .92), (.70, 0), (.78, -3), (1, 0)])
            # he goes up over his hind feet: the hips sit down and back, the shoulders fly
            piv = J[B["arm_hl"]]
            loin = J[B["loin"]] - piv
            sit = np.clip(a / (34 if way == "trunk" else 24), 0, 1)
            dz = .13 * h * sit
            hy = -.10 * h * sit
            r = R(1) * a
            y = piv[1] + hy + loin[1] * np.cos(r) - loin[2] * np.sin(r)
            z = piv[2] + dz + loin[1] * np.sin(r) + loin[2] * np.cos(r)
            for k, n in enumerate(("fl", "fr")):
                up = ss(.10 + .03 * k, .22, u) * (1 - ss(.60, .72 - .03 * k, u))
                paw = np.sin(PI2 * (u * 3.2 + .5 * k)) * up
                S = np.stack([o, y - J[B["loin"]][1], z - J[B["loin"]][2]], 1)
                air = np.stack([o + s.toe[n][0] * .85, h * (.66 + .72 * np.sin(r)) * (.62 if way == "rear" else 1) + .10 * h * paw, s.toe[n][2] - .20 * h - .12 * h * paw], 1)
                land = s.toe[n] + np.stack([o, o, o], 1)
                feet[n] = land * (1 - up)[:, None] + air * up[:, None]
                fold[n] = up * (74 + 26 * paw) if way == "rear" else up * 40
                psi[n] = -up * 52
            for n in ("hl", "hr"):
                feet[n] = s.toe[n] + np.stack([o, o, .05 * h * sit * (1 if n == "hl" else -.4)], 1)
            tr = [(k * ss(.04, .30, u) * (1 - ss(.62, .95, u)), 0.0) for k in (46, 60, 34, -26)] if way == "trunk" else None
            up = np.clip(a / top, -.2, 1)
            M, P = s.pose(F, dy=y - J[B["loin"]][1] - (0), z=z - J[B["loin"]][2], pitch=a, feet=feet, psi=psi, fold=fold, loop=False, plant={"fl": 0 * u, "fr": 0 * u, "hl": 0 * u, "hr": 0 * u},
                          n1=-16 * up, n2=-14 * up, hd=-18 * up + 6 * np.sin(PI2 * u * 2) * up, ears=-40 * up, eary=30 * up if way == "trunk" else 0, tail=(26 * up, 14 * up, 6 * up), trunk=tr, flex=6 * up)
            return M, P, -1.2
        if way == "gore":
            low = keys(u, [(0, 0), (.16, 1), (.24, 1), (.36, -.55), (.52, -.35), (1, 0)])
            go = keys(u, [(0, 0), (.16, -.10), (.34, .26), (.55, .20), (1, 0)]) * h
            dip = keys(u, [(0, 0), (.16, .10), (.36, -.02), (1, 0)]) * h
            for n in ("fl", "fr"):
                k = ss(.16, .32, u) * (1 - ss(.66, .92, u))
                hop = np.sin(math.pi * np.clip((u - .16) / .16, 0, 1)) + np.sin(math.pi * np.clip((u - .68) / .22, 0, 1))
                feet[n] = s.toe[n] + np.stack([o, .09 * h * hop, -.24 * h * k], 1)
                fold[n] = 40 * hop
                psi[n] = -26 * hop
            M, P = s.pose(F, dyf=-dip, dyh=-dip * .3, z=-go, feet=feet, psi=psi, fold=fold, loop=False, settle=.8,
                          n1=-34 * np.clip(low, 0, 1) - 26 * np.clip(low, -1, 0), n2=-14 * np.clip(low, 0, 1) - 12 * np.clip(low, -1, 0), hd=-16 * np.clip(low, 0, 1) - 44 * np.clip(low, -1, 0),
                          nr=-20 * np.clip(low, -1, 0), ears=-20 * np.abs(low), tail=(24 * np.abs(low), 10 * np.abs(low), 0))
            return M, P, -1.0
        if way == "swipe":
            a = keys(u, [(0, 0), (.24, 56), (.50, 52), (.80, 0), (1, 0)])
            piv = J[B["arm_hl"]]
            loin = J[B["loin"]] - piv
            sit = a / 56
            r = R(1) * a
            y = piv[1] - .06 * h * sit + loin[1] * np.cos(r) - loin[2] * np.sin(r)
            z = piv[2] + .20 * h * sit + loin[1] * np.sin(r) + loin[2] * np.cos(r)
            for k, n in enumerate(("fl", "fr")):
                up = ss(.08, .22, u) * (1 - ss(.70, .82, u))
                hit = bell(u, .34 + .16 * k, .10)
                sx = s.g[n]["side"]
                air = np.stack([sx * (.30 - .42 * hit) * h * .6, h * (1.05 + .85 * np.sin(r)) - .25 * h * hit, s.toe[n][2] + .28 * h * sit - .42 * h * hit], 1)
                feet[n] = s.toe[n] * (1 - up)[:, None] + air * up[:, None]
                fold[n], psi[n] = 34 * up * (1 - hit), -46 * up * (1 - hit) + 20 * hit
            M, P = s.pose(F, dy=y - J[B["loin"]][1], z=z - J[B["loin"]][2], pitch=a, feet=feet, psi=psi, fold=fold, loop=False, plant={n: 0 * u for n in LEGS}, n1=-26 * sit, n2=-16 * sit, hd=-10 * sit + 8 * np.sin(PI2 * u * 3) * sit, ears=-30 * sit)
            return M, P, -1.6
        # the cat: down on his haunches, then the leap, claws first
        lowr = keys(u, [(0, 0), (.20, 1), (.26, 1), (.34, 0), (1, 0)])
        go = keys(u, [(0, 0), (.20, -.14), (.40, .62), (.58, .60), (1, 0)]) * h
        a = keys(u, [(0, 0), (.20, -3), (.34, 26), (.50, 4), (1, 0)])
        fly = keys(u, [(0, 0), (.24, 0), (.38, .26), (.52, 0), (1, 0)]) * h
        for k, n in enumerate(("fl", "fr")):
            up = ss(.22, .32, u) * (1 - ss(.48, .56, u))
            back = np.sin(math.pi * np.clip((u - .66 - .08 * k) / .20, 0, 1))
            at = go * ss(.24, .36, u)
            feet[n] = s.toe[n] + np.stack([o, up * .85 * h + back * .10 * h, -at - up * .42 * h], 1)
            fold[n], psi[n] = 30 * up + 34 * back, 26 * up - 30 * back
        for k, n in enumerate(("hl", "hr")):
            up = ss(.30, .38, u) * (1 - ss(.50, .58, u))
            back = np.sin(math.pi * np.clip((u - .72 - .08 * k) / .20, 0, 1))
            at = go * ss(.32, .54, u)
            feet[n] = s.toe[n] + np.stack([o, up * .16 * h + back * .08 * h, -at + up * .28 * h], 1)
            psi[n] = -50 * up - 24 * back
        M, P = s.pose(F, dy=-lowr * .30 * h + fly, z=-go, pitch=a, flex=14 * lowr - 16 * bell(u, .38, .12), feet=feet, psi=psi, fold=fold, loop=False, settle=.7, plant={n: 1.0 * ((u < .3) | (u > .55)) for n in LEGS},
                      n1=-8 * lowr + 6 * bell(u, .38, .14), hd=6 * lowr, ears=-34 * bell(u, .36, .30), tail=(20 + 26 * bell(u, .4, .3) - 20, 14 * bell(u, .4, .3), 10 * bell(u, .3, .3)), tside=[14 * np.sin(PI2 * u * 2) * (1 - u), 18 * np.sin(PI2 * u * 2 - .8) * (1 - u), 18 * np.sin(PI2 * u * 2 - 1.6) * (1 - u)])
        return M, P, -1.1

    def flinch(s, F):
        u = np.arange(F) / (F - 1)
        k = keys(u, [(0, 0), (.22, 1), (.5, .45), (1, 0)])
        h = s.h
        o = 0 * u
        feet = {n: s.toe[n] + np.stack([o, .07 * h * np.sin(math.pi * np.clip((u - .1 - .12 * i) / .4, 0, 1)), .08 * h * k], 1) for i, n in enumerate(("fr", "hl"))}
        return s.stood(F, feet=feet, fold={"fr": 34 * np.sin(math.pi * np.clip((u - .1) / .4, 0, 1))}, dy=-.045 * h * k, z=.07 * h * k, pitch=4 * k, roll=5 * k, bend=7 * k, n1=16 * k, n2=8 * k, hd=-10 * k, ny=26 * k, nr=10 * k, ears=-44 * k, tail=(20 * k, 10 * k, 0),
                       trunk=[(18 * k, 0.0)] * 4 if s.man["strike"] == "trunk" else None, loop=False, settle=.7) + (-.6,)

    def stumble(s, F):
        """down on his knees, and up again"""
        u = np.arange(F) / (F - 1)
        h = s.h
        o = 0 * u
        k = keys(u, [(0, 0), (.20, 1), (.46, 1), (.80, 0), (1, 0)])
        feet, psi, fold = {}, {}, {}
        A = s.g["fl"]
        kneel = A["A"][1] - (A["la"] * .86 + .055 * h) if s.man["strike"] != "trunk" else .16 * h
        kneel = min(kneel, .46 * h)
        legs = {}
        for i, n in enumerate(("fl", "fr")):
            q = keys(u, [(0, 0), (.18, 1), (.46 + .10 * i, 1), (.66 + .10 * i, 0), (1, 0)])
            back = .34 * h * q
            feet[n] = s.toe[n] + np.stack([o, .05 * h * q + .10 * h * np.sin(math.pi * np.clip((u - .46 - .1 * i) / .2, 0, 1)), back], 1)
            fold[n], psi[n] = 88 * q, -84 * q
        M, P = s.pose(F, dyf=-kneel * k, dyh=-.05 * h * k, feet=feet | {n: s.toe[n] + np.zeros((F, 3)) for n in ("hl", "hr")}, psi=psi, fold=fold, loop=False, plant={"fl": 1 - k, "fr": 1 - k},
                      n1=18 * k, n2=8 * k, hd=-22 * k + 14 * bell(u, .7, .16), nr=8 * k, ears=-40 * k, tail=(26 * k, 12 * k, 0), trunk=[(24 * k, 0.0)] * 4 if s.man["strike"] == "trunk" else None)
        return M, P, -1.8

    def death(s, F, way):
        """the legs give way, then stretch as he goes over; the game rolls him onto his flank meanwhile"""
        u = np.arange(F) / (F - 1)
        k = ss(.0, .42, u)
        e = ss(.35, .95, u)
        sg = 1 if way == 0 else -1
        legs = {}
        for i, n in enumerate(LEGS):
            d = s.g[n]
            low = (d["side"] == sg)
            q = [(26, 6), (14, 20), (10, 16), (22, 4)][i]
            a, b = q if way == 0 else q[::-1]
            if d["fore"]:
                f = (24 * k * (1 - e) + a * e, 62 * k * (1 - e) + (a + 12) * e, -58 * k * (1 - .55 * e) + b * e, -70 * k * (1 - .4 * e), (2 if low else -8) * e)
            else:
                f = (42 * k * (1 - e) + (a - 10) * e, -26 * k * (1 - e) - (6 + b) * e, 38 * k * (1 - e) + (4 - b) * e, -46 * k * (1 - .3 * e), (2 if low else -8) * e)
            legs[n] = f
        drop = .30 * s.h * np.sin(math.pi * np.clip(u / .9, 0, 1)) ** .8 * (1 - .6 * e)
        lift = keys(u, [(0, 0), (.22, 1), (.62, .3), (.74, -.25), (.86, .06), (1, 0)])
        return s.pose(F, legs=legs, dy=-drop, bend=(10 * k - 4 * e) * sg, flex=6 * k, n1=16 * lift - 10 * e, n2=10 * lift - 6 * e, hd=-14 * lift + 8 * e, ny=22 * lift * sg, nr=sg * -10 * e, ears=-30 * k,
                      tail=(30 * lift + 8 * e, 10 * lift, 0), trunk=[(20 * lift + 6 * e, 0.0)] * 4 if s.man["strike"] == "trunk" else None, loop=False) + (-1.0,)

    def all(s, frames):
        out = []
        for k, n in enumerate(SLOTS):
            F = frames[k]
            if n in ("walk", "trot", "gallop"):
                r = s.gait(n, F)
            elif n.startswith("death"):
                r = s.death(F, 0 if n.endswith("a") else 1)
            else:
                r = getattr(s, n)(F)
            assert np.isfinite(r[0]).all() and np.isfinite(r[1]).all(), (s.m["kind"], n)
            out.append(r)
        return out


def lerp(a, b, t):
    return a + (b - a) * t
