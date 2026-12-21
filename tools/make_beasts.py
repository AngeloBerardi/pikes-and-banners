"""Sculpts the wild beasts and the exotic mounts with Blender: each is one welded, smoothed skin
(as the horse), painted point by point (pale bellies, dark muzzles, stripes, dapples), with horns,
hooves, eyes and ears set on top, and a rig for the walk.

Needs the `bpy` package. Run, then pack for Godot:
    python tools/make_beasts.py /tmp/beasts.bin [kind ...]
    godot --headless --path . --script res://tools/pack_models.gd -- /tmp/beasts.bin res://assets/models/beasts.res

A beast is told by its silhouette: `top`, `belly` and `wide` give the back line, the belly line and
the half width at seven stations from the rump (z = +L) to the chest (z = -L); then the legs, the
neck, the head. The game's axes: Y up, it faces -Z. Limbs as for the horse: 1 fore left, 2 fore
right, 3 hind left, 4 hind right, 5 neck and head, 6 tail, 7 body. The pivots of hips and neck go
in the header; beast_anim in shaders/soldier_anim.gdshaderinc reads them from UV.
Alpha: the hairy material of shaders/matter.gdshaderinc in the final colours (below one half).
"""
import json
import math
import random
import struct
import sys

sys.path.insert(0, __file__.rsplit("/", 1)[0])
from make_horse import Mesh, add, catmull, mul, norm, raw, smooth, sub, weld  # noqa: E402

FUR = 0.502 - 6 * 4 / 255.0
SKIN = 0.502 - 4 * 4 / 255.0
BONE = 0.502


def mix(a, b, t):
    t = min(1.0, max(0.0, t))
    return tuple(a[k] + (b[k] - a[k]) * t for k in range(3))


def rgba(c, a=FUR):
    return (min(1, max(0, c[0])), min(1, max(0, c[1])), min(1, max(0, c[2])), a)


def wob(p, f, s=0.0):
    return math.sin(p[0] * f * 1.3 + s) * math.sin(p[1] * f + s * 2.1) * math.sin(p[2] * f * 0.9 + s * 0.7)


STATIONS = [1.0, 0.72, 0.34, 0.0, -0.36, -0.70, -1.0]

