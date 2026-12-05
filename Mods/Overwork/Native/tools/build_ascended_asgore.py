"""Build the phase 3.5 king from the phase-two animation sheets.

After the barrier absorption Asgore keeps every pose of the phase-two king,
so his trident stamps, fire casts and guard blocks stay frame-exact. Each cel
receives the same changes:

* the cloak and pauldrons burn into ragged black flames with a white rim,
  drawn in the game's black-and-white ink and animated by cel number;
* the six SOULs sit in his breastplate where the medallion used to be;
* two white eyes burn in the shadow of the hood.

It also writes Lua/Animations/asgore_ascended_chest.lua, the per-cel screen
offset of the SOULs, so glows and SOUL flights start from the drawn hearts.

Every output canvas gains PAD pixels on the left, right and top for the
flames. The bottom edge stays on the floor line, so the scene positions a cel
at (phase-two x - 2 * PAD, same y).

Usage: python build_ascended_asgore.py [SPRITES_DIR [OUTPUT_DIR]]
"""
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image

PAD = 8
# Phase-two cels used by the barrier scene, grouped by folder.
GROUPS = {
    "idle": [f"king{i}" for i in range(48)] + [f"kingSettle{i}" for i in range(4)],
    "casting": [f"lift{i}" for i in range(5)] + [f"burn{i}" for i in range(6)]
               + ["unfold", "open"] + [f"lower{i}" for i in range(4)],
    "groundstrike": [f"stamp{i}" for i in range(49)] + [f"again{i}" for i in range(15)],
    "guard": ["lift", "raise1", "turn", "raise2", "reach", "catch", "close", "brace", "recoil", "recover"],
}
# Soul colours in capsule order: cyan, orange, blue, purple, green, yellow.
SOULS = [(66, 236, 255), (255, 157, 55), (60, 110, 255), (211, 105, 255), (86, 240, 119), (255, 230, 70)]
HEART = ["##.##",
         "#####",
         ".###.",
         "..#.."]
# Muzzle used to follow the head through every pose (coordinates in king0).
MUZZLE = (80, 104, 100, 118)
CHEST = (90, 131)        # centre of the breastplate medallion in king0
EYES = ((87, 105), (93, 105))


def load(path):
    return np.array(Image.open(path).convert("RGBA"), dtype=np.int16)


def ink(a):
    """Grey value for matching, transparent pixels count as -255."""
    grey = a[..., :3].mean(axis=2)
    return np.where(a[..., 3] > 0, grey, -255.0)


def locate(template, frame, guess):
    """Offset of the muzzle in a cel, searched around the previous offset."""
    x0, y0, x1, y1 = MUZZLE
    patch = template[y0:y1, x0:x1]
    best, where = None, guess
    for dy in range(guess[1] - 16, guess[1] + 17):
        for dx in range(guess[0] - 16, guess[0] + 17):
            ys, xs = y0 + dy, x0 + dx
            if ys < 0 or xs < 0 or ys + patch.shape[0] > frame.shape[0] or xs + patch.shape[1] > frame.shape[1]:
                continue
            diff = np.abs(frame[ys:ys + patch.shape[0], xs:xs + patch.shape[1]] - patch).mean()
            # Prefer the smaller move when two offsets match equally well.
            diff += 0.02 * (abs(dx - guess[0]) + abs(dy - guess[1]))
            if best is None or diff < best:
                best, where = diff, (dx, dy)
    return where, best


def shift(mask, oy, ox):
    """mask moved by (oy, ox) with empty borders."""
    h, w = mask.shape
    out = np.zeros_like(mask)
    ys0, ys1 = max(0, oy), h + min(0, oy)
    xs0, xs1 = max(0, ox), w + min(0, ox)
    out[ys0:ys1, xs0:xs1] = mask[ys0 - oy:ys1 - oy, xs0 - ox:xs1 - ox]
    return out


def tongue(mask, core, x, y, dx, dy, length, base, sway):
    """Rasterise one curved flame tongue from (x, y) along (dx, dy).

    The core mask receives a thin stroke down the middle of the tongue.
    """
    h, w = mask.shape
    px, py = -dy, dx
    steps = max(6, int(length * 2.5))
    for i in range(steps + 1):
        t = i / steps
        bend = sway * (math.sin(t * math.pi * 0.9) * 0.30 + t * t * 0.45) * length
        cx = x + dx * length * t + px * bend
        cy = y + dy * length * t + py * bend
        r = max(0.5, base * (1 - t) ** 0.7)
        for yy in range(max(0, int(cy - r - 1)), min(h, int(cy + r + 2))):
            for xx in range(max(0, int(cx - r - 1)), min(w, int(cx + r + 2))):
                if (xx - cx) ** 2 + (yy - cy) ** 2 <= r * r + 0.2:
                    mask[yy, xx] = True
        if 0.28 < t < 0.78:
            cxi, cyi = int(round(cx)), int(round(cy))
            if 0 <= cxi < w and 0 <= cyi < h:
                core[cyi, cxi] = True


