class_name Street
extends Node3D
## Wohnstraße vor der Garage: Fahrbahn entlang X, Bordstein, Bäume und Büsche.
## Reine Kulisse mit ein paar Kollisionen (Baumstämme), damit der Kombi Platz hat.

const Z := 19.5            ## Mitte der Fahrbahn
const WIDTH := 7.0
const LENGTH := 180.0


func _ready() -> void:
	name = "Strasse"
	add_child(Shapes.at(Shapes.box(Vector3(LENGTH, 0.02, WIDTH), Palette.ROAD, 0.005), Vector3(0, 0.006, Z)))
	# Mittellinie gestrichelt
	var x := -LENGTH * 0.5 + 2.0
	while x < LENGTH * 0.5:
		add_child(Shapes.at(Shapes.box(Vector3(2.0, 0.01, 0.16), Palette.ROAD_LINE, 0.003), Vector3(x, 0.018, Z)))
		x += 4.5
	# Bordsteine als weiche Wülste (nur Optik, damit der Kombi nicht hängen bleibt)
	for s: float in [-1.0, 1.0]:
		add_child(Shapes.at(Shapes.box(Vector3(LENGTH, 0.06, 0.25), Palette.CONCRETE, 0.03), Vector3(0, 0.02, Z + s * (WIDTH * 0.5 + 0.12))))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	# Bäume an beiden Straßenseiten, Lücken für Einfahrt und Händler
	for i in 18:
		var tx := -70.0 + i * 8.5 + rng.randf_range(-1.5, 1.5)
		for s: float in [-1.0, 1.0]:
			var tz := Z + s * (WIDTH * 0.5 + 2.2)
			if absf(tx) < 4.0 and s < 0.0:
				continue   # Einfahrt der Garage
			if tx > 24.0 and tx < 48.0 and s > 0.0:
				continue   # Parkplatz des Händlers
			if tx > Hall.ORIGIN.x - 11.0 and tx < Hall.ORIGIN.x + 11.0 and s < 0.0:
				continue   # Hof der Gewerbehalle
			if rng.randf() < 0.3:
				continue
			_tree(Vector3(tx, 0, tz), rng)
	# Hecke entlang des Grundstücks
	for i in 9:
		var bx := 4.4 + i * 1.3
		add_child(Shapes.at(Shapes.sphere(0.75, Palette.GRASS_DARK), Vector3(bx, 0.45, 5.0 + rng.randf_range(-0.2, 0.2))))


func _tree(pos: Vector3, rng: RandomNumberGenerator) -> void:
	var h := rng.randf_range(2.2, 3.2)
	var body := StaticBody3D.new()
	body.position = pos
	body.collision_layer = 1
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.2
	shape.height = h
	col.shape = shape
	col.position.y = h * 0.5
	body.add_child(col)
	body.add_child(Shapes.at(Shapes.cylinder(0.17, h, Palette.WOOD.darkened(0.2)), Vector3(0, h * 0.5, 0)))
	var green := [Palette.GRASS_DARK, Color("9fd4a8"), Color("b8e0a0")]
	for j in 3:
		var r := rng.randf_range(0.9, 1.3)
		body.add_child(Shapes.at(Shapes.sphere(r, green[j]), Vector3(rng.randf_range(-0.5, 0.5), h + rng.randf_range(0.0, 0.8), rng.randf_range(-0.5, 0.5))))
	add_child(body)