# H: height of the hip joint; leg: radius of the cannon bone; hoof or paw
KINDS = {
    "deer": dict(L=.56, top=[.98, 1.06, 1.02, .99, 1.01, 1.05, .98], belly=[.80, .66, .64, .61, .58, .60, .74], wide=[.07, .155, .155, .165, .165, .15, .08],
        hip=.80, fx=.095, leg=.026, neck=[(.92, -.44, .10, .17), (1.10, -.60, .075, .125), (1.32, -.71, .062, .092)],
        head=[(1.40, -.72, .068, .072), (1.38, -.81, .062, .066), (1.325, -.92, .040, .044), (1.285, -1.0, .030, .032)], ear=.15, horns="antlers",
        col=(.56, .33, .16), low=(.86, .74, .56), legc=(.42, .26, .14), nose=(.10, .07, .06), tail=.13, rump=(.93, .88, .76), spots=0),
    "elk": dict(L=.85, top=[1.42, 1.56, 1.56, 1.58, 1.68, 1.78, 1.58], belly=[1.16, 1.0, .96, .92, .88, .90, 1.10], wide=[.12, .24, .245, .26, .27, .235, .13],
        hip=1.22, fx=.15, leg=.042, neck=[(1.50, -.68, .16, .29), (1.62, -.90, .135, .21), (1.74, -1.06, .115, .16)],
        head=[(1.80, -1.08, .11, .12), (1.74, -1.22, .10, .115), (1.60, -1.42, .078, .092), (1.48, -1.58, .078, .088), (1.44, -1.64, .05, .055)], ear=.21, horns="palmate",
        col=(.27, .18, .115), low=(.36, .27, .19), legc=(.58, .50, .40), nose=(.16, .12, .10), tail=.10, dewlap=1),
    "reindeer": dict(L=.60, top=[1.0, 1.08, 1.04, 1.02, 1.06, 1.12, 1.0], belly=[.82, .68, .62, .58, .56, .56, .72], wide=[.09, .185, .19, .205, .20, .17, .10],
        hip=.80, fx=.11, leg=.032, neck=[(.94, -.48, .13, .22), (1.02, -.68, .12, .18), (1.12, -.82, .088, .115)],
        head=[(1.19, -.84, .080, .086), (1.15, -.94, .072, .080), (1.07, -1.08, .054, .060), (1.01, -1.17, .046, .050)], ear=.12, horns="antlers",
        col=(.42, .34, .27), low=(.80, .77, .71), legc=(.28, .22, .18), nose=(.16, .13, .12), tail=.12, rump=(.92, .90, .86), ruff=(.90, .88, .83)),
    "gazelle": dict(L=.40, top=[.74, .80, .77, .75, .76, .79, .74], belly=[.62, .53, .52, .50, .47, .48, .58], wide=[.05, .108, .108, .115, .115, .10, .055],
        hip=.64, fx=.066, leg=.017, neck=[(.70, -.32, .065, .115), (.86, -.43, .050, .080), (1.04, -.50, .040, .060)],
        head=[(1.11, -.51, .049, .052), (1.09, -.58, .043, .047), (1.045, -.665, .028, .031), (1.015, -.715, .021, .023)], ear=.11, horns="lyre",
        col=(.80, .54, .25), low=(.97, .94, .87), legc=(.80, .60, .34), nose=(.14, .09, .08), tail=.12, rump=(.97, .94, .88), flank=(.17, .10, .06)),
    "goat": dict(L=.40, top=[.62, .70, .69, .68, .69, .72, .66], belly=[.50, .40, .36, .33, .33, .36, .46], wide=[.07, .135, .145, .155, .145, .125, .075],
        hip=.50, fx=.078, leg=.024, neck=[(.60, -.30, .085, .135), (.73, -.41, .066, .095), (.85, -.47, .055, .072)],
        head=[(.905, -.48, .060, .063), (.875, -.55, .054, .060), (.80, -.645, .038, .042), (.765, -.695, .030, .031)], ear=.10, horns="curved",
        col=(.80, .74, .64), low=(.90, .87, .80), legc=(.38, .28, .20), nose=(.30, .22, .20), tail=.09, beard=1, saddle=(.40, .26, .16)),
    "sheep": dict(L=.42, top=[.70, .80, .81, .81, .81, .80, .70], belly=[.48, .36, .31, .29, .30, .34, .46], wide=[.12, .20, .22, .235, .225, .19, .11],
        hip=.42, fx=.095, leg=.024, neck=[(.62, -.34, .125, .155), (.70, -.44, .10, .115)],
        head=[(.775, -.47, .066, .070), (.735, -.55, .060, .066), (.665, -.64, .044, .046), (.635, -.685, .033, .033)], ear=.09, horns="",
        col=(.90, .87, .79), low=(.78, .73, .64), legc=(.20, .16, .14), nose=(.16, .13, .12), headc=(.19, .16, .14), tail=.12, wool=1),
    "cow": dict(L=.80, top=[1.30, 1.36, 1.30, 1.29, 1.31, 1.34, 1.24], belly=[1.0, .76, .66, .62, .62, .64, .80], wide=[.14, .27, .29, .315, .29, .24, .13],
        hip=.92, fx=.17, leg=.046, neck=[(1.12, -.66, .15, .25), (1.18, -.86, .12, .185)],
        head=[(1.25, -.92, .115, .115), (1.18, -1.03, .10, .11), (1.04, -1.20, .078, .085), (.96, -1.30, .078, .075), (.935, -1.33, .05, .05)], ear=.14, horns="cow",
        col=(.60, .36, .20), low=(.76, .60, .45), legc=(.44, .27, .16), nose=(.82, .62, .54), tail=.62, tuft=1, patches=(.93, .90, .84), udder=1),
    "bison": dict(L=.88, top=[1.22, 1.34, 1.36, 1.46, 1.70, 1.80, 1.42], belly=[.98, .80, .74, .68, .58, .54, .74], wide=[.13, .25, .265, .295, .335, .32, .18],
        hip=.88, fx=.17, leg=.045, neck=[(1.18, -.76, .25, .42), (1.10, -.96, .20, .30)],
        head=[(1.17, -1.02, .175, .19), (1.05, -1.15, .155, .19), (.88, -1.28, .105, .125), (.78, -1.36, .085, .080)], ear=.09, horns="short",
        col=(.40, .25, .14), low=(.24, .15, .09), legc=(.17, .11, .08), nose=(.10, .08, .08), tail=.50, tuft=1, beard=2, mantle=(.17, .10, .06)),
    "buffalo": dict(L=.92, top=[1.34, 1.42, 1.38, 1.40, 1.52, 1.54, 1.34], belly=[1.02, .78, .68, .64, .62, .66, .84], wide=[.16, .30, .33, .355, .345, .30, .17],
        hip=.94, fx=.20, leg=.055, neck=[(1.18, -.78, .21, .30), (1.18, -.98, .165, .22)],
        head=[(1.22, -1.04, .150, .150), (1.13, -1.17, .135, .145), (.97, -1.34, .100, .108), (.88, -1.43, .098, .088), (.86, -1.46, .06, .06)], ear=.17, horns="buffalo",
        col=(.23, .20, .185), low=(.29, .255, .235), legc=(.18, .155, .145), nose=(.12, .105, .10), tail=.62, tuft=1, bare=1),
    "camel": dict(L=.82, top=[1.52, 1.70, 1.66, 1.66, 1.70, 1.70, 1.52], belly=[1.30, 1.12, 1.10, 1.06, 1.02, 1.04, 1.22], wide=[.11, .22, .235, .27, .275, .235, .13],
        hip=1.36, fx=.15, leg=.048, neck=[(1.44, -.72, .14, .24), (1.36, -1.00, .11, .165), (1.52, -1.25, .092, .125), (1.84, -1.38, .080, .100), (2.06, -1.42, .074, .084)],
        head=[(2.15, -1.42, .080, .084), (2.14, -1.54, .078, .082), (2.06, -1.70, .058, .064), (2.01, -1.80, .058, .056), (1.995, -1.835, .035, .035)], ear=.08, horns="",
        col=(.76, .57, .33), low=(.68, .50, .29), legc=(.66, .48, .28), nose=(.42, .30, .20), tail=.55, tuft=1, humps=2, mane=(.48, .32, .17), pad=1),
    "elephant": dict(L=1.30, top=[2.10, 2.45, 2.55, 2.62, 2.56, 2.52, 2.30], belly=[1.55, 1.18, 1.06, 1.00, 1.02, 1.10, 1.40], wide=[.32, .60, .68, .74, .70, .60, .36],
        hip=1.42, fx=.40, leg=.165, neck=[(1.98, -1.10, .46, .56), (2.10, -1.36, .42, .48)],
        head=[(2.28, -1.42, .40, .42), (2.18, -1.68, .37, .43), (1.98, -1.90, .25, .30), (1.74, -2.03, .185, .20), (1.40, -2.10, .145, .150), (1.02, -2.11, .115, .115), (.68, -2.12, .092, .092), (.42, -2.18, .076, .076), (.30, -2.28, .062, .055)],
        ear=.0, bigear=1, horns="tusks", col=(.45, .415, .40), low=(.40, .365, .35), legc=(.40, .365, .35), nose=(.40, .35, .33), tail=.95, tuft=1, bare=1, column=1),
    "wolf": dict(L=.50, top=[.66, .72, .69, .68, .71, .74, .68], belly=[.54, .47, .45, .41, .37, .38, .50], wide=[.06, .115, .105, .115, .125, .115, .07],
        hip=.56, fx=.075, leg=.025, neck=[(.62, -.38, .095, .145), (.71, -.52, .092, .120), (.80, -.62, .074, .088)],
        head=[(.85, -.63, .078, .078), (.83, -.71, .074, .072), (.785, -.80, .044, .046), (.77, -.90, .032, .034), (.768, -.935, .018, .020)], ear=.085, earup=1, horns="",
        col=(.47, .44, .40), low=(.82, .78, .70), legc=(.66, .58, .47), nose=(.05, .04, .04), tail=.42, brush=1, paw=1, saddle=(.22, .21, .21), mask=(.86, .82, .75)),
    "bear": dict(L=.72, top=[.90, 1.02, 1.0, .98, 1.06, 1.14, 1.0], belly=[.58, .42, .36, .34, .36, .42, .58], wide=[.17, .30, .31, .335, .32, .28, .18],
        hip=.62, fx=.21, leg=.075, neck=[(.86, -.56, .22, .28), (.92, -.76, .185, .21)],
        head=[(.98, -.80, .165, .160), (.94, -.93, .150, .145), (.855, -1.06, .085, .085), (.83, -1.15, .066, .062), (.828, -1.18, .035, .035)], ear=.075, roundear=1, horns="",
        col=(.31, .185, .10), low=(.22, .13, .075), legc=(.19, .11, .065), nose=(.05, .04, .04), tail=.10, paw=1, muzzle=(.56, .40, .25), fat=1),
    "boar": dict(L=.50, top=[.64, .72, .73, .75, .80, .82, .70], belly=[.40, .30, .27, .25, .24, .26, .36], wide=[.09, .17, .175, .185, .185, .165, .11],
        hip=.42, fx=.10, leg=.028, neck=[(.58, -.42, .150, .22), (.56, -.56, .125, .175)],
        head=[(.60, -.60, .115, .130), (.53, -.71, .092, .105), (.44, -.84, .058, .064), (.395, -.93, .044, .046), (.38, -.955, .042, .044)], ear=.10, earup=1, horns="boar",
        col=(.27, .195, .14), low=(.19, .135, .10), legc=(.10, .075, .06), nose=(.34, .25, .22), tail=.22, tuft=1, crest=(.10, .07, .055)),
    "lion": dict(L=.68, top=[.92, .98, .93, .92, .95, .99, .92], belly=[.74, .60, .56, .52, .48, .50, .66], wide=[.09, .165, .15, .165, .18, .17, .11],
        hip=.70, fx=.115, leg=.045, neck=[(.86, -.52, .17, .23), (.95, -.70, .155, .185)],
        head=[(1.04, -.76, .125, .125), (1.02, -.87, .118, .118), (.965, -.985, .076, .078), (.945, -1.06, .058, .060), (.944, -1.09, .034, .034)], ear=.075, roundear=1, horns="",
        col=(.82, .60, .30), low=(.93, .83, .64), legc=(.80, .60, .33), nose=(.30, .16, .12), tail=.80, tuft=1, paw=1, muzzle=(.95, .88, .74), lionmane=((.55, .30, .11), (.24, .12, .06))),
    "tiger": dict(L=.74, top=[.88, .95, .90, .89, .92, .96, .88], belly=[.68, .55, .50, .46, .44, .47, .62], wide=[.095, .175, .165, .185, .19, .18, .11],
        hip=.66, fx=.12, leg=.050, neck=[(.82, -.58, .15, .20), (.90, -.76, .135, .160)],
        head=[(.97, -.82, .128, .125), (.955, -.93, .122, .118), (.90, -1.04, .080, .078), (.88, -1.115, .062, .060), (.88, -1.145, .036, .036)], ear=.075, roundear=1, horns="",
        col=(.90, .47, .11), low=(.97, .93, .84), legc=(.90, .52, .17), nose=(.62, .32, .28), tail=.85, paw=1, muzzle=(.97, .94, .87), stripes=1),
}
KINDS["panther"] = dict(KINDS["tiger"], col=(.12, .11, .13), low=(.16, .145, .16), legc=(.11, .10, .12), muzzle=(.15, .14, .15), nose=(.05, .04, .05), stripes=0)


