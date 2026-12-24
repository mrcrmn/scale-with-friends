class_name ModelLib
extends RefCounted
## Modelle aus Blender (tools/blender/build_*.py mit swf_lib.py): lädt die .glb und ersetzt die
## Materialien „swf_<name>“ durch die matten Spielzeug-Materialien der Palette. So hat jedes
## Modell dieselben Farben, und gleiche Farben teilen sich ein Material.

const DIR := "res://assets/models/"

## Woraus die Materialien bestehen (data/finishes/); was fehlt, bleibt glatt wie Plastik und Lack
const SURFACES := {
	"wood": &"wood", "timber": &"wood", "hall_oak": &"wood", "home_timber": &"wood", "casino_panel": &"wood",
	"cream": &"plaster", "wall": &"plaster", "wainscot": &"plaster", "ceiling": &"plaster", "blush": &"plaster",
	"mint": &"plaster", "shop": &"plaster", "casino_wall": &"plaster", "casino_ceiling": &"plaster",
	"concrete": &"concrete", "floor": &"concrete", "stain": &"concrete", "sheetfloor": &"concrete",
	"steel": &"metal", "silver": &"metal", "pewter": &"metal", "gate": &"metal", "frame": &"metal",
	"rack_dark": &"metal", "bezel": &"metal", "ind_zinc": &"metal",
	# WG in Nr. 42
	"wg_plaster": &"plaster", "wg_ochre": &"plaster", "wg_ceiling": &"plaster", "wg_rose": &"plaster", "wg_night": &"plaster",
	"wg_sky": &"plaster",
	"wg_plank_a": &"wood", "wg_plank_b": &"wood", "wg_plank_c": &"wood", "wg_walnut": &"wood", "wg_oak": &"wood",
	"wg_pine": &"wood",
	"wg_sofa": &"fabric", "wg_sofa_dark": &"fabric", "wg_chair": &"fabric", "wg_linen": &"fabric", "wg_quilt_a": &"fabric",
	"wg_quilt_b": &"fabric", "wg_quilt_c": &"fabric", "wg_quilt_d": &"fabric", "wg_rug_a": &"fabric", "wg_rug_b": &"fabric",
	"wg_rug_c": &"fabric",
	"wg_card": &"card",
	"card": &"card", "hall_felt": &"fabric", "seat": &"fabric", "casino_velvet": &"fabric",
	"roof": &"tiles", "sheet": &"tiles",
	"bar_green": &"wood", "bar_wains": &"wood", "bar_cream": &"wood", "bar_plank": &"wood", "bar_plank_b": &"wood",
	"bar_oak": &"wood", "bar_oak_b": &"wood", "bar_oak_c": &"wood", "bar_walnut": &"wood",
	"bar_plaster": &"plaster", "bar_ceiling": &"plaster", "bar_stone": &"concrete", "bar_tin": &"metal",
	"bar_roof": &"tiles",
	"pool_patch": &"fabric",
	"boat_teak": &"wood", "boat_teak_dark": &"wood", "boat_mahogany": &"wood", "boat_sail": &"fabric", "boat_sail_b": &"fabric",
	"boat_vinyl": &"fabric", "boat_vinyl_b": &"fabric", "boat_alu": &"metal",
}

static var _mats := {}


