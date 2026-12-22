"""Büroplätze der Halle: Schreibtische, Stühle, Bildschirme, persönlicher Kram, Besprechung."""

import math

from mathutils import Matrix, Vector

import hall_kit as k
import swf_lib as lib
from hall_kit import at, bent, blobby, book, can, dress, keyboard, leaf, model, mouse, mug, pad, pot, quad_print, round_y, shell, soft
from tech_parts import circle, rect


def chair():
    """Bürostuhl mit Drehkreuz, Armlehnen und Netzrücken."""
    with model("OfficeChair") as p:
        for i in range(5):
            t = math.tau * i / 5 + 0.3
            d = Vector((math.sin(t), 0, math.cos(t)))
            p.rod(Vector((0, 0.105, 0)) + d * 0.03, Vector((0, 0.075, 0)) + d * 0.27, 0.021, "ink", seg=6, r=0.0)
            with p.placed(at(*(d * 0.275), t + 0.5)) as q:
                q.cyl((0, 0.028, 0), 0.028, 0.046, "tire", "x", seg=9, r=0.0)
                q.box((0, 0.05, 0), (0.03, 0.03, 0.035), "ink", 0.0)
        round_y(p, [(0.075, 0.0), (0.075, 0.05), (0.125, 0.042), (0.13, 0.034), (0.26, 0.03), (0.262, 0.018), (0.4, 0.018), (0.4, 0.0)], "ink", seg=10)
        soft(p, (0, 0.412, 0.0), (0.24, 0.045, 0.26), "ink", 0.014)
        p.rod((0.1, 0.41, 0.03), (0.27, 0.4, 0.05), 0.007, "ink", seg=6, r=0.0)
        soft(p, (0.275, 0.4, 0.05), (0.05, 0.012, 0.03), "ink", 0.004)

        def seat(v):                                       # vorn abgerundet, in der Mitte eine Mulde
            n = max(0.0, 1.0 - (v.x / 0.22) ** 2 - (v.z / 0.24) ** 2)
            return Vector((v.x, v.y - (0.022 * n if v.y > 0 else 0.0) - 0.05 * max(0.0, v.z / 0.25) ** 3, v.z))
        blobby(p, (0, 0.475, 0.01), (0.52, 0.105, 0.5), "tint", 0.42, 16, 6, seat)
        p.tube(bent([(0, 0.405, -0.1), (0, 0.41, -0.24), (0, 0.5, -0.31), (0, 0.72, -0.3), (0, 0.86, -0.285)], 2), 0.022, "ink", seg=6)
        p.box((0, 0.84, -0.285), (0.17, 0.13, 0.03), "ink", 0.0)

        def back(v):
            return Vector((v.x, v.y, v.z + 0.55 * v.x * v.x + 0.05 * math.sin((v.y + 0.12) * 5.0)))
        blobby(p, (0, 0.86, -0.235), (0.47, 0.56, 0.075), "tint", 0.38, 14, 8, back)
        for s in (-1, 1):
            p.tube(bent([(s * 0.12, 0.412, 0.0), (s * 0.27, 0.42, -0.01), (s * 0.305, 0.5, -0.01), (s * 0.3, 0.655, 0.0)], 2), 0.014, "ink", seg=6)
            soft(p, (s * 0.3, 0.672, 0.02), (0.075, 0.032, 0.25), "ink", 0.012)


