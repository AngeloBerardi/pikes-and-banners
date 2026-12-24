"""Writes the movements of the beasts (gaits.py) as one texture, read by shaders/beasts.gdshaderinc:
    python3 tools/beasts/make_moves.py /tmp/bmoves.bin
    godot --headless --path . --script res://tools/men/pack_moves.gd -- /tmp/bmoves.bin res://assets/models/beast_moves.res

Row s is the card of set s (rig.SETS): columns 0-11 the clips (x, y, frames, seconds; a deed that does not
loop has negative seconds), 12-42 the joints at rest, 43 the strides in metres (walk, trot, gallop) and the
height of the hip. Below, the clips: two columns for each bone, a turn (quaternion) and a point.
"""
import struct
import sys

import numpy as np

sys.path[:0] = [__file__.rsplit("/", 1)[0], __file__.rsplit("/", 2)[0]]
from beasts import gaits, rig  # noqa: E402

FRAMES = [48, 48, 48, 20, 16, 16, 24, 10, 22, 20, 20, 24]
WIDTH = 16 * rig.NB * 2


def quat(M):
    from scipy.spatial.transform import Rotation
    q = Rotation.from_matrix(M.reshape(-1, 3, 3)).as_quat().reshape(M.shape[:-2] + (4,))
    # the short way round from one frame to the next
    for f in range(1, len(q)):
        s = (q[f] * q[f - 1]).sum(-1, keepdims=True) < 0
        q[f] = np.where(s, -q[f], q[f])
    return q


def main(out):
    from make_beasts import KINDS
    n = len(rig.SETS)
    tall = sum(FRAMES)
    img = np.zeros((n + tall * ((n + 15) // 16), WIDTH, 4), np.float32)
    for k, name in enumerate(rig.SETS):
        m = rig.horse() if name == "horse" else rig.beast(name, KINDS[name])
        b = gaits.Beast(m)
        x, y = (k % 16) * rig.NB * 2, n + (k // 16) * tall
        for i, (M, P, secs) in enumerate(b.all(FRAMES)):
            F = FRAMES[i]
            img[k, i] = x, y, F, secs
            img[y:y + F, x:x + rig.NB * 2:2] = quat(M)
            img[y:y + F, x + 1:x + rig.NB * 2:2, :3] = P
            y += F
        img[k, 12:12 + rig.NB, :3] = m["J"]
        img[k, 43] = [b.man[g]["lam"] * m["h"] for g in ("walk", "trot", "gallop")] + [m["h"]]
        print(name, "strides", img[k, 43].round(2), flush=True)
    data = img.astype(np.float16).tobytes()
    with open(out, "wb") as f:
        f.write(struct.pack("<II", img.shape[1], img.shape[0]) + data)
    print("written", img.shape, len(data) // 1024, "KB")


if __name__ == "__main__":
    main(sys.argv[1])