def stations(o):
    out = []
    for i, s in enumerate(STATIONS):
        t, b = o["top"][i], o["belly"][i]
        out.append((0, (t + b) / 2, s * o["L"], o["wide"][i], (t - b) / 2))
    return out


def joints(o):
    fz, hz = -o["L"] * 0.66, o["L"] * 0.70
    return fz, hz


def leg(o, front, side):
    """rings down a leg; knee at half the hip height, the hock set back"""
    h, r, x = o["hip"], o["leg"], side * o["fx"]
    fz, hz = joints(o)
    paw = o.get("paw", 0) or o.get("pad", 0)
    fat = 1.35 if o.get("fat") else 1.0
    if o.get("column"):
        z = fz if front else hz
        back = 0.0 if front else 0.10 * h * 0.5
        return [(x * .92, h * 1.12, z, r * 1.75, r * 2.3), (x, h * .82, z, r * 1.42, r * 1.62), (x, h * .5, z + back, r * 1.12, r * 1.16),
                (x, h * .25, z + back * .5, r * .98, r * 1.0), (x, h * .10, z, r * 1.10, r * 1.14), (x, .0, z, r * 1.16, r * 1.22)]
    if front:
        z = fz
        return [(x * .80, h * 1.18, z + .02 * h, r * 3.0 * fat, r * 4.8 * fat), (x * .96, h * .92, z + .02 * h, r * 2.7 * fat, r * 3.7 * fat), (x, h * .74, z + .01 * h, r * 1.75 * fat, r * 2.15 * fat),
                (x, h * .58, z, r * 1.22 * fat, r * 1.35 * fat), (x, h * .50, z - .008 * h, r * 1.34 * fat, r * 1.45 * fat), (x, h * .40, z, r * 1.0 * fat, r * 1.08 * fat), (x, h * .25, z, r * .92 * fat, r * .98 * fat),
                (x, h * .165, z, r * 1.22 * fat, r * 1.30 * fat), (x, h * .09, z - .02 * h, r * (1.5 if paw else 1.0) * fat, r * (1.7 if paw else 1.05) * fat), (x, h * .035, z - .04 * h, r * (1.7 if paw else 1.15) * fat, r * (2.1 if paw else 1.2) * fat)]
    z = hz
    k = .10 * h
    return [(x * .62, h * 1.22, z - .02 * h, r * 3.2 * fat, r * 5.2 * fat), (x * .94, h * 1.0, z - .02 * h, r * 3.4 * fat, r * 5.6 * fat), (x, h * .80, z - .03 * h, r * 2.5 * fat, r * 3.7 * fat),
            (x, h * .63, z + k * .55, r * 1.4 * fat, r * 1.95 * fat), (x, h * .52, z + k * 1.15, r * 1.15 * fat, r * 1.6 * fat), (x, h * .43, z + k * .95, r * 1.0 * fat, r * 1.2 * fat), (x, h * .27, z + k * .5, r * .95 * fat, r * 1.0 * fat),
            (x, h * .165, z + k * .2, r * 1.25 * fat, r * 1.32 * fat), (x, h * .09, z - .01 * h, r * (1.5 if paw else 1.0) * fat, r * (1.7 if paw else 1.05) * fat), (x, h * .035, z - .03 * h, r * (1.7 if paw else 1.15) * fat, r * (2.1 if paw else 1.2) * fat)]


