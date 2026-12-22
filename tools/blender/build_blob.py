"""Baut die Blobs und ihre Hüte: assets/models/blob.glb und assets/models/hats.glb.

Ausführen: über das Blender-MCP oder ohne Fenster mit
    blender -b --factory-startup -P tools/blender/build_blob.py -- --preview <ordner>

Ein Blob ist simpel, aber aus einem Guss: Bohnenkörper mit leichter Taille, Augen mit
drehbaren Lidern und Pupillen, Brauen, mehrere Münder zum Umschalten, Arme mit Händen,
Füße mit Sohle. Jedes bewegliche Teil ist ein eigenes Objekt mit Ursprung am Gelenk
(actors/blob/blob_model.gd bewegt sie). Bauchfleck, Wangen und Verlauf malt der Shader
actors/blob/blob_skin.gdshader; dessen Maße müssen zu body_r() passen.

Maße im Körperraum wie BlobVisual: Boden y = 0, Bauchmitte y = 0,6, Scheitel y = 1,224,
vorn ist -z. Im Spiel wird alles mit BlobVisual.SIZE vergrößert.
"""

import importlib
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib

importlib.reload(lib)
from swf_lib import MATS, Part, ball, drop, to_object

MID, HALF, RAD = 0.6, 0.624, 0.42
TOP = MID + HALF
EYE = (0.128, 0.835)           # Augenmitte (x, y)
EYE_R = 0.100
EYE_OUT = 0.045                # so weit steht das Auge aus dem Körper
MOUTH_Y = 0.70
SHOULDER = (0.376, 0.62)       # wie BlobRagdoll


# --- Körperform ---------------------------------------------------------------------------

def body_r(y):
    """Radius des Körpers auf Höhe y: Bohne mit leichter Taille, unten etwas breiter."""
    u = max(-1.0, min(1.0, (y - MID) / HALF))
    r = RAD * (1.0 - abs(u) ** 2.25) ** (1.0 / 2.25)
    return r * (1.0 - 0.055 * u) * (1.0 - 0.035 * math.exp(-((u - 0.06) / 0.24) ** 2))


def belly(y):
    """Bäuchlein: schiebt die Vorderseite unten etwas vor."""
    return 0.022 * math.exp(-((y - 0.38) / 0.2) ** 2)


def surf(x, y, out=0.0):
    """Punkt auf der Vorderseite, um out entlang der Normalen versetzt."""
    def at(px, py):
        r = body_r(py)
        c = math.sqrt(max(r * r - px * px, 0.0))
        return Vector((px, py, -c - belly(py) * c / max(r, 1e-4)))
    p = at(x, y)
    if out == 0.0:
        return p
    e = 0.004
    n = (at(x, y + e) - at(x, y - e)).cross(at(x + e, y) - at(x - e, y)).normalized()
    return p + (n if n.z < 0 else -n) * out