def desk():
    """Schreibtisch 1,4 × 0,7 m mit Stahlgestell, Rollcontainer und Kabelwanne."""
    with model("Desk") as p:
        p.merge(lib.prism(lib.rounded(rect(0, 0, 1.4, 0.7), 0.035, 3), lib.X, lib.Z, lib.Y, 0.722, 0.75), "hall_oak")
        p.merge(lib.prism(lib.rounded(rect(0, 0, 1.38, 0.68), 0.03, 3), lib.X, lib.Z, lib.Y, 0.716, 0.7225), "white")
        for s in (-1, 1):
            for z in (-1, 1):
                p.rod((s * 0.62, 0.012, z * 0.31), (s * 0.58, 0.7, z * 0.22), 0.021, "white", seg=8, r=0.0)
                p.cyl((s * 0.62, 0.01, z * 0.31), 0.027, 0.02, "ink", "y", seg=8, r=0.0)
            soft(p, (s * 0.58, 0.698, 0), (0.05, 0.036, 0.5), "white", 0.0)
        soft(p, (0, 0.7, -0.2), (1.12, 0.03, 0.045), "white", 0.0)
        soft(p, (0.05, 0.64, -0.22), (0.7, 0.05, 0.1), "ink", 0.0)
        # Rollcontainer links unter der Platte
        soft(p, (-0.4, 0.325, 0.02), (0.36, 0.5, 0.5), "tint", 0.018)
        for j, h in enumerate((0.12, 0.12, 0.22)):
            y = 0.5 - (0, 0.13, 0.31)[j]
            soft(p, (-0.4, y, 0.274), (0.335, h, 0.016), "white", 0.006)
            soft(p, (-0.4, y + h * 0.5 - 0.022, 0.288), (0.11, 0.012, 0.018), "steel", 0.0)
        for x in (-0.53, -0.27):
            for z in (-0.18, 0.22):
                p.cyl((x, 0.035, z), 0.033, 0.03, "tire", "x", seg=8, r=0.0)
        with p.on("+y", (0.45, 0.7506, -0.22)) as q:
            q.ink(circle(0, 0, 0.035, 14), "ink")         # Kabeldurchlass


def desk_screen():
    """Filztrennwand zwischen zwei Tischen, beidseitig mit Zetteln."""
    with model("DeskScreen") as p:
        shape = lib.rounded(rect(0, 0.2, 1.36, 0.4), 0.06, 5)
        p.merge(lib.prism(shape, lib.X, lib.Y, lib.Z, -0.014, 0.014), "hall_felt")
        for x in (-0.55, 0.55):
            soft(p, (x, 0.02, 0), (0.05, 0.05, 0.06), "steel", 0.008)
        notes = [(-0.52, 0.27, 0.085, "hall_ochre", 0.06), (-0.41, 0.24, 0.085, "hall_pink", -0.05), (0.48, 0.25, 0.085, "hall_lime", 0.04), (0.56, 0.15, 0.085, "hall_ochre", -0.09)]
        for turn in (0.0, math.pi):
            with p.placed(at(0, 0, 0, turn)) as q:
                for x, y, w, mat, roll in notes:
                    with q.placed(at(x, y, 0.016, 0, -0.03, roll)) as n:
                        n.quads([(0, 0, w, w)], mat, 0.0)
                        n.quads([(-0.01, 0.018 - i * 0.017, w * 0.62, 0.005) for i in range(3)], "ink", 0.0007)


def monitor():
    """Bildschirm 27 Zoll; die leuchtende Fläche setzt das Spiel davor."""
    with model("Monitor") as p:
        soft(p, (0, 0.36, 0), (0.62, 0.37, 0.028), "ink", 0.007)
        quad_print(p, 0, 0.366, 0.598, 0.338, 0.0146, "hall_screen")
        soft(p, (0, 0.36, -0.024), (0.36, 0.22, 0.03), "ink", 0.014)
        p.tube([(0, 0.34, -0.04), (0, 0.33, -0.075), (0, 0.27, -0.085), (0, 0.012, -0.07)], 0.02, "steel", seg=8)
        p.merge(lib.prism(lib.rounded(rect(0, -0.05, 0.25, 0.17), 0.05, 4), lib.X, lib.Z, lib.Y, 0.0, 0.012), "steel")
        with p.placed(at(0, 0.37, -0.0395, math.pi)) as q:
            q.ink(circle(0, 0, 0.028, 16), "steel")