def tube(m, pts, seg=6, per=2):
    m.loft([(p[0], p[1], p[2], p[3], p[3]) for p in pts], seg, per, 1.0)


def skin(o, seg):
    m = Mesh()
    m.loft(stations(o), seg + 4, 4, 0.92)
    L = o["L"]
    neck = [(0, y, z, w, h) for y, z, w, h in o["neck"]]
    head = [(0, y, z, w, h) for y, z, w, h in o["head"]]
    m.loft(neck + [head[0]], seg, 4, 0.95)
    m.loft(head, seg, 4, 0.92)
    # brows and cheeks
    h0, h1 = o["head"][0], o["head"][1]
    if not o.get("bigear"):
        for s in (-1, 1):
            m.ball((s * h1[2] * .55, h1[0] + h1[3] * .42, h1[1] + h1[2] * .15), (h1[2] * .5, h1[3] * .45, h1[2] * .75), 8, 5)
            m.ball((s * h1[2] * .45, h1[0] - h1[3] * .25, h1[1] + h1[2] * .2), (h1[2] * .62, h1[3] * .75, h1[2] * 1.0), 8, 5)
    else:
        for s in (-1, 1):
            m.ball((s * .17, 2.52, -1.56), (.22, .20, .26), 10, 6)
    for front in (True, False):
        for s in (-1, 1):
            m.loft(leg(o, front, s), seg, 3, 1.0)
    # shoulder and haunch
    fz, hz = joints(o)
    for s in (-1, 1):
        w = o["wide"][5]
        m.ball((s * w * .62, (o["top"][5] + o["belly"][5]) / 2 + .02, fz + .02), (w * .52, (o["top"][5] - o["belly"][5]) * .42, L * .24), seg, 6)
        w = o["wide"][1]
        m.ball((s * w * .55, (o["top"][1] + o["belly"][1]) / 2 + .02, hz), (w * .56, (o["top"][1] - o["belly"][1]) * .50, L * .27), seg, 6)
    for k in range(o.get("humps", 0)):
        z = L * (.40 - .78 * k)
        m.loft([(0, 1.55, z, .22, .30), (0, 1.80, z + .01, .15, .22), (0, 1.98, z + .02, .085, .13), (0, 2.05, z + .03, .03, .05)], seg, 3)
    if o.get("wool"):
        rnd = random.Random(4)
        for i in range(70):
            u, v = rnd.random() * math.tau, rnd.uniform(-.75, 1.0)
            z = rnd.uniform(-1.0, 1.0) * L * .98
            cy, w, hh = .555, .215 * (1 - .35 * (z / L) ** 4), .235 * (1 - .3 * (z / L) ** 4)
            a = v * math.pi * .5
            m.ball((math.copysign(math.cos(a), math.cos(u)) * w, cy + math.sin(a) * hh, z), (.052, .05, .056), 7, 5)
        m.ball((0, .835, -.45), (.075, .05, .07), 8, 5)
    if o.get("dewlap"):
        m.loft([(0, 1.52, -1.20, .035, .06), (0, 1.40, -1.18, .035, .05), (0, 1.29, -1.15, .015, .02)], 8, 2)
    if o.get("beard") == 1:
        m.loft([(0, .80, -.60, .022, .03), (0, .72, -.60, .018, .022), (0, .655, -.585, .006, .008)], 8, 2)
    if o.get("beard") == 2:
        m.loft([(0, .92, -1.14, .10, .13), (0, .74, -1.10, .07, .09), (0, .58, -1.04, .02, .03)], 8, 2)
        for s in (-1, 1):
            m.loft([(s * .16, .82, -.60, .10, .13), (s * .17, .56, -.60, .085, .10), (s * .17, .40, -.60, .04, .05)], 8, 2)
        m.ball((0, 1.36, -1.02), (.17, .11, .13), 10, 6)
    if o.get("udder"):
        m.ball((0, .66, .42), (.13, .10, .15), 10, 6)
    if o.get("lionmane"):
        for a in range(11):
            t = a / 11 * math.tau
            m.ball((math.sin(t) * .145, .97 + math.cos(t) * .155, -.72), (.090, .095, .115), 8, 6)
            m.ball((math.sin(t) * .175, .90 + math.cos(t) * .185, -.58), (.095, .100, .125), 8, 6)
        m.ball((0, .66, -.60), (.11, .15, .13), 8, 6)
    if o.get("brush"):
        z0, y0 = L * .98, o["top"][0] - .04
        m.loft([(0, y0, z0 - .04, .030, .030), (0, y0 - .04, z0 + .07, .050, .052), (0, y0 - .18, z0 + .15, .062, .064), (0, y0 - .32, z0 + .15, .040, .042), (0, y0 - .42, z0 + .12, .008, .008)], 9, 3)
    if o.get("crest"):
        m.loft([(0, .74, .25, .030, .04), (0, .80, -.10, .035, .06), (0, .85, -.34, .040, .07), (0, .74, -.58, .030, .05)], 8, 3)
    return m


