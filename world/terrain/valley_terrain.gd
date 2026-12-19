class_name ValleyTerrain
extends RefCounted
## Baut den Terrain3D-Knoten für Valley County: Einstellungen an einer Stelle,
## damit Spiel und Generator (tools/build_terrain.gd) dasselbe Gelände sehen.

const DATA_DIR := "res://world/terrain/data"
const LAYER := 1


## Legt den Knoten an; mit data_dir lädt er die gespeicherten Regionen.
static func make(data_dir: Variant = DATA_DIR) -> Terrain3D:
	var t := Terrain3D.new()
	t.name = "Gelaende"
	t.free_editor_textures = false
	t.region_size = Terrain3D.SIZE_256
	t.vertex_spacing = ValleyLayout.SPACING
	# material und collision gibt es erst im Baum: eigenes Material, Kollision über Terrain3D selbst
	var m := Terrain3DMaterial.new()
	m.world_background = Terrain3DMaterial.NONE
	m.auto_shader_enabled = false
	t.material = m
	# Ganzes Gelände mit Kollision: der Host simuliert Kisten und Kombi auch fern der Kamera
	t.collision_mode = Terrain3DCollision.FULL_GAME
	t.collision_layer = LAYER
	t.collision_mask = 0
	t.assets = _assets()
	if data_dir != null:
		t.data_directory = data_dir
	return t


## Eine weiße Grundtextur; die Farbe kommt aus der Farbkarte von ValleyLayout.
static func _assets() -> Terrain3DAssets:
	var albedo := Image.create_empty(64, 64, true, Image.FORMAT_RGBA8)
	albedo.fill(Color(1, 1, 1, 0.5))
	albedo.generate_mipmaps()
	var normal := Image.create_empty(64, 64, true, Image.FORMAT_RGBA8)
	normal.fill(Color(0.5, 0.5, 1.0, 0.85))   # flache Normale, Alpha = Rauheit
	normal.generate_mipmaps()
	var ta := Terrain3DTextureAsset.new()
	ta.name = "Grund"
	ta.albedo_texture = ImageTexture.create_from_image(albedo)
	ta.normal_texture = ImageTexture.create_from_image(normal)
	var a := Terrain3DAssets.new()
	a.set_texture_asset(0, ta)
	return a
