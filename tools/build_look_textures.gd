extends SceneTree
## Zeichnet die nahtlosen Muster der Looks nach assets/textures/looks/ (nach Änderungen neu ausführen und
## einchecken): $GODOT --headless --path . -s tools/build_look_textures.gd
##
## clay.png: Knete. RG = Neigung der Oberfläche (Mulden, Daumenabdrücke), B = Höhe.
## brush.png: Farbe. R = Pinselstriche, G = Ton je Strich, B = Papierkorn.

const SIZE := 512
const OUT := "res://assets/textures/looks/"


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_clay().save_png(OUT + "clay.png")
	_brush().save_png(OUT + "brush.png")
	print("Muster geschrieben: ", OUT)
	quit()


func _noise(type: int, frequency: float, octaves: int, noise_seed: int) -> Image:
	var n := FastNoiseLite.new()
	n.noise_type = type as FastNoiseLite.NoiseType
	n.frequency = frequency
	n.fractal_octaves = octaves
	n.seed = noise_seed
	return n.get_seamless_image(SIZE, SIZE, false, false, 0.25, true)


func _clay() -> Image:
	var lumps := _noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.012, 2, 3)
	var bend := _noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.018, 1, 8)
	var grain := _noise(FastNoiseLite.TYPE_SIMPLEX, 0.09, 2, 11)
	var height := PackedFloat32Array()
	height.resize(SIZE * SIZE)
	for i in height.size():
		var p := Vector2i(i % SIZE, i / SIZE)
		height[i] = lumps.get_pixelv(p).r * 7.0 + grain.get_pixelv(p).r * 0.5
	# Daumenabdrücke: flache Mulden mit gebogenen Rillen, gleichmäßig verteilt
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	for k in 9:
		var c := Vector2((k % 3 + rng.randf_range(0.2, 0.8)) * SIZE / 3.0, (k / 3 + rng.randf_range(0.2, 0.8)) * SIZE / 3.0)
		var r := rng.randf_range(44.0, 62.0)
		var turn := rng.randf() * PI
		var core := Vector2(rng.randf_range(-0.2, 0.2), 0.35) * r   # Mitte der Rillen liegt nicht in der Mitte
		for y in range(-70, 71):
			for x in range(-70, 71):
				var q := Vector2(x, y).rotated(turn) * Vector2(1.25, 1.0)
				var d := q.length() / r
				if d >= 1.0:
					continue
				var at := Vector2i(posmod(int(c.x) + x, SIZE), posmod(int(c.y) + y, SIZE))
				var wobble := bend.get_pixelv(at).r * 26.0
				var ridge := sin(((q - core) * Vector2(1.0, 0.72)).length() * TAU / 8.5 + wobble * 0.35)
				var soft := smoothstep(0.0, 0.45, 1.0 - d)
				height[at.y * SIZE + at.x] += -1.3 * soft + ridge * 0.42 * soft
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	for y in SIZE:
		for x in SIZE:
			var dx := height[y * SIZE + (x + 1) % SIZE] - height[y * SIZE + posmod(x - 1, SIZE)]
			var dy := height[((y + 1) % SIZE) * SIZE + x] - height[posmod(y - 1, SIZE) * SIZE + x]
			img.set_pixel(x, y, Color(0.5 + dx * 0.35, 0.5 + dy * 0.35, clampf(height[y * SIZE + x] / 8.0, 0.0, 1.0)))
	return img


## Viele kurze, leicht gebogene Striche übereinander: Jeder bringt einen eigenen Ton und Borsten mit.
func _brush() -> Image:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	img.fill(Color(0.5, 0.5, 0.5))
	var paper := _noise(FastNoiseLite.TYPE_SIMPLEX, 0.16, 3, 5)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var bristle := PackedFloat32Array()
	for i in 256:
		bristle.append(rng.randf())
	for k in 620:
		var c := Vector2(rng.randf(), rng.randf()) * SIZE
		var turn := rng.randfn(0.0, 0.32)
		var long := rng.randf_range(48.0, 110.0)
		var wide := rng.randf_range(9.0, 19.0)
		var curve := rng.randf_range(-0.0035, 0.0035)
		var tone := rng.randf()
		var shift := rng.randi() % 200
		var reach := int(long + wide)
		for y in range(-reach, reach + 1):
			for x in range(-reach, reach + 1):
				var q := Vector2(x, y).rotated(-turn)
				q.y += curve * q.x * q.x
				if absf(q.y) > wide or absf(q.x) > long:
					continue
				var hair := lerpf(bristle[shift + int((q.y + wide) * 1.1)], bristle[shift + 1 + int((q.y + wide) * 1.1)], fposmod((q.y + wide) * 1.1, 1.0))
				var tip := long * (0.72 + 0.28 * hair)               # Borsten enden verschieden weit
				if absf(q.x) > tip:
					continue
				var at := Vector2i(posmod(int(c.x) + x, SIZE), posmod(int(c.y) + y, SIZE))
				var cover := minf(minf(wide - absf(q.y), 2.0) / 2.0, minf(tip - absf(q.x), 3.0) / 3.0) * 0.92
				var ridge := smoothstep(wide * 0.62, wide * 0.95, absf(q.y))   # am Rand sammelt sich Farbe
				var old := img.get_pixelv(at)
				var stroke := clampf(tone * 0.62 + hair * 0.26 + ridge * 0.12, 0.0, 1.0)
				img.set_pixelv(at, Color(lerpf(old.r, stroke, cover), lerpf(old.g, tone, cover), 0.5))
	for y in SIZE:
		for x in SIZE:
			var o := img.get_pixel(x, y)
			img.set_pixel(x, y, Color(o.r, o.g, paper.get_pixel(x, y).r))
	return img