def region(o, p):
    """which limb a point of the welded skin belongs to, with its weights"""
    x, y, z = p
    h = o["hip"]
    fz, hz = joints(o)
    n0 = o["neck"][0]
    # neck and head
    if z < n0[1] and (z < -o["L"] * 1.02 or y > (n0[0] - n0[3] * .55)):
        w = smooth(n0[1] + .02, o["neck"][-1][1] if len(o["neck"]) > 2 else o["head"][0][1] + .02, z)
        return (5, w, 0.0, 0.0)
    for front in (True, False):
        zc = fz if front else hz
        k = 0.0
        if not front and not o.get("column"):
            k = .10 * h * (smooth(.80, .55, y / h) - smooth(.45, .10, y / h))
        reach = o["leg"] * (5.6 if y > h * .7 else 3.0)
        if abs(z - zc - k) < reach and y < h * 1.10 and abs(x) > o["fx"] * .25:
            side = -1 if x < 0 else 1
            w1 = smooth(h * 1.06, h * .74, y)
            if y > h * .7:
                w1 *= smooth(o["fx"] * .30, o["fx"] * .95, abs(x))
            w2 = smooth(h * .56, h * .44, y)
            w3 = smooth(h * .20, h * .13, y)
            limb = (1 if side < 0 else 2) if front else (3 if side < 0 else 4)
            return (limb, w1, w2, w3)
    if z > o["L"] * 1.03:
        return (6, smooth(o["L"], o["L"] * 1.45, z), 0.0, 0.0)
    return (7, 0.0, 0.0, 0.0)