def flames(cel, face, phase):
    """Black flame tongues with a white rim along the cloak, below the head."""
    alpha = cel[..., 3] > 0
    red = (cel[..., 0] > 180) & (cel[..., 1] < 90) & (cel[..., 2] < 90) & alpha
    gold = (cel[..., 0] > 180) & (cel[..., 1] > 140) & (cel[..., 2] < 120) & alpha
    # Fire, gold rings and the trident never grow flames.
    body = alpha & ~red & ~gold
    blocked = red | gold
    for _ in range(4):
        blocked = blocked | shift(blocked, 1, 0) | shift(blocked, -1, 0) | shift(blocked, 0, 1) | shift(blocked, 0, -1)
    h, w = body.shape
    fx, fy = face
    grow = np.zeros_like(body)
    core = np.zeros_like(body)
    anchors = []
    # Both outer edges of the cloak, from the shoulders down to the floor.
    for y in range(fy + 14, h - 4, 11):
        row = np.nonzero(body[y])[0]
        if len(row) == 0:
            continue
        for x, side in ((row[0], -1), (row[-1], 1)):
            if not blocked[y, x] and abs(x - fx) > 22:
                anchors.append((x + side, y, side, min(1.0, 0.45 + (y - fy) / 50.0)))
    # Surfaces that face upwards: the trailing hem and the pauldrons.
    for x in range(4, w - 4, 10):
        col = np.nonzero(body[:, x])[0]
        if len(col) == 0:
            continue
        y = col[0]
        if blocked[y, x] or abs(x - fx) < 24 or y < fy - 2:
            continue
        anchors.append((x, y - 1, 0, 0.6 if y < fy + 24 else 1.0))
    for k, (x, y, side, weight) in enumerate(anchors):
        seed = math.sin(x * 12.9898 + y * 78.233) * 43758.5453
        seed -= math.floor(seed)
        flicker = 0.78 + 0.22 * math.sin(phase * 2 + seed * 6.283)
        length = weight * (10 + 13 * seed) * flicker
        dx, dy = (0.55 * side, -0.83) if side else (-0.18, -1.0)
        norm = math.hypot(dx, dy)
        sway = (1 if (k + int(seed * 7)) % 2 else -1) * (0.35 + 0.25 * math.sin(phase + seed * 3.1))
        tongue(grow, core, x, y, dx / norm, dy / norm, length, 3.2 + 2.0 * seed, sway)
    grow &= ~alpha & ~blocked
    core &= grow
    out = cel.copy()
    out[grow] = (0, 0, 0, 255)
    solid = alpha | grow
    edge = np.zeros_like(solid)
    for oy, ox in ((-1, 0), (1, 0), (0, -1), (0, 1)):
        edge |= grow & ~shift(solid, oy, ox)
    out[edge | core] = (255, 255, 255, 255)
    return out


def souls(cel, centre):
    """Six hearts on a black plate, two rows of three."""
    out = cel.copy()
    cx, cy = centre
    left, top = cx - 10, cy - 5
    out[top - 1:top + 11, left - 1:left + 22] = np.where(
        out[top - 1:top + 11, left - 1:left + 22, 3:4] > 0, (0, 0, 0, 255), out[top - 1:top + 11, left - 1:left + 22])
    for i, colour in enumerate(SOULS):
        hx = left + 1 + (i % 3) * 7
        hy = top + (i // 3) * 5
        for dy, row in enumerate(HEART):
            for dx, c in enumerate(row):
                if c == "#":
                    out[hy + dy, hx + dx] = (*colour, 255)
    return out


def eyes(cel, offset):
    out = cel.copy()
    for ex, ey in EYES:
        x, y = ex + offset[0], ey + offset[1]
        # Only light pixels inside the shadow of the hood.
        if (out[y, x, :3] < 60).all() and out[y, x, 3] > 0:
            out[y, x] = (255, 255, 255, 255)
            if (out[y, x + 1, :3] < 60).all():
                out[y, x + 1] = (255, 255, 255, 255)
    return out


def main():
    sprites = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parents[2] / "Sprites"
    source, target = sprites / "asgore_phase2", sprites / "asgore_phase3" / "ascended"
    if len(sys.argv) > 2:
        target = Path(sys.argv[2])
    reference = ink(load(source / "idle" / "king0.png"))
    serial = 0
    report = []
    chest = []
    for group, names in GROUPS.items():
        guess = (0, 0)
        for name in names:
            cel = load(source / group / f"{name}.png")
            h, w = cel.shape[:2]
            offset, score = locate(reference, ink(cel), guess)
            guess = offset
            report.append(f"{group}/{name}: head {offset} match {score:.1f}")
            # Screen offset of the breastplate from its place in king0, in 2x pixels.
            chest.append(f'    ["{group}/{name}"] = {{{2 * offset[0]}, {2 * (h - 191 - offset[1])}}},')
            canvas = np.zeros((h + PAD, w + 2 * PAD, 4), dtype=np.int16)
            canvas[PAD:, PAD:PAD + w] = cel
            moved = (offset[0] + PAD, offset[1] + PAD)
            face = (MUZZLE[0] + 10 + moved[0], MUZZLE[1] + 7 + moved[1])
            # Idle cels loop every 48; the other groups share one flicker clock.
            phase = (int(name[4:]) if name.startswith("king") and name[4:].isdigit() else serial) * 2 * math.pi / 12
            serial += 1
            canvas = flames(canvas, face, phase)
            canvas = souls(canvas, (CHEST[0] + moved[0], CHEST[1] + moved[1]))
            canvas = eyes(canvas, moved)
            (target / group).mkdir(parents=True, exist_ok=True)
            Image.fromarray(canvas.clip(0, 255).astype(np.uint8), "RGBA").save(target / group / f"{name}.png")
    if len(sys.argv) <= 2:
        table = Path(__file__).resolve().parents[2] / "Lua" / "Animations" / "asgore_ascended_chest.lua"
        lines = ["-- Generated by Native/tools/build_ascended_asgore.py. Do not edit.",
                 "-- Screen offset of the six SOULs in each phase 3.5 cel, relative to idle/king0.",
                 "return {", *chest, "}", ""]
        table.write_text("\n".join(lines), encoding="utf-8")
    # Poses where the head is hard to follow, for a visual check of the SOULs.
    for line in report:
        if float(line.rsplit(" ", 1)[1]) > 20:
            print(line)


if __name__ == "__main__":
    main()