def lathe_y(p, prof, mat, seg=40, ripple=None, xf=None):
    """Drehkörper um die Hochachse; prof: [(y, r)] von unten nach oben, ripple(winkel, y) -> Zusatzradius."""
    bm = bmesh.new()
    rings = []
    for y, r in prof:
        if r < 1e-4:
            rings.append([bm.verts.new((0, y, 0))])
            continue
        ring = []
        for k in range(seg):
            a = k * math.tau / seg
            q = r + (ripple(a, y) if ripple else 0.0)
            ring.append(bm.verts.new((q * math.cos(a), y, q * math.sin(a))))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for k in range(seg):
            j = (k + 1) % seg
            if len(a) == 1:
                bm.faces.new((a[0], b[k], b[j]))
            elif len(b) == 1:
                bm.faces.new((a[k], b[0], a[j]))
            else:
                bm.faces.new((a[k], b[k], b[j], a[j]))
    if len(rings[0]) > 1 and len(rings[-1]) > 1 and prof[0] != prof[-1]:
        for k in range(seg):
            j = (k + 1) % seg
            bm.faces.new((rings[-1][k], rings[0][k], rings[0][j], rings[-1][j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return p.merge(bm, mat, xf)


def fuse(blobs, voxel, smooth, tris, fine=None):
    """Kugeln und Kapseln zu einer weichen Form verschmelzen. blobs: [(a, b, ra, rb)] mit Radien an den Enden.
    fine(Punkt): wo das Netz beim Sparen feiner bleiben soll."""
    bm = bmesh.new()
    for a, b, ra, rb in blobs:
        a, b = Vector(a), Vector(b)
        n = max(2, int((b - a).length / (min(ra, rb) * 0.35)) + 1)
        for i in range(n):
            t = i / (n - 1)
            one = bmesh.new()
            bmesh.ops.create_icosphere(one, subdivisions=3, radius=ra + (rb - ra) * t)
            bmesh.ops.translate(one, verts=one.verts, vec=a + (b - a) * t)
            me = bpy.data.meshes.new("tmp")
            one.to_mesh(me)
            one.free()
            bm.from_mesh(me)
            bpy.data.meshes.remove(me)
    ob = to_object(bm, None)
    m = ob.modifiers.new("Verschmelzen", "REMESH")
    m.mode, m.voxel_size = "VOXEL", voxel
    m = ob.modifiers.new("Glatt", "SMOOTH")
    m.factor, m.iterations = 0.5, smooth
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg), depsgraph=dg)
    me.calc_loop_triangles()
    count = len(me.loop_triangles)
    ob.modifiers.clear()
    ob.data = me
    m = ob.modifiers.new("Sparen", "DECIMATE")
    m.ratio = min(1.0, tris / count)
    if fine:
        group = ob.vertex_groups.new(name="fein")
        for v in ob.data.vertices:
            group.add([v.index], 0.5 if fine(v.co) else 1.0, "REPLACE")
        m.vertex_group, m.vertex_group_factor = group.name, 0.1   # volles Gewicht wird gröber
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    small = bpy.data.meshes.new_from_object(ob.evaluated_get(dg), depsgraph=dg)
    out = bmesh.new()
    out.from_mesh(small)
    for layer in out.verts.layers.deform.values():      # sonst zählt „fein“ später als Knochen
        out.verts.layers.deform.remove(layer)
    drop(ob)
    bpy.data.meshes.remove(small)
    return out


def cap(radius, angle, center=(0.0, 0.0), rings=5, seg=24, squash=1.0):
    """Runde Scheibe auf einer Kugel um den Ursprung, Blick nach -z; center: (seitlich, hoch) in Radiant."""
    bm = bmesh.new()
    turn = Matrix.Rotation(center[1], 3, "X") @ Matrix.Rotation(-center[0], 3, "Y")
    def at(t, a):
        v = Vector((math.sin(t) * math.cos(a) * squash, math.sin(t) * math.sin(a), -math.cos(t)))
        return bm.verts.new(turn @ v.normalized() * radius)
    prev = [at(0.0, 0.0)]
    for i in range(1, rings + 1):
        ring = [at(angle * i / rings, k * math.tau / seg) for k in range(seg)]
        for k in range(seg):
            j = (k + 1) % seg
            if len(prev) == 1:
                bm.faces.new((prev[0], ring[k], ring[j]))
            else:
                bm.faces.new((prev[k], ring[k], ring[j], prev[j]))
        prev = ring
    bm.normal_update()
    if sum(f.normal.dot(f.calc_center_median()) for f in bm.faces) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    return bm


def decal(p, outline, mat, y=MOUTH_Y, base=0.002, dome=0.006, rings=4):
    """Umriss (x, y um die Mundmitte) als leicht gewölbtes Kissen auf den Körper legen."""
    cx = sum(q[0] for q in outline) / len(outline)
    cy = sum(q[1] for q in outline) / len(outline)
    bm = bmesh.new()
    prev = [bm.verts.new(surf(cx, y + cy, base + dome))]
    n = len(outline)
    loops = [(i / rings, base + dome * (1.0 - (i / rings) ** 2)) for i in range(1, rings + 1)] + [(1.03, -0.006)]
    for t, h in loops:
        ring = [bm.verts.new(surf(cx + (q[0] - cx) * t, y + cy + (q[1] - cy) * t, h)) for q in outline]
        for k in range(n):
            j = (k + 1) % n
            if len(prev) == 1:
                bm.faces.new((prev[0], ring[k], ring[j]))
            else:
                bm.faces.new((prev[k], ring[k], ring[j], prev[j]))
        prev = ring
    bm.normal_update()
    if sum(f.normal.z for f in bm.faces) > 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    p.merge(bm, mat)


def oval(w, h, seg=28, y=0.0, power=2.0):
    out = []
    for k in range(seg):
        a = k * math.tau / seg
        c, s = math.cos(a), math.sin(a)
        out.append((math.copysign(abs(c) ** (2 / power), c) * w, y + math.copysign(abs(s) ** (2 / power), s) * h))
    return out


# --- Blob ---------------------------------------------------------------------------------

def body():
    p = Part("Body", 0, (0, 0, 0))
    n = 34
    prof = []
    for i in range(n + 1):
        y = MID - HALF * math.cos(math.pi * i / n)
        prof.append((y, 0.0 if i in (0, n) else body_r(y)))
    lathe_y(p, prof, "skin", 52)
    for v in p.bm.verts:
        r = max(math.hypot(v.co.x, v.co.z), 1e-4)
        if v.co.z < 0:
            v.co.z -= belly(v.co.y) * (-v.co.z / r)
    p.build(180)


def eyes():
    for s, tag in ((-1, "L"), (1, "R")):
        c = surf(s * EYE[0], EYE[1])
        c = Vector((c.x * 0.97, c.y, c.z + EYE_R - EYE_OUT))
        out = (s * 0.25, 0.25, -0.9)
        p = Part("Eye" + tag, 1, out, tuple(c))
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=4, radius=EYE_R)
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z > 0.01], context="VERTS")
        p.merge(bm, "eye", Matrix.Translation(c))
        # Glanzpunkte bleiben stehen, wenn die Pupille wandert
        p.merge(cap(EYE_R + 0.0042, 0.105, (0.17, 0.26), 3, 16), "shine", Matrix.Translation(c))
        p.merge(cap(EYE_R + 0.0042, 0.05, (-0.2, -0.16), 2, 12), "shine", Matrix.Translation(c))
        p.build(180)
        q = Part("Pupil" + tag, 1, (0, 0, -0.12), tuple(c), parent="Eye" + tag)
        q.merge(cap(EYE_R + 0.0022, 0.53, (0, 0), 6, 32), "pupil", Matrix.Translation(c))
        q.build(180)
        for name, up in (("LidUp", 1), ("LidLow", -1)):
            lid = Part(name + tag, 1, (0, up * 0.12, -0.05), tuple(c), parent="Eye" + tag)
            r = EYE_R + 0.0065
            bm = bmesh.new()
            bmesh.ops.create_icosphere(bm, subdivisions=4, radius=r)
            geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
            bmesh.ops.bisect_plane(bm, geom=geom, dist=1e-5, plane_co=(0, 0, 0), plane_no=(0, -up, 0), clear_outer=True)
            lid.merge(bm, "skin", Matrix.Translation(c))
            rim = [c + Vector((r * 0.985 * math.cos(a), 0, -r * 0.985 * math.sin(a))) for a in [math.pi * k / 24 for k in range(25)]]
            lid.tube(rim, 0.0075, "skin", seg=8)
            lid.build(180)
        # Braue: weicher Balken mit leichtem Bogen
        b0 = surf(s * EYE[0], 0.99, 0.008)
        brow = Part("Brow" + tag, 1, (s * 0.1, 0.45, -0.5), tuple(b0))
        pts = [(s * EYE[0] - 0.043 + 0.086 * k / 6, 0.99 - 0.010 * ((k - 3) / 3) ** 2) for k in range(7)]
        brow.merge(fuse([(surf(*pts[k], 0.008), surf(*pts[k + 1], 0.008), 0.0145, 0.0145) for k in range(6)], 0.0035, 6, 260), "brow")
        brow.build(180)