def painter(o):
    L, h = o["L"], o["hip"]
    head_z = o["head"][0][1]
    tip = o["head"][-1]
    back = max(o["top"])
    low = min(o["belly"])

    def paint(p, n):
        x, y, z = p
        c = o["col"]
        # countershading: a dark back, a pale belly
        u = (y - low) / (back - low)
        in_head = z < head_z + .02
        if y > h * .62 or in_head:
            c = mix(c, mul(c, .72), smooth(.72, 1.0, u) if not in_head else 0)
            c = mix(c, o["low"], smooth(.10, -.62, n[1]) * (.9 if not in_head else .7))
        else:
            c = mix(c, o["legc"], smooth(.74, .50, y / h))
        c = mul(c, 1.0 + .10 * wob(p, 17) + .07 * wob(p, 41, 1.0))
        if "rump" in o and z > L * .84 and y > h * .82:
            c = mix(c, o["rump"], smooth(L * .84, L * .97, z))
        if "saddle" in o and not in_head:
            c = mix(c, o["saddle"], smooth(.62, .92, u + .10 * wob(p, 13)) * smooth(-L * 1.4, -L * .7, z))
        if "ruff" in o and -L * 1.6 < z < -L * .72 and y > h * .8:
            c = mix(c, o["ruff"], smooth(-L * .72, -L * .92, z) * smooth(.9, .2, n[1]))
        if "flank" in o and abs(z) < L * .82:
            c = mix(c, o["flank"], math.exp(-((y - (low + (back - low) * .33) - .03 * z) / .024) ** 2) * smooth(.3, .6, abs(n[0])))
        if "patches" in o and not in_head and y > h * .5:
            s = math.sin(z * 5.1 + 1.0 + x * 2.0) + math.sin(y * 6.3 - z * 3.0 + x * 4.0) + .4 * math.sin(z * 13 + y * 9)
            c = mix(c, o["patches"], smooth(.35, .55, s))
        if "patches" in o and in_head and abs(x) < .035:
            c = o["patches"]
        if "mantle" in o:
            c = mix(c, o["mantle"], smooth(-L * .10, -L * .48, z + .10 * wob(p, 9)))
        if "crest" in o:
            c = mix(c, o["crest"], smooth(.84, .98, u) * smooth(.35, -.10, z))
        if "mane" in o:
            c = mix(c, o["mane"], smooth(.35, .8, n[1]) * smooth(-L * .9, -L * 1.1, z) * (0 if in_head else 1) * .8)
            c = mix(c, o["mane"], smooth(1.86, 2.02, y) * (1 if z > -L else 0))
            c = mix(c, o["mane"], smooth(1.30, 1.16, y) * smooth(-L * .92, -L * 1.05, z) * .7)
        if "lionmane" in o:
            a, b = o["lionmane"]
            r = math.hypot(x, y - .95)
            inside = smooth(-.44, -.54, z) * (1 if z > -.80 else smooth(-.90, -.82, z)) * smooth(.10, .15, r)
            c = mix(c, mix(a, b, smooth(-.74, -.55, z)), inside)
        if "headc" in o and in_head:
            c = mix(c, o["headc"], smooth(-.47, -.52, z) * (1 if y < .82 else 0))
        if "muzzle" in o and in_head:
            c = mix(c, o["muzzle"], smooth(o["head"][1][1] - .03, o["head"][2][1], z) * smooth(.75, -.1, n[1]))
        if "mask" in o and in_head:
            c = mix(c, o["mask"], smooth(.35, -.25, n[1]))
        if not o.get("bigear"):
            c = mix(c, o["nose"], smooth(tip[1] + abs(o["head"][2][1] - tip[1]) * .32, tip[1] + .008, z))
        else:
            # wrinkled hide: rings on the trunk, dust on the back
            if z < -1.85 and y < 1.85:
                c = mul(c, 1.0 + .14 * math.sin(y * 74))
            c = mix(c, (.62, .52, .42), smooth(.86, 1.0, u) * .5)
            c = mul(c, 1.0 + .06 * math.sin(y * 38 + z * 21 + x * 13))
        if not o.get("paw") and not o.get("pad") and not o.get("column"):
            c = mix(c, (.09, .07, .06), smooth(h * .085, h * .06, y))
        if o.get("paw"):
            c = mix(c, mul(c, .78), smooth(h * .06, h * .01, y))
        return rgba(c, SKIN if o.get("bare") else (0.502 - 8 * 4 / 255.0 if o.get("stripes") else FUR))
    return paint


def extras(o, detail):
    """eyes, ears, horns, tusks, tail: (mesh, colour function, limb tag)"""
    out = []
    h1, h0 = o["head"][1], o["head"][0]
    ex, ey, ez = h1[2] * .93, h1[0] + h1[3] * .34, h1[1] - h1[2] * .10
    if o.get("bigear"):
        ex, ey, ez = .335, 2.27, -1.76
    k = h1[2] * .17
    if o.get("bigear"):
        k = .036
    seg = [8, 6, 5][detail]
    head_c = o.get("headc", o["col"])
    if detail < 2:
        for s in (-1, 1):
            e = Mesh()
            e.ball((s * ex, ey, ez), (k * .8, k, k * 1.15), 8, 5)
            out.append((e, lambda p, n: (.045, .03, .025, BONE), 5))
            if detail == 0:
                g = Mesh()
                g.ball((s * (ex + k * .55), ey + k * .45, ez - k * .45), (k * .30, k * .30, k * .30), 6, 4)
                out.append((g, lambda p, n: (.96, .95, .92, BONE), 5))
    for s in (-1, 1):
        if o.get("bigear"):
            rows = []
            for i in range(5):
                a = i / 4
                rows.append([(s * (.36 + .06 * a + .62 * b * math.sin(math.pi * (.16 + .70 * a))), 2.66 - 1.02 * a + .10 * b * (1 - 2 * a), -1.52 + .34 * b + .05 * math.sin(b * 5 + a * 3)) for b in (0, .35, .7, 1.0)])
            for flip in (0, .025):
                e = Mesh()
                e.sheet([[add(q, (0, 0, flip)) for q in r] for r in rows])
                out.append((e, lambda p, n, f=flip: rgba(mix(o["col"], (.66, .50, .45), .35 if f == 0 else 0), SKIN), 5))
            continue
        r = o["ear"]
        ec, inner = head_c, mix(head_c, (.86, .66, .56), .55)
        bx, by, bz = s * h0[2] * .72, h0[0] + h0[3] * .72, h0[1] + .01
        if o.get("roundear"):
            e = Mesh()
            e.ball((bx * 1.12, by + r * .35, bz), (r * .55, r * .62, r * .24), seg, 5)
            out.append((e, lambda p, n: rgba(inner if n[2] < -.6 else mul(ec, .8)), 5))
        else:
            up, side = (1.0, .22) if o.get("earup") else (.45, .95)
            t = (bx + s * side * r, by + up * r, bz + .02)
            m1 = tuple((bx + t[0]) / 2 if i == 0 else ((by + t[1]) / 2 + r * .10 if i == 1 else bz) for i in range(3))
            e = Mesh()
            e.loft([(bx * .85, by - r * .12, bz, r * .16, r * .12), (m1[0], m1[1], m1[2], r * .27, r * .13), (t[0], t[1], t[2], r * .03, r * .02)], seg, 2 if detail < 2 else 1)
            out.append((e, lambda p, n: rgba(inner if n[2] < -.55 else mul(ec, .85)), 5))
    out += horns(o, detail)
    # tail
    L = o["L"]
    y0, z0 = o["top"][0] - .05, L * .97
    t = o["tail"]
    if not o.get("brush"):
        m = Mesh()
        r = .016 + o["wide"][3] * .06
        thick = 1.8 if o.get("paw") and t > .3 else 1.0
        if t < .2:
            m.loft([(0, y0, z0 - .03, r * 2.0, r * 1.2), (0, y0 - t * .3, z0 + t * .35, r * 2.2, r * 1.2), (0, y0 - t, z0 + t * .45, r * .6, r * .4)], seg, 2)
        else:
            curl = .16 if o.get("paw") else .0
            m.loft([(0, y0, z0 - .04, r * 1.5 * thick, r * 1.5 * thick), (0, y0 - t * .25, z0 + .10, r * thick, r * thick), (0, y0 - t * .62, z0 + .13 + curl * .3, r * .8 * thick, r * .8 * thick), (0, y0 - t * .90, z0 + .13 + curl, r * .75 * thick, r * .75 * thick)], seg, 3 if detail == 0 else 2)
            if o.get("tuft"):
                q = Mesh()
                q.loft([(0, y0 - t * .82, z0 + .13 + curl * .8, r * 1.0, r * 1.0), (0, y0 - t * .94, z0 + .135 + curl, r * 2.3, r * 2.0), (0, y0 - t * 1.12, z0 + .13 + curl, r * .3, r * .3)], seg, 2)
                out.append((q, lambda p, n: rgba((.10, .07, .05)), 6))
        striped = o.get("stripes")
        out.append((m, lambda p, n: rgba((.07, .045, .035) if striped and math.sin(p[1] * 60) > .3 else (o["rump"] if "rump" in o and p[1] < y0 - t * .5 and t < .2 else mul(o["col"], .88)), SKIN if o.get("bare") else FUR), 6))
    return out