def laptop():
    """Aufgeklappter Laptop; Bildschirmfläche setzt das Spiel."""
    with model("Laptop") as p:
        soft(p, (0, 0.009, 0), (0.34, 0.016, 0.235), "steel", 0.005)
        p.quads_xz([(0, -0.03, 0.3, 0.1)], "ink", 0.0174)
        for r in range(4):
            p.quads_xz([(-0.1365 + i * 0.021, -0.067 + r * 0.0245, 0.0175, 0.02) for i in range(14)], "hall_felt", 0.0178)
        p.quads_xz([(0, 0.07, 0.1, 0.06)], "engine", 0.0174)
        with p.placed(at(0, 0.016, -0.115, 0, -0.32)) as q:
            soft(q, (0, 0.112, 0), (0.34, 0.224, 0.01), "steel", 0.004)
            quad_print(q, 0, 0.114, 0.318, 0.198, 0.0062, "hall_screen")
            with q.placed(at(0, 0.115, -0.0052, math.pi)) as b:
                b.ink(circle(0, 0.0, 0.022, 14), "white")
                b.ink(circle(-0.075, -0.05, 0.02, 12), "hall_ochre")
                b.ink(rect(0.08, 0.05, 0.06, 0.03), "hall_red", r=0.008)


def deskmat(p, mat, w=0.86, d=0.34, z=0.13):
    p.merge(lib.prism(lib.rounded(rect(0, z, w, d), 0.02, 3), lib.X, lib.Z, lib.Y, 0.0, 0.004), mat)


def kit_founder():
    """Gründerplatz: Quietscheente, Türschild, Ratgeber, Notizzettel."""
    with model("KitFounder") as p:
        deskmat(p, "hall_navy")
        keyboard(p, (-0.08, 0.004, 0.15), "white", "lining")
        mouse(p, (0.24, 0.004, 0.17), "white", 0.15)
        mug(p, (0.44, 0, 0.12), "hall_red", 1.2)
        # Quietscheente zum Fehlersuchen
        with p.placed(at(0.42, 0.0, -0.1, -0.5)) as q:
            def tail(v):
                return Vector((v.x * (1.0 - 0.35 * max(0.0, -v.z / 0.06)), v.y + 0.022 * max(0.0, -v.z / 0.05) ** 2, v.z))
            blobby(q, (0, 0.036, 0), (0.085, 0.075, 0.115), "damper", 0.9, 12, 6, tail)
            blobby(q, (0, 0.092, 0.022), (0.066, 0.064, 0.066), "damper", 1.0, 10, 6)
            blobby(q, (0, 0.086, 0.06), (0.036, 0.014, 0.03), "blink", 0.9, 8, 4)
            for s in (-1, 1):
                blobby(q, (s * 0.02, 0.101, 0.048), (0.012, 0.014, 0.01), "ink", 1.0, 6, 4)
                blobby(q, (s * 0.041, 0.042, -0.004), (0.014, 0.04, 0.062), "damper", 0.9, 8, 4)
        # Türschild (Text setzt das Spiel)
        p.merge(lib.prism([(-0.035, 0.0), (0.035, 0.0), (0.006, 0.07), (-0.006, 0.07)], lib.Z, lib.Y, lib.X, -0.13, 0.13, (-0.5, 0.0, -0.14)), "hall_oak")
        # Ratgeber
        book(p, (-0.52, 0.0, 0.13), (0.16, 0.034, 0.22), "hall_teal", 0.1)
        book(p, (-0.515, 0.034, 0.13), (0.15, 0.026, 0.21), "hall_red", -0.12)
        book(p, (-0.52, 0.06, 0.13), (0.14, 0.02, 0.2), "hall_ochre", 0.25)


