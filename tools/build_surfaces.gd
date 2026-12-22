extends SceneTree
## Erzeugt die Oberflächenstrukturen in assets/surfaces/ und ihre Daten in data/finishes/:
##   $GODOT --headless --path . -s tools/build_surfaces.gd
## Stil „Soft Toy Tech“: wenige, große, weiche Flecken und Streifen, keine Fotos. Alles kachelt.

const N := 512
const DIR := "res://assets/surfaces/"
## id → Kachel in m, Stärke der Normalen
const KINDS := {
	&"wood": [1.3, 0.25], &"plaster": [3.4, 0.08], &"concrete": [3.6, 0.16], &"metal": [0.9, 0.12],
	&"card": [0.6, 0.25], &"fabric": [0.22, 0.45], &"tiles": [2.6, 0.12],
}


func _init() -> void:
	for id: StringName in KINDS:
		var h := PackedFloat32Array()     # Höhe für die Normalen
		var v := PackedFloat32Array()     # Helligkeit 0–1
		h.resize(N * N)
		v.resize(N * N)
		call("_" + id, h, v)
		_save(id, h, v)
	quit()


## Weiches Rauschen 0–1, nahtlos. w und hh kleiner als N ziehen es in die Länge (Maserung, Bürstung).
func _noise(seed_value: int, freq: float, octaves := 3, w := N, hh := N, cells := false) -> PackedByteArray:
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.frequency = freq
	n.fractal_octaves = octaves
	n.noise_type = FastNoiseLite.TYPE_CELLULAR if cells else FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	var img := n.get_seamless_image(w, hh, false, false, 0.3)
	img.convert(Image.FORMAT_L8)
	if w == N and hh == N:
		return img.get_data()
	# Beim Strecken einen Rand mitnehmen, sonst entsteht an der Kachelkante eine Naht
	var wide := Image.create(w * 3, hh * 3, false, Image.FORMAT_L8)
	for x in 3:
		for y in 3:
			wide.blit_rect(img, Rect2i(0, 0, w, hh), Vector2i(x * w, y * hh))
	wide.resize(N * 3, N * 3, Image.INTERPOLATE_CUBIC)
	return wide.get_region(Rect2i(N, N, N, N)).get_data()


## Maserung waagerecht: breite Bänder, darin feine Fasern.
func _wood(h: PackedFloat32Array, v: PackedFloat32Array) -> void:
	var band := _noise(3, 0.018, 2, 64, N)
	var fibre := _noise(8, 0.09, 2, 32, N)
	for i in N * N:
		var b := smoothstep(0.35, 0.75, band[i] / 255.0)
		var f := smoothstep(0.55, 0.85, fibre[i] / 255.0)
		v[i] = 1.0 - 0.15 * b - 0.12 * f
		h[i] = -0.5 * b - 0.8 * f


## Putz: große, kaum sichtbare Wolken und Kellenstriche.
func _plaster(h: PackedFloat32Array, v: PackedFloat32Array) -> void:
	var cloud := _noise(11, 0.006, 3)
	var trowel := _noise(17, 0.012, 2, 300, N)
	for i in N * N:
		var c := cloud[i] / 255.0
		var t := smoothstep(0.45, 0.8, trowel[i] / 255.0)
		v[i] = 1.0 - 0.09 * c - 0.03 * t
		h[i] = 0.9 * t + 0.4 * c


## Beton: Wolken, dunklere Wasserflecken, ein paar Poren.
func _concrete(h: PackedFloat32Array, v: PackedFloat32Array) -> void:
	var cloud := _noise(23, 0.007, 4)
	var damp := _noise(29, 0.004, 2)
	var pores := _noise(31, 0.022, 1, N, N, true)
	for i in N * N:
		var c := cloud[i] / 255.0
		var d := smoothstep(0.55, 0.72, damp[i] / 255.0)
		var p := 1.0 - smoothstep(0.03, 0.07, pores[i] / 255.0)
		v[i] = 1.0 - 0.1 * c - 0.04 * d - 0.1 * p
		h[i] = 0.35 * c - 1.2 * p


## Blech: feine Bürstung und einzelne Kratzer.
func _metal(h: PackedFloat32Array, v: PackedFloat32Array) -> void:
	var brush := _noise(37, 0.16, 2, 24, N)
	var cloud := _noise(41, 0.008, 2)
	for i in N * N:
		v[i] = 1.0 - 0.06 * brush[i] / 255.0 - 0.09 * cloud[i] / 255.0
		h[i] = 0.6 * brush[i] / 255.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 43
	for s in 26:
		var p := Vector2(rng.randf() * N, rng.randf() * N)
		var dir := Vector2.from_angle(rng.randf_range(-0.5, 0.5))
		var length := rng.randi_range(20, 90)
		for k in length:
			var q := Vector2i(p + dir * k)
			var i := posmod(q.y, N) * N + posmod(q.x, N)
			var fade := sin(PI * k / length)
			v[i] = minf(1.0, v[i] + 0.09 * fade)
			h[i] -= 0.9 * fade