## Material zu einem Namen aus Blender („swf_paint“ oder „paint“).
static func material(blender_name: String) -> StandardMaterial3D:
	var key := blender_name.trim_prefix("swf_")
	if _mats.has(key):
		return _mats[key]
	var m: StandardMaterial3D
	match key:
		"paint": m = Palette.mat(Palette.VAN)
		"trim": m = Palette.mat(Palette.VAN_TRIM)
		"lining": m = Palette.mat(Color("cfcbd9"))
		"dark": m = Palette.mat(Color("5b5870"))
		"ink": m = Palette.mat(Palette.INK)
		"tire": m = Palette.mat(Palette.TIRE)
		"steel": m = Palette.mat(Color("a9adc2"))
		"frame": m = Palette.mat(Palette.RACK)
		"engine": m = Palette.mat(Palette.RACK_RAIL)
		"spring": m = Palette.mat(Palette.SHOP_SIGN)
		"damper": m = Palette.mat(Palette.TOOLS.cuttermesser)
		"glass": m = Palette.mat(Palette.GLASS)
		"light": m = Palette.mat(Color("fff3c4"), 0.8)
		"rear": m = Palette.mat(Palette.LED_RED, 0.5)
		"blink": m = Palette.mat(Palette.TOOLS.akkuschrauber)
		"seat": m = Palette.mat(Palette.CREAM)
		"wood": m = Palette.mat(Palette.WOOD)
		"led": m = Palette.mat(Palette.LED_GREEN, 0.5)
		# --- Fahrzeuge (Lack, Felgen und Leuchten färbt CarPaint)
		"rim": m = Palette.mat(Color("eeebe6"))
		"accent": m = Palette.mat(Palette.TOOLS.cuttermesser)
		"paint2": m = Palette.mat(Palette.VAN_TRIM)
		"chrome": m = Palette.mat(Color("ccd1e0"))
		"sign": m = Palette.mat(Color("ffc25a"), 0.4)
		"bench": m = Palette.mat(Color("6aa9b0"))
		"plate": m = Palette.mat(Palette.WHITE)
		"car_beacon": m = Palette.mat(Color("ff9a2e"), 0.25)
		"car_orange": m = Palette.mat(Color("ee6a2c"))
		"car_cloth": m = Palette.mat(Color("b8503f"))
		# --- Technik und Gegenstände
		"card": m = Palette.mat(Palette.CARDBOARD)
		"tape": m = Palette.mat(Palette.TAPE)
		"pcb": m = Palette.mat(Palette.PCB)
		"bezel": m = Palette.mat(Palette.SERVER_FRONT)
		"zone": m = Palette.mat(Palette.ZONE)
		"rack_dark": m = Palette.mat(Palette.RACK.darkened(0.25))
		"enclosure": m = Palette.mat(Color("dfe3e8"))
		# --- Gebäude und Einrichtung
		"cream": m = Palette.mat(Palette.CREAM)
		"concrete": m = Palette.mat(Palette.CONCRETE)
		"wall": m = Palette.mat(Garage.WALL_COLOR)
		"wainscot": m = Palette.mat(Color("c1d5c8"))
		"ceiling": m = Palette.mat(Color("f6efe6"))
		"floor": m = Palette.mat(Garage.FLOOR_COLOR)
		"stain": m = Palette.mat(Garage.FLOOR_COLOR.darkened(0.12))
		"roof": m = Palette.mat(Palette.ROOF)
		"window": m = Palette.mat(Color("ffe6a8"), 0.6)
		"lamp": m = Palette.mat(Color("fff4d6"), 3.0)
		"timber": m = Palette.mat(Palette.WOOD.darkened(0.15))
		"peg": m = Palette.mat(Color("c9d6e8"))
		"gate": m = Palette.mat(Color("e8edf2"))
		"groove": m = Palette.mat(Color("b0bcca"))
		"shop": m = Palette.mat(Palette.SHOP)
		"silver": m = Palette.mat(Color("d9dbe6"))
		"pewter": m = Palette.mat(Color("c3c6d4"))
		"sheet": m = Palette.mat(Hall.WALL_COLOR)
		"sheetfloor": m = Palette.mat(Hall.FLOOR_COLOR)
		"yellow": m = Palette.mat(Palette.LED_YELLOW)
		"red": m = Palette.mat(Palette.LED_RED)
		"asphalt": m = Palette.mat(Palette.ROAD)
		"mirror": m = Palette.mat(Color("d6ecf7"))
		"note": m = Palette.mat(Color("fff07a"))
		"blush": m = Palette.mat(Color("ffb3c7"))
		"mint": m = Palette.mat(Color("b8f0c8"))
		# --- Wahrzeichen (build_town.py)
		"townstone": m = Palette.mat(Color("e8d6bd"))
		"lilacroof": m = Palette.mat(Color("b5a1e3"))
		"harborcoral": m = Palette.mat(Color("f08f7f"))
		"townglass": m = Palette.mat(Color("8cb0cc"))
		"redrock": m = Palette.mat(Color("de9a78"))
		"redrock2": m = Palette.mat(Color("cc856b"))
		"sandstone": m = Palette.mat(Color("f0c896"))
		"solar": m = Palette.mat(Color("5c6ea8"))
		"water": m = Palette.mat(Color("7ec0dd"))
		# --- Natur und Straße
		"grass": m = Palette.mat(Palette.GRASS)
		"bark": m = Palette.mat(Palette.WOOD.darkened(0.2))
		# --- Grafikkarten
		"gpu_neon_pink": m = Palette.mat(Color("ff4fb0"), 0.7)
		"gpu_neon_cyan": m = Palette.mat(Color("3cd8ff"), 0.7)
		"gpu_neon_red": m = Palette.mat(Color("ff5a3c"), 0.6)
		"gpu_copper": m = Palette.mat(Color("c28566"))
		"gpu_gold": m = Palette.mat(Color("ccae7a"))
		"gpu_rust": m = Palette.mat(Color("855742"))
		"gpu_board_old": m = Palette.mat(Color("8a8052"))
		"gpu_brass": m = Palette.mat(Color("d9a03c"))
		"gpu_nickel": m = Palette.mat(Color("bab5a8"))
		"gpu_velvet": m = Palette.mat(Color("80263a"))
		"gpu_cold": m = Palette.mat(Color("4488b3"))
		"gpu_hot": m = Palette.mat(Color("c04b3c"))
		# (Ende Grafikkarten)
		# --- Server und Netzwerk
		"signal_red": m = Palette.mat(Color("cc4d42"))
		# (Ende Server und Netzwerk)
		# --- Ampeln und Verkehrszeichen
		"sig_white": m = Palette.mat(Color("f7f6f2"))
		"sig_black": m = Palette.mat(Color("2b2a33"))
		"sig_red": m = Palette.mat(Color("d8433b"))
		"sig_yellow": m = Palette.mat(Color("ffc52e"))
		"sig_blue": m = Palette.mat(Color("2b6cb8"))
		"sig_green": m = Palette.mat(Color("35a45f"))
		"sig_grey": m = Palette.mat(Color("a9abb5"))
		"sig_brown": m = Palette.mat(Color("7a4f35"))
		"sig_cream": m = Palette.mat(Color("f6ead2"))
		"sig_zinc": m = Palette.mat(Color("a7abb6"))
		"sig_pole": m = Palette.mat(Color("5d6b72"))
		"sig_dark": m = Palette.mat(Color("3a3d47"))
		"sig_box": m = Palette.mat(Color("9aa89f"))
		"sig_paving": m = Palette.mat(Color("b9a893"))
		"sig_stone": m = Palette.mat(Color("a39f9c"))
		"sig_lens": m = Palette.mat(Color("ffffff"), 1.0)
		# (Ende Ampeln und Verkehrszeichen)
		# --- Kühlung
		"cold": m = Palette.mat(Color("5c99d1"))
		"warm": m = Palette.mat(Color("d96b57"))
		"copper": m = Palette.mat(Color("cc875e"))
		"coolant": m = Palette.mat(Color(0.40, 0.86, 0.80, 0.32), 0.12)
		# (Ende Kühlung)
		# --- Werkzeug, Logistik und Industrie
		"ind_orange": m = Palette.mat(Color("f08a3c"))
		"ind_yellow": m = Palette.mat(Color("f1b52e"))
		"ind_red": m = Palette.mat(Color("bd655a"))
		"ind_blue": m = Palette.mat(Color("4182be"))
		"ind_rust": m = Palette.mat(Color("a86a4a"))
		"ind_rope": m = Palette.mat(Color("cdb88a"))
		"ind_zinc": m = Palette.mat(Color("b9bdc2"))
		"ind_lamp": m = Palette.mat(Color("ff8f2a"), 0.9)
		"ind_lcd": m = Palette.mat(Color("b4cf9c"), 0.15)
		"ind_film": m = Palette.mat(Color(0.93, 0.95, 0.97, 0.22))
		# (Ende Werkzeug, Logistik und Industrie)
		# --- Garagen-Deko
		"gar_sofa": m = Palette.mat(Color("bd9080"))
		"gar_sofa_dark": m = Palette.mat(Color("9c7263"))
		"gar_walnut": m = Palette.mat(Color("9a6a4a"))
		"gar_navy": m = Palette.mat(Color("5a6b94"))
		"gar_mustard": m = Palette.mat(Color("dcbc78"))
		"gar_red": m = Palette.mat(Color("cf746c"))
		"gar_ginger": m = Palette.mat(Color("e8a468"))
		"gar_ginger_dark": m = Palette.mat(Color("c47a45"))
		"gar_tarp": m = Palette.mat(Color("6f97c8"))
		"gar_gold": m = Palette.mat(Color("e6bd62"))
		"gar_bottle": m = Palette.mat(Color("4f7a55"))
		"gar_coffee": m = Palette.mat(Color("5a3d2e"))
		"gar_leaf": m = Palette.mat(Color("6fa65a"))
		"gar_leaf_dry": m = Palette.mat(Color("c2a368"))
		"gar_screen": m = _eye(Color("21242f"), 0.5, 0.0)
		"gar_neon": m = Palette.mat(Color("ff4d80"), 1.7)
		"gar_neon_blue": m = Palette.mat(Color("4fc8ff"), 1.5)
		"gar_marquee": m = Palette.mat(Color("ffcc6b"), 1.2)
		# (Ende Garagen-Deko)
		# --- Hallen-Deko
		"hall_red": m = Palette.mat(Color("c25d52"))
		"hall_teal": m = Palette.mat(Color("4b928b"))
		"hall_ochre": m = Palette.mat(Color("dbaa5e"))
		"hall_navy": m = Palette.mat(Color("34466e"))
		"hall_pink": m = Palette.mat(Color("e0718f"))
		"hall_lime": m = Palette.mat(Color("a5c738"))
		"hall_blue": m = Palette.mat(Color("2f62a8"))
		"hall_felt": m = Palette.mat(Color("6d7482"))
		"hall_oak": m = Palette.mat(Color("c49c74"))
		"hall_clay": m = Palette.mat(Color("c07f63"))
		"hall_soil": m = Palette.mat(Color("5a4234"))
		"hall_mud": m = Palette.mat(Color("93785a"))
		"hall_leaf": m = Palette.mat(Color("5f9a4f"))
		"hall_leaf2": m = Palette.mat(Color("8db85a"))
		"hall_water": m = Palette.mat(Color("7fb8dc"))
		"hall_screen": m = Palette.mat(Color("20242f"))
		"hall_glass": m = Palette.mat(Color(0.82, 0.93, 1.0, 0.2))
		"hall_lamp": m = Palette.mat(Color("ffdf9e"), 1.6)
		"hall_gold":   # Messing, Gong und Pokale: leicht metallisch
			m = Palette.mat(Color("f0c560")).duplicate()
			m.metallic = 0.3
			m.roughness = 0.35
		# (Ende Hallen-Deko)
		# --- Läden
		"shop_red": m = Palette.mat(Color("dc4646"))
		"shop_yellow": m = Palette.mat(Color("f7c340"))
		"shop_teal": m = Palette.mat(Color("45a89e"))
		"shop_blue": m = Palette.mat(Color("4a78c4"))
		"shop_pink": m = Palette.mat(Color("f58aad"))
		"shop_green": m = Palette.mat(Color("6bad59"))
		"shop_choco": m = Palette.mat(Color("734530"))
		"shop_bun": m = Palette.mat(Color("e6a85c"))
		"shop_board": m = Palette.mat(Color("384745"))
		"shop_chrome":
			m = Palette.mat(Color("ccd1de")).duplicate()
			m.metallic = 0.65
			m.roughness = 0.28
		# Leuchten: jede ein eigenes Material, ShopsDecor schaltet und blinkt über die Leuchtstärke
		"shop_glow": m = Palette.mat(Color("fbe3c0"), 0.31).duplicate()
		"shop_bulb": m = Palette.mat(Color("ffdb8c"), 0.31).duplicate()
		"shop_bulb_b": m = Palette.mat(Color("ffcc6b"), 0.31).duplicate()
		"shop_bulb_c": m = Palette.mat(Color("ffe6a6"), 0.31).duplicate()
		"shop_neon": m = Palette.mat(Color("ff5c7a"), 0.31).duplicate()
		"shop_neon_b": m = Palette.mat(Color("5ae6eb"), 0.31).duplicate()
		"shop_screen": m = Palette.mat(Color("425cb8"), 0.31).duplicate()
		# (Ende Läden)
		# --- Wohngebiet
		"home_leaf": m = Palette.mat(Color("7bae60"))
		"home_leaf_dark": m = Palette.mat(Color("5a9054"))
		"home_salad": m = Palette.mat(Color("9cc95a"))
		"home_cactus": m = Palette.mat(Color("5c9a62"))
		"home_soil": m = Palette.mat(Color("7a5a44"))
		"home_stone": m = Palette.mat(Color("a9a39a"))
		"home_stone_dark": m = Palette.mat(Color("7f7a78"))
		"home_timber": m = Palette.mat(Color("9c7a5e"))
		"home_sand": m = Palette.mat(Color("e6cf9a"))
		"home_rope": m = Palette.mat(Color("d8bf8f"))
		"home_terra": m = Palette.mat(Color("c8714e"))
		"home_rust": m = Palette.mat(Color("b0704a"))
		"home_sun": m = Palette.mat(Color("f2c04b"))
		"home_orange": m = Palette.mat(Color("ef8a3c"))
		"home_red": m = Palette.mat(Color("d9574a"))
		"home_pink": m = Palette.mat(Color("f08fa8"))
		"home_rose": m = Palette.mat(Color("dd6688"))
		"home_beet": m = Palette.mat(Color("8a4a7c"))
		"home_blue": m = Palette.mat(Color("4f86c6"))
		"home_sky": m = Palette.mat(Color("a5cfe6"))
		"home_night": m = Palette.mat(Color("2e3a5e"))
		"home_water": m = Palette.mat(Color("5fb0cf"))
		"home_panel": m = Palette.mat(Color("2f4b7c"))
		"home_skin": m = Palette.mat(Color("f2c19b"))
		"home_fur": m = Palette.mat(Color("c98f56"))
		"home_sausage": m = Palette.mat(Color("b5533c"))
		"home_steak": m = Palette.mat(Color("7d4436"))
		"home_net": m = Palette.mat(Color("3b3a4a42"))
		"home_glass": m = Palette.mat(Color("cfe9f238"))
		"home_bulb": m = Palette.mat(Color("ffdf9a"), 0.35)
		"home_neon_pink": m = Palette.mat(Color("ff5c78"))
		"home_neon_blue": m = Palette.mat(Color("5ab8ff"))
		"home_neon_green": m = Palette.mat(Color("66e67a"))
		"home_neon_gold": m = Palette.mat(Color("ffc04a"))
		# (Ende Wohngebiet)
		# --- Stadt
		"city_stone": m = Palette.mat(Color("b8b3ab"))
		"city_bronze": m = Palette.mat(Color("99704a"))
		"city_joint": m = Palette.mat(Color("8c8780"))
		"city_soil": m = Palette.mat(Color("856145"))
		"city_sand": m = Palette.mat(Color("edcc8c"))
		"city_leaf": m = Palette.mat(Color("669959"))
		"city_red": m = Palette.mat(Color("db4d45"))
		"city_coral": m = Palette.mat(Color("ed8070"))
		"city_teal": m = Palette.mat(Color("579994"))
		"city_amber": m = Palette.mat(Color("f2951c"), 0.25)
		# (Ende Stadt)
		# --- Freizeit und Natur
		"od_plank": m = Palette.mat(Color("ab9780"))      # verwittertes Holz
		"od_red": m = Palette.mat(Color("d9483b"))
		"od_blue": m = Palette.mat(Color("4f86c6"))
		"od_bone": m = Palette.mat(Color("e9dcc0"))      # Knochen, Hanf
		"od_green": m = Palette.mat(Color("3f8a5f"))      # Erpel, Zwerg, Moos
		"od_moss": m = Palette.mat(Color("7fa65a"))
		"od_straw": m = Palette.mat(Color("e2be68"))
		"od_fur": m = Palette.mat(Color("b5814f"))
		"od_feather": m = Palette.mat(Color("5a4a43"))
		"od_rust": m = Palette.mat(Color("b0673f"))
		"od_scorch": m = Palette.mat(Color("6b5445"))      # verbrannte Erde, Abdrücke im Sand
		"od_solar": m = Palette.mat(Color("2d4a7d"))
		"od_ember": m = Palette.flat(Color("d84300"))
		"od_flame": m = Palette.flat(Color("f59212"))
		"od_gold":
			m = Palette.mat(Color("ffbe2e")).duplicate()
			m.metallic = 0.35
			m.metallic_specular = 0.8
			m.roughness = 0.28
		# (Ende Freizeit und Natur)
		# --- Land und Landstraße
		"land_barn": m = Palette.mat(Color("a2453a"))
		"land_plank": m = Palette.mat(Color("9a7f68"))
		"land_plank_dark": m = Palette.mat(Color("6d584a"))
		"land_log": m = Palette.mat(Color("b08a60"))
		"land_straw": m = Palette.mat(Color("cdb274"))
		"land_straw_dark": m = Palette.mat(Color("a68c57"))
		"land_galv": m = Palette.mat(Color("a9b0b6"))
		"land_galv_dark": m = Palette.mat(Color("757d85"))
		"land_rust": m = Palette.mat(Color("7e5848"))
		"land_stone": m = Palette.mat(Color("a39d93"))
		"land_stone_dark": m = Palette.mat(Color("77726c"))
		"land_moss": m = Palette.mat(Color("74854a"))
		"land_slate": m = Palette.mat(Color("59606d"))
		"land_leaf": m = Palette.mat(Color("6a9a4c"))
		"land_leaf_dark": m = Palette.mat(Color("47753e"))
		"land_soil": m = Palette.mat(Color("65493a"))
		"land_grape": m = Palette.mat(Color("65406f"))
		"land_apple": m = Palette.mat(Color("c4453a"))
		"land_pumpkin": m = Palette.mat(Color("dd7a30"))
		"land_corn": m = Palette.mat(Color("e8bd4a"))
		"land_white": m = Palette.mat(Color("ebe4d6"))
		"land_black": m = Palette.mat(Color("322f39"))
		"land_pink": m = Palette.mat(Color("dc9c90"))
		"land_horn": m = Palette.mat(Color("d9c7a0"))
		"land_wool": m = Palette.mat(Color("e6dcc8"))
		"land_face": m = Palette.mat(Color("4b4242"))
		"land_yellow": m = Palette.mat(Color("e8b030"))
		"land_orange": m = Palette.mat(Color("e2702a"))
		"land_red": m = Palette.mat(Color("c23a30"))
		"land_blue": m = Palette.mat(Color("2f6aa6"))
		"land_green": m = Palette.mat(Color("2c7650"))
		"land_cloth": m = Palette.mat(Color("4f6a86"))
		"land_gravel": m = Palette.mat(Color("948d82"))
		"land_rubber": m = Palette.mat(Color("3d3b45"))
		"land_glass": m = Palette.mat(Color(0.82, 0.92, 0.95, 0.24))
		"land_lamp": m = Palette.mat(Color("ffd68c"), 0.5)
		"land_grow": m = Palette.mat(Color("ee6bcc"), 0.5)
		"land_beacon": m = Palette.mat(Color("ff4d38"), 0.8)
		"land_led": m = Palette.mat(Color("73f28c"), 0.8)
		"land_screen": m = Palette.mat(Color("1f2940"))
		"land_lens": m = Palette.mat(Color("1a1f2e"))
		# (Ende Land und Landstraße)
		# --- Lachgas
		"gas_teal": m = Palette.mat(Color("2fc9bb"))
		"gas_yellow": m = Palette.mat(Color("ffcd3c"))
		"gas_red": m = Palette.mat(Color("ef5855"))
		"gas_brass": m = Palette.mat(Color("deb566"))
		"gas_hose": m = Palette.mat(Color("ede6db"))
		# (Ende Lachgas)
		# --- Whiteboard
		"board_alu": m = _shiny(Color("d6d9de"), 0.35, 0.42)
		"board_back": m = Palette.mat(Color("b4b6ba"))
		"board_black": m = _shiny(BoardToolData.INKS[0], 0.0, 0.4)
		"board_blue": m = _shiny(BoardToolData.INKS[1], 0.0, 0.4)
		"board_red": m = _shiny(BoardToolData.INKS[2], 0.0, 0.4)
		"board_green": m = _shiny(BoardToolData.INKS[3], 0.0, 0.4)
		"board_shell": m = _shiny(Color("f5a03a"), 0.0, 0.45)
		"board_foam": m = Palette.mat(Color("ead7a2"))
		"board_felt": m = Palette.mat(Color("666873"))
		"board_dust": m = Palette.mat(Color("595b68"))
		"board_smear": m = Palette.mat(Color("6573a4"))
		"board_stain": m = Palette.mat(Color("a9afbd"))
		"board_wine": m = Palette.mat(Color("93555d"))
		"board_moss": m = Palette.mat(Color("527d68"))
		# (Ende Whiteboard)
		# --- WG in Nr. 42. wg_shade und wg_frost schaltet House42 je Zimmer um
		"wg_plaster": m = Palette.mat(Color("e0cfae"))
		"wg_ochre": m = Palette.mat(Color("bd9560"))
		"wg_ceiling": m = Palette.mat(Color("e8decb"))
		"wg_rose": m = Palette.mat(Color("a9695a"))
		"wg_night": m = Palette.mat(Color("36466b"))
		"wg_sky": m = Palette.mat(Color("9db3b8"))
		"wg_sage": m = Palette.mat(Color("5e7558"))
		"wg_trim": m = Palette.mat(Color("eae0ca"))
		"wg_plank_a": m = Palette.mat(Color("9c6d47"))
		"wg_plank_b": m = Palette.mat(Color("8b5e3d"))
		"wg_plank_c": m = Palette.mat(Color("ab7a50"))
		"wg_gap": m = Palette.mat(Color("3a281c"))
		"wg_walnut": m = Palette.mat(Color("5f402b"))
		"wg_oak": m = Palette.mat(Color("a97b4d"))
		"wg_pine": m = Palette.mat(Color("c8a06c"))
		"wg_tile": m = _shiny(Color("e4dfd1"), 0.0, 0.3)
		"wg_petrol": m = _shiny(Color("2e6d69"), 0.0, 0.28)
		"wg_petrol2": m = _shiny(Color("3a7f79"), 0.0, 0.28)
		"wg_grout": m = Palette.mat(Color("b7b0a0"))
		"wg_lino": m = Palette.mat(Color("46574d"))
		"wg_cabinet": m = Palette.mat(Color("3e5b4c"))
		"wg_brass": m = _shiny(Color("d0a045"), 0.85, 0.32)
		"wg_iron": m = _shiny(Color("33323a"), 0.3, 0.55)
		"wg_steel": m = _shiny(Color("c3c7cf"), 0.8, 0.3)
		"wg_enamel": m = _shiny(Color("ede7d9"), 0.0, 0.22)
		"wg_sofa": m = Palette.mat(Color("98422f"))
		"wg_sofa_dark": m = Palette.mat(Color("7b3426"))
		"wg_chair": m = Palette.mat(Color("5c7050"))
		"wg_linen": m = Palette.mat(Color("e7ddc8"))
		"wg_quilt_a": m = Palette.mat(Color("b64a3b"))
		"wg_quilt_b": m = Palette.mat(Color("d59c42"))
		"wg_quilt_c": m = Palette.mat(Color("4c6d8c"))
		"wg_quilt_d": m = Palette.mat(Color("708b5a"))
		"wg_rug_a": m = Palette.mat(Color("8b3a33"))
		"wg_rug_b": m = Palette.mat(Color("d2a75d"))
		"wg_rug_c": m = Palette.mat(Color("2f4b5e"))
		"wg_red": m = _shiny(Color("c4392c"), 0.0, 0.3)
		"wg_black": m = Palette.mat(Color("26252c"))
		"wg_white": m = Palette.mat(Color("f3eee2"))
		"wg_yellow": m = Palette.mat(Color("e3a930"))
		"wg_blue": m = Palette.mat(Color("3a689b"))
		"wg_pink": m = Palette.mat(Color("cf7d85"))
		"wg_orange": m = Palette.mat(Color("da7730"))
		"wg_green": m = Palette.mat(Color("4f8a4a"))
		"wg_leaf": m = Palette.mat(Palette.leaf(Color("5f8f45")))
		"wg_leaf2": m = Palette.mat(Palette.leaf(Color("8aa955")))
		"wg_soil": m = Palette.mat(Color("3f2c22"))
		"wg_terra": m = Palette.mat(Color("b5633e"))
		"wg_paper": m = Palette.mat(Color("f4ecd9"))
		"wg_card": m = Palette.mat(Color("ba8e60"))
		"wg_skin": m = Palette.mat(Color("e9a48c"))
		"wg_water": m = _shiny(Color("4fa3a8"), 0.1, 0.08)
		"wg_screen": m = _shiny(Color("11141d"), 0.0, 0.2)
		"wg_star": m = Palette.mat(Color("ffe39a"), 0.5)
		"wg_ember": m = Palette.mat(Color("ff7a2a"), 1.4)
		"wg_led": m = Palette.mat(Color("46e07f"), 1.6)
		"wg_shade": m = Palette.mat(Color("ffe6bb"))
		"wg_frost": m = Palette.mat(Color("dfe6dc"))
		"wg_glass": m = Palette.mat(Color(0.875, 0.933, 0.941, 0.13))
		# (Ende WG in Nr. 42)
		# --- Billard
		"pool_cloth": m = surface(Palette.mat(Color("25634f")), &"fabric", false, 0.055)
		"pool_worn": m = Palette.mat(Color("35705c"))
		"pool_patch": m = Palette.mat(Color("2b5a70"))
		"pool_wood": m = _shiny(Color("744630"), 0.0, 0.42)
		"pool_side": m = _shiny(Color("8f3f3a"), 0.0, 0.5)
		"pool_dark": m = _shiny(Color("4a2e25"), 0.0, 0.5)
		"pool_brass": m = _shiny(Color("c99b4a"), 0.7, 0.38)
		"pool_leather": m = _shiny(Color("3a2c2a"), 0.0, 0.6)
		"pool_ivory": m = _shiny(Color("f3e8cc"), 0.0, 0.16)
		"pool_amber": m = _shiny(Color("ee9a1e"), 0.0, 0.16)
		"pool_blue": m = _shiny(Color("2459a8"), 0.0, 0.16)
		"pool_black": m = _shiny(Color("1d1c22"), 0.0, 0.14)
		"pool_yellow": m = _shiny(Color("f6c528"), 0.0, 0.16)
		"pool_red": m = _shiny(Color("c71a35"), 0.0, 0.16)
		"pool_purple": m = _shiny(Color("6a3ea0"), 0.0, 0.16)
		"pool_orange": m = _shiny(Color("f07a1c"), 0.0, 0.16)
		"pool_green": m = _shiny(Color("1f8b52"), 0.0, 0.16)
		"pool_maroon": m = _shiny(Color("561a26"), 0.0, 0.16)
		"pool_dot": m = _shiny(Color("c8362f"), 0.0, 0.2)
		"pool_chalk": m = Palette.mat(Color("3f83c4"))
		"pool_maple": m = _shiny(Color("dcb277"), 0.0, 0.35)
		"pool_wrap": m = Palette.mat(Color("2c2b36"))
		"pool_tape": m = Palette.mat(Color("d9d4c4"))
		"pool_shade": m = _shiny(Color("2c5a45"), 0.0, 0.3)
		"pool_shade_red": m = _shiny(Color("9a3630"), 0.0, 0.3)
		"pool_inside": m = Palette.mat(Color("ffe9bd"), 0.9)
		"pool_bulb": m = Palette.mat(Color("ffd98a"), 2.2)
		# (Ende Billard)
		# --- Boote und Stege. boat_hull, boat_stripe, boat_cowl, boat_sail_b je Boot über ModelLib.paint(teil, {name: material}) tauschen
		"boat_hull": m = Palette.mat(Color("ef6b4c"))
		"boat_stripe": m = Palette.mat(Color("f7f1e3"))
		"boat_anti": m = Palette.mat(Color("394666"))
		"boat_liner": m = Palette.mat(Color("e6e2d9"))
		"boat_deck": m = Palette.mat(Color("bbbebd"))
		"boat_grip": m = Palette.mat(Color("8f969e"))
		"boat_alu": m = Palette.mat(Color("bec3c8"))
		"boat_teak": m = Palette.mat(Color("b28054"))
		"boat_teak_dark": m = Palette.mat(Color("784f34"))
		"boat_rubber": m = Palette.mat(Color("444753"))
		"boat_cowl": m = Palette.mat(Color("303952"))
		"boat_vinyl": m = Palette.mat(Color("ede0c7"))
		"boat_vinyl_b": m = Palette.mat(Color("4a7d8f"))
		"boat_sail": m = Palette.mat(Color("f5f0e3"))
		"boat_sail_b": m = Palette.mat(Color("ed8063"))
		"boat_screen": m = Palette.mat(Color("161c29"))
		"boat_dial": m = Palette.mat(Color("f2eee3"))
		"boat_needle": m = Palette.mat(Color("e64733"))
		"boat_port": m = Palette.mat(Color("ff4033"), 0.35).duplicate()      # leuchtet erst bei Nacht (BoatLights)
		"boat_starboard": m = Palette.mat(Color("33e673"), 0.35).duplicate()      # leuchtet erst bei Nacht (BoatLights)
		"boat_lamp": m = Palette.mat(Color("fff1cc"), 0.35).duplicate()      # leuchtet erst bei Nacht (BoatLights)
		"boat_glass": m = Palette.mat(Palette.GLASS)
		"boat_buoy": m = Palette.mat(Color("f1732e"))
		"boat_fender": m = Palette.mat(Color("406b9e"))
		"boat_foam": m = Palette.mat(Color("edede6"))
		"boat_unicorn": m = Palette.mat(Color("f9f4f6"))
		"boat_horn": m = Palette.mat(Color("f2c24c"))
		"boat_mane_a": m = Palette.mat(Color("f182a3"))
		"boat_mane_b": m = Palette.mat(Color("8f7ad6"))
		"boat_mane_c": m = Palette.mat(Color("5cbdc9"))
		"boat_float": m = Palette.mat(Color("5c6370"))
		"boat_brass": m = Palette.mat(Color("cf9e4c"))
		"boat_mahogany": m = Palette.mat(Color("853c24"))
		"boat_algae": m = Palette.mat(Color("546e42"))
		# (Ende Boote und Stege)
		# --- KI-Racks. ai_led, ai_glow_… und ai_stain_… sind eigene Materialien: je Schrank über ModelLib.paint(teil, {name: material}) tauschen
		"ai_led": m = Palette.mat(Color("1fd873"), 0.8).duplicate()
		"ai_glow_hive": m = Palette.mat(Color("ffb01f"), 0.7).duplicate()
		"ai_glow_cathedral": m = Palette.mat(Color("52d838"), 1.0).duplicate()
		"ai_glow_wafer": m = Palette.mat(Color("ff6a14"), 0.9).duplicate()
		"ai_glow_colossus": m = Palette.mat(Color("ffb62e"), 0.7).duplicate()
		"ai_glow_monolith": m = Palette.mat(Color("8a5cff"), 1.0).duplicate()
		"ai_stain_rose": m = Palette.mat(Color("f03a6c"), 0.7).duplicate()
		"ai_stain_blue": m = Palette.mat(Color("2c80f5"), 0.7).duplicate()
		"ai_stain_gold": m = Palette.mat(Color("ffb01f"), 0.7).duplicate()
		"ai_honey": m = Palette.mat(Color("f7b733"))
		"ai_wax": m = Palette.mat(Color("f3d58a"))
		"ai_drip": m = _shiny(Color("e08a1e"), 0.0, 0.18)
		"ai_black": m = _shiny(Color("24242c"), 0.1, 0.38)
		"ai_gold": m = _shiny(Color("f0c05a"), 0.45, 0.32)
		"ai_champagne": m = _shiny(Color("dcc593"), 0.35, 0.42)
		"ai_copper": m = _shiny(Color("dc8a5e"), 0.4, 0.36)
		"ai_verdigris": m = Palette.mat(Color("6cc0a4"))
		"ai_stone": m = Palette.mat(Color("ddd3c2"))
		"ai_stone_dark": m = Palette.mat(Color("a39a90"))
		"ai_tomato": m = _shiny(Color("e2493a"), 0.0, 0.35)
		"ai_enamel": m = _shiny(Color("f7f0e2"), 0.0, 0.35)
		"ai_crust": m = Palette.mat(Color("e0a158"))
		"ai_silicon": m = _shiny(Color("6c6f8c"), 0.45, 0.3)
		"ai_die_a": m = _shiny(Color("a78fe0"), 0.4, 0.25)
		"ai_die_b": m = _shiny(Color("6bb4e0"), 0.4, 0.25)
		"ai_die_c": m = _shiny(Color("74cfa6"), 0.4, 0.25)
		"ai_die_d": m = _shiny(Color("f2b27c"), 0.4, 0.25)
		"ai_porthole": m = Palette.mat(Color(0.82, 0.93, 1.0, 0.13))
		"ai_screen": m = _eye(Color("191c26"), 0.5, 0.0)
		"ai_fiber_a": m = Palette.mat(Color("ffcc29"), 0.12)
		"ai_fiber_b": m = Palette.mat(Color("ff7829"), 0.12)
		"ai_fiber_c": m = Palette.mat(Color("f5548f"), 0.12)
		"ai_fiber_d": m = Palette.mat(Color("2eb8cc"), 0.12)
		"ai_fiber_e": m = Palette.mat(Color("806be6"), 0.12)
		"ai_hose_gold": m = _shiny(Color("f2bb48"), 0.0, 0.4)
		"ai_hose_pale": m = _shiny(Color("f3ead6"), 0.0, 0.4)
		"ai_hose_cold": m = _shiny(Color("3f82d6"), 0.0, 0.3)
		"ai_hose_warm": m = _shiny(Color("e04a3f"), 0.0, 0.3)
		# (Ende KI-Racks)
		# --- Rechenzentrum: eigene Materialien, world/datacenter.gd färbt sie in den Firmenfarben um
		"dc_brand": m = Palette.mat(Color("f2703c")).duplicate()
		"dc_brand2": m = Palette.mat(Color("2b7479")).duplicate()
		"dc_glow": m = Palette.mat(Color("ffc46a"), 0.9).duplicate()
		"dc_screen": m = Palette.mat(Color("191c26"), 0.2).duplicate()
		# (Ende Rechenzentrum)
		"birch": m = Palette.mat(Color("efeae2"))
		"leaf":
			m = Palette.mat(Color("88b87a")).duplicate()
			m.albedo_color = Instances.foliage(Color("88b87a"))
		"pollen": m = Palette.mat(Palette.TAPE)
		"blossom": m = Palette.mat(Palette.SHOP_SIGN)
		"pole": m = Palette.mat(Color("8c8aa0"))
		# --- Casino
		"casino_gold": m = _shiny(Color("edc068"), 0.35, 0.35)
		"casino_chrome": m = _shiny(Color("dfe2ea"), 0.5, 0.25)
		"casino_sign": m = Palette.mat(Color("f29a4a"), 0.6)
		"casino_bulb": m = Palette.mat(Color("ffe6a0"), 1.2)
		"casino_beacon": m = Palette.mat(Color(1.0, 0.42, 0.18, 0.55))
		"casino_flash": m = Palette.mat(Color("ffedb8"), 0.3)
		"casino_screen": m = Palette.mat(Color("1b1f33"), 0.25)
		"casino_button": m = Palette.mat(Color("f0473c"), 0.5)
		"casino_paper": m = Palette.mat(Color("f7efdc"), 0.28)
		"casino_violet": m = Palette.mat(Color("9b6fe0"), 0.28)
		"casino_pink": m = Palette.mat(Color("f2669c"), 0.28)
		"casino_yellow": m = Palette.mat(Color("f5bd3a"), 0.28)
		"casino_blue": m = Palette.mat(Color("2f78c8"), 0.28)
		"casino_sky": m = Palette.mat(Color("9fd4f5"), 0.28)
		"casino_green": m = Palette.mat(Color("3c9f66"), 0.28)
		"casino_red": m = Palette.mat(Color("d8453c"), 0.28)
		"casino_wine": m = Palette.mat(Color("a2505a"))
		"casino_wall": m = Palette.mat(Color("4f7a7a"))
		"casino_panel": m = Palette.mat(Color("7a5240"))
		"casino_ceiling": m = Palette.mat(Color("6a5563"))
		"casino_velvet": m = Palette.mat(Color("b24650"))
		"casino_carpet": m = Palette.mat(Color("6e3a48"))
		"casino_carpet_a": m = Palette.mat(Color("c79a56"))
		"casino_carpet_b": m = Palette.mat(Color("4c8a8a"))
		"casino_window": m = Palette.mat(Color(1.0, 0.92, 0.78, 0.16))
		"casino_letters": m = Palette.mat(Color("ffdc8a"), 1.3)
		"casino_neon": m = Palette.mat(Color("ff5c8d"), 1.3)
		"casino_leaf": m = Palette.mat(Palette.leaf(Color("6fae62")))
		"casino_token": m = Palette.mat(Color("f2b437"), 0.45)
		"casino_glow": m = Palette.mat(Color("fff0c8"), 2.2)
		"casino_amber": m = Palette.mat(Color("e8963c"), 0.8)
		"casino_violet_cloth": m = Palette.mat(Color("6c4a9e"))
		"casino_exit": m = Palette.mat(Color("2f9f5f"), 0.8)
		"casino_marquee": m = Palette.mat(Color("ffeccb"), 0.75)
		"casino_afar": m = _backlit(Color("4a3428"), Color("e8963c"), 0.55)
		"casino_steel_blue": m = Palette.mat(Color("44638a"))
		"casino_visor": m = Palette.mat(Color(0.25, 0.72, 0.45, 0.75))
		# (Ende Casino)
		# --- Bar „The Stand-up“ (build_bar.py)
		"bar_green": m = Palette.mat(Color("3f5e4e"))
		"bar_cream": m = Palette.mat(Color("d9c69e"))
		"bar_plank": m = Palette.mat(Color("8d6748"))
		"bar_plank_b": m = Palette.mat(Color("75543c"))
		"bar_oak": m = Palette.mat(Color("9a6c46"))
		"bar_oak_b": m = Palette.mat(Color("855c3b"))
		"bar_oak_c": m = Palette.mat(Color("ae8055"))
		"bar_walnut": m = Palette.mat(Color("5c3b29"))
		"bar_wains": m = Palette.mat(Color("3d574a"))
		"bar_plaster": m = Palette.mat(Color("cca874"))
		"bar_ceiling": m = Palette.mat(Color("705442"))
		"bar_brick": m = Palette.mat(Color("9e5742"))
		"bar_stone": m = Palette.mat(Color("857d75"))
		"bar_roof": m = Palette.mat(Color("664745"))
		"bar_tin": m = Palette.mat(Color("8f918c"))
		"bar_rust": m = Palette.mat(Color("995c3d"))
		"bar_iron": m = _shiny(Color("38383f"), 0.3, 0.55)
		"bar_steel": m = _shiny(Color("b2b7c2"), 0.45, 0.35)
		"bar_brass": m = _shiny(Color("cc9947"), 0.45, 0.35)
		"bar_copper": m = _shiny(Color("c7754c"), 0.45, 0.35)
		"bar_red": m = Palette.mat(Color("b83d33"))
		"bar_red_dark": m = Palette.mat(Color("752926"))
		"bar_yellow": m = Palette.mat(Color("e0a83d"))
		"bar_leather": m = _shiny(Color("7a452e"), 0.0, 0.5)
		"bar_slate": m = Palette.mat(Color("2b3333"))
		"bar_card": m = Palette.mat(Color("cca87a"))
		"bar_rubber": m = Palette.mat(Color("26262b"))
		"bar_faded": m = Palette.mat(Color("ccc2a8"))
		"bar_glaze": m = Palette.mat(Color("5c858f"))
		"bar_bottle": m = _shiny(Color("5c381f"), 0.0, 0.25)
		"bar_log": m = Palette.mat(Color("664a36"))
		"bar_ember": m = Palette.mat(Color("ff7324"), 2.0)
		"bar_letters": m = Palette.mat(Color("ffd680"), 0.55)
		"bar_neon": m = Palette.mat(Color("ff6b4d"), 1.6)
		"bar_neon_flat": m = Palette.mat(Color("f27359"))
		"bar_lid": m = _shiny(Color("5c6b85"), 0.4, 0.4)
		"bar_gold_lid": m = _shiny(Color("ccad85"), 0.4, 0.4)
		"bar_keeper": m = Palette.mat(Color("e08f5c"))
		"bar_dart_black": m = Palette.mat(Color("1f1c1f"))
		"bar_dart_sisal": m = Palette.mat(Color("d6bd8a"))
		"bar_dart_red": m = Palette.mat(Color("c23329"))
		"bar_dart_green": m = Palette.mat(Color("297545"))
		# (Ende Bar)
		# --- Blobs
		"white": m = Palette.mat(Palette.WHITE)
		"eye": m = _eye(Color("fdfbf6"), 0.35, 0.16)
		"pupil": m = _eye(Color("2b2a36"), 0.0, 0.0)
		"shine": m = Palette.flat(Color.WHITE)
		"mouth": m = Palette.mat(Color("5c2c3e"))
		"tongue": m = Palette.mat(Color("fa8590"))
		_: m = Palette.mat(Palette.WHITE)
	if SURFACES.has(key):
		m = surface(m, SURFACES[key])
	_mats[key] = m
	return m