def kit_night():
    """Platz der Nachteule: bunte Tastatur, Dosenpyramide, Pizzarest, Kopfhörer."""
    with model("KitNight") as p:
        deskmat(p, "ink")
        keyboard(p, (-0.06, 0.004, 0.15), "ink", colors=["hall_red", "hall_ochre", "hall_lime", "hall_teal", "paint", "hall_pink", "hall_red"])
        mouse(p, (0.25, 0.004, 0.17), "ink", -0.1)
        p.box((0.25, 0.026, 0.146), (0.006, 0.012, 0.03), "led", 0.0)
        for i, (x, y) in enumerate(((0, 0), (0.066, 0), (0.132, 0), (0.033, 0.1305), (0.099, 0.1305), (0.066, 0.261))):
            can(p, (0.46 + x, y, -0.2), "hall_lime" if i % 2 else "ink", "ink" if i % 2 else "hall_lime")
        can(p, (0.44, 0.0, 0.05), "hall_lime", "ink")
        # Offene Pizzaschachtel mit letztem Stück
        with p.placed(at(-0.5, 0.0, 0.11, 0.12)) as q:
            soft(q, (0, 0.004, 0), (0.3, 0.008, 0.3), "card", 0.0)
            for s in (-1, 1):
                q.box((s * 0.148, 0.018, 0), (0.004, 0.03, 0.3), "card", 0.0)
                q.box((0, 0.018, s * 0.148), (0.3, 0.03, 0.004), "card", 0.0)
            with q.placed(at(0, 0.034, -0.148, 0, -0.42)) as l:
                l.box((0, 0.145, 0), (0.3, 0.29, 0.005), "card", 0.0)
                l.quads([(0, 0.15, 0.2, 0.05)], "hall_red", 0.0032)
            with q.placed(at(0.02, 0.0085, 0.02, 0.5)) as s:
                s.merge(lib.prism(lib.rounded([(-0.06, 0.1), (0.0, -0.09), (0.06, 0.1)], 0.008, 2), lib.X, lib.Z, lib.Y, 0, 0.012), "hall_ochre")
                s.rod((-0.062, 0.012, 0.1), (0.062, 0.012, 0.1), 0.014, "hall_oak", seg=8, r=0.0)
                for x, z in ((-0.012, 0.05), (0.024, 0.066), (0.004, -0.01)):
                    s.cyl((x, 0.013, z), 0.016, 0.006, "hall_red", "y", seg=10, r=0.0)
            q.quads_xz([(-0.07, 0.07, 0.05, 0.04), (0.08, -0.08, 0.04, 0.05)], "wood", 0.0085)
        # Kopfhörer am Ständer
        with p.placed(at(-0.28, 0.0, -0.2, 0.25)) as q:
            round_y(q, [(0, 0.0), (0, 0.045), (0.01, 0.045), (0.014, 0.01), (0.2, 0.009), (0.2, 0.0)], "steel", seg=9)
            arc = [(0.085 * math.cos(math.pi * i / 8), 0.15 + 0.1 * math.sin(math.pi * i / 8), 0) for i in range(9)]
            q.tube(arc, 0.011, "ink", seg=6, flat=0.7)
            for s in (-1, 1):
                q.cyl((s * 0.075, 0.135, 0), 0.04, 0.03, "ink", "x", seg=12, r=0.0)
                q.cyl((s * 0.094, 0.135, 0), 0.026, 0.01, "hall_pink", "x", seg=12, r=0.0)


def kit_sales():
    """Vertriebsplatz: Telefon, Vertragsstapel zum Unterschreiben, Golfball."""
    with model("KitSales") as p:
        deskmat(p, "hall_teal")
        keyboard(p, (-0.06, 0.004, 0.15), "white", "lining")
        mouse(p, (0.25, 0.004, 0.17), "white")
        with p.placed(at(-0.5, 0.0, 0.06, 0.25)) as q:                 # Telefon mit Hörer
            q.merge(lib.prism([(-0.11, 0.0), (0.11, 0.0), (0.11, 0.022), (-0.11, 0.075)], lib.Z, lib.Y, lib.X, -0.1, 0.1), "ink")
            with q.placed(at(0.03, 0.0455, 0.01, 0, 0.236)) as f:
                f.quads_xz([(-0.022 + i * 0.03, -0.005 + j * 0.028, 0.022, 0.018) for i in range(3) for j in range(3)], "white", 0.0052)
                f.quads_xz([(0.008, -0.06, 0.09, 0.04)], "pcb", 0.0052)
            q.tube(bent([(-0.066, 0.075, -0.085), (-0.066, 0.1, -0.06), (-0.066, 0.092, 0.02), (-0.066, 0.05, 0.085)], 3), 0.015, "ink", seg=6)
            for z, y in ((-0.075, 0.08), (0.075, 0.048)):
                blobby(q, (-0.066, y, z), (0.05, 0.04, 0.06), "ink", 0.8, 8, 5)
        for i in range(4):                                              # Verträge
            with p.placed(at(0.5, 0.006 * i, 0.12, 0.09 * math.sin(i * 2.3))) as q:
                q.box((0, 0.003, 0), (0.21, 0.0058, 0.29), "white", 0.0)
        with p.placed(at(0.5, 0.0242, 0.12, 0.05)) as q:
            q.quads_xz([(-0.015, -0.1, 0.12, 0.014), *[(-0.005, -0.065 + i * 0.022, 0.15, 0.005) for i in range(5)]], "ink", 0.0004)
            q.quads_xz([(0.02, 0.085, 0.12, 0.003)], "ink", 0.0004)
            q.quads_xz([(0.092, 0.08, 0.05, 0.03)], "hall_red", 0.0006)
            q.rod((-0.07, 0.008, 0.055), (0.045, 0.008, 0.09), 0.006, "hall_navy", seg=8, r=0.002)
        round_y(p, [(0.0, 0.0), (0.0, 0.06), (0.012, 0.055), (0.016, 0.014), (0.03, 0.012), (0.034, 0.0)], "hall_oak", (0.42, 0, -0.2), 16)
        blobby(p, (0.42, 0.052, -0.2), (0.046, 0.046, 0.046), "white", 1.0, 10, 6)
        mug(p, (0.3, 0, -0.08), "hall_teal", 0.8)


