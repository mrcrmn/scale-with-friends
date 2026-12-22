"""Weitere Wuchsformen für Bäume, Büsche, Steine, Kakteen und Kleines am Boden (für build_variants.py).

Bausteine und Maße wie build_nature.py: Ursprung auf dem Boden, Kollision in nature.gd bleibt gleich, also steht der
Stamm in der Mitte. Was Laub ist, heißt „tree…“, „bush…“, „reed…“, „grass…“ oder „cactus…“ (Instances.LEAFY).
"""

import math
import random

import bmesh
from mathutils import Matrix, Vector

import build_nature as nature
import swf_lib as lib
from build_nature import Puff, blade, boulder, column, conifer, finish, limb, nearest_puff, petals, rock_shade

TAU = math.tau
Y = Vector((0, 1, 0))


def flat(a, r=1.0):
    return Vector((math.cos(a) * r, 0, math.sin(a) * r))


def bend(ob, dx, dz, height, power=2.0):
    """Fertiges Teil nach oben hin zur Seite biegen: schief gewachsen oder vom Wind gedrückt."""
    for v in ob.data.vertices:
        k = max(0.0, v.co.z / height) ** power
        v.co.x += dx * k
        v.co.y -= dz * k
    return ob


def trunk(p, pts, radii, mat="bark", seg=7, roots=0.5):
    """Stamm mit Wurzelanlauf, unten im Boden."""
    foot = Vector(pts[0])
    limb(p, [foot - Y * 0.15, foot + Y * 0.12, foot + Y * 0.5] + [Vector(q) for q in pts[1:]],
         [radii[0] * 1.75, radii[0] * 1.2, radii[0]] + list(radii[1:]), mat, seg, roots, cap=False)


def twig(p, a, b, c, r, mat="bark", seg=5):
    limb(p, [a, b, c], [r, r * 0.75, r * 0.55], mat, seg, cap=False)


def disc(p, c, n, r, mat, seg=9, lift=0.0, squash=1.0):
    """Runde Scheibe mit Normale n, etwa Schnittfläche oder Astloch."""
    n = Vector(n).normalized()
    u = n.cross(Y).normalized() if abs(n.y) < 0.95 else Vector((1, 0, 0))
    w = u.cross(n)
    bm = bmesh.new()
    ring = [bm.verts.new(Vector(c) + n * lift + (u * math.cos(k * TAU / seg) + w * math.sin(k * TAU / seg) * squash) * r) for k in range(seg)]
    f = bm.faces.new(ring)
    f.normal_update()
    if f.normal.dot(n) < 0:
        f.normal_flip()
    p.merge(bm, mat)


def dots(p, puff, dirs, r, mat):
    """Beeren, Äpfel, Blüten: kleine Achtflächner auf der Hülle einer Laubwolke."""
    for d in dirs:
        d = Vector(d).normalized()
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=1, radius=r)
        p.merge(bm, mat, Matrix.Translation(puff.surface(d) + d * r * 0.25))


def around(n, y0, y1, seed):
    """n gleichmäßig verteilte Richtungen zwischen zwei Höhen."""
    rnd = random.Random(seed)
    out = []
    for i in range(n):
        y = y0 + (y1 - y0) * (i + 0.5) / n
        out.append(flat(i * 2.39996 + rnd.uniform(-0.3, 0.3), math.sqrt(max(0.0, 1 - y * y))) + Y * y)
    return out


# --- Laubbäume ------------------------------------------------------------------------------

def tree_young(at, name="tree_young", staked=False):
    """Junger Baum: dünner Stamm, kleine Krone; an der Straße mit zwei Pfählen und Gurt."""
    p = lib.Part(name)
    trunk(p, [(0, 0, 0), (0.03, 1.4, 0.0), (0.0, 2.3, 0.02)], [0.085, 0.07, 0.05], seg=6)
    twig(p, (0.02, 1.5, 0), (0.22, 1.85, 0.1), (0.34, 2.15, 0.14), 0.04, seg=4)
    puffs = [Puff((0.02, 2.85, 0), (0.78, 0.98, 0.76), 7, 53).add(p, 4),
             Puff((0.38, 2.2, 0.16), (0.36, 0.34, 0.36), 4, 57).add(p, 2)]
    if staked:
        for s in (-1, 1):
            p.cyl((s * 0.42, 0.75, 0.0), 0.045, 1.7, "wood", seg=6, r=0)
            p.box((s * 0.23, 1.38, 0), (0.42, 0.05, 0.03), "ink", r=0, seg=1)
        p.cyl((0.02, 1.38, 0), 0.095, 0.07, "ink", seg=8, r=0)
    return finish(p, nearest_puff(puffs), at=at)


def tree_staked(at):
    return tree_young(at, "tree_staked", True)


def tree_wide(at):
    """Alte Eiche: kurzer dicker Stamm, drei ausladende Polster, breiter als hoch."""
    p = lib.Part("tree_wide")
    trunk(p, [(0, 0, 0), (0.02, 1.2, 0), (-0.03, 1.9, 0), (0, 2.75, 0)], [0.27, 0.24, 0.2, 0.15], seg=8, roots=0.7)
    twig(p, (0.05, 1.35, 0), (0.75, 1.95, 0.12), (1.3, 2.35, 0.15), 0.15)
    twig(p, (-0.05, 1.5, 0), (-0.7, 2.05, -0.2), (-1.15, 2.4, -0.3), 0.14)
    puffs = [Puff((1.4, 2.75, 0.2), (1.12, 0.84, 1.12), 6, 61).add(p, 3),
             Puff((-1.25, 2.85, -0.3), (1.2, 0.9, 1.15), 6, 64).add(p, 3),
             Puff((0.05, 3.4, 0.05), (1.45, 1.1, 1.4), 9, 67).add(p, 4)]
    return finish(p, nearest_puff(puffs), at=at)