## Struktur (data/finishes/<id>.tres) über ein Material legen; --plain lässt alles glatt.
static func surface(m: StandardMaterial3D, id: StringName, in_world := false, tile := 0.0) -> StandardMaterial3D:
	if is_plain():
		return m
	return (load("res://data/finishes/%s.tres" % id) as SurfaceData).dress(m, in_world, tile)


## --plain: alles ohne gemalte Struktur. Liest die Startargumente selbst, damit auch Werkzeuge ohne
## Autoloads (tools/build_map.gd) die Modelle laden können.
static func is_plain() -> bool:
	return OS.get_cmdline_user_args().has("--plain")


## Auge: glatt und etwas selbstleuchtend, damit es auch im Schatten wach aussieht. Der Glanz
## ist als eigener Punkt modelliert, die Pupille spiegelt deshalb nicht.
static func _eye(c: Color, shine: float, glow: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.3
	m.metallic_specular = shine
	m.emission_enabled = glow > 0.0
	m.emission = c
	m.emission_energy_multiplier = glow
	return m


## Metall mit Glanz (Chrom, Messing): spiegelt Himmel und Raumlicht.
static func _shiny(c: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var m := Palette.mat(c).duplicate() as StandardMaterial3D
	m.metallic = metallic
	m.roughness = roughness
	m.metallic_specular = 0.5
	return m


## Dunkle Fläche mit Licht dahinter (Fenster aus der Ferne): tags zurückhaltend, nachts leuchtend.
static func _backlit(c: Color, light: Color, energy: float) -> StandardMaterial3D:
	var m := Palette.mat(c, energy).duplicate() as StandardMaterial3D
	m.emission = light
	return m


## Ganzes Modell als Node3D (Knoten heißen wie die Parts in Blender). null, wenn die Datei fehlt.
static func scene(file: String) -> Node3D:
	var packed := load(DIR + file) as PackedScene
	if packed == null:
		push_error("Modell fehlt: %s" % (DIR + file))
		return null
	var root := packed.instantiate() as Node3D
	for mi: MeshInstance3D in meshes(root):
		paint(mi)
	return root


## Alle Netze unter einem Knoten.
static func meshes(root: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if root is MeshInstance3D:
		out.append(root)
	for n: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		out.append(n)
	return out


## Palette-Materialien auf ein Netz legen. swap tauscht einzelne Namen, z. B. {"paint": mein_material}.
static func paint(mi: MeshInstance3D, swap := {}) -> void:
	for i in mi.mesh.get_surface_count():
		var src := mi.mesh.surface_get_material(i)
		var key := src.resource_name.trim_prefix("swf_") if src else ""
		mi.set_surface_override_material(i, swap.get(key, material(key)))
