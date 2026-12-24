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
const SHADE := 0.24             ## Stärke der Schummerung
const CONTOUR := 5.0            ## Höhenlinie alle 5 m
const GRAVEL := Color("ecd9b4")
const PLOT := Color("c98f6a")
const PIER := Color("a9764f")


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
			var level := layout.water_level(x, z)
			if h < level and layout.water_weight(x, z) > 0.0:
				c = WATER.lerp(WATER_DEEP, clampf((level - h) / 6.0, 0.0, 1.0))
			else:
				c = _ground(layout, x, z, h)
				# Licht von Nordwesten: Hänge nach NW heller, nach SO dunkler
				var slope := (h00 - h11) / (mpp * 1.414)
				var s := clampf(slope * 1.5, -1.0, 1.0) * SHADE
				c = c.lightened(s) if s > 0.0 else c.darkened(-s)
				if floorf(minf(minf(h00, h10), h01) / CONTOUR) != floorf(maxf(maxf(h00, h10), h01) / CONTOUR):
					c = c.darkened(0.09)
			img.set_pixel(ix, iz, c)
	_trees(img, NaturePlan.new(layout, town))
	_roads(img, layout.roads, mpp)
	_buildings(img, town, mpp)
	_piers(img, layout)
	return img


## Ruhige Flächenfarbe (ohne das Sprenkeln der Geländefarbe), Höhe leicht aufgehellt.
static func _ground(layout: ValleyLayout, x: float, z: float, h: float) -> Color:
	var c := ValleyLayout.GRASS.lerp(ValleyLayout.GRASS_LIGHT, clampf(h / 30.0, 0.0, 0.6))
	c = c.lerp(ValleyLayout.SAND, smoothstep(0.25, 0.75, layout.desert_weight(x, z)))
	c = c.lerp(ValleyLayout.ROCK.lightened(0.1), smoothstep(ValleyLayout.BORDER_HEIGHT * 0.45, ValleyLayout.BORDER_HEIGHT * 0.7, h))
	if layout.water_weight(x, z) > 0.0:
		c = c.lerp(ValleyLayout.SHORE, smoothstep(ValleyLayout.WATER_LEVEL + 1.6, ValleyLayout.WATER_LEVEL + 0.3, h))
	var pave := layout.paving(x, z)
	return c.lerp(Color(pave, 1.0), pave.a * 0.8)


## Bäume als dunkle Tupfer, Steine und Kakteen weglassen (zu klein für die Karte).
static func _trees(img: Image, nature: NaturePlan) -> void:
	for it in nature.items:
		if it.kind not in [&"tree_round", &"tree_pine", &"bush"]:
			continue
		var p := to_uv(Vector2(it.pos.x, it.pos.z)) * img.get_width()
		var col: Color = (it.color as Color).darkened(0.25)
		_disk(img, p, 1.3 if it.kind != &"bush" else 0.8, col)


## Erst alle Ränder, dann die Fahrbahnen; Brücken danach noch einmal, weil sie über den anderen
## Straßen liegen. Schotter ist gelblich, Tunnel sind gestrichelt.
static func _roads(img: Image, net: RoadNetwork, mpp: float) -> void:
	for pass_i in 4:
		for ri in net.roads.size():
			var r: Dictionary = net.roads[ri]
			var radius := maxf(float(r.half) / mpp, 2.0 if r.main else 1.6) + (1.0 if pass_i % 2 == 0 else 0.0)
			var color: Color = ROAD_EDGE if pass_i % 2 == 0 else (GRAVEL if r.surface == RoadNetwork.GRAVEL else ROAD)
			var s := 0.0
			while s < r.length:
				var span := net.span_at(ri, s)
				var draw := span != RoadNetwork.TUNNEL or fposmod(s, 16.0) < 8.0
				if pass_i > 1:
					draw = span == RoadNetwork.BRIDGE
				if draw:
					_disk(img, to_uv(net.point_at(ri, s)) * img.get_width(), radius, color)
				s += mpp * 0.5


## Grundflächen aller Gebäude in Weltkoordinaten (x/z), auch für das Navi im Van.
static func house_rects(town: TownPlan) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for lot in town.lots:
		if lot.kind in TownPlan.LOOSE or lot.kind == &"solar_field":
			continue
		rects.append(TownPlan.footprint(lot))
	for r in TownPlan.RESERVED:
		if r not in TownPlan.STATION_GROUNDS and r != TownPlan.CURLING_LOT and r != TownPlan.STACK_LOT:
			rects.append(r)
	rects.append(TownPlan.CURLING_ROOF)
	rects.append_array(PowerStationPlan.buildings())
	return rects


static func _buildings(img: Image, town: TownPlan, mpp: float) -> void:
	for p in TownPlan.PLOTS:
		_outline(img, TownPlan.plot_rect(p))
	for r in house_rects(town):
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


## Bootsstege: alles Begehbare der Anlegestellen als Holzstrich, mindestens ein Bildpunkt breit.
static func _piers(img: Image, layout: ValleyLayout) -> void:
	for d in HarborPlan.docks(layout.height):
		for s: Array in d.solids:
			var size: Vector3 = s[1]
			if maxf(size.x, size.z) < 2.5 or minf(size.x, size.z) < 0.9 or size.y > 1.2:
				continue
			var steps := int(maxf(size.x, size.z) * 2.0)
			for k in steps + 1:
				var p: Vector3 = (s[0] as Transform3D) * Vector3(0, 0, lerpf(-0.5, 0.5, float(k) / steps) * size.z)
				_disk(img, to_uv(Vector2(p.x, p.z)) * img.get_width(), 0.8, PIER)


## Bauplatz: gestrichelter Umriss.
static func _outline(img: Image, r: Rect2) -> void:
	var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for i in 4:
		var a: Vector2 = to_uv(corners[i]) * img.get_width()
		var b: Vector2 = to_uv(corners[(i + 1) % 4]) * img.get_width()
		var n := int(a.distance_to(b))
		for k in n:
			if k % 5 < 3:
				_disk(img, a.lerp(b, float(k) / n), 0.8, PLOT)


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