## Karton: Wellen der Pappe schimmern durch, dazu Fasern.
func _card(h: PackedFloat32Array, v: PackedFloat32Array) -> void:
	var cloud := _noise(47, 0.01, 3)
	var fleck := _noise(53, 0.08, 1, 200, N)
	for i in N * N:
		var wave := 0.5 + 0.5 * sin(TAU * 32.0 * (i % N) / N)
		var f := smoothstep(0.72, 0.86, fleck[i] / 255.0)
		v[i] = 1.0 - 0.05 * wave - 0.1 * cloud[i] / 255.0 - 0.13 * f
		h[i] = 0.5 * wave


## Stoff: grobes Leinengewebe.
func _fabric(h: PackedFloat32Array, v: PackedFloat32Array) -> void:
	var cloud := _noise(59, 0.012, 2)
	const THREADS := 16.0
	for i in N * N:
		var x := THREADS * (i % N) / N
		var y := THREADS * (i / N) / N
		var over := (int(x) + int(y)) % 2 == 0
		var t := sin(PI * fposmod(y if over else x, 1.0))
		v[i] = 0.82 + 0.18 * t - 0.08 * cloud[i] / 255.0
		h[i] = 1.6 * t


## Dachziegel und Fassadenfarbe: Wolken und senkrechte Ablaufspuren vom Regen.
func _tiles(h: PackedFloat32Array, v: PackedFloat32Array) -> void:
	var cloud := _noise(61, 0.008, 3)
	var runs := _noise(67, 0.05, 2, N, 48)
	for i in N * N:
		var r := smoothstep(0.58, 0.85, runs[i] / 255.0)
		v[i] = 1.0 - 0.14 * cloud[i] / 255.0 - 0.1 * r
		h[i] = 0.4 * cloud[i] / 255.0


func _save(id: StringName, h: PackedFloat32Array, v: PackedFloat32Array) -> void:
	var top := 0.0
	for x in v:
		top = maxf(top, x)
	var light := PackedByteArray()
	var bumps := PackedByteArray()
	light.resize(N * N)
	bumps.resize(N * N * 3)
	var sum := 0.0
	for i in N * N:
		var c := clampf(v[i] / top, 0.0, 1.0)
		light[i] = roundi(c * 255.0)
		sum += Color(c, c, c).srgb_to_linear().r
		var x := i % N
		var y := i / N
		var dx := h[y * N + (x + 1) % N] - h[y * N + posmod(x - 1, N)]
		var dy := h[((y + 1) % N) * N + x] - h[posmod(y - 1, N) * N + x]
		var n := Vector3(-dx, dy, 0.5).normalized()
		bumps[i * 3] = roundi((n.x * 0.5 + 0.5) * 255.0)
		bumps[i * 3 + 1] = roundi((n.y * 0.5 + 0.5) * 255.0)
		bumps[i * 3 + 2] = roundi((n.z * 0.5 + 0.5) * 255.0)
	var file := DIR + id
	Image.create_from_data(N, N, false, Image.FORMAT_L8, light).save_png(file + ".png")
	Image.create_from_data(N, N, false, Image.FORMAT_RGB8, bumps).save_png(file + "_n.png")
	_import_settings(file + ".png", false)
	_import_settings(file + "_n.png", true)
	var s := FileAccess.open("res://data/finishes/%s.tres" % id, FileAccess.WRITE)
	s.store_string("""[gd_resource type="Resource" script_class="SurfaceData" load_steps=4 format=3]

[ext_resource type="Script" path="res://core/surface_data.gd" id="1"]
[ext_resource type="Texture2D" path="%s.png" id="2"]
[ext_resource type="Texture2D" path="%s_n.png" id="3"]

[resource]
script = ExtResource("1")
id = &"%s"
albedo = ExtResource("2")
normal = ExtResource("3")
tile_m = %s
bump = %s
mean = %.4f
""" % [file, file, id, KINDS[id][0], KINDS[id][1], sum / (N * N)])
	print("SURFACE %s mittel %.3f" % [id, sum / (N * N)])


## Mipmaps und Kompression für 3D; den Rest der Einstellungen ergänzt der Import.
func _import_settings(png: String, is_normal: bool) -> void:
	if FileAccess.file_exists(png + ".import"):
		return
	var f := FileAccess.open(png + ".import", FileAccess.WRITE)
	f.store_string("[remap]\n\nimporter=\"texture\"\ntype=\"CompressedTexture2D\"\n\n[params]\n\ncompress/mode=2\ncompress/normal_map=%d\nmipmaps/generate=true\ndetect_3d/compress_to=0\n" % (1 if is_normal else 2))