def mouths():
    arc = lambda w, h, n=15: [(w * math.cos(a), -h * math.sin(a)) for a in [math.pi * (0.06 + 0.88 * k / (n - 1)) for k in range(n)]]

    def line(p, pts, r=0.0115):
        path = [surf(x, MOUTH_Y + y, 0.002) for x, y in pts]
        p.tube(path, r, "mouth", seg=10)
        for q in (path[0], path[-1]):
            p.merge(ball(r * 1.02), "mouth", Matrix.Translation(q))

    out = (0, -0.1, -0.7)
    p = Part("MouthSmile", 1, out, tuple(surf(0, MOUTH_Y)))
    line(p, [(x, y + 0.016) for x, y in arc(0.062, 0.042)])
    p.build(180)

    p = Part("MouthOpen", 1, out, tuple(surf(0, MOUTH_Y)))             # Lachen mit Zunge
    shape = [(0.074 * math.cos(a), (0.018 if math.sin(a) > 0 else 0.066) * math.copysign(abs(math.sin(a)) ** 0.8, math.sin(a)) + 0.012)
             for a in [k * math.tau / 36 for k in range(36)]]
    decal(p, shape, "mouth", dome=0.004)
    decal(p, [(x, y - 0.030) for x, y in oval(0.040, 0.017)], "tongue", base=0.006, dome=0.005)
    p.build(180)

    p = Part("MouthOh", 1, out, tuple(surf(0, MOUTH_Y)))                # erschrocken
    decal(p, oval(0.032, 0.044), "mouth", dome=0.004)
    p.build(180)

    p = Part("MouthGrit", 1, out, tuple(surf(0, MOUTH_Y)))              # zusammengebissene Zähne
    decal(p, oval(0.066, 0.031, power=3.2), "mouth", dome=0.003)
    decal(p, oval(0.056, 0.021, power=3.4), "eye", base=0.005, dome=0.003)
    line(p, [(-0.054 + 0.108 * k / 10, 0.0) for k in range(11)], 0.0036)
    for x in (-0.027, 0.0, 0.027):
        p.tube([surf(x, MOUTH_Y + y, 0.0075) for y in (-0.018, 0.0, 0.018)], 0.0022, "mouth", seg=6)
    p.build(180)

    p = Part("MouthWavy", 1, out, tuple(surf(0, MOUTH_Y)))              # benommen
    line(p, [(-0.062 + 0.124 * k / 24, 0.013 * math.sin(k / 24 * math.tau * 2.0)) for k in range(25)], 0.0105)
    p.build(180)


def limbs():
    for s, tag in ((-1, "L"), (1, "R")):
        arm(s, tag)

        foot = Part("Foot" + tag, 2, (s * 0.25, -0.35, -0.1), (s * 0.2, 0.06, -0.05))
        c = Vector((s * 0.2, 0.06, -0.05))
        bm = fuse([((0, 0.012, 0.055), (s * 0.006, 0.004, -0.075), 0.082, 0.092),
                   ((0, 0.060, 0.045), (0, 0.075, 0.045), 0.066, 0.060)], 0.009, 8, 860)
        for v in bm.verts:                                                   # Sohle flach auf dem Boden
            v.co.y = max(v.co.y, -0.046)
        foot.merge(bm, "foot", Matrix.Translation(c))
        rim = [(math.cos(a) * 0.094 + s * 0.004, math.sin(a) * 0.150 - 0.012) for a in [k * math.tau / 32 for k in range(32)]]
        sole = lib.prism(rim, lib.X, lib.Z, lib.Y, -0.060, -0.036)
        bmesh.ops.recalc_face_normals(sole, faces=sole.faces)
        edge = [e for e in sole.edges if abs(e.verts[0].co.y - e.verts[1].co.y) < 1e-6]
        bmesh.ops.bevel(sole, geom=edge, offset=0.008, segments=2, profile=0.5, affect="EDGES", clamp_overlap=True)
        foot.merge(sole, "sole", Matrix.Translation(c))
        foot.build(60)


