extends SceneTree
## Schreibt Valley County als Terrain3D-Daten nach world/terrain/data/.
## Aufruf: $GODOT --headless --path . -s tools/build_terrain.gd
## Nach Änderungen an ValleyLayout erneut laufen lassen und die .res-Dateien einchecken.
## Malt auch das Kartenbild der Karten-App neu (assets/map/valley_map.png).

const OUT := "res://world/terrain/data"

var terrain: Terrain3D


func _initialize() -> void:
	var cam := Camera3D.new()
	root.add_child(cam)
	terrain = ValleyTerrain.make(null)
	root.add_child(terrain)
	terrain.set_camera(cam)
	_build.call_deferred()


func _build() -> void:
	var started := Time.get_ticks_msec()
	var layout := ValleyLayout.new()
	var px := int(ValleyLayout.HALF * 2.0 / ValleyLayout.SPACING)
	var heights := Image.create_empty(px, px, false, Image.FORMAT_RF)
	var colors := Image.create_empty(px, px, false, Image.FORMAT_RGBA8)
	var lo := INF
	var hi := -INF
	for iz in px:
		var z := -ValleyLayout.HALF + iz * ValleyLayout.SPACING
		for ix in px:
			var x := -ValleyLayout.HALF + ix * ValleyLayout.SPACING
			var h := layout.height(x, z)
			lo = minf(lo, h)
			hi = maxf(hi, h)
			heights.set_pixel(ix, iz, Color(h, 0, 0, 1))
			# Dieselbe Umrechnung wie bei Laub und Büschen, sonst passen Rasen und Bäume nicht zusammen
			var c := Palette.leaf(layout.color(x, z))
			c.a = 0.5   # Rauheit neutral
			colors.set_pixel(ix, iz, c)
	print("Höhen %.1f bis %.1f m, %d×%d Punkte, %.1f s" % [lo, hi, px, px, (Time.get_ticks_msec() - started) / 1000.0])
	var offset := Vector3(-ValleyLayout.HALF, 0.0, -ValleyLayout.HALF)
	terrain.data.import_images([heights, null, colors], offset, 0.0, 1.0)
	# Löcher an den Tunnelmündern
	var holes := 0
	for p: Dictionary in layout.portals():
		for dx in range(-8, 9):
			for dz in range(-8, 9):
				var at := Vector3(p.pos.x + dx * ValleyLayout.SPACING, 0.0, p.pos.y + dz * ValleyLayout.SPACING)
				if layout.is_hole(at.x, at.z):
					terrain.data.set_control_hole(at, true)
					holes += 1
	print("Löcher: %d Punkte" % holes)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for f in DirAccess.get_files_at(OUT):
		if f.begins_with("terrain3d") and f.ends_with(".res"):
			DirAccess.remove_absolute(OUT.path_join(f))
	terrain.data.save_directory(OUT)
	var probe := [Vector3(0, 0, 0), Vector3(520, 0, 380), Vector3(1000, 0, -300)]
	for p: Vector3 in probe:
		print("  Höhe bei %s: Terrain %.2f, Layout %.2f" % [p, terrain.data.get_height(p), layout.height(p.x, p.z)])
	print("Regionen: %d, gespeichert in %s" % [terrain.data.get_region_count(), OUT])
	MapPainter.bake(layout)
	quit()