def tree_windswept(at):
    """Vom Wind gedrückt: Stamm und Krone ziehen nach +X, die Rückseite ist kahl."""
    p = lib.Part("tree_windswept")
    trunk(p, [(0, 0, 0), (0.0, 1.5, 0), (0.0, 2.7, 0)], [0.17, 0.14, 0.1])
    twig(p, (0, 1.7, 0), (-0.35, 2.15, 0.1), (-0.62, 2.35, 0.12), 0.055, seg=4)
    puffs = [Puff((0.35, 3.05, 0), (1.35, 0.82, 0.98), 8, 71).add(p, 4),
             Puff((1.3, 2.6, 0.12), (0.72, 0.42, 0.62), 5, 74).add(p, 3)]
    return bend(finish(p, nearest_puff(puffs), at=at), 1.0, 0.1, 3.4, 1.7)


def tree_hollow(at):
    """Alter Baum mit Astloch, aus dem zwei Augen schauen; unten ein abgebrochener Ast."""
    p = lib.Part("tree_hollow")
    trunk(p, [(0, 0, 0), (-0.06, 1.3, 0), (0.02, 2.0, 0), (0.2, 3.0, -0.05)], [0.27, 0.25, 0.21, 0.13], seg=9, roots=0.8)
    hole, n = Vector((-0.05, 1.42, 0.235)), Vector((0, 0.05, 1))
    disc(p, hole, n, 0.17, "wood", 10, 0.0, 1.25)
    disc(p, hole, n, 0.125, "ink", 10, 0.012, 1.25)
    for s in (-1, 1):
        disc(p, hole + Vector((s * 0.045, 0.02, 0)), n, 0.034, "light", 7, 0.02)
        disc(p, hole + Vector((s * 0.045, 0.02, 0)), n, 0.014, "ink", 5, 0.026)
    limb(p, [(-0.2, 1.75, 0), (-0.5, 1.98, 0.05), (-0.68, 2.06, 0.06)], [0.1, 0.085, 0.08], "bark", 6, cap=False)
    disc(p, (-0.68, 2.06, 0.06), (-1, 0.42, 0.05), 0.08, "wood", 6, 0.002)
    twig(p, (0.05, 2.1, 0), (0.6, 2.6, -0.2), (0.95, 2.95, -0.3), 0.1)
    puffs = [Puff((1.0, 3.2, -0.3), (0.86, 0.72, 0.84), 6, 81).add(p, 3),
             Puff((-0.1, 3.75, 0.05), (1.15, 1.05, 1.12), 8, 83).add(p, 4)]
    return finish(p, nearest_puff(puffs), at=at)


def tree_tall(at):
    """Pappel: schmale, hohe Säule."""
    p = lib.Part("tree_tall")
    trunk(p, [(0, 0, 0), (0.0, 1.2, 0), (0.0, 2.2, 0)], [0.17, 0.15, 0.12])
    puffs = [Puff((0.02, 3.35, 0), (0.86, 1.75, 0.84), 9, 91, bump=0.45, flat=0.12).add(p, 4),
             Puff((-0.04, 5.0, 0.03), (0.62, 1.4, 0.6), 6, 93, bump=0.3, reach=0.5).add(p, 3)]
    return finish(p, nearest_puff(puffs), at=at)


def tree_twin(at):
    """Zwei Stämme aus einer Wurzel, jeder mit eigener Krone."""
    p = lib.Part("tree_twin")
    trunk(p, [(0, 0, 0), (0.42, 1.5, 0.1), (0.72, 2.6, 0.12)], [0.17, 0.13, 0.09])
    limb(p, [(-0.02, 0.35, 0), (-0.35, 1.3, -0.1), (-0.55, 2.2, -0.14)], [0.14, 0.11, 0.08], "bark", 6, cap=False)
    puffs = [Puff((0.82, 3.3, 0.14), (1.0, 1.12, 0.98), 8, 95).add(p, 4),
             Puff((-0.72, 2.75, -0.16), (0.9, 0.84, 0.88), 7, 97).add(p, 4)]
    return finish(p, nearest_puff(puffs), at=at)


def tree_apple(at):
    """Obstbaum: niedrig und rund, mit roten Äpfeln; einer liegt schon unten."""
    p = lib.Part("tree_apple")
    trunk(p, [(0, 0, 0), (0.05, 1.0, 0), (0.0, 1.6, 0)], [0.15, 0.13, 0.11])
    twig(p, (0.03, 1.05, 0), (-0.4, 1.5, 0.15), (-0.62, 1.8, 0.2), 0.075)
    crown = Puff((0, 2.45, 0), (1.32, 1.05, 1.3), 9, 101).add(p, 5)
    dots(p, crown, around(9, -0.45, 0.5, 5), 0.085, "red")
    for x, z in ((0.75, 0.4), (-0.35, 0.8)):
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.08)
        p.merge(bm, "red", Matrix.Translation((x, 0.1, z)))
    return finish(p, nearest_puff([crown]), at=at)


def tree_layers(at):
    """Etagenbaum: drei flache Wolken übereinander an einem geschwungenen Stamm."""
    p = lib.Part("tree_layers")
    trunk(p, [(0, 0, 0), (0.22, 1.4, 0.02), (-0.08, 2.6, 0), (0.05, 3.7, 0)], [0.19, 0.16, 0.11, 0.07])
    twig(p, (0.2, 1.5, 0), (0.65, 1.85, 0.1), (0.95, 2.02, 0.12), 0.08)
    twig(p, (-0.05, 2.5, 0), (-0.45, 2.8, -0.1), (-0.75, 2.95, -0.12), 0.07)
    puffs = [Puff((0.95, 2.25, 0.12), (0.98, 0.42, 0.9), 7, 111, flat=0.45).add(p, 3),
             Puff((-0.62, 3.15, -0.1), (1.05, 0.48, 0.98), 7, 113, flat=0.45).add(p, 3),
             Puff((0.12, 4.05, 0), (0.9, 0.56, 0.86), 7, 115, flat=0.4).add(p, 3)]
    return finish(p, nearest_puff(puffs), at=at)


