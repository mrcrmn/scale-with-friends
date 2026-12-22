extends SceneTree
## Rechnet die Rauschbilder für den Boden (paved.gdshader, terrain.gdshader, marks.gdshader) und legt
## sie als Texturen mit Zwischenstufen nach assets/ground/. Alle Bilder kacheln nahtlos.
## Aufruf: $GODOT --headless --path . -s tools/build_ground_textures.gd
##
## noise:  R weiche Flecken, G feine Körnung, B Abstand zum nächsten Riss, A zweite Flecken
## stones: R/G Neigung, B Wölbung, A Zufallswert je Korn
## litter: R Zufallswert je Blatt, G Helligkeit im Blatt, B Rang (Blatt liegt da, wenn der Anteil
##         an Laub größer ist; 1 = keins), A Grasstriche

const OUT := "res://assets/ground"
const N := 512

var _rng := RandomNumberGenerator.new()


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_save("noise", _noise())
	_save("stones", _stones())
	_save("litter", _litter())
	quit()


func _save(name: String, img: Image) -> void:
	img.generate_mipmaps()
	var path := "%s/%s.res" % [OUT, name]
	var err := ResourceSaver.save(ImageTexture.create_from_image(img), path, ResourceSaver.FLAG_COMPRESS)
	print("%s: %s" % [path, error_string(err)])


static func _bytes(planes: Array[PackedFloat32Array]) -> Image:
	var data := PackedByteArray()
	data.resize(N * N * 4)
	for i in N * N:
		for k in 4:
			data[i * 4 + k] = clampi(roundi(planes[k][i] * 255.0), 0, 255)
	return Image.create_from_data(N, N, false, Image.FORMAT_RGBA8, data)


# --- Rauschen -----------------------------------------------------------------------------

## Gradientenrauschen, das nach period Zellen von vorn beginnt; auf 0–1 gestreckt.
func _fbm(period: int, octaves: int, seed_value: int, gain := 0.5) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(N * N)
	var amp := 1.0
	for o in octaves:
		var p := period << o
		_rng.seed = seed_value + o * 101
		var grad := PackedVector2Array()
		for i in p * p:
			grad.append(Vector2.from_angle(_rng.randf() * TAU))
		for y in N:
			var fy := float(y) * p / N
			var iy := int(fy)
			var ty := fy - iy
			var wy := ty * ty * ty * (ty * (ty * 6.0 - 15.0) + 10.0)
			var y1 := (iy + 1) % p
			for x in N:
				var fx := float(x) * p / N
				var ix := int(fx)
				var tx := fx - ix
				var wx := tx * tx * tx * (tx * (tx * 6.0 - 15.0) + 10.0)
				var x1 := (ix + 1) % p
				var a := grad[iy * p + ix].dot(Vector2(tx, ty))
				var b := grad[iy * p + x1].dot(Vector2(tx - 1.0, ty))
				var c := grad[y1 * p + ix].dot(Vector2(tx, ty - 1.0))
				var d := grad[y1 * p + x1].dot(Vector2(tx - 1.0, ty - 1.0))
				out[y * N + x] += amp * lerpf(lerpf(a, b, wx), lerpf(c, d, wx), wy)
		amp *= gain
	return _stretch(out)


## Auf 0–1 bringen, Mitte 0,5; Ausreißer (0,5 % je Seite) werden gekappt.
static func _stretch(v: PackedFloat32Array) -> PackedFloat32Array:
	var sorted := v.duplicate()
	sorted.sort()
	var lo := sorted[int(v.size() * 0.005)]
	var hi := sorted[int(v.size() * 0.995)]
	for i in v.size():
		v[i] = clampf((v[i] - lo) / (hi - lo), 0.0, 1.0)
	return v


