"""Gemeinsame Werkzeuge für alle Blender-Modelle des Spiels (Blender 4.2+/5.x).

Stil „Soft Toy Tech“: matte Pastellflächen, runde Kanten, klare Silhouetten, wenige gezielte
Details. Farben kommen im Spiel aus der Palette: Das Material heißt in Blender „swf_<name>“,
core/model_lib.gd ordnet dem Namen die Farbe zu. Neue Namen immer an beiden Stellen eintragen.

Benutzung (siehe build_van.py):

    import swf_lib as lib
    stage = lib.Stage("SWF_Van", "van.glb", "Van")
    p = lib.Part("Tisch", origin=(0, 0, 0))
    p.box((0, 0.7, 0), (1.2, 0.05, 0.6), "wood")
    p.build()
    result = stage.finish()

Alle Koordinaten sind Godot-Koordinaten: Y oben, -Z vorne, Meter. Jedes Part wird ein eigenes
Objekt mit Ursprung an seinem Gelenk; „explode“ und „layer“ steuern die Explosionsansicht
(Regler „explosion“ am Wurzel-Empty) und landen als Extras in der .glb.

Ohne offenes Blender: blender -b -P tools/blender/build_van.py
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

# Vorschaufarben; im Spiel kommen sie aus core/model_lib.gd
PREVIEW = {
    "paint": (0.56, 0.77, 0.91), "trim": (0.965, 0.945, 0.906), "lining": (0.80, 0.79, 0.85),
    "dark": (0.357, 0.345, 0.44), "ink": (0.23, 0.227, 0.29), "tire": (0.30, 0.29, 0.34),
    "steel": (0.66, 0.68, 0.76), "frame": (0.29, 0.306, 0.41), "engine": (0.54, 0.56, 0.69),
    "spring": (1.0, 0.706, 0.635), "damper": (0.97, 0.84, 0.455), "glass": (0.75, 0.9, 1.0),
    "light": (1.0, 0.953, 0.77), "rear": (1.0, 0.48, 0.48), "blink": (0.95, 0.65, 0.35),
    "seat": (0.953, 0.89, 0.78), "wood": (0.847, 0.659, 0.47), "led": (0.49, 1.0, 0.69),
    "plate": (0.984, 0.973, 0.949),
    # --- Fahrzeuge
    "rim": (0.93, 0.92, 0.90), "accent": (0.98, 0.83, 0.45), "paint2": (0.965, 0.945, 0.906), "chrome": (0.80, 0.82, 0.88),
    "sign": (1.0, 0.76, 0.35), "bench": (0.42, 0.66, 0.70), "car": (1.0, 1.0, 1.0),
    "car_beacon": (1.0, 0.62, 0.20), "car_orange": (0.95, 0.45, 0.20), "car_cloth": (0.78, 0.38, 0.33),
    # --- Ampeln und Verkehrszeichen
    "sig_white": (0.969, 0.965, 0.949), "sig_black": (0.169, 0.165, 0.2), "sig_red": (0.847, 0.263, 0.231),
    "sig_yellow": (1.0, 0.773, 0.18), "sig_blue": (0.169, 0.424, 0.722), "sig_green": (0.208, 0.643, 0.373),
    "sig_grey": (0.663, 0.671, 0.71), "sig_brown": (0.478, 0.31, 0.208), "sig_cream": (0.965, 0.918, 0.824),
    "sig_zinc": (0.655, 0.671, 0.714), "sig_pole": (0.365, 0.42, 0.447), "sig_dark": (0.227, 0.239, 0.278),
    "sig_box": (0.604, 0.659, 0.624), "sig_paving": (0.725, 0.659, 0.576), "sig_stone": (0.639, 0.624, 0.612),
    "sig_lens": (1.0, 0.9, 0.6),
    # --- Technik und Gegenstände
    "card": (0.851, 0.706, 0.561), "tape": (0.949, 0.82, 0.478),
    "tint": (0.62, 0.68, 0.80), "tint_dark": (0.50, 0.55, 0.67), "tint_light": (0.78, 0.83, 0.90),
    "pcb": (0.455, 0.776, 0.616), "bezel": (0.604, 0.651, 0.78), "zone": (1.0, 0.886, 0.604),
    "rack_dark": (0.218, 0.23, 0.31), "enclosure": (0.875, 0.89, 0.91),
    # --- Gebäude und Einrichtung
    "cream": (0.953, 0.89, 0.78), "concrete": (0.851, 0.824, 0.773),
    "wall": (0.937, 0.894, 0.839), "wainscot": (0.757, 0.835, 0.784), "ceiling": (0.965, 0.937, 0.902),
    "floor": (0.812, 0.784, 0.741), "stain": (0.714, 0.690, 0.652), "roof": (0.91, 0.647, 0.596),
    "window": (1.0, 0.902, 0.659), "lamp": (1.0, 0.957, 0.839), "timber": (0.72, 0.561, 0.4),
    "peg": (0.788, 0.839, 0.91), "gate": (0.91, 0.929, 0.949), "groove": (0.69, 0.737, 0.792),
    "shop": (0.78, 0.722, 0.918), "pcb": (0.455, 0.776, 0.616), "silver": (0.851, 0.859, 0.902), "pewter": (0.765, 0.776, 0.831),
    "sheet": (0.835, 0.867, 0.894), "sheetfloor": (0.765, 0.776, 0.784), "yellow": (1.0, 0.878, 0.4), "red": (1.0, 0.482, 0.482),
    "asphalt": (0.639, 0.631, 0.722), "mirror": (0.839, 0.925, 0.969), "note": (1.0, 0.941, 0.478),
    "blush": (1.0, 0.702, 0.78), "mint": (0.722, 0.941, 0.784),
    # Bausatz: Name ohne „swf_“, Farben im Spiel aus world/kit.gd
    "kit_tint": (0.95, 0.83, 0.69), "kit_trim": (0.98, 0.97, 0.95), "kit_glass": (1.0, 0.9, 0.66), "kit_door": (0.6, 0.65, 0.78),
    "kit_metal": (0.66, 0.68, 0.76), "kit_base": (0.85, 0.82, 0.77), "kit_accent": (1.0, 0.706, 0.635),
    "kit_fence": (0.66, 0.68, 0.76), "kit_wood": (0.678, 0.525, 0.376),
    # --- Wahrzeichen (build_town.py)
    "townstone": (0.91, 0.84, 0.74), "lilacroof": (0.71, 0.63, 0.89), "harborcoral": (0.94, 0.56, 0.50),
    "townglass": (0.55, 0.69, 0.80), "redrock": (0.87, 0.60, 0.47), "redrock2": (0.80, 0.52, 0.42),
    "sandstone": (0.94, 0.78, 0.59), "solar": (0.36, 0.43, 0.66), "water": (0.49, 0.75, 0.87),
    # --- Natur und Straße
    "grass": (0.659, 0.835, 0.635), "bark": (0.678, 0.525, 0.376),
    # --- Grafikkarten
    "gpu_neon_pink": (1.0, 0.31, 0.69), "gpu_neon_cyan": (0.24, 0.85, 1.0), "gpu_neon_red": (1.0, 0.35, 0.24), "gpu_copper": (0.76, 0.52, 0.40),
    "gpu_gold": (0.80, 0.68, 0.48), "gpu_rust": (0.52, 0.34, 0.26), "gpu_board_old": (0.54, 0.50, 0.32),
    "gpu_brass": (0.85, 0.62, 0.24), "gpu_nickel": (0.73, 0.71, 0.66), "gpu_velvet": (0.50, 0.14, 0.21), "gpu_cold": (0.27, 0.53, 0.70), "gpu_hot": (0.75, 0.29, 0.24),
    # (Ende Grafikkarten)
    # --- Server und Netzwerk
    "signal_red": (0.80, 0.30, 0.26),
    # (Ende Server und Netzwerk)
    # --- Kühlung
    "cold": (0.36, 0.60, 0.82), "warm": (0.85, 0.42, 0.34), "copper": (0.80, 0.53, 0.37), "coolant": (0.40, 0.86, 0.80),
    # (Ende Kühlung)
    # --- Werkzeug, Logistik und Industrie
    "ind_orange": (0.941, 0.541, 0.235), "ind_yellow": (0.945, 0.710, 0.180), "ind_red": (0.741, 0.396, 0.353),
    "ind_blue": (0.255, 0.510, 0.745), "ind_rust": (0.660, 0.415, 0.290), "ind_rope": (0.804, 0.722, 0.541),
    "ind_zinc": (0.725, 0.741, 0.761), "ind_lamp": (1.0, 0.63, 0.24), "ind_lcd": (0.70, 0.80, 0.62), "ind_film": (0.90, 0.93, 0.95),
    # (Ende Werkzeug, Logistik und Industrie)
    # --- Garagen-Deko
    "gar_sofa": (0.741, 0.565, 0.502), "gar_sofa_dark": (0.612, 0.447, 0.388), "gar_walnut": (0.604, 0.416, 0.290),
    "gar_navy": (0.353, 0.420, 0.580), "gar_mustard": (0.863, 0.737, 0.471), "gar_red": (0.812, 0.455, 0.424),
    "gar_ginger": (0.910, 0.643, 0.408), "gar_ginger_dark": (0.769, 0.478, 0.271), "gar_tarp": (0.435, 0.592, 0.784),
    "gar_gold": (0.902, 0.741, 0.384), "gar_bottle": (0.310, 0.478, 0.333), "gar_coffee": (0.353, 0.239, 0.180),
    "gar_leaf": (0.435, 0.651, 0.353), "gar_leaf_dry": (0.761, 0.639, 0.408), "gar_screen": (0.13, 0.14, 0.19),
    "gar_neon": (1.0, 0.36, 0.54), "gar_neon_blue": (0.36, 0.84, 1.0), "gar_marquee": (1.0, 0.80, 0.42),
    # (Ende Garagen-Deko)
    # --- Hallen-Deko
    "hall_red": (0.72, 0.23, 0.2), "hall_teal": (0.13, 0.45, 0.45), "hall_ochre": (0.82, 0.55, 0.14), "hall_navy": (0.17, 0.25, 0.42),
    "hall_pink": (0.80, 0.36, 0.48), "hall_lime": (0.60, 0.72, 0.16), "hall_blue": (0.12, 0.35, 0.66), "hall_felt": (0.36, 0.39, 0.45),
    "hall_oak": (0.68, 0.50, 0.33), "hall_clay": (0.70, 0.36, 0.22), "hall_soil": (0.28, 0.19, 0.14), "hall_mud": (0.52, 0.41, 0.29),
    "hall_leaf": (0.23, 0.45, 0.20), "hall_leaf2": (0.44, 0.60, 0.25), "hall_gold": (0.85, 0.62, 0.20), "hall_water": (0.45, 0.70, 0.85),
    "hall_lamp": (1.0, 0.87, 0.62), "hall_screen": (0.08, 0.09, 0.13), "hall_glass": (0.80, 0.90, 0.97),
    # (Ende Hallen-Deko)
    # --- Läden
    "shop_red": (0.86, 0.27, 0.27), "shop_yellow": (0.97, 0.76, 0.25), "shop_teal": (0.27, 0.66, 0.62), "shop_blue": (0.29, 0.47, 0.77),
    "shop_glow": (0.98, 0.89, 0.75), "shop_pink": (0.96, 0.54, 0.68), "shop_green": (0.42, 0.68, 0.35), "shop_choco": (0.45, 0.27, 0.19), "shop_bun": (0.90, 0.66, 0.36),
    "shop_board": (0.22, 0.28, 0.27), "shop_chrome": (0.80, 0.82, 0.87), "shop_bulb": (1.0, 0.86, 0.55), "shop_bulb_b": (1.0, 0.80, 0.42),
    "shop_bulb_c": (1.0, 0.90, 0.65), "shop_neon": (1.0, 0.36, 0.48), "shop_neon_b": (0.35, 0.90, 0.92), "shop_screen": (0.26, 0.36, 0.72),
    # (Ende Läden)
    # --- Wohngebiet
    "home_leaf": (0.482, 0.682, 0.376), "home_leaf_dark": (0.353, 0.565, 0.329), "home_salad": (0.612, 0.788, 0.353), "home_cactus": (0.361, 0.604, 0.384),
    "home_soil": (0.478, 0.353, 0.267), "home_stone": (0.663, 0.639, 0.604), "home_stone_dark": (0.498, 0.478, 0.471), "home_timber": (0.612, 0.478, 0.369),
    "home_sand": (0.902, 0.812, 0.604), "home_rope": (0.847, 0.749, 0.561), "home_terra": (0.784, 0.443, 0.306), "home_rust": (0.690, 0.439, 0.290),
    "home_sun": (0.949, 0.753, 0.294), "home_orange": (0.937, 0.541, 0.235), "home_red": (0.851, 0.341, 0.290), "home_pink": (0.941, 0.561, 0.659),
    "home_rose": (0.867, 0.400, 0.533), "home_beet": (0.541, 0.290, 0.486), "home_blue": (0.310, 0.525, 0.776), "home_sky": (0.647, 0.812, 0.902),
    "home_night": (0.180, 0.227, 0.369), "home_water": (0.373, 0.690, 0.812), "home_panel": (0.184, 0.294, 0.486), "home_skin": (0.949, 0.757, 0.608),
    "home_fur": (0.788, 0.561, 0.337), "home_sausage": (0.710, 0.325, 0.235), "home_steak": (0.490, 0.267, 0.212), "home_net": (0.231, 0.227, 0.290),
    "home_glass": (0.812, 0.914, 0.949), "home_bulb": (1.000, 0.875, 0.604),
    "home_neon_pink": (1.0, 0.36, 0.47), "home_neon_blue": (0.35, 0.72, 1.0), "home_neon_green": (0.40, 0.90, 0.48), "home_neon_gold": (1.0, 0.75, 0.29),
    "kit_wall": (1.0, 0.98, 0.95), "kit_room": (0.42, 0.52, 0.60), "kit_lamp": (1.0, 0.90, 0.66),
    # (Ende Wohngebiet)
    # --- Stadt
    "city_stone": (0.72, 0.70, 0.67), "city_bronze": (0.60, 0.44, 0.29), "city_soil": (0.52, 0.38, 0.27), "city_sand": (0.93, 0.80, 0.55),
    "city_leaf": (0.40, 0.60, 0.35), "city_red": (0.86, 0.30, 0.27), "city_coral": (0.93, 0.50, 0.44), "city_teal": (0.34, 0.60, 0.58),
    "city_amber": (0.95, 0.58, 0.11), "city_joint": (0.55, 0.53, 0.50),
    # (Ende Stadt)
    # --- Freizeit und Natur
    "od_plank": (0.671, 0.592, 0.502), "od_red": (0.851, 0.282, 0.231), "od_blue": (0.310, 0.525, 0.776),
    "od_bone": (0.914, 0.863, 0.753), "od_green": (0.247, 0.541, 0.373), "od_moss": (0.498, 0.651, 0.353),
    "od_straw": (0.886, 0.745, 0.408), "od_fur": (0.710, 0.506, 0.310), "od_feather": (0.353, 0.290, 0.263),
    "od_rust": (0.690, 0.404, 0.247), "od_scorch": (0.420, 0.329, 0.271), "od_solar": (0.176, 0.290, 0.490),
    "od_ember": (0.847, 0.263, 0.000), "od_flame": (0.961, 0.573, 0.071), "od_gold": (0.949, 0.757, 0.306),
    # (Ende Freizeit und Natur)
    # --- Land und Landstraße
    "land_barn": (0.635, 0.271, 0.227), "land_plank": (0.604, 0.498, 0.408), "land_plank_dark": (0.427, 0.345, 0.290),
    "land_log": (0.690, 0.541, 0.376), "land_straw": (0.804, 0.698, 0.455), "land_straw_dark": (0.651, 0.549, 0.341),
    "land_galv": (0.663, 0.690, 0.714), "land_galv_dark": (0.459, 0.490, 0.522), "land_rust": (0.604, 0.357, 0.247),
    "land_stone": (0.639, 0.616, 0.576), "land_stone_dark": (0.467, 0.447, 0.424), "land_moss": (0.455, 0.522, 0.290),
    "land_slate": (0.349, 0.376, 0.427), "land_leaf": (0.416, 0.604, 0.298), "land_leaf_dark": (0.278, 0.459, 0.243),
    "land_soil": (0.396, 0.286, 0.227), "land_grape": (0.396, 0.251, 0.435), "land_apple": (0.769, 0.271, 0.227),
    "land_pumpkin": (0.867, 0.478, 0.188), "land_corn": (0.910, 0.741, 0.290), "land_white": (0.922, 0.894, 0.839),
    "land_black": (0.196, 0.184, 0.224), "land_pink": (0.863, 0.612, 0.565), "land_horn": (0.851, 0.780, 0.627), "land_wool": (0.902, 0.863, 0.784),
    "land_face": (0.294, 0.259, 0.259), "land_yellow": (0.910, 0.690, 0.188), "land_orange": (0.886, 0.439, 0.165), "land_red": (0.761, 0.227, 0.188),
    "land_blue": (0.184, 0.416, 0.651), "land_green": (0.173, 0.463, 0.314), "land_cloth": (0.310, 0.416, 0.525),
    "land_gravel": (0.580, 0.553, 0.510), "land_rubber": (0.239, 0.231, 0.271),
    "land_glass": (0.80, 0.90, 0.93), "land_lamp": (1.0, 0.84, 0.55), "land_grow": (0.93, 0.42, 0.80), "land_beacon": (1.0, 0.30, 0.22),
    "land_led": (0.45, 0.95, 0.55), "land_screen": (0.12, 0.16, 0.25), "land_lens": (0.10, 0.12, 0.18),
    # (Ende Land und Landstraße)
    # --- Lachgas
    "gas_teal": (0.184, 0.788, 0.733), "gas_yellow": (1.0, 0.804, 0.235), "gas_red": (0.937, 0.345, 0.333),
    "gas_brass": (0.87, 0.71, 0.40), "gas_hose": (0.93, 0.90, 0.86),
    # (Ende Lachgas)
    # --- Whiteboard
    "board_alu": (0.80, 0.82, 0.85), "board_back": (0.70, 0.71, 0.73), "board_black": (0.17, 0.165, 0.20), "board_blue": (0.13, 0.33, 0.76),
    "board_red": (0.82, 0.20, 0.18), "board_green": (0.13, 0.56, 0.31), "board_shell": (0.96, 0.62, 0.20), "board_foam": (0.93, 0.84, 0.62),
    "board_felt": (0.40, 0.41, 0.46), "board_dust": (0.34, 0.35, 0.41), "board_smear": (0.36, 0.42, 0.62),
    "board_stain": (0.62, 0.65, 0.72), "board_wine": (0.56, 0.30, 0.34), "board_moss": (0.27, 0.46, 0.38),
    # (Ende Whiteboard)
    # --- WG in Nr. 42 (build_house42.py)
    "wg_plaster": (0.878, 0.812, 0.682), "wg_ochre": (0.741, 0.584, 0.376), "wg_ceiling": (0.910, 0.871, 0.796), "wg_rose": (0.663, 0.412, 0.353),
    "wg_night": (0.212, 0.275, 0.420), "wg_sky": (0.616, 0.702, 0.722), "wg_sage": (0.369, 0.459, 0.345), "wg_trim": (0.918, 0.878, 0.792),
    "wg_plank_a": (0.612, 0.427, 0.278), "wg_plank_b": (0.545, 0.369, 0.239), "wg_plank_c": (0.671, 0.478, 0.314), "wg_gap": (0.227, 0.157, 0.110),
    "wg_walnut": (0.373, 0.251, 0.169), "wg_oak": (0.663, 0.482, 0.302), "wg_pine": (0.784, 0.627, 0.424), "wg_tile": (0.894, 0.875, 0.820),
    "wg_petrol": (0.180, 0.427, 0.412), "wg_petrol2": (0.227, 0.498, 0.475), "wg_grout": (0.718, 0.690, 0.627), "wg_lino": (0.275, 0.341, 0.302),
    "wg_cabinet": (0.243, 0.357, 0.298), "wg_brass": (0.816, 0.627, 0.271), "wg_iron": (0.200, 0.196, 0.227), "wg_steel": (0.765, 0.780, 0.812),
    "wg_enamel": (0.929, 0.906, 0.851), "wg_sofa": (0.596, 0.259, 0.184), "wg_sofa_dark": (0.482, 0.204, 0.149), "wg_chair": (0.361, 0.439, 0.314),
    "wg_linen": (0.906, 0.867, 0.784), "wg_quilt_a": (0.714, 0.290, 0.231), "wg_quilt_b": (0.835, 0.612, 0.259), "wg_quilt_c": (0.298, 0.427, 0.549),
    "wg_quilt_d": (0.439, 0.545, 0.353), "wg_rug_a": (0.545, 0.227, 0.200), "wg_rug_b": (0.824, 0.655, 0.365), "wg_rug_c": (0.184, 0.294, 0.369),
    "wg_red": (0.769, 0.224, 0.173), "wg_black": (0.149, 0.145, 0.173), "wg_white": (0.953, 0.933, 0.886), "wg_yellow": (0.890, 0.663, 0.188),
    "wg_blue": (0.227, 0.408, 0.608), "taxi_screen": (0.93, 0.96, 0.98), "wg_pink": (0.812, 0.490, 0.522), "wg_orange": (0.855, 0.467, 0.188), "wg_green": (0.310, 0.541, 0.290),
    "wg_leaf": (0.373, 0.561, 0.271), "wg_leaf2": (0.541, 0.663, 0.333), "wg_soil": (0.247, 0.173, 0.133), "wg_terra": (0.710, 0.388, 0.243),
    "wg_paper": (0.957, 0.925, 0.851), "wg_card": (0.729, 0.557, 0.376), "wg_skin": (0.914, 0.643, 0.549), "wg_water": (0.310, 0.639, 0.659),
    "wg_screen": (0.067, 0.078, 0.114), "wg_star": (1.000, 0.890, 0.604), "wg_ember": (1.000, 0.478, 0.165), "wg_led": (0.275, 0.878, 0.498),
    "wg_shade": (1.000, 0.902, 0.733), "wg_frost": (0.875, 0.902, 0.863), "wg_glass": (0.875, 0.933, 0.941),
    # (Ende WG in Nr. 42)
    # --- Billard
    "pool_cloth": (0.184, 0.455, 0.388), "pool_worn": (0.290, 0.529, 0.451), "pool_patch": (0.169, 0.353, 0.439), "pool_wood": (0.455, 0.275, 0.188),
    "pool_side": (0.561, 0.247, 0.227), "pool_dark": (0.290, 0.180, 0.145), "pool_brass": (0.788, 0.608, 0.290), "pool_leather": (0.227, 0.173, 0.165),
    "pool_ivory": (0.953, 0.910, 0.800), "pool_amber": (0.933, 0.604, 0.118), "pool_blue": (0.141, 0.349, 0.659), "pool_black": (0.114, 0.110, 0.133),
    "pool_yellow": (0.965, 0.773, 0.157), "pool_red": (0.780, 0.102, 0.208), "pool_purple": (0.416, 0.243, 0.627), "pool_orange": (0.941, 0.478, 0.110),
    "pool_green": (0.122, 0.545, 0.322), "pool_maroon": (0.337, 0.102, 0.149),
    "pool_dot": (0.784, 0.212, 0.184), "pool_chalk": (0.247, 0.514, 0.769), "pool_maple": (0.863, 0.698, 0.467), "pool_wrap": (0.173, 0.169, 0.212),
    "pool_tape": (0.851, 0.831, 0.769), "pool_shade": (0.173, 0.353, 0.271), "pool_shade_red": (0.604, 0.212, 0.188), "pool_inside": (1.0, 0.914, 0.741),
    "pool_bulb": (1.0, 0.851, 0.541),
    # (Ende Billard)
    # --- KI-Racks (build_ai_racks.py)
    "ai_led": (0.49, 1.0, 0.69), "ai_glow_hive": (1.0, 0.72, 0.24), "ai_glow_cathedral": (0.50, 0.95, 0.45), "ai_glow_wafer": (1.0, 0.55, 0.22),
    "ai_glow_colossus": (1.0, 0.80, 0.42), "ai_glow_monolith": (0.62, 0.48, 1.0), "ai_stain_rose": (1.0, 0.36, 0.52), "ai_stain_blue": (0.30, 0.62, 1.0), "ai_stain_gold": (1.0, 0.76, 0.28),
    "ai_honey": (0.86, 0.58, 0.12), "ai_wax": (0.86, 0.72, 0.42), "ai_drip": (0.76, 0.40, 0.05), "ai_black": (0.13, 0.13, 0.16), "ai_gold": (0.80, 0.60, 0.26),
    "ai_champagne": (0.74, 0.63, 0.43), "ai_copper": (0.74, 0.42, 0.26), "ai_verdigris": (0.32, 0.62, 0.52), "ai_stone": (0.76, 0.72, 0.65), "ai_stone_dark": (0.52, 0.49, 0.46),
    "ai_tomato": (0.74, 0.20, 0.15), "ai_enamel": (0.88, 0.85, 0.79), "ai_crust": (0.78, 0.53, 0.27), "ai_silicon": (0.36, 0.37, 0.47), "ai_die_a": (0.55, 0.48, 0.76),
    "ai_die_b": (0.36, 0.60, 0.76), "ai_die_c": (0.40, 0.68, 0.56), "ai_die_d": (0.82, 0.60, 0.42), "ai_porthole": (0.82, 0.93, 1.0), "ai_screen": (0.09, 0.10, 0.14),
    "ai_fiber_a": (1.0, 0.80, 0.16), "ai_fiber_b": (1.0, 0.47, 0.16), "ai_fiber_c": (0.96, 0.33, 0.56), "ai_fiber_d": (0.18, 0.72, 0.80), "ai_fiber_e": (0.50, 0.42, 0.90),
    "ai_hose_gold": (0.86, 0.64, 0.24), "ai_hose_pale": (0.90, 0.86, 0.76), "ai_hose_cold": (0.22, 0.45, 0.78), "ai_hose_warm": (0.80, 0.24, 0.20),
    # (Ende KI-Racks)
    # --- Rechenzentrum
    "dc_brand": (0.95, 0.42, 0.24), "dc_brand2": (0.16, 0.42, 0.46), "dc_glow": (1.0, 0.78, 0.42), "dc_screen": (0.09, 0.10, 0.14),
    # (Ende Rechenzentrum)
    # --- Boote und Stege (build_boats.py, build_boat_fleet.py, build_docks.py)
    "boat_hull": (0.937, 0.420, 0.300), "boat_stripe": (0.969, 0.945, 0.890), "boat_anti": (0.225, 0.275, 0.400), "boat_liner": (0.900, 0.885, 0.850),
    "boat_deck": (0.735, 0.745, 0.740), "boat_grip": (0.560, 0.590, 0.620), "boat_alu": (0.745, 0.765, 0.785), "boat_teak": (0.700, 0.500, 0.330),
    "boat_teak_dark": (0.470, 0.310, 0.205), "boat_rubber": (0.265, 0.280, 0.325), "boat_cowl": (0.190, 0.225, 0.320), "boat_vinyl": (0.930, 0.880, 0.780),
    "boat_vinyl_b": (0.290, 0.490, 0.560), "boat_sail": (0.960, 0.940, 0.890), "boat_sail_b": (0.930, 0.500, 0.390), "boat_screen": (0.085, 0.110, 0.160),
    "boat_dial": (0.950, 0.935, 0.890), "boat_needle": (0.900, 0.280, 0.200), "boat_port": (1.0, 0.250, 0.200), "boat_starboard": (0.200, 0.900, 0.450),
    "boat_lamp": (1.0, 0.945, 0.800), "boat_glass": (0.720, 0.860, 0.920), "boat_buoy": (0.945, 0.450, 0.180), "boat_fender": (0.250, 0.420, 0.620),
    "boat_foam": (0.930, 0.930, 0.900), "boat_unicorn": (0.975, 0.955, 0.965), "boat_horn": (0.950, 0.760, 0.300), "boat_mane_a": (0.945, 0.510, 0.640),
    "boat_mane_b": (0.560, 0.480, 0.840), "boat_mane_c": (0.360, 0.740, 0.790), "boat_float": (0.360, 0.390, 0.440), "boat_brass": (0.810, 0.620, 0.300),
    "boat_mahogany": (0.520, 0.235, 0.140), "boat_algae": (0.330, 0.430, 0.260),
    # (Ende Boote und Stege)
    "tint": (0.624, 0.831, 0.659), "leaf": (0.447, 0.741, 0.424), "birch": (0.94, 0.92, 0.89),
    "pollen": (0.965, 0.82, 0.42), "blossom": (1.0, 0.706, 0.635),
    "red": (0.89, 0.49, 0.44), "pole": (0.549, 0.541, 0.627),
    # --- Casino
    "casino_gold": (0.886, 0.678, 0.271), "casino_chrome": (0.79, 0.80, 0.85), "casino_sign": (0.95, 0.55, 0.25),
    "casino_bulb": (1.0, 0.90, 0.62), "casino_beacon": (1.0, 0.45, 0.20), "casino_flash": (1.0, 0.95, 0.75),
    "casino_screen": (0.10, 0.12, 0.20), "casino_button": (0.95, 0.30, 0.25), "casino_paper": (0.98, 0.95, 0.88),
    "casino_violet": (0.62, 0.45, 0.88), "casino_pink": (0.97, 0.42, 0.62), "casino_yellow": (0.98, 0.76, 0.24),
    "casino_blue": (0.20, 0.50, 0.85), "casino_sky": (0.62, 0.84, 0.98), "casino_green": (0.24, 0.66, 0.42),
    "casino_red": (0.85, 0.27, 0.24),
    "casino_wine": (0.62, 0.23, 0.29), "casino_wall": (0.18, 0.41, 0.43), "casino_panel": (0.42, 0.26, 0.20),
    "casino_ceiling": (0.36, 0.24, 0.31), "casino_velvet": (0.76, 0.21, 0.27), "casino_carpet": (0.49, 0.17, 0.24),
    "casino_carpet_a": (0.79, 0.56, 0.24), "casino_carpet_b": (0.18, 0.50, 0.51), "casino_window": (0.75, 0.9, 1.0),
    "casino_letters": (1.0, 0.86, 0.50), "casino_neon": (1.0, 0.36, 0.55), "casino_leaf": (0.35, 0.58, 0.32),
    "casino_token": (0.96, 0.72, 0.25), "casino_glow": (1.0, 0.93, 0.76), "casino_amber": (0.95, 0.62, 0.28),
    "casino_violet_cloth": (0.42, 0.29, 0.62), "casino_exit": (0.22, 0.68, 0.42), "casino_visor": (0.25, 0.72, 0.45), "casino_steel_blue": (0.24, 0.38, 0.55), "casino_marquee": (1.0, 0.93, 0.78), "casino_afar": (0.78, 0.48, 0.24),
    # (Ende Casino)
    # --- Bar „The Stand-up“ (build_bar.py)
    "bar_green": (0.24, 0.36, 0.30), "bar_cream": (0.86, 0.78, 0.62), "bar_plank": (0.55, 0.40, 0.28),
    "bar_plank_b": (0.46, 0.33, 0.24), "bar_oak": (0.60, 0.42, 0.27), "bar_oak_b": (0.52, 0.36, 0.23),
    "bar_oak_c": (0.68, 0.50, 0.33), "bar_walnut": (0.36, 0.23, 0.16), "bar_wains": (0.24, 0.34, 0.29),
    "bar_plaster": (0.80, 0.66, 0.46), "bar_ceiling": (0.44, 0.33, 0.26), "bar_brick": (0.62, 0.34, 0.26),
    "bar_stone": (0.52, 0.49, 0.46), "bar_roof": (0.40, 0.28, 0.27), "bar_tin": (0.56, 0.57, 0.55),
    "bar_rust": (0.60, 0.36, 0.24), "bar_iron": (0.22, 0.22, 0.25), "bar_steel": (0.70, 0.72, 0.76),
    "bar_brass": (0.80, 0.60, 0.28), "bar_copper": (0.78, 0.46, 0.30), "bar_red": (0.72, 0.24, 0.20),
    "bar_red_dark": (0.46, 0.16, 0.15), "bar_yellow": (0.88, 0.66, 0.24), "bar_leather": (0.48, 0.27, 0.18),
    "bar_slate": (0.17, 0.20, 0.20), "bar_card": (0.80, 0.66, 0.48), "bar_rubber": (0.15, 0.15, 0.17),
    "bar_faded": (0.80, 0.76, 0.66), "bar_glaze": (0.36, 0.52, 0.56), "bar_bottle": (0.36, 0.22, 0.12),
    "bar_log": (0.40, 0.29, 0.21), "bar_ember": (1.0, 0.45, 0.14), "bar_letters": (1.0, 0.84, 0.50),
    "bar_neon": (1.0, 0.42, 0.30), "bar_neon_flat": (0.95, 0.45, 0.35), "bar_lid": (0.36, 0.42, 0.52),
    "bar_gold_lid": (0.80, 0.68, 0.52), "bar_keeper": (0.88, 0.56, 0.36),
    "bar_dart_black": (0.12, 0.11, 0.12), "bar_dart_sisal": (0.84, 0.74, 0.54), "bar_dart_red": (0.76, 0.20, 0.16),
    "bar_dart_green": (0.16, 0.46, 0.27),
    # (Ende Bar)
    # --- Fische (build_fish.py)
    "fi_eye": (0.969, 0.961, 0.933), "fi_pupil": (0.137, 0.133, 0.173), "fi_badge": (0.941, 0.271, 0.227), "fi_badge_soft": (0.969, 0.639, 0.722),
    "fi_ping": (0.294, 0.890, 0.541), "fi_gold": (0.949, 0.741, 0.271), "fi_lock": (0.961, 0.722, 0.180), "fi_cod": (0.553, 0.608, 0.471),
    "fi_cod_belly": (0.937, 0.914, 0.839), "fi_cod_dark": (0.392, 0.443, 0.310), "fi_carp": (0.812, 0.541, 0.227), "fi_carp_belly": (0.953, 0.851, 0.627),
    "fi_carp_dark": (0.612, 0.353, 0.141), "fi_carp_scale": (0.890, 0.647, 0.322), "fi_carp_fin": (0.722, 0.384, 0.173), "fi_fl": (0.663, 0.541, 0.392),
    "fi_fl_belly": (0.945, 0.906, 0.831), "fi_fl_light": (0.776, 0.663, 0.506), "fi_fl_dark": (0.467, 0.361, 0.259), "fi_boot": (0.435, 0.329, 0.267),
    "fi_boot_dark": (0.318, 0.235, 0.192), "fi_boot_sole": (0.200, 0.188, 0.184), "fi_boot_brass": (0.788, 0.631, 0.290), "fi_boot_lace": (0.902, 0.851, 0.722),
    "fi_boot_patch": (0.357, 0.478, 0.580), "fi_trout": (0.420, 0.569, 0.522), "fi_trout_belly": (0.941, 0.902, 0.824), "fi_trout_pink": (0.886, 0.502, 0.424),
    "fi_trout_dark": (0.247, 0.353, 0.322), "fi_salmon": (0.933, 0.541, 0.471), "fi_salmon_belly": (0.984, 0.886, 0.831), "fi_salmon_dark": (0.741, 0.325, 0.282),
    "fi_perch": (0.576, 0.671, 0.298), "fi_perch_belly": (0.949, 0.925, 0.796), "fi_perch_dark": (0.290, 0.369, 0.180), "fi_perch_fin": (0.937, 0.482, 0.220),
    "fi_duck": (1.000, 0.824, 0.243), "fi_duck_wing": (0.961, 0.741, 0.169), "fi_duck_bill": (0.961, 0.541, 0.196), "fi_eel": (0.235, 0.286, 0.376),
    "fi_eel_belly": (0.576, 0.635, 0.729), "fi_eel_fin": (0.337, 0.396, 0.514), "fi_eel_glow": (0.553, 1.000, 0.290), "fi_pike": (0.435, 0.569, 0.286),
    "fi_pike_belly": (0.937, 0.925, 0.804), "fi_pike_spot": (0.839, 0.863, 0.549), "fi_pike_fin": (0.659, 0.396, 0.184), "fi_ray": (0.341, 0.322, 0.451),
    "fi_ray_belly": (0.863, 0.843, 0.918), "fi_ray_edge": (0.247, 0.227, 0.349), "fi_ray_spot": (1.000, 0.416, 0.353), "fi_koi": (0.973, 0.953, 0.918),
    "fi_koi_red": (0.941, 0.396, 0.227), "fi_koi_ink": (0.176, 0.169, 0.235), "fi_koi_fin": (0.902, 0.863, 0.969), "fi_koi_glow": (0.604, 0.420, 1.000),
    "fi_sword": (0.235, 0.416, 0.624), "fi_sword_belly": (0.875, 0.914, 0.949), "fi_sword_dark": (0.153, 0.278, 0.400), "fi_blade": (0.765, 0.812, 0.863),
    "fi_whale": (0.294, 0.451, 0.651), "fi_whale_belly": (0.894, 0.925, 0.953), "fi_whale_groove": (0.718, 0.784, 0.847), "fi_whale_dark": (0.208, 0.325, 0.486),
    "fi_uni": (0.804, 0.769, 0.941), "fi_uni_belly": (0.984, 0.973, 1.000), "fi_uni_dark": (0.596, 0.545, 0.824), "fi_horn": (1.000, 0.886, 0.604),
    "fi_cork": (0.851, 0.678, 0.471), "fi_cork_dark": (0.710, 0.541, 0.345), "fi_rod": (0.184, 0.435, 0.467), "fi_rod_light": (0.345, 0.639, 0.651), "fi_reel": (0.290, 0.333, 0.439),
    "fi_reel_dark": (0.184, 0.212, 0.282), "fi_line": (0.914, 0.949, 0.957), "fi_slate": (0.180, 0.227, 0.239), "fi_net": (0.910, 0.875, 0.784), "fi_gull": (0.725, 0.765, 0.824),
    # (Ende Fische)
    # --- Blobs
    "white": (0.984, 0.973, 0.949),
    "skin": (1.0, 0.604, 0.635), "foot": (0.82, 0.49, 0.52), "brow": (0.62, 0.33, 0.37), "sole": (1.0, 0.85, 0.86),
    "band": (1.0, 0.82, 0.83), "bulb": (1.0, 0.88, 0.80), "eye": (0.99, 0.985, 0.97), "pupil": (0.17, 0.165, 0.22),
    "shine": (1.0, 1.0, 1.0), "mouth": (0.36, 0.17, 0.24), "tongue": (0.98, 0.52, 0.55),
    "hat": (1.0, 0.42, 0.42), "hat_dark": (0.88, 0.35, 0.35), "hat_accent": (0.984, 0.973, 0.949),
}
MATS = list(PREVIEW)
GLOWING = ("light", "rear", "led", "window", "lamp", "sign",
           "ai_led", "ai_glow_hive", "ai_glow_cathedral", "ai_glow_wafer", "ai_glow_colossus", "ai_glow_monolith", "ai_stain_rose", "ai_stain_blue", "ai_stain_gold", "dc_glow", "fi_ping", "fi_eel_glow", "fi_koi_glow")

# Godot (x, y, z) -> Blender (x, -z, y)
G2B = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
B2G = G2B.inverted()

STAGE = None                  # aktive Bühne, setzt Stage()
SOLVER = "EXACT"              # Boolesche Schnitte; „MANIFOLD“ braucht dichte Körper, ist dann aber robuster
PARTS = {}                    # Name -> Part der aktiven Bühne


def srgb(c):
    return tuple(v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in c)


def material(name):
    full = name if name.startswith("kit_") else "swf_" + name
    m = bpy.data.materials.get(full) or bpy.data.materials.new(full)
    col = srgb(PREVIEW[name])
    alpha = {"glass": 0.45, "kit_fence": 0.35, "ai_porthole": 0.16, "wg_glass": 0.13}.get(name, 1.0)
    m.diffuse_color = (*col, alpha)
    m.use_nodes = True
    bsdf = next((n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (*col, 1.0)
        bsdf.inputs["Roughness"].default_value = 0.15 if name == "glass" else 0.7
        bsdf.inputs["Alpha"].default_value = alpha
        if name in GLOWING:
            bsdf.inputs["Emission Color"].default_value = (*col, 1.0)
            bsdf.inputs["Emission Strength"].default_value = 0.6
    return m


def smooth(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3.0 - 2.0 * t)


# --- Umrisse und Volumen --------------------------------------------------------------------

def area(poly):
    return 0.5 * sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(poly, poly[1:] + poly[:1]))


def inset(poly, t):
    """Umriss um t nach innen versetzen (t < 0: nach außen)."""
    s = 1.0 if area(poly) > 0 else -1.0
    out = []
    n = len(poly)
    for i in range(n):
        p0, p1, p2 = Vector(poly[i - 1]), Vector(poly[i]), Vector(poly[(i + 1) % n])
        d1, d2 = (p1 - p0).normalized(), (p2 - p1).normalized()
        n1, n2 = Vector((-d1.y, d1.x)) * s, Vector((-d2.y, d2.x)) * s
        m = n1 + n2
        out.append(tuple(p1 + m * (t / max(1e-6, m.dot(n1)))))
    return out


def rounded(poly, radii, seg=5):
    """Ecken eines Umrisses abrunden (radii: Zahl oder Liste je Ecke)."""
    n = len(poly)
    rs = radii if isinstance(radii, (list, tuple)) else [radii] * n
    out = []
    for i in range(n):
        p0, p1, p2 = Vector(poly[i - 1]), Vector(poly[i]), Vector(poly[(i + 1) % n])
        r = rs[i]
        a, b = (p0 - p1), (p2 - p1)
        if r <= 1e-4:
            out.append(tuple(p1))
            continue
        la, lb = a.length, b.length
        a.normalize()
        b.normalize()
        half = math.acos(max(-1.0, min(1.0, a.dot(b)))) * 0.5
        d = min(r / math.tan(half), la * 0.49, lb * 0.49)
        t0, t1 = p1 + a * d, p1 + b * d
        for k in range(seg + 1):
            u = k / seg
            # Bézier statt Kreisbogen: weicher Übergang, passt immer zwischen die Tangenten
            out.append(tuple(t0 * (1 - u) ** 2 + p1 * (2 * u * (1 - u)) + t1 * u ** 2))
    return out


def prism(poly, u, v, w, w0, w1, origin=(0, 0, 0)):
    """Geschlossenes Prisma: Umriss in der Ebene u/v, ausgezogen entlang w von w0 bis w1."""
    bm = bmesh.new()
    o, u, v, w = Vector(origin), Vector(u), Vector(v), Vector(w)
    lo = [bm.verts.new(o + u * p[0] + v * p[1] + w * w0) for p in poly]
    hi = [bm.verts.new(o + u * p[0] + v * p[1] + w * w1) for p in poly]
    bm.faces.new(lo)
    bm.faces.new(list(reversed(hi)))
    n = len(poly)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((lo[i], hi[i], hi[j], lo[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


X, Y, Z = (1, 0, 0), (0, 1, 0), (0, 0, 1)


def vol_side(poly, x0, x1, r=0.0, t=0.0):
    """Schnittvolumen quer durchs Auto, Umriss in der Seitenansicht als (z, y)."""
    return prism(rounded(inset(poly, t), max(0.0, r - t)), Z, Y, X, x0, x1)


def vol_top(poly, y0, y1, r=0.0, t=0.0):
    """Schnittvolumen von oben, Umriss in der Draufsicht als (x, z)."""
    return prism(rounded(inset(poly, t), max(0.0, r - t)), X, Z, Y, y0, y1)


def vol_back(poly, z0, z1, r=0.0, t=0.0):
    """Schnittvolumen von vorn oder hinten, Umriss als (x, y)."""
    return prism(rounded(inset(poly, t), max(0.0, r - t)), X, Y, Z, z0, z1)


# --- Netze und Boolesche Schnitte (Rohdaten in Godot-Koordinaten) ----------------------------

def to_object(bm, mat="paint", name="tmp"):
    if mat is not None:
        for f in bm.faces:
            f.material_index = MATS.index(mat)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for m in MATS:
        me.materials.append(material(m))
    ob = bpy.data.objects.new(name, me)
    STAGE.link(ob)
    return ob


def drop(ob):
    me = ob.data
    bpy.data.objects.remove(ob, do_unlink=True)
    if me and me.users == 0:
        bpy.data.meshes.remove(me)


def cut(ob, cutter, op, keep_cutter=False):
    """Boolesche Operation direkt anwenden; op: DIFFERENCE, INTERSECT oder UNION."""
    mod = ob.modifiers.new("Schnitt", "BOOLEAN")
    mod.operation = op
    mod.solver = SOLVER
    if SOLVER == "EXACT":
        mod.material_mode = "INDEX"
    mod.object = cutter
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
    ob.modifiers.clear()
    old = ob.data
    ob.data = me
    bpy.data.meshes.remove(old)
    if not keep_cutter:
        drop(cutter)
    return ob


def copy(ob, name="tmp"):
    c = bpy.data.objects.new(name, ob.data.copy())
    STAGE.link(c)
    return c


def soften(ob, width=0.007, seg=2):
    """Schnittkanten leicht runden, damit die Fugen weich wirken."""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    before = BVHTree.FromBMesh(bm)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0008)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=0.0008)
    edges = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > math.radians(55)]
    bmesh.ops.bevel(bm, geom=edges, offset=width, segments=seg, profile=0.5, affect="EDGES", clamp_overlap=False)
    # An spitzen Ecken schießt das Runden über: solche Punkte zurück aufs Blech setzen
    for v in bm.verts:
        near, _n, _i, dist = before.find_nearest(v.co)
        if near is not None and dist > width * 1.2:
            v.co = near
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=0.0002)
    bm.to_mesh(ob.data)
    bm.free()


# --- Bauteile aus Grundkörpern ----------------------------------------------------------------

class Part:
    """Ein Modul: sammelt Körper in Godot-Koordinaten des Modells und wird am Ende ein Objekt."""

    def __init__(self, name, layer=0, explode=(0, 0, 0), origin=(0, 0, 0), rot=(0, 0, 0), parent=None):
        self.name = name
        self.layer = layer
        self.explode = explode
        self.xf = Matrix.Translation(Vector(origin)) @ _rot(rot)
        self.parent = parent
        self.bm = bmesh.new()
        self.warp = None      # optional: Funktion Vector -> Vector für warped=True
        self.object = None

    def merge(self, bm, mat=None, xf=None, warped=False):
        if xf is not None:
            bmesh.ops.transform(bm, matrix=xf, verts=bm.verts)
        if warped:
            for v in bm.verts:
                v.co = self.warp(v.co)
        if mat is not None:
            for f in bm.faces:
                f.material_index = MATS.index(mat)
        me = bpy.data.meshes.new("tmp")
        bm.to_mesh(me)
        bm.free()
        self.bm.from_mesh(me)
        bpy.data.meshes.remove(me)
        return self

    def skin(self, obs):
        """Zugeschnittene Bleche übernehmen (die Objekte werden verbraucht)."""
        for ob in obs:
            self.bm.from_mesh(ob.data)
            drop(ob)
        return self

    def bead(self, x, z0, z1, radius, mat, steps=14):
        """Sicke: folgt der Oberfläche des Blechs von oben gesehen."""
        tree = BVHTree.FromBMesh(self.bm)
        pts = []
        for i in range(steps + 1):
            hit = tree.ray_cast(Vector((x, 5.0, z0 + (z1 - z0) * i / steps)), Vector((0, -1, 0)))
            if hit[0] is not None:
                pts.append(hit[0] + Vector((0, 0.001, 0)))
        pts[0].y -= radius
        pts[-1].y -= radius
        return self.tube(pts, radius, mat, seg=8)

    def box(self, c, s, mat, r=0.02, rot=(0, 0, 0), seg=2, warped=False, cuts=0):
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.transform(bm, matrix=Matrix.Diagonal(Vector((*s, 1.0))), verts=bm.verts)
        r = min(r, min(s) * 0.49)
        if r > 0.001:
            bmesh.ops.bevel(bm, geom=bm.edges[:], offset=r, segments=seg, profile=0.5,
                            affect="EDGES", clamp_overlap=True)
        for k in range(1, cuts):
            slice_at(bm, X, -s[0] * 0.5 + s[0] * k / cuts)
        return self.merge(bm, mat, Matrix.Translation(Vector(c)) @ _rot(rot), warped)

    def cyl(self, c, radius, h, mat, axis="y", r2=None, seg=20, r=0.01, rot=None):
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=radius,
                              radius2=radius if r2 is None else r2, depth=h)
        if r > 0.001:
            rim = [e for e in bm.edges if abs(e.verts[0].co.z - e.verts[1].co.z) < 1e-6]
            bmesh.ops.bevel(bm, geom=rim, offset=min(r, h * 0.45, radius * 0.45), segments=2, profile=0.5,
                            affect="EDGES", clamp_overlap=True)
        turn = {"z": Matrix.Identity(4), "y": Matrix.Rotation(-math.pi / 2, 4, "X"),
                "x": Matrix.Rotation(math.pi / 2, 4, "Y")}[axis]
        xf = Matrix.Translation(Vector(c)) @ (_rot(rot) if rot else Matrix.Identity(4)) @ turn
        return self.merge(bm, mat, xf)

    def rod(self, a, b, radius, mat, seg=12, r=0.006):
        """Stange von a nach b."""
        a, b = Vector(a), Vector(b)
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=radius, radius2=radius, depth=(b - a).length)
        if r > 0.001:
            rim = [e for e in bm.edges if abs(e.verts[0].co.z - e.verts[1].co.z) < 1e-6]
            bmesh.ops.bevel(bm, geom=rim, offset=min(r, radius * 0.45), segments=2, profile=0.5,
                            affect="EDGES", clamp_overlap=True)
        q = Vector((0, 0, 1)).rotation_difference(b - a).to_matrix().to_4x4()
        return self.merge(bm, mat, Matrix.Translation((a + b) * 0.5) @ q)

    def tube(self, pts, radius, mat, seg=8, flat=1.0):
        """Rohr entlang eines Wegs (Auspuff, Federn, Radlauf-Kante); flat staucht es seitlich."""
        pts = [Vector(p) for p in pts]
        bm = bmesh.new()
        rings = []
        up = None
        for i, p in enumerate(pts):
            d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            if up is None:
                up = Vector(X) if abs(d.x) < 0.9 else Vector(Y)
            side = d.cross(up).normalized()
            up = side.cross(d).normalized()
            rings.append([bm.verts.new(p + (up * math.cos(k * math.tau / seg) * flat
                                            + side * math.sin(k * math.tau / seg)) * radius) for k in range(seg)])
        for a, b in zip(rings, rings[1:]):
            for k in range(seg):
                bm.faces.new((a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k]))
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        return self.merge(bm, mat)

    def lathe(self, profile, mat, c=(0, 0, 0), seg=28):
        """Drehkörper um die x-Achse; profile: [(x, radius)], geschlossen über die Achse oder als Ring."""
        bm = bmesh.new()
        rings = []
        for px, pr in profile:
            if pr < 1e-5:
                rings.append([bm.verts.new((px, 0, 0))])
            else:
                rings.append([bm.verts.new((px, pr * math.cos(k * math.tau / seg), pr * math.sin(k * math.tau / seg)))
                              for k in range(seg)])
        pairs = list(zip(rings, rings[1:]))
        if len(rings[0]) > 1 and len(rings[-1]) > 1:
            pairs.append((rings[-1], rings[0]))
        for a, b in pairs:
            for k in range(seg):
                j = (k + 1) % seg
                if len(a) == 1:
                    bm.faces.new((a[0], b[j], b[k]))
                elif len(b) == 1:
                    bm.faces.new((a[k], a[j], b[0]))
                else:
                    bm.faces.new((a[k], a[j], b[j], b[k]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        return self.merge(bm, mat, Matrix.Translation(Vector(c)))

    def build(self, angle=32.0):
        """Als Objekt in die Szene stellen. angle: ab diesem Winkel bleibt eine Kante hart."""
        bmesh.ops.transform(self.bm, matrix=G2B @ self.xf.inverted(), verts=self.bm.verts)
        used = sorted({f.material_index for f in self.bm.faces})
        for f in self.bm.faces:
            f.material_index = used.index(f.material_index)
            f.smooth = True
        me = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(me)
        self.bm.free()
        for i in used:
            me.materials.append(material(MATS[i]))
        me["swf"] = STAGE.scene_name
        me.set_sharp_from_angle(angle=math.radians(angle))
        ob = bpy.data.objects.new(self.name, me)
        STAGE.link(ob)
        up = PARTS[self.parent] if self.parent else None
        ob.parent = up.object if up else STAGE.root
        rel = up.xf.inverted() @ self.xf if up else self.xf
        ob.matrix_basis = G2B @ rel @ B2G
        mod = ob.modifiers.new("Normalen", "WEIGHTED_NORMAL")
        mod.keep_sharp = True
        ob["explode"] = [float(v) for v in self.explode]
        ob["layer"] = self.layer
        explode_driver(ob, STAGE.root, self.explode)
        self.object = ob
        PARTS[self.name] = self
        return ob


def explode_driver(ob, root, vec):
    """Verschiebung = Regler „explosion“ × Vektor des Bauteils (nur einfache Ausdrücke, kein Skript nötig)."""
    for axis, value in enumerate((vec[0], -vec[2], vec[1])):
        if abs(value) < 1e-6:
            continue
        d = ob.driver_add("delta_location", axis).driver
        d.type = "SCRIPTED"
        var = d.variables.new()
        var.name = "e"
        var.targets[0].id = root
        var.targets[0].data_path = '["explosion"]'
        d.expression = "e * %.4f" % value


def _rot(rot):
    return Matrix.Rotation(rot[1], 4, "Y") @ Matrix.Rotation(rot[0], 4, "X") @ Matrix.Rotation(rot[2], 4, "Z")


def slice_at(bm, normal, d):
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-5,
                           plane_co=Vector(normal) * d, plane_no=Vector(normal))


def ball(radius):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=radius)
    return bm


def fill(ob, mat):
    for p in ob.data.polygons:
        p.material_index = MATS.index(mat)


def mirror(poly):
    return [(-x, y) for x, y in reversed(poly)]


def ribbon(p, pts, width, thick, mat="steel"):
    """Flaches Band entlang eines Wegs in der y-z-Ebene, Breite entlang x (Blattfeder, Gurt)."""
    bm = bmesh.new()
    rings = []
    for i, c in enumerate(pts):
        c = Vector(c)
        d = (Vector(pts[min(i + 1, len(pts) - 1)]) - Vector(pts[max(i - 1, 0)])).normalized()
        n = Vector(X).cross(d).normalized() * thick * 0.5
        h = Vector(X) * width * 0.5
        rings.append([bm.verts.new(c + n + h), bm.verts.new(c - n + h), bm.verts.new(c - n - h), bm.verts.new(c + n - h)])
    for a, b in zip(rings, rings[1:]):
        for k in range(4):
            bm.faces.new((a[k], a[(k + 1) % 4], b[(k + 1) % 4], b[k]))
    bm.faces.new(rings[0])
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.merge(bm, mat)


# --- Bühne: eigene Szene, Export --------------------------------------------------------------

class Stage:
    """Eigene Blender-Szene für ein Modell. Die Szenen des Nutzers bleiben unberührt."""

    def __init__(self, scene, glb, root, layers=()):
        global STAGE
        STAGE = self
        self.scene_name = scene
        self.out = os.path.join(ROOT, "assets", "models", glb)
        self.layers = list(layers)
        window = bpy.context.window
        self.previous = window.scene.name if window and window.scene.name != scene else None
        self._clear()
        self.scene = bpy.data.scenes.new(scene)
        if window:
            window.scene = self.scene
        PARTS.clear()
        self.root = bpy.data.objects.new(root, None)
        self.root.empty_display_size = 0.5
        self.scene.collection.objects.link(self.root)
        self.root["explosion"] = 0.0
        self.root.id_properties_ui("explosion").update(min=0.0, max=1.0, soft_min=0.0, soft_max=1.0,
                                                       description="0 = zusammengebaut, 1 = Explosionsansicht")

    def _clear(self):
        old = bpy.data.scenes.get(self.scene_name)
        if old:
            for ob in list(old.collection.all_objects):
                bpy.data.objects.remove(ob, do_unlink=True)
            for col in list(old.collection.children):
                bpy.data.collections.remove(col)
            bpy.data.scenes.remove(old)
        # Nur eigene Netze wegräumen, die kein Objekt mehr nutzt
        used = {ob.data for ob in bpy.data.objects}
        for me in [m for m in bpy.data.meshes if m.get("swf") == self.scene_name and m not in used]:
            bpy.data.meshes.remove(me)

    def link(self, ob):
        self.scene.collection.objects.link(ob)

    def _sort_layers(self):
        """Eine Sammlung je Ebene: im Outliner einzeln ein- und ausblenden."""
        for i, layer in enumerate(self.layers):
            col = bpy.data.collections.new("%d %s" % (i + 1, layer))
            self.scene.collection.children.link(col)
            for part in PARTS.values():
                if part.layer == i:
                    col.objects.link(part.object)
                    self.scene.collection.objects.unlink(part.object)

    def finish(self):
        """Nach assets/models/ exportieren und Kennzahlen liefern."""
        self._sort_layers()
        bpy.context.view_layer.update()
        os.makedirs(os.path.dirname(self.out), exist_ok=True)
        bpy.ops.export_scene.gltf(filepath=self.out, export_format="GLB", use_active_scene=True,
                                  export_apply=True, export_yup=True, export_materials="EXPORT",
                                  export_cameras=False, export_lights=False, export_extras=True,
                                  export_animations=False)
        dg = bpy.context.evaluated_depsgraph_get()
        tris = {}
        for name, part in PARTS.items():
            ev = part.object.evaluated_get(dg)
            me = ev.to_mesh()
            me.calc_loop_triangles()
            tris[name] = len(me.loop_triangles)
            ev.to_mesh_clear()
        if "--preview" in sys.argv:
            self.preview(sys.argv[sys.argv.index("--preview") + 1])
        if self.previous:
            bpy.context.window.scene = bpy.data.scenes[self.previous]
        return {"parts": len(tris), "tris": tris, "total": sum(tris.values()), "glb": self.out, "size": os.path.getsize(self.out)}

    # --- Vorschaubilder: blender -b -P tools/blender/build_van.py -- --preview <ordner>

    def preview(self, folder, views=None, size=(1280, 800)):
        """Bilder von vorn, hinten und in der Explosionsansicht. views: [(Name, Richtung, explosion)]"""
        scene = self.scene
        lo, hi = self._bounds(0.0)
        views = views or [("front", (-0.7, 0.35, -0.8), 0.0), ("rear", (0.7, 0.4, 0.8), 0.0)]
        if any(max(map(abs, p.explode)) > 0 for p in PARTS.values()) and len(views) == 2:
            views.append(("explosion", (-0.7, 0.35, -0.8), 1.0))
        cam = bpy.data.objects.new("Vorschau", bpy.data.cameras.new("Vorschau"))
        sun = bpy.data.objects.new("Sonne", bpy.data.lights.new("Sonne", "SUN"))
        sun.data.energy, sun.data.angle = 3.2, 0.2
        sun.rotation_euler = (math.radians(48), 0, math.radians(-35))
        world = bpy.data.worlds.new("Vorschau")
        world.use_nodes = True
        bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
        bg.inputs[0].default_value, bg.inputs[1].default_value = (0.62, 0.72, 0.82, 1), 0.9
        for ob in (cam, sun):
            scene.collection.objects.link(ob)
        scene.world, scene.camera = world, cam
        scene.render.engine = "BLENDER_EEVEE"
        scene.render.resolution_x, scene.render.resolution_y = size
        scene.view_settings.view_transform = "Standard"
        cam.data.lens = 50
        os.makedirs(folder, exist_ok=True)
        for name, direction, amount in views:
            lo, hi = self._bounds(amount)
            center, radius = (lo + hi) * 0.5, (hi - lo).length * 0.5
            to = (G2B @ Vector((*direction, 0.0))).to_3d().normalized()
            cam.location = center + to * radius * 3.1
            cam.rotation_euler = (-to).to_track_quat("-Z", "Y").to_euler()
            cam.data.clip_end = radius * 20.0
            scene.render.filepath = os.path.join(folder, "%s_%s.png" % (self.root.name.lower(), name))
            bpy.ops.render.render(write_still=True, scene=scene.name)
        self._bounds(0.0)

    def _bounds(self, amount):
        self.root["explosion"] = amount
        self.root.update_tag()
        bpy.context.view_layer.update()
        pts = [p.object.matrix_world @ Vector(c) for p in PARTS.values() for c in p.object.bound_box]
        return Vector(map(min, zip(*pts))), Vector(map(max, zip(*pts)))


# --- Farbe je Instanz (MultiMesh) und Nahaufnahmen: Natur und Straße ---------------------------

SHADE = "Schatten"


def shade_vertices(ob, fn=None):
    """Helligkeit je Ecke als Eckenfarbe; fn(Punkt in Godot-Koordinaten des Teils) -> 0 bis 1."""
    col = ob.data.color_attributes.new(SHADE, "FLOAT_COLOR", "POINT")
    for v in ob.data.vertices:
        s = max(0.0, min(1.0, fn(Vector((v.co.x, v.co.z, -v.co.y))))) if fn else 1.0
        # Godot liest die Eckenfarbe als sRGB: hier steht der sichtbare Wert, nicht der lineare
        col.data[v.index].color = (s, s, s, 1.0)


def tint_material(name="kit_tint"):
    """„swf_tint“ durch das Material ersetzen, das im Spiel die Farbe der Instanz nimmt
    (world/kit.gd). Es liest die Eckenfarbe, deshalb landet sie auch in der .glb."""
    src = material("tint")
    dst = bpy.data.materials.get(name) or src.copy()
    dst.name = name
    dst.use_nodes = True
    tree = dst.node_tree
    bsdf = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")
    node = tree.nodes.new("ShaderNodeVertexColor")
    node.layer_name = SHADE
    tree.links.new(node.outputs["Color"], bsdf.inputs["Base Color"])
    for part in PARTS.values():
        mats = part.object.data.materials
        for i, m in enumerate(mats):
            if m == src:
                mats[i] = dst


# Feste Farben eines gepackten Teils; die Nummer steht in der .glb im UV (x = (Nummer + 0,5) / 16).
# Dieselbe Reihenfolge hat Instances.FIXED in world/instances.gd.
PACKED = ("tint", "bark", "birch", "leaf", "ink", "wood", "pollen", "blossom",
          "steel", "dark", "white", "light", "concrete", "tire", "red", "pole")


def pack_materials():
    """Alle Teile auf ein einziges Material „tint“ umstellen: Was mehrere Farben hat, braucht im
    Spiel trotzdem nur einen Draw Call. Welche feste Farbe eine Fläche hat, steht im UV."""
    for part in PARTS.values():
        me = part.object.data
        part.unpacked = ([m.name for m in me.materials], [f.material_index for f in me.polygons])
        uv = me.uv_layers.new(name="Farbe")
        for f in me.polygons:
            code = PACKED.index(me.materials[f.material_index].name.removeprefix("swf_"))
            for loop in f.loop_indices:
                uv.data[loop].uv = ((code + 0.5) / 16.0, 0.5)
            f.material_index = 0
        me.materials.clear()
        me.materials.append(material("tint"))


def unpack_materials():
    """Für die Vorschaubilder: wieder ein Material je Farbe."""
    for part in PARTS.values():
        me = part.object.data
        names, faces = part.unpacked
        me.materials.clear()
        for name in names:
            me.materials.append(bpy.data.materials["kit_tint" if name == "swf_tint" else name])
        me.polygons.foreach_set("material_index", faces)
        me.update()


def _preview_tint(name="kit_tint"):
    """Nur für die Bilder: Instanzfarbe mit der Eckenfarbe multiplizieren (nach dem Export)."""
    tree = bpy.data.materials[name].node_tree
    bsdf = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")
    source = bsdf.inputs["Base Color"].links[0].from_socket
    mix = tree.nodes.new("ShaderNodeVectorMath")
    mix.operation = "MULTIPLY"
    mix.inputs[1].default_value = srgb(PREVIEW["tint"])
    tree.links.new(source, mix.inputs[0])
    tree.links.new(mix.outputs[0], bsdf.inputs["Base Color"])


def closeups(stage, folder, groups, direction=(-0.55, 0.3, 0.8)):
    """Je Gruppe ein Vorschaubild nur mit diesen Teilen; groups: {Bildname: [Teile]}."""
    everything = dict(PARTS)
    _preview_tint()
    for name, parts in groups.items():
        for ob in [o for o in stage.scene.collection.objects if o.type in ("LIGHT", "CAMERA")]:
            bpy.data.objects.remove(ob, do_unlink=True)      # Licht des vorigen Bilds
        for key, part in everything.items():
            part.object.hide_render = key not in parts
        PARTS.clear()
        PARTS.update({key: everything[key] for key in parts})
        stage.preview(folder, [(name, direction, 0.0)])
    PARTS.clear()
    PARTS.update(everything)
    for part in everything.values():
        part.object.hide_render = False