def tree_dead(at):
    """Abgestorben: kahle Äste, Spechtloch und Baumpilze am Stamm."""
    p = lib.Part("tree_dead")
    trunk(p, [(0, 0, 0), (0.08, 1.4, 0), (-0.05, 2.6, 0.05), (0.12, 3.7, 0.1)], [0.2, 0.16, 0.11, 0.04], seg=8, roots=0.8)
    for a, y, l, up, r in ((0.4, 1.5, 0.95, 0.75, 0.075), (2.6, 1.95, 0.85, 0.7, 0.07), (4.4, 2.35, 0.75, 0.75, 0.055), (1.4, 2.8, 0.5, 0.6, 0.04)):
        e = Vector((0.03, y, 0.02))
        mid, tip = e + flat(a, l * 0.6) + Y * up * 0.45, e + flat(a + 0.25, l) + Y * up
        limb(p, [e, mid, tip], [r, r * 0.7, 0.012], "bark", 5, cap=False)
        limb(p, [mid, mid + flat(a - 0.7, l * 0.3) + Y * 0.32], [r * 0.5, 0.01], "bark", 4, cap=False)
    disc(p, (0.02, 2.05, 0.145), (0, 0, 1), 0.06, "ink", 8, 0.0)
    for y, a, r in ((0.75, 1.2, 0.17), (0.95, 1.55, 0.13), (1.12, 1.15, 0.1)):
        c = flat(a, 0.14) + Vector((0.05, y, 0))
        limb(p, [c - Y * 0.03, c, c + Y * 0.045], [r * 0.6, r, r * 0.4], "pollen", 7, cap=True)
    return finish(p, lambda v: 0.8 + 0.2 * lib.smooth(v.y / 3), at=at)


def birch_stem(p, pts, radii, notches, seg=7):
    trunk(p, pts, radii, "birch", seg, 0.35)
    for y, a in notches:
        # Punkt auf der Mittellinie in dieser Höhe
        for q, w, r0, r1 in zip(pts, pts[1:], radii, radii[1:]):
            if q[1] <= y <= w[1]:
                u = (y - q[1]) / (w[1] - q[1])
                c, r = Vector(q).lerp(Vector(w), u), r0 + (r1 - r0) * u
        d = flat(a)
        p.box(c + d * (r - 0.004), (0.11, 0.045, 0.022), "ink", r=0, rot=(0, math.pi / 2 - a, 0), seg=1)


def tree_birch_twin(at):
    p = lib.Part("tree_birch_twin")
    birch_stem(p, [(0.0, 0, 0), (0.3, 1.5, 0.08), (0.42, 2.8, 0.1)], [0.12, 0.1, 0.07], ((0.7, 0.6), (1.2, 2.4), (1.7, 4.9)))
    birch_stem(p, [(-0.12, 0, -0.05), (-0.42, 1.3, -0.1), (-0.6, 2.2, -0.1)], [0.1, 0.085, 0.06], ((0.6, 1.4), (1.05, 4.1), (1.6, 2.2)), 6)
    puffs = [Puff((0.5, 3.8, 0.1), (0.8, 1.35, 0.8), 9, 121, bump=0.5).add(p, 4),
             Puff((-0.7, 3.0, -0.1), (0.64, 1.0, 0.64), 7, 123, bump=0.5).add(p, 4)]
    return finish(p, nearest_puff(puffs), at=at)


def tree_birch_young(at):
    p = lib.Part("tree_birch_young")
    birch_stem(p, [(0, 0, 0), (0.05, 1.2, 0.02), (0.0, 2.4, 0)], [0.075, 0.062, 0.045], ((0.55, 1.0), (0.95, 3.4), (1.4, 5.3)), 6)
    puffs = [Puff((0.0, 2.95, 0), (0.6, 1.2, 0.58), 8, 127, bump=0.5).add(p, 4)]
    return finish(p, nearest_puff(puffs), at=at)


def tree_birch_lean(at):
    """Birke, die sich zur Seite neigt, mit hängenden Zweigpolstern."""
    p = lib.Part("tree_birch_lean")
    birch_stem(p, [(0, 0, 0), (0.0, 1.6, 0), (0.0, 3.2, 0)], [0.13, 0.11, 0.07], ((0.6, 1.2), (1.0, 3.0), (1.5, 0.8), (2.0, 4.6)))
    twig(p, (0, 2.1, 0), (0.45, 2.5, 0.1), (0.75, 2.55, 0.12), 0.05, "birch", 4)
    puffs = [Puff((0.05, 3.85, 0), (0.95, 1.2, 0.92), 9, 131, bump=0.5).add(p, 4),
             Puff((0.95, 2.45, 0.14), (0.42, 0.68, 0.42), 6, 133, bump=0.5).add(p, 3)]
    return bend(finish(p, nearest_puff(puffs), at=at), 0.75, -0.2, 4.0, 1.5)


# --- Nadelbäume -----------------------------------------------------------------------------

def tree_pine_young(at):
    return conifer("tree_pine_young", at, 3.4, 3, 1.18, 6, 21, foot=0.35)


def tree_pine_slim(at):
    return conifer("tree_pine_slim", at, 8.2, 7, 1.12, 5, 23, foot=0.8)


def tree_pine_bent(at):
    """Von Schnee und Wind krumm gedrückt."""
    return bend(conifer("tree_pine_bent", at, 6.2, 4, 1.5, 6, 25), 1.15, 0.25, 6.2, 2.2)


def tree_pine_bare(at):
    """Unten verkahlt: hoher nackter Stamm mit Aststummeln, Röcke erst weiter oben."""
    ob = conifer("tree_pine_bare", at, 7.6, 4, 1.45, 6, 27, foot=2.9)
    return ob


def tree_pine_scots(at):
    """Kiefer: langer gebogener Stamm, Schirm aus flachen Nadelwolken."""
    p = lib.Part("tree_pine_scots")
    trunk(p, [(0, 0, 0), (0.18, 1.8, 0.05), (0.02, 3.6, 0), (0.2, 4.9, 0)], [0.2, 0.17, 0.13, 0.08])
    twig(p, (0.05, 3.3, 0), (-0.55, 3.75, 0.15), (-0.95, 3.95, 0.2), 0.075)
    twig(p, (0.1, 3.9, 0), (0.7, 4.2, -0.15), (1.0, 4.35, -0.2), 0.065)
    puffs = [Puff((-1.0, 4.15, 0.2), (0.86, 0.4, 0.8), 6, 141, flat=0.5).add(p, 3),
             Puff((1.05, 4.6, -0.2), (0.82, 0.42, 0.78), 6, 143, flat=0.5).add(p, 3),
             Puff((0.2, 5.25, 0.02), (1.15, 0.55, 1.08), 7, 145, flat=0.45).add(p, 3)]
    return finish(p, nearest_puff(puffs), at=at)