def kit_intern():
    """Praktikumsplatz: Kaktus mit Partyhut, Ordner, Stifte, Trinkflasche."""
    with model("KitIntern") as p:
        deskmat(p, "hall_pink")
        keyboard(p, (-0.06, 0.004, 0.15), "white", "lining")
        mouse(p, (0.25, 0.004, 0.17), "hall_pink", 0.2)
        with p.placed(at(0.48, 0.0, -0.08)) as q:                       # Kaktus
            pot(q, "hall_clay", 0.055, 0.075, seg=10)
            def ribs(v):
                a = math.atan2(v.x, v.z)
                f = 1.0 + 0.09 * math.cos(a * 8.0)
                return Vector((v.x * f, v.y, v.z * f))
            blobby(q, (0, 0.128, 0), (0.078, 0.15, 0.078), "hall_leaf", 0.85, 24, 6, ribs)
            blobby(q, (0.05, 0.135, 0.0), (0.032, 0.06, 0.032), "hall_leaf", 0.9, 8, 5, rot=(0, 0, -0.35))
            round_y(q, [(0.195, 0.0), (0.195, 0.032), (0.265, 0.004), (0.268, 0.0)], "hall_ochre", seg=10)
            blobby(q, (0, 0.27, 0), (0.02, 0.02, 0.02), "hall_red", 1.0, 8, 5)
            for s in (-1, 1):
                q.cyl((s * 0.017, 0.15, 0.04), 0.013, 0.006, "ink", "z", seg=12, r=0.0)
            q.box((0, 0.152, 0.041), (0.02, 0.004, 0.003), "ink", 0.0)
        for i, (mat, h) in enumerate((("hall_red", 0.27), ("hall_navy", 0.29), ("hall_ochre", 0.27))):   # Ordner
            with p.placed(at(-0.6 + i * 0.066, 0, -0.18)) as q:
                soft(q, (0, h * 0.5, 0), (0.06, h, 0.24), mat, 0.006)
                q.quads([(0, h * 0.62, 0.038, 0.09)], "white", 0.1206)
                q.quads([(0, h * 0.62 + 0.02 - 0.02 * j, 0.024, 0.005) for j in range(3)], "ink", 0.1212)
                dress(q, circle(0, h * 0.22, 0.012, 10), "ink", 0.1206)
        with p.placed(at(-0.36, 0.0, -0.17)) as q:                       # Stifteköcher
            round_y(q, [(0.0, 0.0), (0.0, 0.036), (0.09, 0.038), (0.09, 0.033), (0.04, 0.032), (0.04, 0.0)], "hall_teal", seg=10)
            for i, mat in enumerate(("hall_ochre", "hall_red", "ink", "hall_lime")):
                t = i * 1.7
                q.rod((0.01 * math.sin(t), 0.045, 0.01 * math.cos(t)), (0.03 * math.sin(t), 0.15 + 0.012 * i, 0.03 * math.cos(t)), 0.0045, mat, seg=5, r=0.0)
        round_y(p, [(0.0, 0.0), (0.0, 0.034), (0.16, 0.036), (0.185, 0.02), (0.19, 0.022), (0.22, 0.022), (0.225, 0.0)], "steel", (0.3, 0, -0.18), 10)
        with p.placed(at(-0.5, 0.0, 0.17, -0.15)) as q:                  # Notizbuch
            soft(q, (0, 0.007, 0), (0.16, 0.014, 0.22), "hall_leaf2", 0.004)
            q.rod((0.05, 0.019, -0.06), (0.07, 0.019, 0.07), 0.005, "ink", seg=6, r=0.0)