def horns(o, detail):
    out = []
    kind = o["horns"]
    h0 = o["head"][0]
    seg = [7, 5, 4][detail]
    per = [3, 2, 1][detail]
    bone = lambda p, n: rgba(mul((.72, .62, .46), .8 + .35 * math.sin(p[1] * 60) * .3 + .2), SKIN)
    dark = lambda p, n: rgba(mul((.22, .17, .12), 1.0 + .25 * math.sin(p[1] * 130 + p[0] * 60)), SKIN)
    S = h0[2] / .068
    for s in (-1, 1):
        o0 = (s * h0[2] * .42, h0[0] + h0[3] * .75, h0[1] + .0)

        def at(dx, dy, dz, r, base=o0, k=S):
            return (base[0] + s * dx * k, base[1] + dy * k, base[2] + dz * k, r * k)
        m = Mesh()
        if kind == "antlers":
            beam = [at(0, -.01, 0, .015), at(.07, .12, .05, .0125), at(.17, .25, .05, .0110), at(.215, .38, -.02, .0085), at(.19, .49, -.09, .003)]
            tube(m, beam, seg, per)
            for a, b, c in ((at(.02, .04, .015, .009), at(.04, .08, -.09, .007), at(.05, .15, -.14, .002)), (at(.10, .165, .05, .009), at(.13, .22, -.05, .007), at(.13, .30, -.09, .002)),
                            (at(.18, .27, .045, .009), at(.27, .34, .02, .006), at(.30, .43, .0, .002)), (at(.21, .37, -.01, .008), at(.27, .45, .02, .005), at(.28, .53, .03, .002))):
                tube(m, [a, b, c], seg, 2 if detail == 0 else 1)
            out.append((m, bone, 5))
        elif kind == "palmate":
            tube(m, [at(0, -.02, 0, .022), at(.09, .02, .01, .020), at(.16, .06, .02, .024)], seg, per)
            rows = []
            for i in range(5):
                a = i / 4
                rows.append([at(.15 + .27 * a, .05 + .13 * a - .05 * (1 - a), -.09 * (1 - a * .3), .0)[:3], at(.15 + .29 * a, .08 + .15 * a, .02, .0)[:3], at(.14 + .25 * a, .11 + .20 * a, .13 * (1 - a * .2), .0)[:3]])
            for dy in (0, .02):
                m.sheet([[add(q, (0, dy, 0)) for q in r] for r in rows])
            for i in range(5):
                a = i / 4
                b = at(.17 + .25 * a, .07 + .11 * a, -.085 * (1 - a * .3), .011)
                tube(m, [b, (b[0] + s * .05, b[1] + .10, b[2] - .07, .008), (b[0] + s * .06, b[1] + .20, b[2] - .09, .002)], seg, 1)
            out.append((m, bone, 5))
        elif kind == "lyre":
            tube(m, [at(0, -.01, 0, .016), at(.03, .09, .04, .014), at(.075, .19, .055, .0115), at(.06, .28, .03, .008), at(.025, .345, -.01, .002)], seg, per)
            out.append((m, dark, 5))
        elif kind == "curved":
            tube(m, [at(0, -.01, 0, .021), at(.03, .10, .03, .018), at(.075, .16, .11, .015), at(.125, .13, .20, .010), at(.15, .05, .245, .003)], seg, per)
            out.append((m, dark, 5))
        elif kind == "short":
            b = (s * .13, 1.27, -1.06)
            tube(m, [(b[0], b[1], b[2], .045), (b[0] + s * .10, b[1] + .01, b[2], .038), (b[0] + s * .16, b[1] + .08, b[2] - .02, .026), (b[0] + s * .145, b[1] + .17, b[2] - .04, .004)], seg, per)
            out.append((m, dark, 5))
        elif kind == "cow":
            b = (s * .08, 1.335, -.93)
            tube(m, [(b[0], b[1], b[2], .026), (b[0] + s * .09, b[1] + .015, b[2] - .02, .022), (b[0] + s * .15, b[1] + .07, b[2] - .07, .014), (b[0] + s * .145, b[1] + .13, b[2] - .11, .003)], seg, per)
            out.append((m, lambda p, n: rgba(mix((.88, .82, .68), (.25, .2, .16), smooth(1.40, 1.46, p[1])), SKIN), 5))
        elif kind == "buffalo":
            b = (s * .10, 1.34, -1.05)
            tube(m, [(b[0], b[1], b[2], .062), (b[0] + s * .16, b[1] - .01, b[2] + .07, .054), (b[0] + s * .33, b[1] + .05, b[2] + .13, .042), (b[0] + s * .42, b[1] + .20, b[2] + .10, .026), (b[0] + s * .37, b[1] + .34, b[2] + .03, .004)], seg, per)
            out.append((m, lambda p, n: rgba(mul((.40, .36, .31), .85 + .3 * abs(math.sin((p[0] + p[1]) * 40))), SKIN), 5))
        elif kind == "boar":
            b = (s * .046, .415, -.88)
            tube(m, [(b[0], b[1], b[2], .010), (b[0] + s * .022, b[1] + .03, b[2] - .012, .009), (b[0] + s * .024, b[1] + .075, b[2] + .008, .002)], seg, per)
            out.append((m, lambda p, n: rgba((.93, .90, .78), BONE), 5))
        elif kind == "tusks":
            tube(m, [(s * .20, 1.86, -1.92, .062), (s * .25, 1.60, -2.10, .056), (s * .27, 1.44, -2.36, .044), (s * .24, 1.46, -2.62, .028), (s * .20, 1.56, -2.78, .006)], [9, 7, 5][detail], per)
            out.append((m, lambda p, n: rgba(mix((.80, .70, .50), (.95, .92, .82), smooth(-2.0, -2.2, p[2])), SKIN), 5))
    return out