# --- Arme und Hände -----------------------------------------------------------------------
#
# Ein Modell je Seite für beide Ansichten: Arm wie eine weiche Nudel, Hand mit drei Fingern und
# Daumen, jedes Glied ein Knochen. Die Knochen liegen flach nebeneinander, actors/blob/blob_arm.gd
# setzt sie selbst. Die Hand ist in „Handmaß“ beschrieben (rechte Hand, Ursprung im Handteller):
# Finger nach -z, Handfläche nach -y, Daumen nach -x. Im Körper hängt sie um HAND vergrößert mit
# den Fingern nach unten, Daumen vorn, Handfläche innen; so rechnet auch HandShape (hand_shape.gd).

HAND = 1.1
UPPER = Vector((0.0, 0.020, 0.0))           # Schulterende, Mitte und Handgelenk im Arm (rechts)
ELBOW = Vector((0.024, -0.070, 0.0))
WRIST = Vector((0.044, -0.150, 0.0))        # hier sitzt das Schweißband
PALM_AT = Vector((0.050, -0.214, 0.0))      # Ursprung der Hand
# Finger: Ansatz, Spreizung (Grad), Länge der drei Glieder, Radius; Zeigefinger zuerst
FINGERS = (((-0.0315, 0.002, -0.0400), 9.0, (0.034, 0.027, 0.020), 0.0170),
           ((0.0000, 0.004, -0.0460), 0.0, (0.036, 0.029, 0.021), 0.0175),
           ((0.0315, 0.001, -0.0390), -9.0, (0.033, 0.026, 0.019), 0.0165))
THUMB = ((-0.0270, -0.0070, 0.0140), Vector((-0.66, -0.30, -0.69)).normalized(), (0.036, 0.029, 0.021), (0.0205, 0.0185, 0.0172))


def chains():
    """Gelenke der vier Finger in der rechten Hand: [(Name, [vier Punkte], [drei Radien])]."""
    out = []
    for k, (root, spread, lengths, r) in enumerate(FINGERS):
        a = math.radians(spread)
        d = Vector((-math.sin(a), 0.0, -math.cos(a)))
        pts = [Vector(root)]
        for l in lengths:
            pts.append(pts[-1] + d * l)
        out.append(("Finger%d" % (k + 1), pts, [r, r, r * 0.97]))
    pts = [Vector(THUMB[0])]
    for l in THUMB[2]:
        pts.append(pts[-1] + THUMB[1] * l)
    out.append(("Thumb", pts, list(THUMB[3])))
    return out


PALM = [((-0.0190, -0.001, 0.028), FINGERS[0][0], 0.0220, 0.0190),            # Mittelhand: (von, bis, Radien)
        ((0.0000, 0.000, 0.028), FINGERS[1][0], 0.0235, 0.0195),
        ((0.0190, -0.001, 0.028), FINGERS[2][0], 0.0220, 0.0185)]


def arm(s, tag):
    o = Vector((s * SHOULDER[0], SHOULDER[1], 0))
    m = Matrix.Diagonal((s, 1.0, 1.0))
    to_arm = lambda v: m @ (PALM_AT + Vector((v[1], v[2], v[0])) * HAND)      # Handmaß -> Arm
    blobs = [(m @ UPPER, m @ ELBOW, 0.080, 0.063), (m @ ELBOW, m @ WRIST, 0.063, 0.050),
             (m @ WRIST, to_arm((0, 0, 0.026)), 0.049, 0.030)]
    blobs += [(to_arm(a), to_arm(b), ra * HAND, rb * HAND) for a, b, ra, rb in PALM]
    blobs.append((to_arm((-0.014, -0.006, 0.030)), to_arm(THUMB[0]), 0.021 * HAND, THUMB[3][0] * HAND))
    blobs.append((to_arm((0.021, -0.005, 0.026)), to_arm((0.027, -0.004, -0.018)), 0.0205 * HAND, 0.019 * HAND))
    parts = chains()
    for name, pts, rs in parts:
        for k in range(3):
            blobs.append((to_arm(pts[k]), to_arm(pts[k + 1]), rs[k] * HAND, (rs[k + 1] if k < 2 else rs[2]) * HAND))
    p = Part("Arm" + tag, 2, (s * 0.75, 0.0, 0), tuple(o))
    # Fein bleiben die Finger und die Schulterkugel: Greift der Arm nach vorn, sieht man ihren Rand am Bauch
    fine = lambda co: co.y < to_arm((0, 0, -0.030)).y or co.y > UPPER.y - 0.045
    p.merge(fuse(blobs, 0.0042, 5, ARM_TRIS, fine), "skin", Matrix.Translation(o))
    skin = len(p.bm.verts)
    band(p, o + m @ WRIST, (m @ (WRIST - ELBOW)), 0.0535, 0.036)
    ob = p.build(180)
    bones = [("Upper", m @ UPPER, m @ (WRIST - UPPER)), ("Elbow", m @ ELBOW, m @ (WRIST - UPPER)),
             ("Wrist", m @ WRIST, m @ (WRIST - UPPER)), ("Hand", to_arm((0, 0, 0)), Vector((0, -1, 0)))]
    for name, pts, rs in parts:
        bones += [("%s_%d" % (name, k + 1), to_arm(pts[k]), to_arm(pts[k + 1]) - to_arm(pts[k])) for k in range(3)]
        bones.append((name + "_Tip", to_arm(pts[3]), to_arm(pts[3]) - to_arm(pts[2])))
    rig(ob, "Rig" + tag, bones, lambda co, i: {"Wrist": 1.0} if i >= skin else weigh(s, co, parts))
    ob["hand_scale"] = HAND
    ob["radii"] = [r for _, _, rs in parts for r in rs]
    ob["palm"] = [v for a, b, ra, rb in PALM for v in (*a, *b, ra, rb)]


