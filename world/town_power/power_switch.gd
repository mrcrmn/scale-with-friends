class_name PowerSwitch
extends StaticBody3D
## Der große Schalter vor dem Rathaus. Solange die Feier wartet, legt E ihn um (für alle, der Host prüft);
## danach bleibt er als Denkmal stehen, und wer ihn zurücklegen will, bekommt Ärger mit dem Bürgermeister.

const FILE := "town_power.glb"
const HINGE := Vector3(0.0, 1.02, 0.06)
const OPEN := -1.72                            ## Hebel ausgeschaltet: liegt nach vorn (rad um X)
const LAMPS := [Vector3(-0.34, 1.40, 0.13), Vector3(0.34, 1.40, 0.13)]      ## rot, grün
const THROW_S := 0.42
const PLATE_ROOM := 0.46                       ## Platz für die Schrift auf dem Messingschild (m)
const RED := Color("e8483c")
const GREEN := Color("3fd06a")

var world: Node
var on := false
var _lever: Node3D
var _lamps: Array[StandardMaterial3D] = []
var _no := 0


func _init(game_world: Node, switched: bool) -> void:
	world = game_world
	on = switched
	name = "PowerSwitch"
	collision_layer = 1
	collision_mask = 0


func _ready() -> void:
	add_child(ModelShelf.take(FILE, &"tp_switch"))
	_box(Vector3(1.10, 0.82, 0.80), Vector3(0.0, 0.41, 0.0))
	_box(Vector3(0.96, 1.20, 0.14), Vector3(0.0, 1.40, 0.19))
	_box(Vector3(0.44, 0.50, 0.50), Vector3(0.0, 1.10, -0.35))                # damit man auch den Hebel selbst trifft
	_lever = ModelShelf.take(FILE, &"tp_lever")
	_lever.position = HINGE
	_lever.rotation.x = 0.0 if on else OPEN
	add_child(_lever)
	for i in 2:
		var lamp := ModelShelf.take(FILE, &"tp_lamp")
		lamp.position = LAMPS[i]
		var m := Palette.mat(RED if i == 0 else GREEN).duplicate() as StandardMaterial3D
		m.emission_enabled = true
		m.emission = RED if i == 0 else GREEN
		lamp.set_surface_override_material(0, m)
		add_child(lamp)
		_lamps.append(m)
	_light()
	var plate := Shapes.label(tr("MAIN SWITCH\nThe Whole Valley\nDO NOT TURN OFF"), 30, Color("4a3320"))
	plate.outline_size = 0
	plate.double_sided = false
	plate.line_spacing = -4.0
	var longest := 1
	for row in plate.text.split("\n"):
		longest = maxi(longest, row.length())
	plate.pixel_size = minf(0.0024, PLATE_ROOM / (longest * 30 * 0.56))     # auch übersetzt bleibt die Schrift auf dem Schild
	plate.position = Vector3(0.0, 0.46, -0.268)
	plate.rotation.y = PI
	plate.visibility_range_end = 25.0
	add_child(plate)


func _box(size: Vector3, at: Vector3) -> void:
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.position = at
	add_child(col)


func _light() -> void:
	_lamps[0].emission_energy_multiplier = 0.05 if on else 1.4
	_lamps[1].emission_energy_multiplier = 1.4 if on else 0.05


## Umlegen, wie es alle sehen; done meldet den Moment des Kontakts.
func throw(done: Callable) -> void:
	if on:
		return
	on = true
	var t := create_tween()
	t.tween_property(_lever, "rotation:x", OPEN - 0.12, 0.16).set_trans(Tween.TRANS_SINE)
	t.tween_property(_lever, "rotation:x", 0.0, THROW_S).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	t.tween_callback(_light)
	t.tween_callback(done)
	t.tween_property(_lever, "rotation:x", -0.10, 0.07)
	t.tween_property(_lever, "rotation:x", 0.0, 0.10)


func contact() -> Vector3:
	return to_global(Vector3(0.0, 1.75, 0.02))


func interaction_prompt(_blob: Node) -> String:
	return tr("E: Turn the valley off?") if on else tr("E: Throw the big switch")


func interact(_blob: Node) -> void:
	if not on:
		Game.command(AppCommands.town_power(PowerSales.SWITCH))
		return
	var lines := [tr("Please don't. There is a whole valley on this."), tr("Mayor Butterworth is looking at you."),
		tr("It is glued. After the first week it had to be.")]
	world.hud.toast(lines[_no % lines.size()], Palette.ZONE)
	_no += 1
	Sfx.play("ui_deny", null, -4.0)
	var t := create_tween()                     # der Hebel zuckt, mehr nicht
	t.tween_property(_lever, "rotation:x", -0.07, 0.06)
	t.tween_property(_lever, "rotation:x", 0.0, 0.12)