def tree_pine_broken(at):
    """Sturmschaden: Spitze abgebrochen, heller Splitterrand, unten noch zwei Röcke."""
    p = lib.Part("tree_pine_broken")
    limb(p, [(0, -0.15, 0), (0, 0.3, 0), (0.0, 2.4, 0), (0.05, 3.9, 0)], [0.3, 0.21, 0.17, 0.13], "bark", 7, 0.5, cap=False)
    for k in range(4):
        a = k * TAU / 4 + 0.4
        limb(p, [Vector((0.05, 3.82, 0)) + flat(a, 0.07), Vector((0.05, 4.05 + 0.22 * ((k * 3) % 4) / 2, 0)) + flat(a, 0.09)], [0.075, 0.0], "wood", 4, cap=False)
    info = []
    seg = 14
    for y0, r, h, turn in ((0.95, 1.5, 1.35, 0.3), (1.95, 1.05, 1.15, 1.1)):
        bm = bmesh.new()
        rings = []
        for pr, py, wave in ((0.35, 0.16, 0.0), (0.93, -0.02, 1.0), (1.0, 0.06, 1.0), (0.66, 0.34, 0.5), (0.12, 0.86, 0.0)):
            rings.append([bm.verts.new((math.cos(turn + k * TAU / seg) * r * pr * (1 + 0.085 * wave * (-1) ** k), y0 + h * py - 0.09 * r * wave * (-1) ** k,
                                        math.sin(turn + k * TAU / seg) * r * pr * (1 + 0.085 * wave * (-1) ** k))) for k in range(seg)])
        for a, b in zip(rings, rings[1:]):
            for k in range(seg):
                bm.faces.new((a[k], b[k], b[(k + 1) % seg], a[(k + 1) % seg]))
        bm.normal_update()
        if sum(f.normal.dot(f.calc_center_median() - Vector((0, y0 + h * 0.3, 0))) for f in bm.faces) < 0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces)
        p.merge(bm, "tint")
        info.append((y0, h, r))
    limb(p, [(0.02, 3.1, 0), (0.5, 3.35, 0.2), (0.85, 3.3, 0.3)], [0.05, 0.035, 0.01], "bark", 4, cap=False)
    return finish(p, lambda v: 0.7 + 0.22 * lib.smooth(math.hypot(v.x, v.z) / 1.3) + 0.08 * min(1.0, v.y / 4), at=at)


# --- Büsche ---------------------------------------------------------------------------------

def bush_wide(at):
    """Flacher Bodendecker aus drei Polstern."""
    p = lib.Part("bush_wide")
    puffs = [Puff((-0.75, 0.24, 0.1), (0.66, 0.38, 0.62), 5, 151).add(p, 3), Puff((0.72, 0.22, -0.15), (0.7, 0.36, 0.64), 5, 153).add(p, 2),
             Puff((0.0, 0.32, 0.05), (0.7, 0.46, 0.7), 5, 155).add(p, 2)]
    return finish(p, nearest_puff(puffs), at=at)


def bush_berry(at):
    p = lib.Part("bush_berry")
    puff = Puff((0, 0.55, 0), (0.86, 0.8, 0.84), 8, 161, bump=0.5).add(p, 3)
    dots(p, puff, around(11, -0.1, 0.85, 7), 0.052, "red")
    return finish(p, nearest_puff([puff]), at=at)


def bush_bloom(at):
    """Blühender Strauch: Blüten sitzen in Büscheln auf der Kuppe."""
    p = lib.Part("bush_bloom")
    puff = Puff((0, 0.5, 0), (0.98, 0.74, 0.92), 7, 165, bump=0.55).add(p, 3)
    for d in around(9, 0.05, 0.95, 9):
        petals(p, puff.surface(d.normalized()) + d * 0.03, 0.13)
    return finish(p, nearest_puff([puff]), at=at)


def bush_tall(at):
    """Wacholder: aufrecht und schmal, mit zweitem Trieb."""
    p = lib.Part("bush_tall")
    puffs = [Puff((-0.08, 0.95, 0), (0.44, 1.12, 0.44), 8, 171, bump=0.42, flat=0.1).add(p, 3),
             Puff((0.38, 0.52, 0.14), (0.34, 0.64, 0.34), 6, 173, bump=0.42, flat=0.1).add(p, 2)]
    return finish(p, nearest_puff(puffs), at=at)