ARM_TRIS = 2500              # je Haut eines Arms; test_blob_mood.gd deckelt den ganzen Blob


def rig(ob, name, bones, weights):
    """Skelett an ein Teil hängen; bones: [(Name, Ursprung, Richtung)] und weights(Punkt, Nummer) -> {Knochen: Anteil}
    in Godot-Koordinaten des Teils."""
    data = bpy.data.armatures.new(name)
    rigged = bpy.data.objects.new(name, data)
    lib.STAGE.link(rigged)
    rigged.parent, rigged.matrix_basis = ob.parent, ob.matrix_basis.copy()
    ob.parent, ob.matrix_basis = rigged, Matrix.Identity(4)
    bpy.context.view_layer.objects.active = rigged
    bpy.ops.object.mode_set(mode="EDIT")
    for bone, at, direction in bones:
        b = data.edit_bones.new(bone)
        b.head = lib.G2B.to_3x3() @ at
        b.tail = b.head + (lib.G2B.to_3x3() @ direction.normalized()) * 0.03
        b.roll = 0.0
    bpy.ops.object.mode_set(mode="OBJECT")
    groups = {bone: ob.vertex_groups.new(name=bone) for bone, _, _ in bones}
    back = lib.B2G.to_3x3()
    for i, v in enumerate(ob.data.vertices):
        w = sorted(weights(back @ v.co, i).items(), key=lambda q: -q[1])[:4]
        total = sum(q[1] for q in w)
        for bone, part in w:
            if part / total > 0.004:
                groups[bone].add([i], part / total, "REPLACE")
    m = ob.modifiers.new("Skelett", "ARMATURE")
    m.object = rigged
    ob.modifiers.move(len(ob.modifiers) - 1, 0)


def capsule(p, a, b, ra, rb):
    """Abstand eines Punkts zur Oberfläche einer Kapsel."""
    d = b - a
    t = max(0.0, min(1.0, (p - a).dot(d) / d.length_squared))
    return (p - a - d * t).length - (ra + (rb - ra) * t)


def weigh(s, co, parts):
    """Weiche Gewichte: Arm nach Höhe, Finger nach Lage entlang des Fingers, Übergänge verschliffen."""
    ease = lib.smooth
    q = Matrix.Diagonal((s, 1.0, 1.0)) @ co - PALM_AT
    h = Vector((q.z, q.x, q.y)) / HAND                                          # Punkt im Handmaß
    axis = (WRIST - UPPER).normalized()
    along = lambda p: (p - UPPER).dot(axis)
    a = Matrix.Diagonal((s, 1.0, 1.0)) @ co
    t, e, w = along(a), along(ELBOW), along(WRIST)
    hand = ease((0.058 - h.z) / 0.030)                                          # ab dem Band gehört es zur Hand
    out = {}
    if hand < 1.0:
        if t < e:
            k = ease(t / e)
            out = {"Upper": (1 - k), "Elbow": k}
        else:
            k = ease((t - e) / (w - e))
            out = {"Elbow": (1 - k), "Wrist": k}
        out = {n: v * (1 - hand) for n, v in out.items()}
    if hand <= 0.0:
        return out
    near = {"Hand": min(capsule(h, Vector(a_), Vector(b_), ra, rb) for a_, b_, ra, rb in PALM)}
    for name, pts, rs in parts:
        near[name] = min(capsule(h, pts[k], pts[k + 1], rs[k], rs[k]) for k in range(3))
    soft = {n: math.exp(-(max(0.0, d) / 0.0060) ** 2) + 1e-6 for n, d in near.items()}
    total = sum(soft.values())
    add = lambda n, v: out.__setitem__(n, out.get(n, 0.0) + v)
    add("Hand", hand * soft["Hand"] / total)
    for name, pts, rs in parts:
        part = hand * soft[name] / total
        d = (pts[3] - pts[0]).normalized()
        t = (h - pts[0]).dot(d)
        j1, j2 = (pts[1] - pts[0]).length, (pts[2] - pts[0]).length
        root = ease((t + 0.006) / 0.030) if name == "Thumb" else ease((t + 0.011) / 0.022)
        b1, b2 = ease((t - j1 + 0.010) / 0.020), ease((t - j2 + 0.009) / 0.018)
        add("Hand", part * (1 - root))
        add(name + "_1", part * root * (1 - b1))
        add(name + "_2", part * root * b1 * (1 - b2))
        add(name + "_3", part * root * b1 * b2)
    return out


