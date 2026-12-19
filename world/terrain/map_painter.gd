class_name MapPainter
extends RefCounted
## Kartenbild von Valley County für die Karten-App: Gelände mit Schummerung, Wasser, Straßen
## und Gebäude von oben. Wird mit dem Gelände gebacken (tools/build_terrain.gd), weil eine
## Million Höhenabfragen zu lange für den Spielstart dauern.

const SIZE := 1024
const PATH := "res://assets/map/valley_map.png"
const WATER := Color("a8d8ea")
const WATER_DEEP := Color("86c3dd")
const ROAD := Color("fbf8f2")
const ROAD_EDGE := Color("a9a3bd")
const BUILDING := Color("cfc3dc")
const BUILDING_EDGE := Color("8f84a6")
const SHADE := 0.18             ## Stärke der Schummerung


## Weltpunkt (x, z) → Bildkoordinate 0..1.
static func to_uv(p: Vector2) -> Vector2:
	return (p + Vector2.ONE * ValleyLayout.HALF) / (ValleyLayout.HALF * 2.0)


static func from_uv(uv: Vector2) -> Vector2:
	return uv * ValleyLayout.HALF * 2.0 - Vector2.ONE * ValleyLayout.HALF


static func paint(layout: ValleyLayout, town: TownPlan, size := SIZE) -> Image:
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGB8)
	var mpp := ValleyLayout.HALF * 2.0 / size
	# Höhen an den Pixelecken für die Schummerung
	var n := size + 1
	var hs := PackedFloat32Array()
	hs.resize(n * n)
	for iz in n:
		for ix in n:
			hs[iz * n + ix] = layout.height(-ValleyLayout.HALF + ix * mpp, -ValleyLayout.HALF + iz * mpp)
	for iz in size:
		for ix in size:
			var x := -ValleyLayout.HALF + (ix + 0.5) * mpp
			var z := -ValleyLayout.HALF + (iz + 0.5) * mpp
			var h00 := hs[iz * n + ix]
			var h10 := hs[iz * n + ix + 1]
			var h01 := hs[(iz + 1) * n + ix]
			var h11 := hs[(iz + 1) * n + ix + 1]
			var h := (h00 + h10 + h01 + h11) * 0.25
			var c: Color
			if h < ValleyLayout.WATER_LEVEL and layout.water_weight(x, z) > 0.0:
				c = WATER.lerp(WATER_DEEP, clampf((ValleyLayout.WATER_LEVEL - h) / 6.0, 0.0, 1.0))
			else:
				c = _ground(layout, x, z, h)
				# Licht von Nordwesten: Hänge nach NW heller, nach SO dunkler
				var slope := (h00 - h11) / (mpp * 1.414)
				var s := clampf(slope * 1.5, -1.0, 1.0) * SHADE
				c = c.lightened(s) if s > 0.0 else c.darkened(-s)
			img.set_pixel(ix, iz, c)
	_trees(img, NaturePlan.new(layout, town))
	_roads(img, layout.roads, mpp)
	_buildings(img, town, mpp)
	return img


## Ruhige Flächenfarbe (ohne das Sprenkeln der Geländefarbe), Höhe leicht aufgehellt.
static func _ground(layout: ValleyLayout, x: float, z: float, h: float) -> Color:
	var c := ValleyLayout.GRASS.lerp(ValleyLayout.GRASS_LIGHT, clampf(h / 30.0, 0.0, 0.6))
	c = c.lerp(ValleyLayout.SAND, smoothstep(0.25, 0.75, layout.desert_weight(x, z)))
	c = c.lerp(ValleyLayout.ROCK.lightened(0.1), smoothstep(ValleyLayout.BORDER_HEIGHT * 0.45, ValleyLayout.BORDER_HEIGHT * 0.7, h))
	if layout.water_weight(x, z) > 0.0:
		c = c.lerp(ValleyLayout.SHORE, smoothstep(ValleyLayout.WATER_LEVEL + 1.6, ValleyLayout.WATER_LEVEL + 0.3, h))
	if layout.flat_at(x, z) in [&"gewerbegebiet", &"industrie", &"hafen"]:
		c = c.lerp(BUILDING.lightened(0.4), 0.45)
	return c


## Bäume als dunkle Tupfer, Steine und Kakteen weglassen (zu klein für die Karte).
static func _trees(img: Image, nature: NaturePlan) -> void:
	for it in nature.items:
		if it.kind not in [&"tree_round", &"tree_pine", &"bush"]:
			continue
		var p := to_uv(Vector2(it.pos.x, it.pos.z)) * img.get_width()
		var col: Color = (it.color as Color).darkened(0.25)
		_disk(img, p, 1.3 if it.kind != &"bush" else 0.8, col)


static func _roads(img: Image, net: RoadNetwork, mpp: float) -> void:
	for pass_i in 2:
		for r: Dictionary in net.roads:
			var radius := maxf(float(r.half) / mpp, 2.0) + (1.0 if pass_i == 0 else 0.0)
			var color := ROAD_EDGE if pass_i == 0 else ROAD
			var line: PackedVector2Array = r.line
			for i in line.size() - 1:
				var a := line[i]
				var b := line[i + 1]
				var steps := maxi(int(a.distance_to(b) / (mpp * 0.5)), 1)
				for k in steps + 1:
					_disk(img, to_uv(a.lerp(b, float(k) / steps)) * img.get_width(), radius, color)


static func _buildings(img: Image, town: TownPlan, mpp: float) -> void:
	var rects: Array[Rect2] = []
	for lot in town.lots:
		if lot.kind in TownPlan.LOOSE:
			continue
		rects.append(TownPlan.footprint(lot))
	rects.append_array(TownPlan.RESERVED)
	for r in rects:
		var a := to_uv(r.position) * img.get_width()
		var b := to_uv(r.end) * img.get_width()
		var x0 := clampi(floori(a.x), 0, img.get_width() - 1)
		var x1 := clampi(ceili(b.x), 0, img.get_width() - 1)
		var y0 := clampi(floori(a.y), 0, img.get_height() - 1)
		var y1 := clampi(ceili(b.y), 0, img.get_height() - 1)
		for y in range(y0, y1 + 1):
			for x in range(x0, x1 + 1):
				var edge := x == x0 or x == x1 or y == y0 or y == y1
				img.set_pixel(x, y, BUILDING_EDGE if edge else BUILDING)


static func _disk(img: Image, c: Vector2, radius: float, color: Color) -> void:
	var r := ceili(radius)
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			if dx * dx + dy * dy > radius * radius:
				continue
			var x := int(c.x) + dx
			var y := int(c.y) + dy
			if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
				img.set_pixel(x, y, color)


## Malt das Kartenbild in voller Größe und speichert es (aus tools/build_terrain.gd und build_map.gd).
static func bake(layout: ValleyLayout) -> void:
	var started := Time.get_ticks_msec()
	var img := paint(layout, TownPlan.new(layout))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PATH.get_base_dir()))
	img.save_png(PATH)
	print("Karte %d×%d in %.1f s nach %s" % [SIZE, SIZE, (Time.get_ticks_msec() - started) / 1000.0, PATH])