def fern(p, c, n, length, seed):
    """Farnwedel: gebogene, gefiederte Blätter im Kreis."""
    rnd = random.Random(seed)
    for i in range(n):
        a = i * TAU / n + rnd.uniform(-0.2, 0.2)
        d, s = flat(a), flat(a + math.pi / 2)
        l = length * rnd.uniform(0.8, 1.1)
        spine = [Vector(c) + d * l * u + Y * (l * (1.7 * u - 1.35 * u * u) - 0.02) for u in (0.05, 0.3, 0.6, 0.85, 1.0)]
        wide = [0.03, 0.17, 0.15, 0.08, 0.0]
        bm = bmesh.new()
        # Oberseite dachförmig, Unterseite flach: von allen Seiten geschlossen
        mid = [bm.verts.new(q + Y * 0.02) for q in spine]
        left = [bm.verts.new(q + s * w * length - Y * 0.05 * length) for q, w in zip(spine, wide)][:4]
        right = [bm.verts.new(q - s * w * length - Y * 0.05 * length) for q, w in zip(spine, wide)][:4]
        for k in range(4):
            if k < 3:
                bm.faces.new((mid[k], mid[k + 1], left[k + 1], left[k]))
                bm.faces.new((mid[k + 1], mid[k], right[k], right[k + 1]))
                bm.faces.new((left[k], left[k + 1], right[k + 1], right[k]))
            else:
                bm.faces.new((mid[3], mid[4], left[3]))
                bm.faces.new((mid[4], mid[3], right[3]))
                bm.faces.new((left[3], mid[4], right[3]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        p.merge(bm, "tint")


def bush_fern(at):
    p = lib.Part("bush_fern")
    fern(p, (0, 0, 0), 8, 0.95, 5)
    fern(p, (0.05, 0.12, 0), 5, 0.62, 8)
    return finish(p, lambda v: 0.66 + 0.34 * lib.smooth(v.y / 0.4), 60.0, at)


def bush_broom(at):
    """Ginster: aufrechte Ruten mit gelben Blüten."""
    rnd = random.Random(12)
    p = lib.Part("bush_broom")
    for i in range(15):
        a = i * 2.39996
        d = flat(a)
        r = 0.05 + 0.02 * i
        tip = d * (r + 0.18 + 0.03 * i) + Y * rnd.uniform(0.85, 1.35) * (1.0 - 0.018 * i)
        blade(p, d * r * 0.6 - Y * 0.05, tip, 0.045, bend=0.25)
        if i % 2 == 0:
            bm = bmesh.new()
            bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.055)
            p.merge(bm, "pollen", Matrix.Translation(tip - Y * 0.12))
    return finish(p, lambda v: 0.68 + 0.32 * lib.smooth(v.y / 0.8), 60.0, at)


def bush_dry(at):
    """Dürrer Wüstenbusch: verzweigtes Gestrüpp, wie ein Steppenläufer."""
    rnd = random.Random(14)
    p = lib.Part("bush_dry")
    for i in range(11):
        a = i * 2.39996
        up = 0.25 + 0.75 * (i % 4) / 3
        mid = flat(a, 0.32) + Y * (0.16 + 0.3 * up)
        tip = flat(a + 0.35, 0.66 - 0.22 * up) + Y * (0.22 + 0.62 * up)
        limb(p, [(0, -0.05, 0), mid, tip], [0.035, 0.026, 0.008], "tint", 4, cap=False)
        for s in (-1, 1):
            limb(p, [mid, mid + flat(a + s * 0.9, rnd.uniform(0.18, 0.3)) + Y * rnd.uniform(0.08, 0.24)], [0.02, 0.006], "tint", 3, cap=False)
    return finish(p, lambda v: 0.62 + 0.38 * lib.smooth(v.y / 0.6), 60.0, at)


# --- Steine ---------------------------------------------------------------------------------

def rock_slab(at):
    """Flache Platten, schräg geschichtet."""
    p = lib.Part("rock_slab")
    boulder(p, (0.0, 0.1, 0.0), (1.2, 0.3, 0.92), 31, 0.06, 0.2)
    boulder(p, (-0.18, 0.42, -0.08), (0.92, 0.22, 0.72), 33, 0.05, 0.55)
    boulder(p, (0.12, 0.66, 0.02), (0.55, 0.17, 0.5), 35, 0.04, -0.3)
    return finish(p, rock_shade, 50.0, at)


def rock_tall(at):
    """Stehender Stein mit einem kleinen davor."""
    p = lib.Part("rock_tall")
    boulder(p, (-0.05, 0.62, 0), (0.62, 1.12, 0.54), 41, 0.09, 0.4)
    boulder(p, (0.6, 0.08, 0.34), (0.4, 0.32, 0.36), 43, 0.05, 1.0)
    return finish(p, lambda v: 0.72 + 0.28 * lib.smooth((v.y + 0.1) / 1.5), 50.0, at)


def rock_pile(at):
    """Geröll: fünf kleinere Brocken beieinander."""
    p = lib.Part("rock_pile")
    for i, (x, y, z, s) in enumerate(((-0.55, 0.12, 0.1, 0.46), (0.12, 0.16, -0.38, 0.5), (0.68, 0.08, 0.12, 0.4), (0.05, 0.1, 0.52, 0.38), (0.06, 0.46, 0.02, 0.36))):
        boulder(p, (x, y, z), (s * 1.1, s * 0.8, s), 50 + i, 0.045, i * 1.3)
    return finish(p, rock_shade, 50.0, at)


def rock_moss(at):
    """Bemooster Findling: ein grünes Kissen auf der Schattenseite, dazu Farn."""
    p = lib.Part("rock_moss")
    boulder(p, (0, 0.3, 0), (1.0, 0.78, 0.86), 61, 0.1)
    Puff((-0.20, 0.725, -0.10), (0.66, 0.21, 0.58), 7, 63, flat=0.2).add(p, 3, "leaf")
    Puff((0.50, 0.60, 0.30), (0.40, 0.22, 0.38), 4, 65, flat=0.2).add(p, 2, "leaf")
    return finish(p, rock_shade, 60.0, at)


def rock_split(at):
    """Geborstener Brocken, in dessen Spalt ein Bäumchen wächst."""
    p = lib.Part("rock_split")
    boulder(p, (-0.52, 0.32, 0), (0.6, 0.8, 0.82), 71, 0.08, 0.06)
    boulder(p, (0.52, 0.26, 0.06), (0.52, 0.66, 0.74), 73, 0.08, -0.1)
    limb(p, [(0, 0.0, 0), (0.04, 0.6, 0.02), (0.0, 1.05, 0)], [0.05, 0.04, 0.025], "bark", 5, cap=False)
    Puff((0.0, 1.22, 0), (0.36, 0.34, 0.36), 5, 75).add(p, 2, "leaf")
    return finish(p, rock_shade, 55.0, at)


# --- Kakteen --------------------------------------------------------------------------------

def cactus_shade(h):
    return lambda v: (0.74 + 0.26 * lib.smooth(v.y / h * 1.3)) * nature.GROOVES.get(nature._key(v), 1.0)


def cactus_many(at):
    """Alter Kandelaber mit vier Armen."""
    return nature.cactus("cactus_many", at, 3.3, [(0.2, 1.0, 0.74, 1.25), (1.9, 1.5, 0.66, 0.95), (3.5, 0.85, 0.78, 0.8), (4.9, 1.8, 0.6, 0.7)])


def cactus_young(at):
    nature.GROOVES.clear()
    p = lib.Part("cactus_young")
    column(p, [(0, -0.1, 0), (0, 0.4, 0), (0, 1.1, 0)], 0.27, 14)
    column(p, [(0.42, -0.1, 0.18), (0.44, 0.2, 0.2), (0.45, 0.42, 0.2)], 0.17, 10)
    petals(p, Vector((0, 1.34, 0)), 0.14)
    return finish(p, cactus_shade(1.3), at=at)


def cactus_barrel(at):
    """Drei Kugelkakteen, jeder mit Blüte."""
    nature.GROOVES.clear()
    p = lib.Part("cactus_barrel")
    for x, z, r, h in ((-0.2, 0, 0.46, 0.82), (0.55, 0.22, 0.32, 0.52), (0.2, -0.52, 0.26, 0.4)):
        c = Vector((x, 0, z))
        limb(p, [c - Y * 0.08, c + Y * h * 0.25, c + Y * h * 0.6, c + Y * h * 0.88, c + Y * h], [r * 0.7, r, r * 0.97, r * 0.55, 0.0], "tint", 16 if r > 0.4 else 12, ribs=8 if r > 0.4 else 6, rib=0.1)
        petals(p, c + Y * (h + 0.03), r * 0.42)
    return finish(p, cactus_shade(0.8), at=at)


def cactus_prickly(at):
    """Feigenkaktus: flache Ohren, aufeinandergewachsen, mit roten Früchten."""
    p = lib.Part("cactus_prickly")

    def pad(c, r, tall, yaw, tilt, fruits=0):
        m = Matrix.Translation(Vector(c)) @ Matrix.Rotation(yaw, 4, "Y") @ Matrix.Rotation(tilt, 4, "Z")
        dirs, faces = nature.geodesic(2)
        bm = bmesh.new()
        vs = [bm.verts.new((d.x * r, tall + d.y * tall, d.z * 0.1)) for d in dirs]
        for f in faces:
            bm.faces.new([vs[i] for i in f])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        p.merge(bm, "tint", m)
        for k in range(fruits):
            a = math.pi / 2 + (k - (fruits - 1) / 2) * 0.55
            fruit = bmesh.new()
            bmesh.ops.create_icosphere(fruit, subdivisions=1, radius=0.06)
            p.merge(fruit, "blossom", m @ Matrix.Translation((math.cos(a) * r, tall + math.sin(a) * tall + 0.02, 0)))

    pad((0, -0.05, 0), 0.4, 0.46, 0.2, 0.05)
    pad((0.24, 0.62, 0.04), 0.3, 0.36, 0.5, -0.55, 3)
    pad((-0.24, 0.66, -0.02), 0.32, 0.38, -0.2, 0.5, 2)
    pad((-0.02, 0.82, 0), 0.26, 0.32, 0.9, -0.02, 3)
    pad((0.55, -0.05, 0.3), 0.28, 0.32, 1.2, -0.35, 2)
    pad((-0.45, 1.2, -0.02), 0.2, 0.24, 0.1, 0.2, 1)
    return finish(p, lambda v: 0.74 + 0.26 * lib.smooth(v.y / 1.2), at=at)


# --- Ufer und Totholz -----------------------------------------------------------------------

def reed_low(at):
    """Seggenbult: viele kurze, weit überhängende Halme."""
    rnd = random.Random(33)
    p = lib.Part("reed_low")
    for i in range(16):
        d = flat(i * 2.39996)
        r = 0.05 + 0.014 * i
        blade(p, d * r - Y * 0.5, d * (r + rnd.uniform(0.3, 0.55)) + Y * rnd.uniform(0.35, 0.72), 0.04, bend=0.45)
    return finish(p, lambda v: 0.68 + 0.32 * lib.smooth(v.y / 0.6 + 0.2), 50.0, at)


def reed_plume(at):
    """Pampasartiges Rohr: hohe Halme mit hellen Fahnen."""
    rnd = random.Random(35)
    p = lib.Part("reed_plume")
    for i in range(8):
        d = flat(i * 2.39996)
        r = 0.07 + 0.03 * i
        blade(p, d * r - Y * 0.6, d * (r + rnd.uniform(0.2, 0.42)) + Y * rnd.uniform(0.7, 1.1), 0.036, bend=0.5)
    for i, h in enumerate((1.75, 1.5, 1.6, 1.3)):
        d = flat(0.7 + i * 1.9)
        foot, top = d * 0.12 - Y * 0.6, d * 0.34 + Y * h
        limb(p, [foot, top], [0.017, 0.012], "tint", 3, cap=False)
        limb(p, [top - Y * 0.42 - d * 0.03, top - Y * 0.2, top + d * 0.05 + Y * 0.04], [0.02, 0.07, 0.0], "pollen", 5, cap=False)
    return finish(p, lambda v: 0.7 + 0.3 * lib.smooth(v.y / 0.9 + 0.2), 50.0, at)


def reed_iris(at):
    """Sumpfschwertlilie: breite Schwertblätter, drei gelbe Blüten."""
    rnd = random.Random(37)
    p = lib.Part("reed_iris")
    for i in range(10):
        d = flat(i * 2.39996)
        r = 0.05 + 0.03 * i
        blade(p, d * r - Y * 0.55, d * (r + rnd.uniform(0.05, 0.2)) + Y * rnd.uniform(0.55, 0.9), 0.055, bend=0.2)
    for x, z, h in ((0.08, 0.05, 1.0), (-0.22, 0.1, 0.86), (0.12, -0.24, 0.92)):
        limb(p, [(x, -0.5, z), (x, h, z)], [0.016, 0.014], "tint", 3, cap=False)
        petals(p, Vector((x, h, z)), 0.13, "pollen")
    return finish(p, lambda v: 0.7 + 0.3 * lib.smooth(v.y / 0.8 + 0.2), 50.0, at)


def stump_moss(at):
    """Vermoderter Stumpf mit Moospolster und Pilzen."""
    p = lib.Part("stump_moss")
    limb(p, [(0, -0.12, 0), (0, 0.12, 0), (0.02, 0.3, 0), (0.02, 0.36, 0)], [0.44, 0.34, 0.3, 0.27], "bark", 10, 0.25)
    Puff((-0.04, 0.38, -0.05), (0.3, 0.13, 0.28), 6, 201, flat=0.2).add(p, 3, "leaf")
    Puff((0.34, 0.06, -0.2), (0.24, 0.12, 0.2), 4, 203, flat=0.2).add(p, 2, "leaf")
    for x, z, h, r in ((0.3, 0.28, 0.2, 0.09), (0.18, 0.4, 0.14, 0.065), (0.42, 0.14, 0.12, 0.055)):
        limb(p, [(x, -0.04, z), (x, h, z)], [r * 0.4, r * 0.3], "birch", 4, cap=False)
        limb(p, [(x, h * 0.85, z), (x, h * 0.95, z), (x, h * 1.5, z)], [r * 0.4, r, 0.0], "red", 7, cap=False)
    return finish(p, None, 50.0, at)


def stump_tall(at):
    """Abgebrochener Stamm mit Splittern und einem Trieb."""
    p = lib.Part("stump_tall")
    limb(p, [(0, -0.12, 0), (0, 0.15, 0), (0.03, 0.8, 0)], [0.4, 0.29, 0.24], "bark", 9, 0.35, cap=False)
    disc(p, (0.03, 0.8, 0), Y, 0.235, "wood", 9, -0.02)
    for k in range(6):
        c = Vector((0.03, 0.76, 0)) + flat(k * TAU / 6, 0.18)
        limb(p, [c, c + Y * (0.16 + 0.3 * ((k * 5) % 6) / 5) + flat(k * TAU / 6, 0.03)], [0.07, 0.0], "wood" if k % 2 else "bark", 4, cap=False)
    for s in (-1, 1):
        blade(p, (0.2, 0.5, 0.1), (0.42 + s * 0.06, 0.82 + s * 0.05, 0.2 + s * 0.1), 0.04)
    return finish(p, None, 45.0, at)


def stump_log(at):
    """Umgestürzter Stamm: liegt längs, Schnittflächen hell, Pilze und Moos obenauf."""
    p = lib.Part("stump_log")
    a, b = Vector((-1.0, 0.2, 0.12)), Vector((1.05, 0.17, -0.1))
    limb(p, [a, a.lerp(b, 0.35) + Y * 0.03, a.lerp(b, 0.7), b], [0.27, 0.25, 0.235, 0.21], "bark", 10, cap=False)
    axis = (b - a).normalized()
    disc(p, a, -axis, 0.268, "wood", 10, 0.0)
    disc(p, a, -axis, 0.13, "bark", 8, 0.004)
    disc(p, b, axis, 0.208, "wood", 10, 0.0)
    limb(p, [(0.35, 0.3, 0), (0.5, 0.62, 0.1)], [0.08, 0.06], "bark", 6, cap=False)
    disc(p, (0.5, 0.62, 0.1), (0.4, 0.9, 0.25), 0.06, "wood", 6, 0.002)
    Puff((-0.35, 0.42, 0.04), (0.42, 0.11, 0.2), 6, 211, flat=0.2).add(p, 2, "leaf")
    for x in (-0.8, -0.62, 0.1):
        limb(p, [(x, 0.2, 0.3), (x, 0.24, 0.3), (x, 0.28, 0.28)], [0.07, 0.12, 0.05], "pollen", 6)
    return finish(p, None, 45.0, at)


# --- Kleines am Boden -----------------------------------------------------------------------

def grass_tall(at):
    """Hohes Gras mit drei Ähren."""
    rnd = random.Random(41)
    p = lib.Part("grass_tall")
    for i in range(4):
        d = flat(i * TAU / 4 + rnd.uniform(-0.3, 0.3))
        blade(p, d * 0.04 - Y * 0.04, d * rnd.uniform(0.16, 0.28) + Y * rnd.uniform(0.36, 0.55), 0.03, bend=0.5)
    for a, h in ((0.9, 0.72), (3.2, 0.6)):
        d = flat(a)
        blade(p, d * 0.02 - Y * 0.04, d * 0.16 + Y * h, 0.014)
        limb(p, [d * 0.12 + Y * (h - 0.16), d * 0.155 + Y * (h - 0.06), d * 0.19 + Y * (h + 0.03)], [0.006, 0.03, 0.0], "pollen", 3, cap=False)
    return finish(p, lambda v: 0.7 + 0.3 * lib.smooth(v.y / 0.4), 50.0, at)


def grass_low(at):
    """Kurzer dichter Büschel."""
    rnd = random.Random(43)
    p = lib.Part("grass_low")
    for i in range(6):
        d = flat(i * 2.39996)
        r = 0.02 + 0.02 * i
        blade(p, d * r - Y * 0.03, d * (r + rnd.uniform(0.08, 0.16)) + Y * rnd.uniform(0.12, 0.22), 0.034)
    return finish(p, lambda v: 0.7 + 0.3 * lib.smooth(v.y / 0.16), 50.0, at)


def grass_leaf(at):
    """Wegerich: breite Blätter flach am Boden, in der Mitte ein Kolben."""
    p = lib.Part("grass_leaf")
    for i in range(6):
        a = i * TAU / 6 + 0.2 * (i % 2)
        d, s = flat(a), flat(a + math.pi / 2)
        l = 0.24 + 0.05 * (i % 3)
        q = [d * 0.03 - Y * 0.02, d * l * 0.55 + s * 0.075 + Y * 0.075, d * l + Y * 0.06, d * l * 0.55 - s * 0.075 + Y * 0.075, d * l * 0.5 + Y * 0.045]
        bm = bmesh.new()
        v = [bm.verts.new(x) for x in q]
        for f in ((0, 4, 1), (1, 4, 2), (2, 4, 3), (3, 4, 0)):
            bm.faces.new([v[k] for k in f])
        bm.normal_update()
        if sum(f.normal.y for f in bm.faces) < 0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces)
        p.merge(bm, "tint")
    limb(p, [(0, -0.02, 0), (0.02, 0.26, 0.01)], [0.011, 0.009], "tint", 3, cap=False)
    limb(p, [(0.02, 0.22, 0.01), (0.021, 0.27, 0.01), (0.024, 0.36, 0.01)], [0.012, 0.022, 0.0], "bark", 4, cap=False)
    return finish(p, lambda v: 0.72 + 0.28 * lib.smooth(v.y / 0.12), 50.0, at)