def band(p, at, direction, radius, width):
    """Schweißband: weicher Ring quer zum Arm."""
    prof = []
    for k in range(8):
        a = math.pi * k / 7
        prof.append((-math.cos(a) * width * 0.5, radius + 0.010 * math.sin(a) ** 0.6))
    prof += [(width * 0.5, radius - 0.02), (-width * 0.5, radius - 0.02)]
    turn = Vector((0, 1, 0)).rotation_difference(direction.normalized()).to_matrix().to_4x4()
    lathe_y(p, prof, "band", 24, xf=Matrix.Translation(at) @ turn)


def antenna():
    base = Vector((0.035, body_top(0.035) - 0.004, 0.02))
    p = Part("Antenna", 1, (0.1, 0.65, 0), tuple(base))
    lathe_y(p, [(-0.012, 0.030), (0.004, 0.028), (0.013, 0.018), (0.017, 0.0)], "foot", 20, xf=Matrix.Translation(base))
    p.tube([base + Vector((0.030 * t * t, 0.165 * t, 0.012 * t)) for t in [k / 10 for k in range(11)]], 0.0105, "foot", seg=10)
    p.build(60)
    b = base + Vector((0.034, 0.195, 0.014))
    q = Part("Bulb", 1, (0.05, 0.2, 0), tuple(b), parent="Antenna")
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=3, radius=0.044)
    q.merge(bm, "bulb", Matrix.Translation(b))
    q.build(180)


def body_top(x):
    """Höhe des Scheitels bei seitlichem Abstand x."""
    lo, hi = MID, TOP
    for _ in range(40):
        m = (lo + hi) * 0.5
        lo, hi = (m, hi) if body_r(m) > abs(x) else (lo, m)
    return lo


# --- Hüte ---------------------------------------------------------------------------------

def shell(y0, gap, lift, steps=16):
    """Profil einer Mütze: folgt dem Kopf mit Abstand gap ab Höhe y0, oben um lift höher; mit Innenseite am Rand."""
    top = TOP + lift
    out = []
    for i in range(steps + 1):
        a = i / steps
        y = y0 + (top - y0) * math.sin(a * math.pi * 0.5)
        # Radius vom Kopf darunter: am Rand liegt die Mütze an, oben bekommt sie Luft
        r = 0.0 if i == steps else body_r(y0 + (TOP - y0) * min(0.9995, math.sin(a * math.pi * 0.5))) + gap * (1.0 - a ** 3)
        out.append((y, r))
    inner = [(y0 + 0.03, body_r(y0 + 0.03) - 0.02), (y0 - 0.006, body_r(y0) + gap * 0.3), (y0 - 0.008, body_r(y0) + gap * 0.75)]
    return inner + out


def seams(p, prof, n, mat, r=0.0035, off=0.0):
    pts = [q for q in prof[3:] if q[1] > 0.012]
    for k in range(n):
        a = off + k * math.tau / n
        p.tube([(rr * math.cos(a), y, rr * math.sin(a)) for y, rr in pts], r, mat, seg=6)