def meeting_table():
    """Besprechungstisch 2,0 × 0,95 m mit Tulpenfüßen, Konferenzspinne und Unterlagen."""
    with model("MeetingTable") as p:
        top = lib.rounded(rect(0, 0, 1.9, 0.92), 0.32, 6)
        p.merge(lib.prism(top, lib.X, lib.Z, lib.Y, 0.725, 0.75), "hall_oak")
        p.merge(lib.prism(lib.inset(top, 0.03), lib.X, lib.Z, lib.Y, 0.705, 0.726), "hall_oak")
        for x in (-0.52, 0.52):
            round_y(p, [(0.0, 0.0), (0.0, 0.27), (0.012, 0.27), (0.03, 0.2), (0.07, 0.07), (0.16, 0.042), (0.5, 0.042), (0.64, 0.075), (0.706, 0.18), (0.706, 0.0)], "ink", (x, 0, 0), 16)
        # Konferenztelefon: dreiarmige Spinne
        with p.placed(at(0, 0.75, 0, 0.35)) as q:
            star = []
            for i in range(3):
                a = math.tau * i / 3
                star += [(0.17 * math.sin(a - 0.16), 0.17 * math.cos(a - 0.16)), (0.17 * math.sin(a + 0.16), 0.17 * math.cos(a + 0.16)),
                         (0.055 * math.sin(a + math.pi / 3), 0.055 * math.cos(a + math.pi / 3))]
            q.merge(lib.prism(lib.rounded(star, 0.02, 3), lib.X, lib.Z, lib.Y, 0.008, 0.034), "ink")
            round_y(q, [(0.03, 0.05), (0.042, 0.045), (0.044, 0.0)], "steel", seg=12)
            for i in range(3):
                a = math.tau * i / 3
                q.cyl((0.135 * math.sin(a), 0.0345, 0.135 * math.cos(a)), 0.012, 0.004, "led", "y", seg=8, r=0.0)
        for x, z, yaw, mat in ((-0.62, 0.27, 0.2, "white"), (0.55, 0.29, -0.15, "white"), (0.6, -0.28, 3.0, "hall_ochre"), (-0.5, -0.29, 3.3, "white")):
            with p.placed(at(x, 0.75, z, yaw)) as q:
                q.box((0, 0.004, 0), (0.17, 0.008, 0.23), mat, 0.0)
                q.quads_xz([(-0.01, -0.07 + i * 0.026, 0.12 - 0.03 * (i % 2), 0.006) for i in range(5)], "ink", 0.0086)
                q.rod((0.1, 0.006, -0.05), (0.115, 0.006, 0.08), 0.0055, "hall_red", seg=6, r=0.0)
        mug(p, (-0.36, 0.75, 0.32), "hall_teal", 2.0)
        mug(p, (0.34, 0.75, -0.3), "white", -1.0)
        mug(p, (0.82, 0.75, 0.2), "hall_ochre", 0.4)