def flower_daisy(at):
    """Gänseblümchen: fünf kleine Blüten dicht über dem Boden."""
    p = lib.Part("flower_daisy")
    for i in range(4):
        q = flat(i * 2.39996 + 0.4, 0.07 + 0.045 * i)
        top = q * 1.15 + Y * (0.17 - 0.02 * i)
        limb(p, [q - Y * 0.03, top], [0.012, 0.009], "leaf", 3, cap=False)
        bm = bmesh.new()
        n, r = 6, 0.066
        mid = bm.verts.new(top)
        ring = [bm.verts.new(top + flat(k * TAU / n, r) + Y * 0.012) for k in range(n)]
        for k in range(n):
            bm.faces.new((mid, ring[(k + 1) % n], ring[k]))
        p.merge(bm, "tint")
        limb(p, [top, top + Y * 0.03], [0.026, 0.0], "pollen", 3, cap=False)
    return finish(p, None, 50.0, at)


def flower_lupin(at):
    """Lupinen: zwei hohe Blütenkerzen über Blättern."""
    p = lib.Part("flower_lupin")
    for x, z, h in ((0.03, 0.0, 0.62), (-0.13, 0.09, 0.46)):
        limb(p, [(x, -0.04, z), (x, h * 0.45, z)], [0.016, 0.014], "leaf", 3, cap=False)
        limb(p, [(x, h * 0.38, z), (x, h * 0.45, z), (x * 1.1, h * 0.75, z), (x * 1.15, h, z)], [0.02, 0.062, 0.045, 0.0], "tint", 5, cap=False)
    for a in (0.5, 2.6, 4.4):
        blade(p, (0, -0.02, 0), flat(a, 0.2) + Y * 0.14, 0.03, "leaf")
    return finish(p, lambda v: 0.75 + 0.25 * lib.smooth(v.y / 0.6), 40.0, at)