## Zellen mit zufällig versetzten Kernen: je Bildpunkt Abstand zum Rand, Richtung zum Kern, Nummer.
func _cells(count: int, seed_value: int, warp := 0.0) -> Dictionary:
	_rng.seed = seed_value
	var core := PackedVector2Array()
	var id := PackedFloat32Array()
	for i in count * count:
		core.append(Vector2(_rng.randf_range(0.1, 0.9), _rng.randf_range(0.1, 0.9)))
		id.append(_rng.randf())
	var bend := _fbm(9, 3, seed_value + 7) if warp > 0.0 else PackedFloat32Array()
	var edge := PackedFloat32Array()
	var tone := PackedFloat32Array()
	var to_core := PackedVector2Array()
	for y in N:
		for x in N:
			var p := Vector2(x, y) * count / N
			if warp > 0.0:
				p += Vector2(bend[y * N + x] - 0.5, bend[((y + 171) % N) * N + (x + 89) % N] - 0.5) * warp
			var c := Vector2i(p.floor())
			var best := INF
			var second := INF
			var near := Vector2.ZERO
			var next := Vector2.ZERO
			var who := 0
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var k := posmod(c.y + dy, count) * count + posmod(c.x + dx, count)
					var d := Vector2(c.x + dx, c.y + dy) + core[k] - p
					var l := d.length_squared()
					if l < best:
						second = best
						next = near
						best = l
						near = d
						who = k
					elif l < second:
						second = l
						next = d
			edge.append((near + next).dot((next - near).normalized()) * 0.5)
			tone.append(id[who])
			to_core.append(near)
	return {"edge": edge, "id": tone, "core": to_core}


func _noise() -> Image:
	var cracks := _cells(7, 31, 0.55)
	var gap := PackedFloat32Array()
	for v: float in cracks.edge:
		gap.append(minf(v * 2.5, 1.0))
	return _bytes([_fbm(4, 5, 1), _fbm(40, 3, 2, 0.7), gap, _fbm(7, 4, 3)])


func _stones() -> Image:
	var cells := _cells(56, 5)
	var planes: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array(), cells.id]
	for i in N * N:
		var dome := smoothstep(0.0, 0.3, float(cells.edge[i]))
		var lean: Vector2 = -cells.core[i] * (1.0 - 0.4 * dome)
		planes[0].append(0.5 + lean.x * 0.7)
		planes[1].append(0.5 + lean.y * 0.7)
		planes[2].append(dome)
	return _bytes(planes)


# --- Laub und Gras --------------------------------------------------------------------------

func _litter() -> Image:
	var planes: Array[PackedFloat32Array] = []
	for fill: float in [0.0, 0.5, 1.0, 0.0]:
		var plane := PackedFloat32Array()
		plane.resize(N * N)
		plane.fill(fill)
		planes.append(plane)
	# Laub: hoher Rang zuerst, damit häufige Blätter obenauf liegen
	_rng.seed = 12
	const LEAVES := 420
	for i in LEAVES:
		var rank := 0.95 * (1.0 - float(i) / LEAVES) + 0.03
		_leaf(planes, Vector2(_rng.randf(), _rng.randf()) * N, _rng.randf() * TAU, _rng.randf_range(8.0, 14.0), _rng.randf(), rank)
	# Gras: viele kurze, schmale Striche übereinander, die jüngsten am hellsten
	var grass := planes[3]
	grass.fill(0.42)
	for i in 9000:
		_stroke(grass, Vector2(_rng.randf(), _rng.randf()) * N, -PI * 0.5 + _rng.randfn(0.0, 0.5), _rng.randf_range(9.0, 24.0), _rng.randf_range(0.12, 0.9))
	planes[3] = _stretch(grass)
	return _bytes(planes)


func _leaf(planes: Array[PackedFloat32Array], mid: Vector2, turn: float, size: float, tone: float, rank: float) -> void:
	var u := Vector2.from_angle(turn)
	var v := Vector2(-u.y, u.x)
	var r := ceili(size)
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var d := Vector2(dx, dy)
			var a := d.dot(u) / size
			var b := d.dot(v) / size
			if absf(a) >= 1.0:
				continue
			# Blattform: vorn spitz, hinten rund; Mittelrippe hell, eine Hälfte im Schatten
			var wide := 0.46 * sqrt(1.0 - a * a) * (1.0 - 0.35 * a)
			if absf(b) > wide:
				continue
			var k := posmod(int(mid.y) + dy, N) * N + posmod(int(mid.x) + dx, N)
			planes[0][k] = tone
			planes[1][k] = 0.95 if absf(b) < 0.05 else (0.68 if b > 0.0 else 0.45)
			planes[2][k] = rank


func _stroke(plane: PackedFloat32Array, from: Vector2, turn: float, length: float, tone: float) -> void:
	var dir := Vector2.from_angle(turn)
	var side := Vector2(-dir.y, dir.x)
	for i in int(length):
		var t := i / length
		var p := from + dir * i + side * (t * t * 3.0)
		var w := 1.3 * (1.0 - t)
		for k in range(-1, 2):
			if absf(k) > w:
				continue
			var q := p + side * k
			var at := posmod(int(q.y), N) * N + posmod(int(q.x), N)
			plane[at] = lerpf(plane[at], tone * (0.6 + 0.4 * t), 0.75)
