"""Zimmer hinter den Fenstern: rendert zwanzig kleine Räume und ihre Bewohner als Bilder (Cycles).

Ergebnis in assets/rooms/:
- rooms_day.webp   alle Zimmer bei Tageslicht vom Fenster; im Alphakanal die Tiefe (0 = am Fenster, 1 = Rückwand)
- rooms_lit.webp   dieselben Zimmer abends mit eingeschalteten Lampen
- rooms_cast.webp  Bewohner (obere Reihe) und Dinge auf der Fensterbank mit Alphakanal

world/life/room_window.gdshader rechnet daraus Räume mit Tiefe. Aufbau der Bilder: COLS x ROWS Kacheln,
gesehen von einer Kamera EYE m vor dem Fenster, die genau die vordere Öffnung des Zimmers füllt. Bei den
Bewohnern ist Rot die Haut und Blau der Hut, der Shader färbt beides um.

    blender -b --factory-startup -P tools/blender/build_rooms.py [-- --only 0,4,cast --out <ordner> --samples 32]
"""

import importlib
import math
import os
import random
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib
import rooms_furniture as f

importlib.reload(lib)
importlib.reload(f)
from rooms_furniture import (D, H, W, ball, bare_bulb, bed, blade, boards, bookcase, books, box, carton, cyl, desk, floor_lamp, frame,
                             office_chair, paint, pendant, place, plant, rug, screen, shell, sofa, tubes)

COLS, ROWS = 5, 4
TILE = (560, 504)                # 10 : 9 wie die Öffnung von 3,0 x 2,7 m
EYE = 4.0
CAST = 256
CAST_COLS, CAST_ROWS = 8, 3


def option(name, default=""):
    return sys.argv[sys.argv.index(name) + 1] if name in sys.argv else default


OUT = option("--out", os.path.join(lib.ROOT, "assets", "rooms"))
SAMPLES = int(option("--samples", "64"))
LAMPS = 2.6                       # Belichtung der Abendbilder


# --- Die Zimmer: jede Funktion zeichnet in p und gibt die Lampen zurück [(Ort, Watt, Farbe)] ------------

WARM, NEUTRAL, COOL = (1.0, 0.72, 0.42), (1.0, 0.86, 0.68), (0.82, 0.9, 1.0)


def living(p):
    shell(p, paint("w0", "8fa38a"), paint("f0", "9a6a45"), paint("b0", "7c927a"))
    boards(p, "r_wood_dark")
    rug(p, (-0.1, -1.6), 2.2, 1.5, paint("rug0", "b5503f"), "r_cream")
    box(p, (0.62, 0.28, -2.72), (1.5, 0.42, 0.42), "r_wood", 0.02)
    for x in (0.27, 0.97):
        box(p, (x, 0.28, -2.505), (0.62, 0.3, 0.02), "r_wood_light", 0.01)
    screen(p, (0.62, 0.86, -2.76), 1.04, 0.6, mat="r_black")
    sofa(p, (-1.0, 0, -1.55), 1.7, paint("sofa0", "4f6d8f"), ("r_yellow", "r_orange"), math.pi * 0.5)
    lamp = floor_lamp(p, (-1.18, -2.6), 1.62)
    frame(p, (-0.72, 1.62, -2.985), 0.62, 0.46, "r_wood_dark", "r_cream", art=((-0.08, 0.02, 0.2, 0.24, "r_teal"), (0.12, -0.05, 0.16, 0.16, "r_orange")))
    frame(p, (1.485, 1.6, -1.5), 0.6, 0.8, "r_black", "r_paper", -math.pi * 0.5, ((0, 0.1, 0.3, 0.3, "r_red"),))
    box(p, (-0.02, 0.36, -1.5), (0.62, 0.05, 0.9), "r_wood_dark", 0.02)
    for sx in (-1, 1):
        for sz in (-1, 1):
            box(p, (-0.02 + sx * 0.24, 0.17, -1.5 + sz * 0.36), (0.05, 0.34, 0.05), "r_wood_dark", 0.01)
    cyl(p, (0.06, 0.43, -1.36), 0.045, 0.1, "r_red")
    box(p, (-0.08, 0.4, -1.68), (0.22, 0.03, 0.3), "r_sky", 0.005, (0, 0.3, 0))
    plant(p, (1.22, 0, -2.3), 1.0, "r_white", 13, 4, spread=0.34, r=0.15)
    return [(lamp, 50, WARM), ((0.2, 2.2, -1.2), 14, WARM)]


def kitchen(p):
    shell(p, paint("w1", "d9b45e"), paint("f1", "c9c0ae"), paint("b1", "cfa850"))
    for i in range(6):
        for k in range(6):
            if (i + k) % 2:
                box(p, (-1.25 + i * 0.5, 0.001, -0.25 - k * 0.5), (0.5, 0.006, 0.5), "r_teal", 0)
    fr = paint("cab1", "e8e0cc")
    for i in range(4):
        x = -1.12 + i * 0.6
        box(p, (x, 0.46, -2.72), (0.58, 0.76, 0.52), fr, 0.012)
        cyl(p, (x + 0.2, 0.62, -2.445), 0.014, 0.03, "r_steel", "z")
        if i != 1:
            box(p, (x, 1.86, -2.82), (0.58, 0.66, 0.34), fr, 0.012)
            cyl(p, (x + 0.2, 1.64, -2.64), 0.014, 0.03, "r_steel", "z")
    box(p, (-0.22, 0.86, -2.7), (2.44, 0.05, 0.6), "r_wood", 0.01)
    box(p, (-0.52, 1.8, -2.84), (0.56, 0.3, 0.3), "r_steel", 0.03)
    box(p, (-0.52, 2.2, -2.9), (0.26, 0.6, 0.18), "r_steel", 0.01)
    cyl(p, (-0.62, 0.98, -2.7), 0.12, 0.18, "r_red")
    cyl(p, (-0.62, 1.08, -2.7), 0.125, 0.02, "r_steel")
    for i, m in enumerate(("r_orange", "r_white", "r_blue")):
        cyl(p, (0.15 + i * 0.16, 0.98, -2.78), 0.055, 0.18 - i * 0.03, m)
    box(p, (1.2, 0.95, -2.62), (0.62, 1.88, 0.66), paint("fridge", "b8483d"), 0.06)
    box(p, (1.2, 1.32, -2.285), (0.6, 0.012, 0.02), "r_black", 0)
    for y in (1.0, 1.55):
        cyl(p, (0.96, y, -2.26), 0.016, 0.3, "r_steel")
    for x, y, m in ((1.3, 1.6, "r_yellow"), (1.16, 1.72, "r_white"), (1.36, 1.44, "r_sky")):
        box(p, (x, y, -2.285), (0.09, 0.11, 0.012), m, 0.002)
    cyl(p, (-0.35, 0.74, -1.25), 0.48, 0.04, "r_wood_light", seg=40)
    cyl(p, (-0.35, 0.37, -1.25), 0.05, 0.72, "r_wood_dark")
    cyl(p, (-0.35, 0.03, -1.25), 0.26, 0.05, "r_wood_dark")
    ball(p, (-0.35, 0.8, -1.25), 0.13, "r_white", (1, 0.4, 1))
    for i, m in enumerate(("r_red", "r_green", "r_orange", "r_red")):
        ball(p, (-0.35 + 0.06 * math.cos(i * 1.6), 0.86, -1.25 + 0.06 * math.sin(i * 1.6)), 0.042, m)
    for x, yaw in ((-1.05, math.pi * 0.5), (0.36, -math.pi * 0.5)):
        q = lib.Part("tmp")
        box(q, (0, 0.46, 0), (0.4, 0.04, 0.4), "r_wood_light", 0.012)
        for sx in (-1, 1):
            for sz in (-1, 1):
                box(q, (sx * 0.17, 0.23, sz * 0.17), (0.035, 0.46, 0.035), "r_wood_light", 0.006)
            box(q, (sx * 0.17, 0.72, -0.18), (0.035, 0.5, 0.035), "r_wood_light", 0.006)
        for y in (0.7, 0.88):
            box(q, (0, y, -0.18), (0.34, 0.07, 0.025), "r_wood_light", 0.008)
        place(p, q, (x, 0, -1.25), yaw)
    lamp = pendant(p, -0.35, -1.25, 1.95, "r_shade_red")
    return [(lamp, 42, WARM), ((0.0, 2.3, -2.1), 9, NEUTRAL)]


def bedroom(p):
    shell(p, paint("w2", "6f86a6"), paint("f2", "b08a63"), paint("b2", "5f7798"))
    boards(p, "r_wood_dark")
    bed(p, -0.35, -2.92, -0.95, 1.55, "r_white", paint("blanket2", "c46a4e"))
    for x in (-1.32, 0.68):
        box(p, (x, 0.26, -2.72), (0.34, 0.5, 0.36), "r_wood", 0.02)
    cyl(p, (0.68, 0.56, -2.72), 0.045, 0.1, "r_white")
    cyl(p, (0.68, 0.72, -2.72), 0.12, 0.2, "r_shade", r2=0.08, r=0.0)
    box(p, (-1.32, 0.56, -2.7), (0.18, 0.08, 0.12), "r_black", 0.02)
    box(p, (-1.32, 0.56, -2.636), (0.14, 0.05, 0.006), "r_led_green", 0)
    frame(p, (-0.35, 1.72, -2.985), 1.0, 0.5, "r_wood_dark", "r_sky", art=((-0.2, -0.1, 0.5, 0.16, "r_green"), (0.25, 0.08, 0.12, 0.12, "r_yellow")))
    box(p, (1.2, 1.05, -1.85), (0.56, 2.1, 1.3), "r_wood", 0.02)
    for s in (-1, 1):
        box(p, (0.915, 1.05, -1.85 + s * 0.32), (0.02, 1.94, 0.6), "r_wood_light", 0.012)
        cyl(p, (0.895, 1.05, -1.85 + s * 0.06), 0.014, 0.03, "r_steel", "x")
    rug(p, (0.3, -0.75), 1.2, 0.7, "r_cream", "r_teal")
    return [((0.68, 0.85, -2.6), 16, WARM), ((-0.2, 2.35, -1.5), 14, WARM)]


