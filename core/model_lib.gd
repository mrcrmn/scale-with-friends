class_name ModelLib
extends RefCounted
## Modelle aus Blender (tools/blender/build_*.py mit swf_lib.py): lädt die .glb und ersetzt die
## Materialien „swf_<name>“ durch die matten Spielzeug-Materialien der Palette. So hat jedes
## Modell dieselben Farben, und gleiche Farben teilen sich ein Material.

const DIR := "res://assets/models/"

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
		"pcb": m = Palette.mat(Palette.PCB)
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
		"gpu_glass": m = Palette.mat(Color(0.7, 0.9, 1.0, 0.16))
		# (Ende Grafikkarten)
		# --- Server und Netzwerk
		# (Ende Server und Netzwerk)
		# --- Kühlung
		# (Ende Kühlung)
		# --- Werkzeug, Logistik und Industrie
		# (Ende Werkzeug, Logistik und Industrie)
		# --- Garagen-Deko
		# (Ende Garagen-Deko)
		# --- Hallen-Deko
		# (Ende Hallen-Deko)
		# --- Läden
		# (Ende Läden)
		# --- Wohngebiet
		# (Ende Wohngebiet)
		# --- Stadt
		# (Ende Stadt)
		# --- Freizeit und Natur
		# (Ende Freizeit und Natur)
		# --- Lachgas
		"gas_teal": m = Palette.mat(Color("2fc9bb"))
		"gas_yellow": m = Palette.mat(Color("ffcd3c"))
		"gas_red": m = Palette.mat(Color("ef5855"))
		"gas_brass": m = Palette.mat(Color("deb566"))
		"gas_hose": m = Palette.mat(Color("ede6db"))
		# (Ende Lachgas)
		"birch": m = Palette.mat(Color("efeae2"))
		"leaf":
			m = Palette.mat(Color("72bd6c")).duplicate()
			m.albedo_color = Instances.foliage(Color("72bd6c"))
		"pollen": m = Palette.mat(Palette.TAPE)
		"blossom": m = Palette.mat(Palette.SHOP_SIGN)
		"red": m = Palette.mat(Color("e37d70"))
		"pole": m = Palette.mat(Color("8c8aa0"))
		# --- Blobs
		"white": m = Palette.mat(Palette.WHITE)
		"eye": m = _eye(Color("fdfbf6"), 0.35, 0.16)
		"pupil": m = _eye(Color("2b2a36"), 0.0, 0.0)
		"shine": m = Palette.flat(Color.WHITE)
		"mouth": m = Palette.mat(Color("5c2c3e"))
		"tongue": m = Palette.mat(Color("fa8590"))
		_: m = Palette.mat(Palette.WHITE)
	_mats[key] = m
	return m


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