def flower_poppy(at):
    """Mohn: offene Schalen auf dünnen Stielen, eine Knospe."""
    p = lib.Part("flower_poppy")
    for x, z, h, r in ((0.02, 0.03, 0.42, 0.095), (0.17, -0.1, 0.33, 0.08)):
        top = Vector((x * 1.3, h, z * 1.3))
        limb(p, [(x * 0.5, -0.04, z * 0.5), top], [0.013, 0.01], "leaf", 3, cap=False)
        limb(p, [top - Y * 0.01, top + Y * 0.045, top + Y * 0.05, top + Y * 0.012], [0.02, r, r * 0.8, 0.0], "tint", 5, cap=False)
        limb(p, [top + Y * 0.012, top + Y * 0.05], [0.026, 0.0], "ink", 3, cap=False)
    limb(p, [(-0.06, -0.04, -0.04), (-0.13, 0.26, -0.07)], [0.012, 0.009], "leaf", 3, cap=False)
    limb(p, [(-0.13, 0.25, -0.07), (-0.135, 0.285, -0.07), (-0.14, 0.33, -0.07)], [0.01, 0.026, 0.0], "leaf", 3, cap=False)
    return finish(p, None, 50.0, at)


def flower_puff(at):
    """Löwenzahn: eine gelbe Blüte und zwei Pusteblumen."""
    p = lib.Part("flower_puff")
    for x, z, h, mat in ((0.0, 0.02, 0.3, "white"), (0.13, -0.08, 0.21, "white"), (-0.12, -0.05, 0.15, "pollen")):
        top = Vector((x * 1.3, h, z * 1.3))
        limb(p, [(x * 0.5, -0.04, z * 0.5), top], [0.011, 0.009], "leaf", 3, cap=False)
        if mat == "white":
            bm = bmesh.new()
            bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.062)
            p.merge(bm, mat, Matrix.Translation(top + Y * 0.04))
        else:
            limb(p, [top, top + Y * 0.018, top + Y * 0.03], [0.02, 0.06, 0.0], mat, 6, cap=False)
    return finish(p, None, 80.0, at)


