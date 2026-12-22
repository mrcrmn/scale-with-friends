class_name ReactorPost
extends Area3D
## Platz beim Hochfahren: das Pult (0) oder eines der vier Ventile (1–4). E nimmt ihn ein, alles Weitere
## regelt ReactorSync. Die Fläche hält niemanden auf.

var sync: Node
var seat := 0


func _init(owner_sync: Node, index: int) -> void:
	sync = owner_sync
	seat = index
	name = "Platz%d" % index
	collision_layer = 1
	collision_mask = 0
	monitoring = false
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.4, 1.3, 0.9) if seat == StartupLogic.DESK else Vector3(1.3, 1.3, 0.5)
	col.shape = shape
	# Pult: vor dem Standplatz (−Z), Ventil: um das Handrad
	col.position = Vector3(0.0, 1.0, -0.55) if seat == StartupLogic.DESK else Vector3.ZERO
	add_child(col)
	if seat != StartupLogic.DESK and not Args.is_headless():
		_number()


## Emailleschild mit der Nummer über dem Ventil, in der Farbe der Tasten am Pult
func _number() -> void:
	var at := Vector3(0.0, 1.58, -0.27)
	var rim := Shapes.cylinder(0.21, 0.03, Color("2b2a31"))
	var face := Shapes.cylinder(0.185, 0.035, ReactorDials.VALVE_COLORS[seat - 1])
	for p: MeshInstance3D in [rim, face]:
		p.visibility_range_end = 40.0
		add_child(Shapes.at(p, at, Vector3(PI * 0.5, 0.0, 0.0)))
	var l := Shapes.label(str(seat), 96, Color("2b2a31"))
	l.font = UiKit.font(&"title")
	l.outline_size = 0
	l.double_sided = false
	l.pixel_size = 0.0026
	l.position = at + Vector3(0.0, 0.0, 0.022)
	l.visibility_range_end = 30.0
	add_child(l)


func interaction_prompt(blob: Node) -> String:
	return sync.prompt(seat, blob)


func interact(blob: Node) -> void:
	sync.ask_seat(seat, blob)