def build(kind, detail):
    o = KINDS[kind]
    size = max(o["top"])
    many = 1.35 if kind in ("elephant", "lion", "bison") else 1.0
    target = int([1900, 760, 260][detail] * many)
    v, n, t = weld(skin(o, 12), size / 62.0 if kind not in ("gazelle", "deer") else size / 78.0, 5 if o.get("wool") else 7, target)
    # the welding eats a little of the flesh: give it back along the normals
    fat = size * 0.004
    v = [add(p, mul(q, fat)) for p, q in zip(v, n)]
    paint = painter(o)
    V, N, C, U = [], [], [], []
    I = []
    for p, q in zip(v, n):
        V.append(p)
        N.append(q)
        C.append(paint(p, q))
        U.append(region(o, p))
    I += t
    for m, colour, tag in extras(o, detail):
        ev, en, et = raw(m)
        b = len(V)
        for p, q in zip(ev, en):
            V.append(p)
            N.append(q)
            C.append(colour(p, q))
            if tag == 5:
                U.append((5, 1.0, 0.0, 0.0))
            else:
                U.append((6, smooth(o["top"][0], o["top"][0] - max(.25, o["tail"]), p[1]), 0.0, 0.0))
        I += [(a + b, c + b, d + b) for a, c, d in et]
    return V, N, C, U, I


def main():
    kinds = sys.argv[2:] or list(KINDS)
    head, blob = [], b""
    for kind in kinds:
        o = KINDS[kind]
        fz, hz = joints(o)
        n0 = o["neck"][0]
        pivots = {"1": [o["hip"], fz], "2": [o["hip"], fz], "3": [o["hip"], hz], "4": [o["hip"], hz], "5": [n0[0], n0[1]],
                  "6": [o["top"][0] - .05, o["L"] * .97], "7": [o["hip"], 0.0]}
        for d in range(3):
            V, N, C, U, I = build(kind, d)
            part = struct.pack("<II", len(V), len(I) * 3)
            part += b"".join(struct.pack("<3f", *p) for p in V)
            part += b"".join(struct.pack("<3f", *p) for p in N)
            part += b"".join(bytes(int(round(c * 255)) for c in q) for q in C)
            part += b"".join(struct.pack("<2f", l + min(1, max(0, a)) * .5 * .999, math.floor(min(1, max(0, b)) * 100) + min(1, max(0, c)) * .5) for l, a, b, c in U)
            part += b"".join(struct.pack("<3i", t[0], t[2], t[1]) for t in I)
            head.append({"name": "%s/%d" % (kind, d), "at": len(blob), "pivots": pivots})
            blob += part
            print(kind, d, len(V), len(I), flush=True)
    h = json.dumps(head).encode()
    with open(sys.argv[1], "wb") as f:
        f.write(struct.pack("<I", len(h)) + h + blob)


if __name__ == "__main__":
    main()