def mushroom_fly(at):
    """Fliegenpilz mit weißen Tupfen."""
    p = lib.Part("mushroom_fly")
    limb(p, [(0, -0.04, 0), (0, 0.17, 0)], [0.05, 0.034], "birch", 5, cap=False)
    limb(p, [(0, 0.14, 0), (0, 0.155, 0), (0, 0.23, 0), (0, 0.27, 0)], [0.04, 0.14, 0.09, 0.0], "red", 8, cap=False)
    for a, r, y in ((0.3, 0.1, 0.205), (2.2, 0.095, 0.21), (4.2, 0.1, 0.205), (1.2, 0.03, 0.262)):
        disc(p, flat(a, r) + Y * y, flat(a, 0.7 if r > 0.05 else 0.2) + Y, 0.022, "white", 4, 0.004)
    return finish(p, None, 60.0, at)


def mushroom_thin(at):
    """Tintlinge: vier schlanke Hüte im Büschel."""
    p = lib.Part("mushroom_thin")
    for x, z, h in ((0, 0, 0.24), (0.07, 0.04, 0.17), (-0.06, 0.05, 0.15), (0.02, -0.07, 0.12)):
        limb(p, [(x * 0.7, -0.04, z * 0.7), (x, h * 0.7, z)], [0.014, 0.012], "birch", 3, cap=False)
        limb(p, [(x, h * 0.55, z), (x, h * 0.8, z), (x, h * 1.05, z)], [0.042, 0.034, 0.0], "tint", 5, cap=False)
    return finish(p, None, 60.0, at)


TREES = [tree_young, tree_staked, tree_wide, tree_windswept, tree_hollow, tree_tall, tree_twin, tree_apple, tree_layers, tree_dead,
         tree_birch_twin, tree_birch_young, tree_birch_lean]
PINES = [tree_pine_young, tree_pine_slim, tree_pine_bent, tree_pine_bare, tree_pine_scots, tree_pine_broken]
BUSHES = [bush_wide, bush_berry, bush_bloom, bush_tall, bush_fern, bush_broom, bush_dry]
ROCKS = [rock_slab, rock_tall, rock_pile, rock_moss, rock_split]
CACTI = [cactus_many, cactus_young, cactus_barrel, cactus_prickly]
SHORE = [reed_low, reed_plume, reed_iris, stump_moss, stump_tall, stump_log]
SMALL = [grass_tall, grass_low, grass_leaf, flower_daisy, flower_lupin, flower_poppy, flower_puff, mushroom_fly, mushroom_thin]