def kids(p):
    shell(p, paint("w3", "74b0a8"), paint("f3", "c79a68"), paint("b3", "e0b04a"))
    q = "r_wood_light"
    for y in (0.36, 1.42):
        box(p, (-0.98, y, -1.95), (0.94, 0.12, 1.96), q, 0.02)
        box(p, (-0.98, y + 0.12, -1.95), (0.88, 0.14, 1.9), "r_white", 0.05)
        box(p, (-0.98, y + 0.2, -1.65), (0.92, 0.1, 1.24), "r_red" if y < 1 else "r_blue", 0.045)
        box(p, (-0.98, y + 0.24, -2.68), (0.6, 0.12, 0.34), "r_white", 0.05)
    for x in (-1.44, -0.52):
        for z in (-2.92, -0.98):
            box(p, (x, 1.0, z), (0.07, 2.0, 0.07), q, 0.015)
    for k in range(5):
        box(p, (-0.5, 0.35 + k * 0.28, -1.22), (0.05, 0.04, 0.42), q, 0.01)
    box(p, (-0.5, 1.72, -2.1), (0.04, 0.07, 1.6), q, 0.01)
    # Rakete aus Pappe
    cyl(p, (0.55, 0.72, -2.45), 0.26, 0.9, "r_card")
    cyl(p, (0.55, 1.4, -2.45), 0.26, 0.5, "r_red", r2=0.02, r=0)
    ball(p, (0.55, 0.9, -2.2), 0.09, "r_sky", (1, 1, 0.3))
    for k in range(3):
        a = k * math.tau / 3 + 0.5
        box(p, (0.55 + 0.3 * math.cos(a), 0.3, -2.45 + 0.3 * math.sin(a)), (0.24, 0.5, 0.04), "r_red", 0.01, (0, -a, 0))
    box(p, (1.25, 0.3, -1.9), (0.44, 0.56, 1.1), "r_white", 0.02)
    for i, m in enumerate(("r_red", "r_yellow", "r_blue", "r_green")):
        box(p, (1.04, 0.18 + (i // 2) * 0.27, -2.15 + (i % 2) * 0.5), (0.04, 0.2, 0.42), m, 0.012)
    ball(p, (1.2, 0.7, -1.6), 0.12, "r_orange")
    ball(p, (0.75, 0.14, -1.0), 0.14, "r_red")
    for x, z, m in ((0.2, -1.3, "r_blue"), (0.36, -1.4, "r_yellow"), (0.27, -1.36, "r_green")):
        box(p, (x, 0.05 if m != "r_green" else 0.15, z), (0.1, 0.1, 0.1), m, 0.01, (0, x * 5, 0))
    rug(p, (0.35, -1.35), 1.5, 1.2, "r_navy", "r_yellow")
    for i, (x, y, m) in enumerate(((0.35, 2.0, "r_paper"), (0.75, 2.12, "r_paper"), (1.12, 1.92, "r_paper"))):
        frame(p, (x, y, -2.985), 0.32, 0.26, "r_paper", "r_white", art=((-0.05, 0.0, 0.1, 0.1, ("r_red", "r_green", "r_purple")[i]), (0.06, -0.03, 0.06, 0.12, ("r_blue", "r_yellow", "r_orange")[i])))
    lamp = pendant(p, 0.3, -1.5, 2.25, "r_yellow", 0.2)
    return [(lamp, 40, NEUTRAL)]


def study(p):
    shell(p, paint("w4", "a45b48"), paint("f4", "7d5638"), paint("b4", "93503f"))
    boards(p, "r_wood_dark")
    desk(p, (-0.25, -2.55), 1.7, 0.7, "r_wood")
    screen(p, (-0.4, 1.12, -2.7), 0.62, 0.38)
    screen(p, (0.24, 1.08, -2.62), 0.5, 0.32, -0.4, mat=paint("r_code", "7ee6a8", 1.6))
    box(p, (-0.4, 0.775, -2.36), (0.42, 0.02, 0.14), "r_black", 0.006)
    cyl(p, (0.38, 0.81, -2.34), 0.04, 0.09, "r_yellow")
    office_chair(p, (-0.25, 0, -1.85), "r_navy", 0.5)
    bookcase(p, (1.18, 0, -2.98), 0.6, 2.2, 0.3, 6, "r_wood", 5)
    for k in range(9):
        box(p, (-1.3 + 0.02 * (k % 3), 0.03 + k * 0.045, -1.6 + 0.015 * (k % 2)), (0.3, 0.04, 0.4), ("r_paper", "r_sky", "r_cream")[k % 3], 0.004, (0, 0.1 * (k % 4), 0))
    frame(p, (-0.75, 1.85, -2.985), 0.9, 0.55, "r_wood_dark", "r_wood_light", art=tuple(
        (-0.32 + 0.16 * i, 0.12 * ((i * 7) % 3 - 1), 0.11, 0.11, ("r_yellow", "r_pink", "r_sky")[i % 3]) for i in range(5)))
    q = (-0.98, 0.78, -2.62)
    cyl(p, q, 0.08, 0.02, "r_black")
    p.rod(q, (-1.08, 1.1, -2.62), 0.012, "r_black")
    p.rod((-1.08, 1.1, -2.62), (-0.86, 1.26, -2.56), 0.012, "r_black")
    cyl(p, (-0.83, 1.22, -2.55), 0.09, 0.12, "r_red", r2=0.04, r=0)
    ball(p, (-0.83, 1.17, -2.55), 0.04, "r_bulb")
    plant(p, (-1.25, 0, -2.6), 0.9, "r_cream", 9, 3, spread=0.3)
    return [((-0.82, 1.1, -2.45), 14, WARM), ((0.1, 2.3, -1.5), 12, WARM)]


def library(p):
    shell(p, paint("w5", "4c5f4d"), paint("f5", "6e4a33"), paint("b5", "4c5f4d"))
    for i in range(3):
        bookcase(p, (-1.0 + i * 1.0, 0, -2.99), 0.99, 2.5, 0.32, 7, "r_wood_dark", 11 + i)
    bookcase(p, (1.49, 0, -1.7), 1.6, 2.3, 0.28, 6, "r_wood_dark", 21, yaw=-math.pi * 0.5)
    q = lib.Part("tmp")
    box(q, (0, 0.24, 0), (0.78, 0.26, 0.74), "r_orange", 0.08)
    box(q, (0, 0.66, -0.3), (0.76, 0.86, 0.2), "r_orange", 0.09, (-0.12, 0, 0))
    for s in (-1, 1):
        box(q, (s * 0.35, 0.44, 0), (0.15, 0.42, 0.74), "r_orange", 0.07)
    box(q, (0, 0.42, 0.06), (0.54, 0.16, 0.6), "r_orange", 0.06)
    place(p, q, (-0.55, 0, -1.75), 0.55)
    lamp = floor_lamp(p, (-1.2, -2.2), 1.7)
    rug(p, (-0.2, -1.5), 1.9, 1.5, "r_navy", "r_red")
    for x, z, n, s in ((0.35, -1.5, 9, 1), (0.72, -1.8, 14, 2), (0.45, -2.2, 6, 3), (-1.2, -1.1, 11, 4)):
        rnd = random.Random(s)
        for k in range(n):
            box(p, (x + rnd.uniform(-0.02, 0.02), 0.04 + k * 0.045, z), (0.2, 0.042, 0.28), rnd.choice(("r_red", "r_blue", "r_cream", "r_green", "r_yellow", "r_purple")), 0.006,
                (0, rnd.uniform(-0.4, 0.4), 0))
    return [(lamp, 34, WARM), ((0.4, 2.3, -1.2), 9, WARM)]


def jungle(p):
    shell(p, paint("w6", "8fae7e"), paint("f6", "b47a55"), paint("b6", "7ea070"))
    for y in (0.75, 1.45):
        box(p, (0.0, y, -2.8), (2.7, 0.04, 0.34), "r_wood", 0.01)
    for i in range(6):
        plant(p, (-1.2 + i * 0.48, 1.47, -2.8), 0.42 + 0.1 * (i % 3), ("r_terra", "r_white", "r_blue")[i % 3], 10, 40 + i, r=0.08)
        plant(p, (-1.15 + i * 0.48, 0.77, -2.78), 0.36 + 0.09 * ((i + 1) % 3), ("r_yellow", "r_terra", "r_teal")[i % 3], 9, 50 + i, r=0.08)
    for x, z, h, s in ((-1.1, -1.2, 1.7, 1), (1.05, -1.4, 1.9, 2), (0.35, -2.2, 1.2, 3), (-0.4, -1.9, 1.0, 5)):
        plant(p, (x, 0, z), h, "r_terra", 18, 60 + s, spread=0.42, r=0.17)
    for x, z in ((-0.6, -1.0), (0.5, -1.6), (1.1, -2.3)):
        cyl(p, (x, 2.35, z), 0.13, 0.16, "r_terra", r2=0.1)
        for k in range(14):
            a = k * 2.4
            tip = (x + 0.24 * math.cos(a), 1.75 - 0.4 * ((k * 5) % 7) / 7, z + 0.24 * math.sin(a))
            p.tube([(x + 0.09 * math.cos(a), 2.42, z + 0.09 * math.sin(a)), (x + 0.2 * math.cos(a), 2.25, z + 0.2 * math.sin(a)), tip], 0.007, "r_leaf2", seg=5)
            blade(p, (tip[0], tip[1] + 0.2, tip[2]), tip, 0.09, "r_leaf")
        for s in (-1, 1):
            p.rod((x + s * 0.12, 2.42, z), (x, H, z), 0.004, "r_cream", seg=6)
    # Pflanzenlicht: rosa Leuchte über dem Regal
    box(p, (0, 2.2, -2.7), (2.0, 0.05, 0.14), "r_black", 0.01)
    box(p, (0, 2.17, -2.7), (1.94, 0.02, 0.1), "r_led_pink", 0.0)
    return [((-0.7, 2.0, -2.4), 13, (1.0, 0.36, 0.78)), ((0.7, 2.0, -2.4), 13, (1.0, 0.36, 0.78)), ((0, 2.3, -1.0), 7, WARM)]


def music(p):
    shell(p, paint("w7", "57466e"), paint("f7", "4b3a35"), paint("b7", "6b5385"))
    for i in range(6):
        for k in range(3):
            if (i + k) % 2:
                box(p, (-1.25 + i * 0.5, 1.5 + k * 0.4, -2.96), (0.46, 0.36, 0.07), "r_foam", 0.03)
    rug(p, (0.1, -1.7), 2.4, 1.7, paint("rug7", "a83f3b"), "r_yellow")
    # Verstärkertürme
    for x, n in ((-1.1, 2), (1.12, 2)):
        for k in range(n):
            box(p, (x, 0.36 + k * 0.72, -2.55), (0.68, 0.7, 0.4), "r_black", 0.03)
            box(p, (x, 0.33 + k * 0.72, -2.345), (0.6, 0.52, 0.02), "r_grey", 0.006)
            for sx in (-1, 1):
                cyl(p, (x + sx * 0.14, 0.33 + k * 0.72, -2.335), 0.12, 0.02, "r_foam", "z")
        box(p, (x, 1.56, -2.55), (0.66, 0.24, 0.32), "r_red" if x < 0 else "r_orange", 0.03)
        for k in range(6):
            cyl(p, (x - 0.22 + k * 0.088, 1.56, -2.385), 0.02, 0.025, "r_cream", "z")
        ball(p, (x + 0.27, 1.62, -2.385), 0.014, "r_led_green")
    # Schlagzeug
    cyl(p, (0.0, 0.32, -2.2), 0.31, 0.4, "r_red", "z", 0.02, 36)
    cyl(p, (0.0, 0.32, -1.995), 0.28, 0.01, "r_cream", "z", 0.0, 36)
    cyl(p, (-0.22, 0.76, -2.25), 0.15, 0.18, "r_red", rot=(0.25, 0, 0.1))
    cyl(p, (0.18, 0.78, -2.25), 0.14, 0.17, "r_red", rot=(0.25, 0, -0.1))
    cyl(p, (0.42, 0.42, -2.0), 0.19, 0.26, "r_red")
    for x, y, z in ((-0.5, 1.12, -2.3), (0.52, 1.18, -2.35)):
        p.rod((x, 0, z), (x, y, z), 0.012, "r_steel")
        cyl(p, (x, y, z), 0.22, 0.012, "r_yellow", rot=(0.22, 0, 0.12), r=0)
    guitar(p, (-0.85, 0.62, -1.7), 0.2, "r_orange")
    lamp = floor_lamp(p, (1.25, -1.3), 1.5, "r_shade_red")
    box(p, (0, 2.5, -2.88), (2.6, 0.03, 0.03), "r_led_pink", 0)
    return [(lamp, 22, WARM), ((0, 2.3, -2.6), 14, (1.0, 0.3, 0.7)), ((-0.6, 2.2, -1.4), 7, (0.45, 0.55, 1.0))]


def guitar(p, c, lean, mat):
    q = lib.Part("tmp")
    for y, r in ((0.0, 0.19), (0.26, 0.145)):
        cyl(q, (0, y, 0), r, 0.08, mat, "z", 0.02, 32)
    cyl(q, (0, 0.16, 0.042), 0.05, 0.006, "r_black", "z", 0)
    box(q, (0, 0.62, 0.03), (0.05, 0.72, 0.03), "r_wood_dark", 0.006)
    box(q, (0, 1.02, 0.02), (0.09, 0.16, 0.025), "r_wood_dark", 0.01)
    place(p, q, c, 0.35)


def moving(p):
    shell(p, paint("w8", "cdbfa6"), paint("f8", "a87a52"), paint("b8", "c4b59b"))
    boards(p, "r_wood_dark")
    for x, y, w, h in ((-0.5, 1.6, 0.7, 0.5), (0.85, 1.7, 0.44, 0.6)):         # helle Stellen, wo Bilder hingen
        box(p, (x, y, -2.999), (w, h, 0.004), paint("pale8", "dfd4bf"), 0)
    rnd = random.Random(8)
    stack = [(-1.1, -2.6, 0.62, 4), (-0.45, -2.65, 0.58, 3), (0.2, -2.6, 0.62, 4), (0.9, -2.6, 0.64, 3), (-1.15, -1.75, 0.56, 2), (1.1, -1.7, 0.58, 3), (0.45, -1.8, 0.5, 1)]
    for x, z, s, n in stack:
        y = 0.0
        for k in range(n):
            t = s * rnd.uniform(0.62, 0.86)
            carton(p, (x + rnd.uniform(-0.04, 0.04), y, z + rnd.uniform(-0.04, 0.04)), (s * rnd.uniform(0.82, 1.0), t, s * 0.8), rnd.uniform(-0.16, 0.16), True,
                   (None, "r_red", "r_blue", None, "r_green")[rnd.randrange(5)])
            y += t
    p.rod((-0.5, 0.02, -1.45), (-0.62, 1.5, -2.25), 0.11, paint("rug8", "a84a3e"), seg=20)
    plant(p, (0.45, 0.42, -1.8), 0.7, "r_white", 9, 9, r=0.1)
    return [(bare_bulb(p, 0.0, -1.5), 48, WARM)]


def reno(p):
    shell(p, paint("w9", "bdb6a6"), paint("f9", "8d8377"), paint("b9", "b3aa99"), skirting=None)
    new = paint("new9", "3f8f8b")
    box(p, (-0.86, 1.35, -2.996), (1.28, 2.7, 0.008), new, 0)
    for i in range(9):                                                           # ausgefranste Kante der Farbrolle
        y = 0.15 + i * 0.3
        box(p, (-0.2 + 0.06 * math.sin(i * 2.3), y, -2.995), (0.3 + 0.12 * math.sin(i * 1.7), 0.26, 0.008), new, 0.003)
    box(p, (0.4, 0.004, -1.6), (2.0, 0.008, 2.2), "r_paper", 0.002, (0, 0.1, 0))
    for s in (-1, 1):                                                             # Stehleiter
        for z0, z1, m in ((-1.75, -2.05, "r_yellow"), (-2.45, -2.12, "r_steel")):
            p.rod((0.45 + s * 0.24, 0, z0), (0.45 + s * 0.17, 1.75, z1), 0.022, m)
    for k in range(5):
        t = (k + 1) / 6
        box(p, (0.45, 1.75 * t, -1.75 - 0.3 * t), (0.42, 0.03, 0.1), "r_yellow", 0.006)
    box(p, (0.45, 1.77, -2.08), (0.4, 0.04, 0.22), "r_yellow", 0.01)
    cyl(p, (0.45, 1.88, -2.08), 0.09, 0.18, "r_white")
    cyl(p, (0.45, 1.965, -2.08), 0.08, 0.012, new)
    for x, z, m in ((-0.25, -1.5, "r_white"), (0.02, -1.35, "r_steel"), (-0.45, -1.25, "r_white")):
        cyl(p, (x, 0.13, z), 0.12, 0.26, m)
        cyl(p, (x, 0.262, z), 0.105, 0.01, (new, "r_orange", "r_yellow")[int(abs(x) * 9) % 3])
    for k in range(5):
        box(p, (1.2, 0.05 + k * 0.075, -2.0), (0.4, 0.07, 1.5), "r_wood_light", 0.008, (0, 0.03 * (k % 3), 0))
    box(p, (1.42, 1.15, -2.7), (0.03, 2.2, 0.9), "r_card", 0.004, (0, 0, 0.09))
    # Kabel aus der Wand
    for i, m in enumerate(("r_red", "r_blue", "r_yellow")):
        p.tube([(0.75, 1.3, -2.99), (0.75 + 0.05 * i, 1.26, -2.86), (0.72 + 0.09 * i, 1.1, -2.8)], 0.008, m, seg=6)
    return [(bare_bulb(p, -0.1, -1.4, 1.95), 50, NEUTRAL)]


def rig(p):
    shell(p, paint("w10", "39405e"), paint("f10", "4a4a55"), paint("b10", "333a57"), "r_black")
    for x in (-1.05, 0.0, 1.05):
        for s in (-1, 1):
            for z in (-2.9, -2.45):
                box(p, (x + s * 0.47, 1.1, z), (0.035, 2.2, 0.035), "r_steel", 0.005)
        for k in range(4):
            y = 0.25 + k * 0.52
            box(p, (x, y, -2.67), (0.94, 0.03, 0.46), "r_black", 0.005)
            for i in range(3):
                cx = x - 0.3 + i * 0.3
                box(p, (cx, y + 0.19, -2.65), (0.26, 0.3, 0.36), "r_foam", 0.012)
                cyl(p, (cx, y + 0.2, -2.462), 0.105, 0.014, ("r_led_blue", "r_led_pink", "r_led_blue", "r_led_green")[(i + k) % 4], "z", 0, 28)
                cyl(p, (cx, y + 0.2, -2.455), 0.09, 0.016, "r_black", "z", 0, 28)
                for b in range(5):
                    a = b * math.tau / 5
                    box(p, (cx + 0.045 * math.cos(a), y + 0.2 + 0.045 * math.sin(a), -2.445), (0.075, 0.03, 0.006), "r_steel", 0.002, (0, 0, a))
    for i in range(6):
        p.tube([(-1.3 + i * 0.5, 2.2, -2.6), (-1.1 + i * 0.42, 2.45, -2.2), (-0.7 + i * 0.3, 2.6, -1.4), (-0.6 + i * 0.25, 2.62, -0.6)], 0.016, ("r_blue", "r_yellow", "r_black")[i % 3], seg=6)
    desk(p, (0.85, -1.4), 1.0, 0.6, "r_black")
    screen(p, (0.85, 1.1, -1.55), 0.66, 0.4, -0.3, mat=paint("r_chart", "5cffb0", 1.8))
    cyl(p, (-0.9, 0.5, -1.4), 0.3, 0.1, "r_white", "z", 0.02)
    cyl(p, (-0.9, 0.5, -1.34), 0.26, 0.02, "r_steel", "z", 0)
    p.rod((-0.9, 0.0, -1.4), (-0.9, 0.24, -1.4), 0.02, "r_white")
    return [((-0.8, 1.2, -2.1), 9, (0.25, 0.5, 1.0)), ((0.8, 1.5, -2.1), 9, (1.0, 0.25, 0.7)), ((0.0, 2.2, -1.4), 9, (0.4, 0.55, 1.0))]


def hall(p):
    shell(p, paint("w11", "c9a27a"), paint("f11", "7c5a40"), paint("b11", "bd946b"))
    for i in range(8):
        box(p, (0.95, 0.1 + i * 0.19, -1.4 - i * 0.2), (1.0, 0.2, 0.24), "r_wood_light", 0.01)
        box(p, (0.95, 0.205 + i * 0.19, -1.37 - i * 0.2), (0.6, 0.012, 0.25), "r_red", 0.004)
    p.rod((0.47, 0.95, -1.3), (0.47, 2.35, -2.75), 0.03, "r_wood_dark")
    for i in range(8):
        p.rod((0.47, 0.2 + i * 0.19, -1.4 - i * 0.2), (0.47, 1.02 + i * 0.19, -1.4 - i * 0.2), 0.014, "r_white")
    box(p, (-0.85, 1.75, -2.96), (0.9, 0.12, 0.04), "r_wood_dark", 0.01)
    for i, m in enumerate(("r_red", "r_navy", "r_yellow")):
        x = -1.15 + i * 0.3
        cyl(p, (x, 1.74, -2.9), 0.015, 0.1, "r_steel", "z")
        box(p, (x, 1.33, -2.86), (0.26, 0.76, 0.14), m, 0.06)
    for i, m in enumerate(("r_brown", "r_red", "r_blue")):
        for s in (-1, 1):
            box(p, (-1.15 + i * 0.3 + s * 0.055, 0.05, -2.75), (0.09, 0.09, 0.24), m, 0.03)
    rug(p, (-0.4, -1.3), 0.9, 1.9, "r_teal", "r_cream")
    frame(p, (-1.485, 1.6, -1.5), 0.5, 0.7, "r_yellow", "r_sky", math.pi * 0.5)
    return [(pendant(p, -0.4, -1.5, 2.2), 42, WARM)]


def office(p):
    shell(p, paint("w12", "c5c9cc"), paint("f12", "5b6472"), paint("b12", "7fa3ad"), "r_grey")
    for x, z, yaw in ((-0.72, -2.4, 0), (0.78, -2.4, 0), (0.05, -1.25, 0)):
        desk(p, (x, z), 1.3, 0.66, "r_wood_light", "r_steel")
        screen(p, (x - 0.12, 1.1, z - 0.14), 0.58, 0.36, 0.1)
        box(p, (x - 0.1, 0.77, z + 0.14), (0.36, 0.018, 0.13), "r_black", 0.004)
        cyl(p, (x + 0.42, 0.8, z + 0.05), 0.035, 0.09, "r_orange")
        for k in range(4):
            box(p, (x + 0.48, 0.77 + k * 0.012, z - 0.18), (0.21, 0.011, 0.29), "r_paper", 0.001, (0, 0.08 * k, 0))
        office_chair(p, (x + 0.05, 0, z + 0.55), "r_teal" if x < 0.5 else "r_orange", 0.5 * x)
    frame(p, (-0.5, 1.95, -2.985), 1.3, 0.6, "r_steel", "r_white", art=((-0.35, 0.05, 0.3, 0.02, "r_red"), (-0.2, -0.1, 0.5, 0.02, "r_blue"), (0.3, 0.05, 0.24, 0.24, "r_yellow")))
    plant(p, (1.25, 0, -1.6), 1.2, "r_white", 13, 12, spread=0.3)
    return [(tubes(p, -1.9, 2.0), 46, COOL), ((0, 2.45, -0.8), 16, COOL)]


def meeting(p):
    shell(p, paint("w13", "d8c9a8"), paint("f13", "5e5a66"), paint("b13", "cf7a4a"), "r_grey")
    q = lib.rounded([(-1.0, -0.42), (1.0, -0.42), (1.0, 0.42), (-1.0, 0.42)], 0.3, 6)
    p.merge(lib.prism([(x, z - 1.7) for x, z in q], (1, 0, 0), (0, 0, 1), (0, 1, 0), 0.7, 0.75), "r_white")
    for s in (-1, 1):
        box(p, (s * 0.55, 0.35, -1.7), (0.08, 0.7, 0.4), "r_steel", 0.02)
    for x, z, y in ((-0.7, -1.0, 0.0), (0.0, -0.98, 0.15), (0.7, -1.02, -0.1), (-0.5, -2.35, math.pi), (0.35, -2.35, math.pi - 0.2)):
        office_chair(p, (x, 0, z), "r_navy", y)
    frame(p, (0, 1.75, -2.985), 1.9, 0.95, "r_steel", "r_white", art=(
        (-0.6, 0.25, 0.42, 0.03, "r_navy"), (-0.6, 0.15, 0.3, 0.03, "r_navy"), (-0.3, -0.25, 0.1, 0.12, "r_blue"), (-0.12, -0.2, 0.1, 0.22, "r_blue"),
        (0.06, -0.13, 0.1, 0.36, "r_blue"), (0.24, -0.26, 0.1, 0.1, "r_red"), (0.42, -0.29, 0.1, 0.04, "r_red"), (0.62, 0.22, 0.3, 0.2, "r_yellow")))
    for x in (-0.4, 0.3, 0.55):
        cyl(p, (x, 0.79, -1.7), 0.035, 0.09, "r_paper")
    box(p, (-0.05, 0.765, -1.65), (0.3, 0.02, 0.22), "r_black", 0.004)
    return [(tubes(p, -1.6, 2.0), 50, NEUTRAL)]


def cafe(p):
    shell(p, paint("w14", "6d8a80"), paint("f14", "b98a5c"), paint("b14", "5d7a70"))
    boards(p, "r_wood_dark")
    box(p, (0.15, 0.5, -2.05), (2.1, 1.0, 0.5), "r_wood", 0.02)
    for i in range(7):
        box(p, (-0.76 + i * 0.3, 0.5, -1.795), (0.27, 0.86, 0.015), "r_wood_light", 0.008)
    box(p, (0.15, 1.02, -2.03), (2.2, 0.05, 0.6), "r_white", 0.012)
    box(p, (0.72, 1.24, -2.1), (0.56, 0.4, 0.4), "r_steel", 0.04)
    for k in range(2):
        cyl(p, (0.6 + k * 0.24, 1.1, -1.88), 0.035, 0.06, "r_black")
    for y in (1.55, 2.0):
        box(p, (0.0, y, -2.88), (2.4, 0.035, 0.24), "r_wood_light", 0.008)
        for i in range(12):
            m = ("r_white", "r_red", "r_yellow", "r_white", "r_teal", "r_brown")[(i * 5 + int(y * 10)) % 6]
            cyl(p, (-1.08 + i * 0.196, y + 0.1, -2.87), 0.05 + 0.012 * (i % 2), 0.13 + 0.05 * (i % 3), m)
    ball(p, (-0.3, 1.08, -2.0), 0.19, "r_sky", (1, 0.75, 1))
    for i in range(3):
        ball(p, (-0.3 + (i - 1) * 0.1, 1.12, -1.88), 0.06, "r_wood", (1.3, 0.7, 1))
    for x in (-0.95, 1.0):
        cyl(p, (x, 0.7, -0.95), 0.3, 0.035, "r_wood_light", seg=32)
        cyl(p, (x, 0.35, -0.95), 0.035, 0.7, "r_black")
        cyl(p, (x, 0.02, -0.95), 0.2, 0.03, "r_black")
        cyl(p, (x + 0.06, 0.76, -0.95), 0.04, 0.08, "r_white")
    out = []
    for x in (-0.7, 0.15, 1.0):
        out.append((pendant(p, x, -1.9, 1.9, "r_shade", 0.15), 15, WARM))
    return out


def store(p):
    shell(p, paint("w15", "9aa1a8"), paint("f15", "85857f"), paint("b15", "8b939b"), None, "r_grey")
    rnd = random.Random(15)
    for x in (-1.42, -0.48, 0.48, 1.42):
        box(p, (x, 1.35, -2.4), (0.07, 2.7, 0.07), "r_blue", 0.008)
        box(p, (x, 1.35, -1.75), (0.07, 2.7, 0.07), "r_blue", 0.008)
    for y in (0.12, 0.95, 1.8):
        for z in (-2.4, -1.75):
            box(p, (0, y, z), (2.9, 0.09, 0.05), "r_orange", 0.008)
        box(p, (0, y + 0.05, -2.08), (2.84, 0.02, 0.62), "r_wood_light", 0.004)
        for k in range(3):
            x = -0.95 + k * 0.95
            for i in range(rnd.randint(1, 2)):
                s = rnd.uniform(0.36, 0.42)
                carton(p, (x - 0.2 + i * 0.42, y + 0.06, -2.05), (s, rnd.uniform(0.34, 0.6), 0.5), rnd.uniform(-0.06, 0.06), True, (None, "r_red", "r_blue")[rnd.randrange(3)])
    return [(tubes(p, -0.9, 2.2), 52, COOL)]


def attic(p):
    shell(p, paint("w16", "94714f"), paint("f16", "7a5a3e"), paint("b16", "8a6847"), None, "r_wood")
    boards(p, "r_wood_dark")
    for i in range(6):
        box(p, (0, 0.24 + i * 0.45, -2.99), (3.0, 0.012, 0.012), "r_wood_dark", 0)
    for s in (-1, 1):
        box(p, (s * 1.02, 2.0, -1.5), (0.12, 2.0, 0.12), "r_wood_dark", 0.01, (0, 0, s * 0.75))
    box(p, (0, 2.45, -1.5), (3.0, 0.14, 0.12), "r_wood_dark", 0.01)
    box(p, (-0.6, 0.3, -2.3), (0.9, 0.5, 0.5), "r_brown", 0.04)
    box(p, (-0.6, 0.58, -2.3), (0.92, 0.14, 0.52), "r_brown", 0.05)
    for x in (-0.9, -0.3):
        box(p, (x, 0.36, -2.3), (0.07, 0.68, 0.54), "r_yellow", 0.01)
    carton(p, (0.6, 0, -2.4), (0.6, 0.5, 0.5), 0.2)
    carton(p, (0.65, 0.5, -2.4), (0.46, 0.36, 0.4), -0.15, mark="r_red")
    ball(p, (1.15, 0.9, -2.2), 0.17, "r_cream", (1, 1.5, 0.8))
    p.rod((1.15, 0, -2.2), (1.15, 0.8, -2.2), 0.03, "r_wood_dark")
    ball(p, (0.0, 0.2, -1.7), 0.2, "r_sky")
    p.rod((0.0, 0.0, -1.7), (0.0, 0.05, -1.7), 0.1, "r_wood")
    return [(bare_bulb(p, 0.1, -1.6, 2.0), 40, WARM)]


def signals(p):
    shell(p, paint("w17", "6b705c"), paint("f17", "54493f"), paint("b17", "a98a63"))
    rnd = random.Random(17)
    pins = []
    for i in range(16):
        x, y = -1.2 + (i % 6) * 0.45 + rnd.uniform(-0.07, 0.07), 1.25 + (i // 6) * 0.42 + rnd.uniform(-0.06, 0.06)
        box(p, (x, y, -2.985), (rnd.uniform(0.18, 0.32), rnd.uniform(0.16, 0.26), 0.01), ("r_paper", "r_sky", "r_white", "r_yellow")[i % 4], 0.001, (0, 0, rnd.uniform(-0.15, 0.15)))
        ball(p, (x, y + 0.07, -2.965), 0.018, "r_red")
        pins.append((x, y + 0.07, -2.96))
    for a, b in ((0, 7), (7, 3), (3, 13), (13, 8), (8, 1), (1, 14), (14, 5), (5, 10), (10, 0), (2, 9), (9, 15), (12, 6), (6, 4)):
        p.rod(pins[a], pins[b], 0.007, "r_red", seg=6, r=0)
    desk(p, (0, -2.55), 2.5, 0.66, "r_wood")
    for i, (x, w, h) in enumerate(((-0.95, 0.5, 0.36), (-0.35, 0.56, 0.24), (0.3, 0.5, 0.42), (0.9, 0.46, 0.3))):
        box(p, (x, 0.77 + h * 0.5, -2.6), (w, h, 0.36), ("r_foam", "r_steel", "r_green", "r_foam")[i], 0.02)
        for k in range(4):
            cyl(p, (x - w * 0.32 + k * w * 0.2, 0.83, -2.415), 0.022, 0.02, "r_cream", "z")
        box(p, (x + w * 0.1, 0.77 + h * 0.66, -2.415), (w * 0.52, h * 0.34, 0.01), "r_led_green" if i % 2 == 0 else "r_shade", 0.002)
    office_chair(p, (0.2, 0, -1.75), "r_brown", -0.4)
    p.rod((-0.62, 0.77, -2.3), (-0.55, 1.1, -2.2), 0.01, "r_black")
    ball(p, (-0.55, 1.12, -2.19), 0.035, "r_steel")
    return [((0.1, 1.5, -2.1), 9, (0.55, 1.0, 0.6)), (bare_bulb(p, -0.3, -1.6, 2.1), 22, WARM)]


def cats(p):
    shell(p, paint("w18", "c98a86"), paint("f18", "a57a56"), paint("b18", "bb7a78"))
    boards(p, "r_wood_dark")
    cyl(p, (0.85, 1.1, -2.4), 0.07, 2.2, "r_cream")
    cyl(p, (1.25, 0.7, -2.1), 0.07, 1.4, "r_cream")
    for x, y, z, r in ((0.85, 0.6, -2.4, 0.3), (0.85, 1.4, -2.4, 0.28), (0.85, 2.2, -2.4, 0.26), (1.25, 1.42, -2.1, 0.24)):
        cyl(p, (x, y, z), r, 0.07, "r_teal", r=0.03, seg=32)
    box(p, (1.2, 0.25, -2.35), (0.52, 0.48, 0.5), "r_teal", 0.05)
    cyl(p, (1.2, 0.28, -2.09), 0.13, 0.02, "r_black", "z", 0)
    cat(p, (0.85, 1.435, -2.35), "r_orange", 0.3)
    cat(p, (0.85, 2.235, -2.38), "r_grey", -0.4)
    cat(p, (1.25, 1.455, -2.05), "r_white", -0.7)
    sofa(p, (-0.62, 0, -2.45), 1.5, paint("sofa18", "7d8f5a"), ("r_pink", "r_cream"))
    cat(p, (-0.85, 0.52, -2.3), "r_black", 0.2)
    cat(p, (-0.3, 0.52, -2.25), "r_orange", -0.3)
    cat(p, (-0.62, 0.87, -2.76), "r_cream", 0.1)
    cat(p, (0.1, 0.0, -1.2), "r_grey", 0.9)
    cat(p, (-0.9, 0.0, -1.15), "r_white", -0.5)
    for i in range(4):
        cyl(p, (0.35 + i * 0.22, 0.03, -1.55), 0.08, 0.06, ("r_red", "r_blue", "r_yellow", "r_green")[i], r2=0.1)
    rug(p, (-0.3, -1.4), 1.6, 1.1, "r_cream", "r_red")
    frame(p, (-0.62, 1.8, -2.985), 0.62, 0.72, "r_yellow", "r_navy", art=((0, -0.08, 0.26, 0.3, "r_orange"), (0, 0.14, 0.18, 0.16, "r_orange")))
    lamp = floor_lamp(p, (-1.28, -1.9), 1.5, "r_shade_red")
    return [(lamp, 30, WARM), ((0.3, 2.3, -1.4), 12, WARM)]


def cat(p, c, mat, yaw=0.0, s=1.0):
    """Sitzende Katze, Blick nach +z."""
    q = lib.Part("tmp")
    ball(q, (0, 0.11 * s, -0.02 * s), 0.115 * s, mat, (0.86, 1.05, 1.05))
    ball(q, (0, 0.2 * s, 0.03 * s), 0.08 * s, mat, (0.8, 1.2, 0.8))
    ball(q, (0, 0.32 * s, 0.055 * s), 0.078 * s, mat, (1.08, 0.94, 0.95))
    for m in (-1, 1):
        cyl(q, (m * 0.047 * s, 0.4 * s, 0.045 * s), 0.03 * s, 0.065 * s, mat, r2=0.003, r=0, seg=12, rot=(0, 0, -m * 0.2))
        ball(q, (m * 0.03 * s, 0.332 * s, 0.121 * s), 0.0135 * s, "r_eye", (1, 1.15, 0.6))
        ball(q, (m * 0.03 * s, 0.332 * s, 0.1285 * s), 0.0068 * s, "r_black", (0.8, 1.3, 0.6))
        ball(q, (m * 0.04 * s, 0.025 * s, 0.09 * s), 0.032 * s, mat, (0.9, 0.7, 1.2))
    ball(q, (0, 0.305 * s, 0.128 * s), 0.009 * s, "r_pink")
    q.tube([(0.06 * s, 0.03 * s, -0.1 * s), (0.16 * s, 0.025 * s, -0.04 * s), (0.17 * s, 0.03 * s, 0.06 * s), (0.11 * s, 0.03 * s, 0.13 * s)], 0.02 * s, mat, seg=10)
    place(p, q, c, yaw)


def workshop(p):
    shell(p, paint("w19", "a8a089"), paint("f19", "7d7468"), paint("b19", "6f8f9a"), None)
    # Bootsrippen auf Böcken
    for i in range(6):
        z = -2.7 + i * 0.34
        r = 0.62 * math.sin(0.5 + i * 0.38)
        pts = [(math.cos(a) * r - 0.25, 0.62 + 0.62 * (1 - math.sin(a)) * 1.0 - 0.2, z) for a in [k * math.pi / 10 for k in range(11)]]
        p.tube(pts, 0.026, "r_wood_light", seg=8)
    for k, a in enumerate((0.25, 0.7, 1.15, 1.57, 2.0, 2.45, 2.9)):
        pts = []
        for i in range(6):
            r = 0.64 * math.sin(0.5 + i * 0.38)
            pts.append((math.cos(a) * r - 0.25, 0.42 + 0.62 * (1 - math.sin(a)), -2.7 + i * 0.34))
        p.tube(pts, 0.03, "r_wood" if k % 2 else "r_orange", seg=6)
    for z in (-2.45, -1.3):
        box(p, (-0.25, 0.36, z), (0.9, 0.07, 0.08), "r_wood_dark", 0.01)
        for s in (-1, 1):
            p.rod((-0.25 + s * 0.42, 0, z), (-0.25 + s * 0.3, 0.36, z), 0.03, "r_wood_dark")
    box(p, (1.0, 1.65, -2.97), (0.9, 1.0, 0.03), "r_wood_light", 0.01)
    for i, (x, y, m) in enumerate(((0.7, 1.95, "r_red"), (0.88, 1.9, "r_blue"), (1.06, 1.96, "r_yellow"), (1.25, 1.88, "r_red"), (0.78, 1.45, "r_green"), (1.15, 1.42, "r_orange"))):
        p.rod((x, y - 0.14, -2.94), (x, y + 0.12, -2.94), 0.016, m)
        box(p, (x, y + 0.13, -2.94), (0.11, 0.06, 0.03), "r_steel", 0.008)
    desk(p, (1.12, -2.55), 0.72, 0.6, "r_wood")
    cyl(p, (1.0, 0.86, -2.5), 0.06, 0.2, "r_blue")
    p.rod((-1.35, 0.02, -2.4), (-1.42, 2.3, -2.9), 0.03, "r_wood")
    box(p, (-1.4, 2.2, -2.88), (0.03, 0.6, 0.18), "r_wood", 0.012)
    return [(pendant(p, -0.2, -1.7, 2.15, "r_teal"), 42, NEUTRAL), ((1.0, 2.2, -2.2), 8, WARM)]


ROOMS = [living, kitchen, bedroom, kids, study, library, jungle, music, moving, reno, rig, hall, office, meeting, cafe, store, attic, signals, cats, workshop]


# --- Rendern ---------------------------------------------------------------------------------------

def setup(size, transparent=False):
    scene = lib.STAGE.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = SAMPLES
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 6
    scene.cycles.caustics_reflective = scene.cycles.caustics_refractive = False
    prefs = bpy.context.preferences.addons["cycles"].preferences
    for kind in ("OPTIX", "CUDA", "HIP", "ONEAPI"):
        try:
            prefs.compute_device_type = kind
            prefs.get_devices()
        except Exception:
            continue
        if any(d.type == kind for d in prefs.devices):
            for d in prefs.devices:
                d.use = d.type == kind
            scene.cycles.device = "GPU"
            break
    scene.render.resolution_x, scene.render.resolution_y = size
    scene.render.film_transparent = transparent
    scene.view_settings.view_transform = "Standard"
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA" if transparent else "RGB"
    return scene


def add(name, data):
    ob = bpy.data.objects.new(name, data)
    lib.STAGE.link(ob)
    return ob


def at(ob, loc, target=None):
    ob.location = lib.G2B @ Vector(loc)
    if target is not None:
        ob.rotation_euler = ((lib.G2B @ Vector(target)) - ob.location).to_track_quat("-Z", "Y").to_euler()
    return ob


def set_world(scene, rgb, strength):
    world = scene.world or bpy.data.worlds.new("Raum")
    scene.world = world
    world.use_nodes = True
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value, bg.inputs[1].default_value = (*rgb, 1.0), strength


def glow(on):
    """Leuchtende Materialien einschalten (Lampen) oder dunkel lassen."""
    for name, power in f.GLOW.items():
        mat = bpy.data.materials.get("swf_" + name)
        if mat:
            bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
            col = bsdf.inputs["Base Color"].default_value
            bsdf.inputs["Emission Color"].default_value = col
            bsdf.inputs["Emission Strength"].default_value = power if on else (0.25 if name.startswith("r_led") or name in ("r_screen", "r_code", "r_chart") else 0.0)


def read(path):
    img = bpy.data.images.load(path, check_existing=False)
    img.colorspace_settings.name = "Non-Color"
    w, h = img.size
    px = np.empty(w * h * 4, dtype=np.float32)
    img.pixels.foreach_get(px)
    bpy.data.images.remove(img)
    return px.reshape(h, w, 4)


def write(path, px):
    h, w = px.shape[:2]
    img = bpy.data.images.new("atlas", w, h, alpha=True, float_buffer=False)
    img.colorspace_settings.name = "Non-Color"
    img.alpha_mode = "CHANNEL_PACKED"
    img.pixels.foreach_set(px.astype(np.float32).ravel())
    img.filepath_raw = path
    img.file_format = "WEBP"
    img.save(quality=92)
    bpy.data.images.remove(img)


def depth_of(ob):
    """Tiefe je Bildpunkt per Strahl von der Kamera: 0 am Fenster, 1 an der Rückwand."""
    from mathutils.bvhtree import BVHTree
    bm = f.bmesh.new()
    bm.from_mesh(ob.data)
    tree = BVHTree.FromBMesh(bm)
    bm.free()
    w, h = TILE[0] // 4, TILE[1] // 4
    out = np.ones((h, w), dtype=np.float32)
    eye = Vector((0, H * 0.5, EYE))
    for j in range(h):
        for i in range(w):
            to = Vector((-W + 2 * W * (i + 0.5) / w, H * (j + 0.5) / h, 0.0))
            d = (to - eye).normalized()
            hit = tree.ray_cast(lib.G2B @ to, (lib.G2B @ d.to_4d()).to_3d())
            if hit[0] is not None:
                out[j, i] = min(1.0, max(0.0, hit[0].y / D))
    return np.repeat(np.repeat(out, 4, 0), 4, 1)


def render_rooms(which, folder):
    scene = setup(TILE)
    cam = add("Kamera", bpy.data.cameras.new("Kamera"))
    scene.camera = cam
    at(cam, (0, H * 0.5, EYE), (0, H * 0.5, 0))
    cam.data.sensor_fit = "HORIZONTAL"
    cam.data.angle = 2 * math.atan(W / EYE)
    cam.data.clip_start = EYE - 0.02
    sky = bpy.data.lights.new("Himmel", "AREA")
    sky.shape, sky.size, sky.size_y, sky.color = "RECTANGLE", 2.6, 2.2, (0.93, 0.97, 1.0)
    window = at(add("Himmel", sky), (0, 1.5, 0.15), (0, 1.0, -3))
    window.visible_camera = False
    window.visible_glossy = False
    for i in which:
        lib.PARTS.clear()
        p = lib.Part(ROOMS[i].__name__)
        lamps = ROOMS[i](p)
        ob = p.build(40)
        obs = []
        for k, (pos, power, color) in enumerate(lamps):
            data = bpy.data.lights.new("Lampe%d" % k, "POINT")
            data.energy, data.color, data.shadow_soft_size = power * LAMPS, color, 0.12
            lamp = at(add("Lampe%d" % k, data), pos)
            lamp.visible_camera = False
            obs.append(lamp)
        for state in ("day", "lit"):
            sky.energy = 72.0 if state == "day" else 0.0
            window.hide_render = state == "lit"
            for lamp in obs:
                lamp.hide_render = state == "day"
            glow(state == "lit")
            set_world(scene, (0.75, 0.85, 1.0), 0.35 if state == "day" else 0.02)
            scene.render.filepath = os.path.join(folder, "%s_%02d.png" % (state, i))
            bpy.ops.render.render(write_still=True, scene=scene.name)
        np.save(os.path.join(folder, "depth_%02d.npy" % i), depth_of(ob))
        for lamp in obs:
            bpy.data.objects.remove(lamp, do_unlink=True)
        bpy.data.objects.remove(ob, do_unlink=True)
        print("ZIMMER", i, ROOMS[i].__name__)


# --- Bewohner und Fensterbank ----------------------------------------------------------------------

paint("r_eye", "e8e0b0")


def leafy(p):
    plant(p, (0, 0, 0), 0.3, "r_terra", 16, 5, spread=0.42, r=0.085)


def cactus(p):
    cyl(p, (0, 0.07, 0), 0.075, 0.14, "r_yellow", r2=0.09)
    cyl(p, (0, 0.27, 0), 0.055, 0.28, "r_leaf2", r=0.03)
    ball(p, (0, 0.41, 0), 0.055, "r_leaf2")
    for s, y in ((1, 0.25), (-1, 0.31)):
        p.tube([(0, y, 0), (s * 0.1, y, 0), (s * 0.11, y + 0.09, 0)], 0.028, "r_leaf2", seg=12)
        ball(p, (s * 0.11, y + 0.09, 0), 0.029, "r_leaf2")
    ball(p, (0.02, 0.47, 0.01), 0.032, "r_pink")


def tulips(p):
    p.merge(_turned([(0.0, 0.0), (0.05, 0.0), (0.075, 0.07), (0.04, 0.17), (0.055, 0.21), (0.0, 0.2)]), "r_blue")
    for i in range(7):
        a = i * 2.4
        tip = (0.12 * math.cos(a), 0.4 + 0.04 * (i % 3), 0.07 * math.sin(a))
        p.tube([(0, 0.18, 0), (tip[0] * 0.5, 0.32, tip[2] * 0.5), tip], 0.006, "r_leaf2", seg=6)
        ball(p, tip, 0.034, ("r_red", "r_yellow", "r_pink")[i % 3], (0.9, 1.3, 0.9))
        blade(p, (0, 0.19, 0), (0.1 * math.cos(a + 1), 0.34, 0.06 * math.sin(a + 1)), 0.035, "r_leaf")


def _turned(profile, seg=28):
    bm = f.bmesh.new()
    rings = []
    for r, y in profile:
        n = seg if r > 1e-5 else 1
        rings.append([bm.verts.new((r * math.cos(k * math.tau / seg), y, r * math.sin(k * math.tau / seg))) for k in range(n)])
    for a, b in zip(rings, rings[1:]):
        for k in range(seg):
            j = (k + 1) % seg
            if len(a) == 1:
                bm.faces.new((a[0], b[k], b[j]))
            elif len(b) == 1:
                bm.faces.new((a[k], b[0], a[j]))
            else:
                bm.faces.new((a[k], b[k], b[j], a[j]))
    f.bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def cat_orange(p):
    cat(p, (0, 0, 0), "r_orange", 0.15, 1.15)


def cat_black(p):
    cat(p, (0, 0, 0), "r_foam", -0.35, 1.1)


def cat_asleep(p):
    ball(p, (0, 0.075, 0), 0.12, "r_grey", (1.55, 0.68, 0.9))
    ball(p, (-0.16, 0.09, 0.06), 0.068, "r_grey", (1.08, 0.9, 0.95))
    for m in (-1, 1):
        cyl(p, (-0.16 + m * 0.036, 0.155, 0.05), 0.026, 0.05, "r_grey", r2=0.003, r=0, seg=12)
        box(p, (-0.16 + m * 0.028, 0.095, 0.123), (0.022, 0.005, 0.004), "r_black", 0.001)
    p.tube([(0.16, 0.05, 0), (0.2, 0.03, 0.08), (0.1, 0.03, 0.13), (-0.02, 0.03, 0.12)], 0.022, "r_grey", seg=10)


def book_pile(p):
    for k, (m, w, a) in enumerate((("r_red", 0.3, 0.05), ("r_navy", 0.27, -0.1), ("r_yellow", 0.28, 0.12), ("r_green", 0.24, -0.04), ("r_cream", 0.22, 0.2))):
        box(p, (0, 0.025 + k * 0.05, 0), (w, 0.046, 0.2), m, 0.008, (0, a, 0))
    books(p, -0.27, -0.16, 0, 0, 0.16, 4, tall=0.3)
    ball(p, (0, 0.29, 0), 0.045, "r_red")


def candles(p):
    for x, h in ((-0.1, 0.16), (0.02, 0.24), (0.13, 0.11)):
        cyl(p, (x, h * 0.5, 0), 0.034, h, "r_cream")
        ball(p, (x, h + 0.03, 0), 0.014, "r_fire", (0.8, 2.0, 0.8))


def router(p):
    box(p, (0, 0.05, 0), (0.3, 0.07, 0.18), "r_black", 0.02)
    for x in (-0.11, 0.0, 0.11):
        p.rod((x, 0.07, -0.05), (x * 1.5, 0.38, -0.05), 0.011, "r_black")
    for i in range(5):
        ball(p, (-0.1 + i * 0.05, 0.055, 0.092), 0.008, "r_led_green" if i != 3 else "r_led_blue")


def trophy(p):
    box(p, (0, 0.04, 0), (0.15, 0.08, 0.12), "r_wood_dark", 0.012)
    p.merge(_turned([(0.0, 0.08), (0.05, 0.08), (0.016, 0.12), (0.016, 0.18), (0.075, 0.24), (0.09, 0.36), (0.078, 0.36), (0.06, 0.26), (0.0, 0.22)]), "r_yellow")
    for s in (-1, 1):
        p.tube([(s * 0.08, 0.34, 0), (s * 0.14, 0.33, 0), (s * 0.13, 0.26, 0), (s * 0.065, 0.24, 0)], 0.011, "r_yellow", seg=8)


def duck(p):
    ball(p, (0, 0.09, 0), 0.11, "r_yellow", (1.2, 0.85, 0.95))
    ball(p, (-0.07, 0.21, 0.02), 0.075, "r_yellow")
    ball(p, (-0.145, 0.195, 0.03), 0.032, "r_orange", (1.3, 0.5, 1))
    for z in (0.085, -0.03):
        ball(p, (-0.095, 0.235, z), 0.012, "r_black")
    blade(p, (0.08, 0.1, 0.08), (0.2, 0.17, 0.06), 0.1, "r_yellow")


def scope(p):
    for k in range(3):
        a = k * math.tau / 3 + 0.5
        p.rod((0, 0.26, 0), (0.15 * math.cos(a), 0, 0.12 * math.sin(a)), 0.01, "r_wood")
    p.rod((0.16, 0.22, -0.04), (-0.12, 0.38, 0.06), 0.036, "r_navy")
    p.rod((-0.12, 0.38, 0.06), (-0.2, 0.425, 0.09), 0.048, "r_yellow")


def fishbowl(p):
    ball(p, (0, 0.13, 0), 0.13, paint("r_bowl", "8cc6d8"), (1.1, 0.95, 1.0))
    cyl(p, (0, 0.24, 0), 0.085, 0.02, "r_white")
    ball(p, (0.02, 0.13, 0.115), 0.035, "r_orange", (1.5, 0.9, 0.7))
    blade(p, (0.055, 0.13, 0.115), (0.11, 0.14, 0.11), 0.05, "r_orange")
    blade(p, (-0.06, 0.05, 0.1), (-0.07, 0.2, 0.1), 0.03, "r_leaf")


def bear(p):
    ball(p, (0, 0.11, 0), 0.1, "r_wood", (1, 1.1, 0.9))
    ball(p, (0, 0.11, 0.045), 0.065, "r_cream", (1, 1.1, 0.8))
    ball(p, (0, 0.27, 0.01), 0.082, "r_wood")
    ball(p, (0, 0.25, 0.075), 0.035, "r_cream")
    ball(p, (0, 0.265, 0.107), 0.011, "r_black")
    for m in (-1, 1):
        ball(p, (m * 0.062, 0.335, 0), 0.03, "r_wood")
        ball(p, (m * 0.03, 0.29, 0.08), 0.0095, "r_black")
        ball(p, (m * 0.11, 0.14, 0.03), 0.04, "r_wood", (1, 1.4, 1))
        ball(p, (m * 0.07, 0.03, 0.09), 0.045, "r_wood", (0.9, 0.9, 1.3))


def bottles(p):
    for x, m, h in ((-0.13, "r_leaf2", 0.3), (-0.03, "r_brown", 0.24), (0.07, "r_sky", 0.33), (0.16, "r_leaf2", 0.27)):
        p.merge(_turned([(0.0, 0.0), (0.042, 0.0), (0.044, h * 0.58), (0.016, h * 0.76), (0.016, h), (0.0, h)]), m, Matrix.Translation((x, 0, 0)))
        box(p, (x, h * 0.3, 0.04), (0.055, h * 0.26, 0.012), "r_paper", 0.003)


def card_shrine(p):
    box(p, (0, 0.12, 0), (0.36, 0.17, 0.07), "r_foam", 0.018)
    for x in (-0.09, 0.09):
        cyl(p, (x, 0.12, 0.037), 0.066, 0.012, "r_led_blue", "z", 0, 28)
        cyl(p, (x, 0.12, 0.041), 0.057, 0.014, "r_black", "z", 0, 28)
        for b in range(6):
            a = b * math.tau / 6
            box(p, (x + 0.03 * math.cos(a), 0.12 + 0.03 * math.sin(a), 0.049), (0.046, 0.018, 0.004), "r_steel", 0.001, (0, 0, a))
    for s in (-1, 1):
        box(p, (s * 0.15, 0.02, 0), (0.05, 0.04, 0.12), "r_wood", 0.008)
        cyl(p, (s * 0.24, 0.07, 0.02), 0.022, 0.12, "r_cream")
        ball(p, (s * 0.24, 0.15, 0.02), 0.01, "r_fire", (0.8, 2.0, 0.8))


SILL = [leafy, cactus, tulips, cat_orange, cat_black, cat_asleep, book_pile, candles, router, trophy, duck, scope, fishbowl, bear, bottles, card_shrine]


def flat_material(name, rgb):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*rgb, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.8
    return m


def blob(pose):
    """Ein Blob aus blob.glb, eingefärbt: Haut rot, Hut blau, der Rest grau. Blick nach +z (zum Betrachter)."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(lib.ROOT, "assets", "models", "blob.glb"))
    new = [o for o in bpy.data.objects if o not in before]
    parts = {o.name.split(".")[0]: o for o in new}
    show = ["Body", "EyeL", "EyeR", "PupilL", "PupilR", "LidUpL", "LidUpR", "LidLowL", "LidLowR", "BrowL", "BrowR", "ArmL", "ArmR", "FootL", "FootR", pose.get("mouth", "MouthSmile")]
    colors = {"skin": (1, 0, 0), "foot": (0.62, 0, 0), "brow": (0.28, 0, 0), "sole": (1, 0.3, 0.3), "band": (1, 0.3, 0.3), "eye": (0.85, 0.85, 0.85),
              "pupil": (0.02, 0.02, 0.02), "shine": (1, 1, 1), "mouth": (0.03, 0.03, 0.03), "tongue": (0.5, 0.2, 0.2)}
    for name, ob in parts.items():
        ob.hide_render = name not in show
        if ob.type != "MESH":
            continue
        for i, slot in enumerate(ob.material_slots):
            key = slot.material.name.split(".")[0].removeprefix("swf_")
            ob.data.materials[i] = flat_material("cast_" + key, colors.get(key, (0.3, 0.3, 0.3)))
    root = add("Blob", None)
    for ob in new:
        if ob.parent is None:
            ob.parent = root
    for side, m in (("L", -1), ("R", 1)):
        arm = parts["Arm" + side]
        arm.rotation_mode = "QUATERNION"
        aim = pose.get("arm" + side, (m * 0.35, -1.0, 0.1))
        # Der Arm zeigt in Ruhe nach unten; Zielrichtung in Godot-Achsen des Blobs (Blick -z)
        d = (lib.G2B @ Vector((*aim, 0.0))).to_3d().normalized()
        arm.rotation_quaternion = Vector((0, 0, -1)).rotation_difference(d)
        lid = parts["LidUp" + side]
        lid.rotation_mode = "XYZ"
        up = pose.get("lid", 0.0)
        lid.rotation_euler = (1.36 + (-0.34 - 1.36) * up, 0, 0)
        low = parts["LidLow" + side]
        low.rotation_mode = "XYZ"
        low.rotation_euler = (-1.43, 0, 0)
        brow = parts["Brow" + side]
        brow.rotation_mode = "XYZ"
        brow.rotation_euler.y = m * pose.get("tilt", 0.0)
        foot = parts["Foot" + side]
        foot.location = lib.G2B @ Vector((m * 0.2, 0.06 + pose.get("lift" + side, 0.0), -0.05 + pose.get("step" + side, 0.0)))
    s = pose.get("size", 1.24)
    root.scale = (s, s, s)
    root.rotation_euler = (0, pose.get("lean", 0.0), math.pi + pose.get("yaw", 0.0))
    return root, new


CAST_HAT = paint("r_hat", "0000ff")

PEOPLE = [
    {"yaw": math.pi * 0.42, "stepL": -0.2, "stepR": 0.2, "liftL": 0.06, "armL": (-0.3, -0.8, 0.6), "armR": (0.3, -0.8, -0.6), "lean": 0.05, "hat": "cap"},
    {"yaw": math.pi * 0.42, "stepL": 0.2, "stepR": -0.2, "liftR": 0.06, "armL": (-0.3, -0.8, -0.6), "armR": (0.3, -0.8, 0.6), "lean": -0.05, "hat": "cap"},
    {"yaw": 0.12, "armL": (-0.5, -0.9, -0.2), "armR": (0.75, 0.75, -0.1), "mouth": "MouthOpen", "hat": "bun"},
    {"yaw": 0.1, "armL": (-0.1, 0.35, -1.0), "armR": (0.1, 0.35, -1.0), "prop": "binoculars", "hat": "beanie"},
    {"yaw": 0.25, "armL": (-0.9, 0.05, -0.55), "armR": (0.05, -0.45, -0.9), "prop": "guitar", "mouth": "MouthOpen", "hat": "beanie", "lean": 0.08},
    {"yaw": -0.1, "armL": (-0.95, -0.35, -0.25), "armR": (0.95, -0.35, -0.25), "mouth": "MouthGrit", "lid": 0.42, "tilt": -0.55, "hat": "bun"},
    {"yaw": 0.5, "armL": (-0.35, -0.2, -1.0), "armR": (0.3, -0.15, -1.0), "prop": "can", "hat": "cap"},
    {"yaw": 0.0, "size": 0.9, "armL": (-0.7, 0.9, 0.0), "armR": (0.7, 0.9, 0.0), "mouth": "MouthOpen", "hat": "propeller"},
]


def wear(p, kind, y=1.16):
    """Kopfbedeckung in „r_hat“, damit der Shader sie umfärbt."""
    if kind == "cap":
        ball(p, (0, y - 0.03, 0), 0.3, "r_hat", (1, 0.52, 1))
        box(p, (0, y - 0.02, 0.3), (0.34, 0.03, 0.26), "r_hat", 0.012, (0.12, 0, 0))
    elif kind == "beanie":
        ball(p, (0, y - 0.02, 0), 0.31, "r_hat", (1, 0.72, 1))
        cyl(p, (0, y - 0.02, 0), 0.325, 0.1, "r_hat", r=0.04)
        ball(p, (0, y + 0.24, 0), 0.07, "r_white")
    elif kind == "bun":
        ball(p, (0, y - 0.01, -0.03), 0.31, "r_hat", (1, 0.55, 1))
        ball(p, (0, y + 0.2, -0.05), 0.13, "r_hat")
    elif kind == "propeller":
        ball(p, (0, y - 0.03, 0), 0.3, "r_hat", (1, 0.55, 1))
        p.rod((0, y + 0.1, 0), (0, y + 0.22, 0), 0.015, "r_white")
        box(p, (0, y + 0.22, 0), (0.44, 0.02, 0.07), "r_white", 0.008)


def carry(p, kind):
    if kind == "binoculars":
        for m in (-1, 1):
            cyl(p, (m * 0.13, 0.86, 0.6), 0.09, 0.26, "r_foam", "z", r2=0.11)
            cyl(p, (m * 0.13, 0.86, 0.735), 0.085, 0.01, "r_white", "z", 0)
        box(p, (0, 0.86, 0.56), (0.12, 0.06, 0.12), "r_foam", 0.01)
    elif kind == "guitar":
        q = lib.Part("tmp")
        for x, r in ((0.0, 0.25), (0.3, 0.19)):
            cyl(q, (x, 0, 0), r, 0.1, "r_grey", "z", 0.025, 32)
        cyl(q, (0.16, 0, 0.055), 0.07, 0.008, "r_black", "z", 0)
        box(q, (0.76, 0, 0.03), (0.8, 0.06, 0.04), "r_foam", 0.008)
        box(q, (1.18, 0, 0.02), (0.16, 0.11, 0.03), "r_foam", 0.01)
        bmesh_rotate(q, 0.32)
        place(p, q, (-0.16, 0.46, 0.6), 0.0)
    elif kind == "can":
        cyl(p, (-0.02, 0.52, 0.72), 0.13, 0.24, "r_grey", r=0.02)
        p.tube([(0.08, 0.46, 0.74), (0.26, 0.56, 0.8), (0.36, 0.7, 0.84)], 0.024, "r_grey", seg=10)
        cyl(p, (0.38, 0.72, 0.845), 0.06, 0.04, "r_grey", "x", r2=0.035)
        p.tube([(-0.14, 0.6, 0.72), (-0.24, 0.64, 0.72), (-0.22, 0.48, 0.72), (-0.13, 0.44, 0.72)], 0.016, "r_grey", seg=8)


def bmesh_rotate(q, a):
    f.bmesh.ops.transform(q.bm, matrix=Matrix.Rotation(a, 4, "Z"), verts=q.bm.verts)


def render_cast(folder):
    scene = setup((CAST, CAST), True)
    cam = add("Kamera2", bpy.data.cameras.new("Kamera2"))
    scene.camera = cam
    cam.data.type = "ORTHO"
    set_world(scene, (1.0, 1.0, 1.0), 0.75)
    key = bpy.data.lights.new("Licht", "SUN")
    key.energy, key.angle = 2.0, 0.4
    sun = at(add("Licht", key), (1.5, 3, 4), (0, 0.6, 0))
    for i, pose in enumerate(PEOPLE):
        size = 2.0
        cam.data.ortho_scale = size
        at(cam, (0, size * 0.5 - 0.02, 6), (0, size * 0.5 - 0.02, 0))
        root, parts = blob(pose)
        lib.PARTS.clear()
        p = lib.Part("Extra")
        wear(p, pose["hat"])
        if "prop" in pose:
            carry(p, pose["prop"])
        extra = p.build(40)
        turn = Matrix.Rotation(pose.get("yaw", 0.0), 4, "Z") @ Matrix.Scale(pose.get("size", 1.24), 4)
        extra.matrix_basis = turn @ extra.matrix_basis
        glow(False)
        scene.render.filepath = os.path.join(folder, "cast_%02d.png" % i)
        bpy.ops.render.render(write_still=True, scene=scene.name)
        for ob in [*parts, root, extra]:
            bpy.data.objects.remove(ob, do_unlink=True)
        print("BEWOHNER", i)
    for i, fn in enumerate(SILL):
        size = 0.6
        cam.data.ortho_scale = size
        at(cam, (0, size * 0.5 - 0.01, 3), (0, size * 0.5 - 0.01, 0))
        lib.PARTS.clear()
        p = lib.Part(fn.__name__)
        fn(p)
        ob = p.build(40)
        glow(True)
        scene.render.filepath = os.path.join(folder, "cast_%02d.png" % (len(PEOPLE) + i))
        bpy.ops.render.render(write_still=True, scene=scene.name)
        bpy.data.objects.remove(ob, do_unlink=True)
        print("FENSTERBANK", i, fn.__name__)
    bpy.data.objects.remove(sun, do_unlink=True)


# --- Zusammensetzen --------------------------------------------------------------------------------

def assemble(folder):
    """Kacheln zu den drei Bildern; Kachel 0 liegt oben links."""
    w, h = TILE
    for state in ("day", "lit"):
        sheet = np.zeros((h * ROWS, w * COLS, 4), dtype=np.float32)
        sheet[..., 3] = 1.0
        for i in range(len(ROOMS)):
            path = os.path.join(folder, "%s_%02d.png" % (state, i))
            if not os.path.exists(path):
                continue
            px = read(path)
            if state == "day":
                px[..., 3] = np.load(os.path.join(folder, "depth_%02d.npy" % i))
            y = (ROWS - 1 - i // COLS) * h
            x = (i % COLS) * w
            sheet[y:y + h, x:x + w] = px
        write(os.path.join(OUT, "rooms_%s.webp" % state), sheet)
    sheet = np.zeros((CAST * CAST_ROWS, CAST * CAST_COLS, 4), dtype=np.float32)
    for i in range(CAST_COLS * CAST_ROWS):
        path = os.path.join(folder, "cast_%02d.png" % i)
        if os.path.exists(path):
            y = (CAST_ROWS - 1 - i // CAST_COLS) * CAST
            x = (i % CAST_COLS) * CAST
            sheet[y:y + CAST, x:x + CAST] = read(path)
    write(os.path.join(OUT, "rooms_cast.webp"), sheet)


lib.Stage("SWF_Rooms", "rooms.glb", "Rooms")
tiles = option("--tiles", os.path.join(bpy.app.tempdir, "zimmer"))
os.makedirs(tiles, exist_ok=True)
os.makedirs(OUT, exist_ok=True)
only = [n for n in option("--only").split(",") if n]         # „--only nichts“ setzt nur die vorhandenen Kacheln zusammen
rooms = [i for i in range(len(ROOMS)) if not only or str(i) in only or ROOMS[i].__name__ in only]
if rooms:
    render_rooms(rooms, tiles)
if not only or "cast" in only:
    render_cast(tiles)
assemble(tiles)
print("ROOMS", OUT)