def meet_chair():
    """Schalenstuhl mit Holzbeinen."""
    with model("MeetChair") as p:
        for sx in (-1, 1):
            for sz in (-1, 1):
                p.rod((sx * 0.215, 0.0, 0.02 + sz * 0.215), (sx * 0.12, 0.43, 0.02 + sz * 0.12), 0.017, "hall_oak", seg=7, r=0.0)
            p.rod((sx * 0.14, 0.33, -0.12), (sx * 0.14, 0.33, 0.16), 0.01, "ink", seg=5, r=0.0)
        for s in (-1, 1):
            p.rod((-0.14, 0.33, 0.02 + s * 0.14), (0.14, 0.33, 0.02 + s * 0.14), 0.01, "ink", seg=5, r=0.0)

        def form(u, v):
            """v = 0 Vorderkante der Sitzfläche, v = 1 Oberkante der Lehne; die Ecken laufen rund aus."""
            a, b = u * 2.0 - 1.0, v * 2.0 - 1.0
            x = a * math.sqrt(1.0 - 0.44 * b ** 4)
            v = 0.5 + 0.5 * b * math.sqrt(1.0 - 0.3 * a ** 4)
            side = abs(x) ** 2.4
            if v < 0.5:
                t = v / 0.5
                z = 0.25 - 0.42 * t
                y = 0.455 - 0.035 * math.sin(math.pi * min(1.0, t * 1.05)) - 0.03 * (1 - t) ** 3
                w = 0.235 + 0.015 * math.sin(math.pi * t)
                lift = 0.03 + 0.09 * t * t
            else:
                t = (v - 0.5) / 0.5
                a = min(1.0, t * 2.2)
                z = -0.17 - 0.075 * math.sin(a * math.pi / 2) - 0.045 * max(0.0, t - 0.3)
                y = 0.42 + 0.37 * t ** 0.92 + 0.03 * t
                w = 0.25 - 0.045 * t * t
                lift = 0.12 * (1 - t) ** 1.5
            return (x * w, y + side * lift, z + side * (0.075 if v > 0.5 else 0.0) * (0.35 + v * 0.65))
        shell(p, form, 8, 12, 0.016, "tint")
        blobby(p, (0, 0.442, 0.03), (0.33, 0.045, 0.31), "hall_felt", 0.5, 12, 4)


def wall_screen():
    """Flacher Wandbildschirm 1,0 × 0,58 m; das Bild setzt das Spiel davor."""
    with model("WallScreen") as p:
        soft(p, (0, 0, 0.055), (1.0, 0.58, 0.036), "ink", 0.008)
        quad_print(p, 0, 0.005, 0.965, 0.54, 0.0738, "hall_screen")
        soft(p, (0, 0, 0.02), (0.34, 0.26, 0.04), "engine", 0.006)
        p.box((0.45, -0.282, 0.0735), (0.012, 0.005, 0.002), "led", 0.0)


def planter():
    """Raumteiler: Pflanzkasten auf Füßen, dicht bepflanzt. 1,8 × 0,34 m."""
    with model("Planter") as p:
        for x in (-0.82, 0.82):
            for z in (-0.12, 0.12):
                p.rod((x, 0.0, z), (x, 0.12, z), 0.016, "ink", seg=8, r=0.0)
        soft(p, (0, 0.33, 0), (1.8, 0.44, 0.34), "tint", 0.018)
        soft(p, (0, 0.555, 0), (1.82, 0.022, 0.36), "hall_oak", 0.006)
        soft(p, (0, 0.562, 0), (1.72, 0.018, 0.27), "hall_soil", 0.0)
        for i in range(7):
            x = -0.75 + i * 0.25
            kind = i % 3
            n = (8, 9, 6)[kind]
            for j in range(n):
                t = math.tau * j / n + i * 0.7
                out = 0.03 + 0.012 * (j % 3)
                base = (x + out * math.sin(t), 0.57, out * math.cos(t) * 0.8)
                if kind == 0:
                    leaf(p, base, t, 1.25 - 0.1 * (j % 2), 0.34 + 0.05 * (j % 3), 0.07, 1.1, "hall_leaf", 3, 0.3, 0.8)
                elif kind == 1:
                    leaf(p, base, t, 1.45 - 0.08 * (j % 3), 0.42 + 0.07 * (j % 2), 0.045, 0.35, "hall_leaf2", 3, 0.35, 0.7)
                else:
                    leaf(p, base, t, 1.0 + 0.2 * (j % 2), 0.24 + 0.04 * (j % 2), 0.12, 1.4, "hall_leaf" if j % 2 else "hall_leaf2", 4, 0.18, 0.85)


ALL = [chair, desk, desk_screen, monitor, laptop, kit_founder, kit_night, kit_sales, kit_intern, meeting_table, meet_chair, wall_screen, planter]