def cap_hat(name, mats=("hat",)):
    p = Part(name, 0, (0, 0.4, 0))
    prof = shell(1.055, 0.012, 0.050)
    lathe_y(p, prof, "hat", 48)
    if len(mats) > 1:                                      # Felder abwechselnd färben
        for f in p.bm.faces:
            c = f.calc_center_median()
            if int(math.floor((math.atan2(c.z, c.x) % math.tau) / (math.tau / 6))) % 2 and c.y > 1.056:
                f.material_index = MATS.index(mats[1])
    seams(p, prof, 6, "hat_dark")
    lathe_y(p, [(1.046, body_r(1.05) + 0.004), (1.052, body_r(1.05) + 0.017), (1.068, body_r(1.06) + 0.018), (1.076, body_r(1.07) + 0.006)], "hat_dark", 48)
    # Schirm: gewölbt, vorn rund, seitlich nach unten gezogen
    r0 = body_r(1.055) + 0.012
    bm = bmesh.new()
    na, nt = 20, 8
    grid = []
    for i in range(na + 1):
        a = -1 + 2 * i / na
        phi = a * math.radians(62)
        reach = 0.175 * math.sqrt(max(0.0, 1.0 - a * a)) + 0.004
        row = []
        for j in range(nt + 1):
            t = j / nt
            row.append(bm.verts.new((r0 * math.sin(phi) * (1 + 0.10 * t), 1.060 - 0.046 * a * a - 0.040 * t * t * (1 - 0.4 * a * a) - 0.004 * t,
                                     -r0 * math.cos(phi) - reach * t)))
        grid.append(row)
    for a, b in zip(grid, grid[1:]):
        for j in range(nt):
            bm.faces.new((a[j], b[j], b[j + 1], a[j + 1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.solidify(bm, geom=bm.faces[:] + bm.edges[:] + bm.verts[:], thickness=0.016)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.merge(bm, "hat_dark")
    return p


def hats():
    p = cap_hat("cap")
    lathe_y(p, [(TOP + 0.040, 0.026), (TOP + 0.056, 0.024), (TOP + 0.064, 0.014), (TOP + 0.067, 0.0)], "hat_accent", 20)
    # rundes Abzeichen vorn
    n = Vector((0, 0.42, -0.91)).normalized()
    turn = Vector((0, 1, 0)).rotation_difference(n).to_matrix().to_4x4()
    lathe_y(p, [(-0.02, 0.052), (0.006, 0.052), (0.013, 0.046), (0.013, 0.0)], "hat_accent", 28,
            xf=Matrix.Translation((0, 1.150, -body_r(1.128) - 0.010)) @ turn)
    p.build(40)

    p = cap_hat("propeller", ("hat", "hat_accent"))
    lathe_y(p, [(TOP + 0.030, 0.028), (TOP + 0.05, 0.022), (TOP + 0.10, 0.012), (TOP + 0.105, 0.0)], "steel", 18)
    p.build(40)
    hub = (0, TOP + 0.105, 0)
    q = Part("Blades", 0, (0, 0.2, 0), hub, parent="propeller")
    for s in (-1, 1):
        bm = lib.prism(oval(0.112, 0.036, 24), lib.X, lib.Z, lib.Y, -0.006, 0.006)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bmesh.ops.bevel(bm, geom=[e for e in bm.edges if abs(e.verts[0].co.y - e.verts[1].co.y) < 1e-6], offset=0.004, segments=2, profile=0.5, affect="EDGES")
        q.merge(bm, "hat_accent" if s > 0 else "hat", Matrix.Translation(hub) @ Matrix.Rotation(s * 0.35, 4, "X") @ Matrix.Translation((s * 0.115, 0, 0)))
    q.merge(ball(0.024), "steel", Matrix.Translation(hub))
    q.build(40)

    # Strickmütze: Rippen, dicker Umschlag, Bommel
    p = Part("beanie", 0, (0, 0.4, 0))
    knit = lambda a, y: 0.0055 * abs(math.sin(a * 11)) * min(1.0, (TOP + 0.075 - y) * 9.0)
    lathe_y(p, shell(1.06, 0.022, 0.075, 18), "hat", 110, knit)
    r = body_r(1.06)
    cuff = [(1.00 + 0.115 * k / 12, body_r(1.00 + 0.115 * k / 12) + 0.018 + 0.026 * math.sin(math.pi * k / 12) ** 0.55) for k in range(13)]
    cuff += [(1.11, body_r(1.11) - 0.01), (1.005, body_r(1.005) - 0.01)]
    lathe_y(p, cuff, "hat_dark", 110, lambda a, y: 0.008 * abs(math.sin(a * 11)))
    pom = []                                                  # viele Fäden gleichmäßig auf einer Kugel
    for k in range(60):
        y = 1 - 2 * (k + 0.5) / 60
        q = Vector((math.sqrt(1 - y * y) * math.cos(k * 2.39996), y, math.sqrt(1 - y * y) * math.sin(k * 2.39996))) * 0.078
        pom.append(((0, TOP + 0.135, 0), q + Vector((0, TOP + 0.135, 0)), 0.030, 0.0165))
    p.merge(fuse(pom, 0.006, 5, 2200), "hat_accent")
    p.build(60)

    # Partyhut: schief, Spiralband, Bommel, Krempe
    tilt = Matrix.Translation((0.05, TOP - 0.055, 0)) @ Matrix.Rotation(-0.2, 4, "Z")
    p = Part("party", 0, (0.1, 0.4, 0))
    h, r = 0.44, 0.172
    lathe_y(p, [(-0.012, r - 0.02), (-0.010, r + 0.006), (0.004, r + 0.012), (0.018, r - 0.002)] + [(h * t, r * (1 - t) + 0.004) for t in (0.3, 0.6, 0.9, 1.0)] + [(h + 0.006, 0.0)], "hat", 40, xf=tilt)
    turns = [tilt @ Vector(((r * (1 - t) + 0.005) * math.cos(t * math.tau * 3.2), h * t, (r * (1 - t) + 0.005) * math.sin(t * math.tau * 3.2)))
             for t in [0.05 + 0.88 * k / 110 for k in range(111)]]
    p.tube(turns, 0.0105, "hat_accent", seg=8)
    burst = [((0, h + 0.012, 0), (0.052 * math.cos(a) * math.cos(b), h + 0.012 + 0.052 * math.sin(b), 0.052 * math.sin(a) * math.cos(b)), 0.022, 0.017)
             for b, n in ((-0.5, 6), (0.35, 6), (1.1, 4), (1.57, 1)) for a in [k * math.tau / n + b for k in range(n)]]
    p.merge(fuse(burst, 0.006, 3, 1000), "hat_accent", tilt)
    p.build(60)

    # Krone: Reif mit Wulst, sechs geschwungene Zacken, Perlen und Steine
    p = Part("crown", 0, (0, 0.4, 0))
    r0, seg = body_r(1.10) + 0.016, 96
    bm = bmesh.new()
    lo, hi = [], []
    for k in range(seg):
        a = k * math.tau / seg - math.pi / 2
        t = abs(((k / seg * 6 + 0.5) % 1.0) * 2 - 1)          # 0 im Tal, 1 an der Spitze
        t = 1.0 - t
        up = 0.085 + 0.105 * t ** 1.5
        lo.append(bm.verts.new((r0 * math.cos(a), 1.095, r0 * math.sin(a))))
        q = r0 + 0.028 * t
        hi.append(bm.verts.new((q * math.cos(a), 1.095 + up, q * math.sin(a))))
    for k in range(seg):
        j = (k + 1) % seg
        bm.faces.new((lo[k], hi[k], hi[j], lo[j]))
    bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if abs(e.verts[0].co.y - e.verts[1].co.y) > 0.05 and e.verts[0].co.y < 1.1 or e.verts[1].co.y < 1.1 and abs(e.verts[0].co.y - e.verts[1].co.y) > 0.05], cuts=3)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.solidify(bm, geom=bm.faces[:] + bm.edges[:] + bm.verts[:], thickness=0.016)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.merge(bm, "hat")
    for y in (1.098, 1.150):
        lathe_y(p, [(y + 0.012 * math.sin(b), r0 + 0.003 + 0.013 * math.cos(b)) for b in [k * math.tau / 10 for k in range(11)]], "hat_dark", 56)
    for k in range(6):
        a = k * math.tau / 6 - math.pi / 2
        q = r0 + 0.030
        p.merge(ball(0.021), "hat", Matrix.Translation((q * math.cos(a), 1.095 + 0.198, q * math.sin(a))))
        bm = bmesh.new()                                      # Stein: flache Raute mit Facetten
        bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.021)
        spin = Matrix.Rotation(-a, 4, "Y") @ Matrix.Diagonal((0.6, 1.0, 1.0, 1.0))
        p.merge(bm, "hat_accent", Matrix.Translation(((r0 + 0.010) * math.cos(a), 1.124, (r0 + 0.010) * math.sin(a))) @ spin)
    p.build(35)

    # Headset: breiter Bügel mit Polster, Ohrmuscheln, Mikrofonarm
    p = Part("headset", 0, (0, 0.4, 0))
    ear, ex = 0.915, body_r(0.915) + 0.012
    path = []
    for k in range(33):
        a = math.pi * k / 32
        y = ear + (TOP + 0.034 - ear) * math.sin(a) ** 0.92
        path.append(Vector(((ex + 0.022) * math.cos(a), y, 0.02)))
    strap(p, path, 0.060, 0.016, "hat")
    strap(p, [q + (Vector((0, ear + 0.1, 0.02)) - q).normalized() * 0.016 for q in path[9:24]], 0.050, 0.018, "hat_accent")
    for s in (-1, 1):
        side = Matrix.Translation((s * ex, ear, 0.02)) @ Matrix.Rotation(-s * math.pi / 2, 4, "Z") @ Matrix.Rotation(0.0, 4, "Y")
        lathe_y(p, [(-0.02, 0.0), (-0.02, 0.085), (-0.006, 0.106), (0.016, 0.108), (0.030, 0.092), (0.030, 0.0)], "ink", 36, xf=side)
        lathe_y(p, [(0.022, 0.0), (0.022, 0.094), (0.052, 0.090), (0.066, 0.070), (0.069, 0.0)], "hat", 36, xf=side)
        lathe_y(p, [(0.060, 0.0), (0.066, 0.052), (0.073, 0.048), (0.074, 0.0)], "hat_accent", 32, xf=side)
    tip = surf(-0.115, 0.695, 0.055)
    a, b, c = Vector((-ex - 0.045, ear - 0.05, -0.02)), Vector((-ex - 0.03, 0.72, -0.24)), tip
    p.tube([a * (1 - t) ** 2 + b * 2 * t * (1 - t) + c * t * t for t in [k / 16 for k in range(17)]], 0.0105, "hat", seg=10)
    p.merge(fuse([(tip + Vector((-0.014, 0, 0.004)), tip + Vector((0.020, 0, -0.004)), 0.028, 0.030)], 0.006, 4, 400), "ink")
    p.build(50)


def strap(p, path, width, thick, mat):
    """Breites, abgerundetes Band über den Kopf (Breite entlang z)."""
    bm = bmesh.new()
    rings = []
    n = 16
    for i, c in enumerate(path):
        d = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        up = d.cross(Vector((0, 0, 1))).normalized()
        ring = []
        for k in range(n):
            a = k * math.tau / n
            ca, sa = math.cos(a), math.sin(a)
            ring.append(bm.verts.new(c + up * math.copysign(abs(sa) ** 0.7, sa) * thick * 0.5
                                     + Vector((0, 0, 1)) * math.copysign(abs(ca) ** 0.7, ca) * width * 0.5))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for k in range(n):
            bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]))
    bm.faces.new(rings[0])
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.merge(bm, mat)


stage = lib.Stage("SWF_Blob", "blob.glb", "Blob", ["Körper", "Gesicht", "Arme und Füße"])
body()
eyes()
mouths()
limbs()
antenna()
result = stage.finish()
print("BLOB", {k: v for k, v in result.items() if k != "tris"}, result["tris"])

stage = lib.Stage("SWF_Hats", "hats.glb", "Hats", ["Hüte"])
hats()
hat_result = stage.finish()
print("HATS", {k: v for k, v in hat_result.items() if k != "tris"}, hat_result["tris"])
