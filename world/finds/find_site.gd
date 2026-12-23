class_name FindSite
extends FindSpot
## Eine Grabstelle: Schild, rotes X, Loch und Kiste. Das Gelände lässt sich nicht ausheben, deshalb wächst
## ein Erdwall um eine dunkle Mitte, und die Kiste schiebt sich darin nach oben.

const DEEP := -0.44            ## Kiste vor dem ersten Schimmer (m unter dem Boden)
const UP := -0.05              ## … und freigelegt
const PEEK := 0.55             ## ab diesem Anteil der Stiche schaut sie heraus
const SOIL: Array[Color] = [Color("7a5a44"), Color("5f4433"), Color("8d6c50")]
const REACH := 2.4             ## m bis zur Mitte, so weit reicht die Schaufel
## Was Carl in den Deckel geschrieben hat
const LID := {
	&"tree": "IOU one graphics card.\nMarket will recover.\n– Carl",
	&"lake": "Cold storage. Finally.\nOne for each partner.\n– Carl",
	&"hill": "For when the chart dips.\nBreathe in. HODL.\n– Carl",
}

var _hole: Node3D
var _heap: Node3D
var _cross: Node3D
var _chest: Node3D
var _lid: Node3D
var _post: Node3D
var _note: Label3D
var _solid: CollisionShape3D
var _pop := Jiggle.new(240.0, 11.0)     ## Wackeln nach einem Stich
var _grow := 0.0                        ## gezeigter Fortschritt, läuft dem Stand nach
var _open := 0.0


func _ready() -> void:
	_build()
	_grow = share()
	_open = 1.0 if taken else 0.0
	_pose()


func interaction_prompt(blob: Node) -> String:
	if taken or blob.get("carried"):
		return ""
	if done():
		return tr("E: Open the box")
	var inv: Inventory = blob.inventory
	if inv.best_tool(&"shovel", true):
		return tr("Hold LMB: Dig") if stage == 0 else tr("Hold LMB: Dig (%d %%)") % roundi(share() * 100.0)
	return tr("Select the shovel to dig") if inv.has_tool(&"shovel") else tr("X marks the spot. You'll need a shovel.")


## Carls Zettel am Schild. Ändert sich, wenn woanders etwas gefunden wurde.
func set_note(text: String) -> void:
	if _note:
		_note.free()
	_note = print_on(_post, "note", wrapped(text), Palette.INK)


func show_stage(n: int, from: Blob = null) -> void:
	var before := stage
	stage = n
	if from == null or n <= before:
		_grow = share()
		_pose()
		return
	_pop.kick(Vector3(0, 2.6, 0))
	if done():
		_reveal()


func show_taken(finder: Blob) -> void:
	taken = true
	stage = FindLog.steps(id)
	_solid.set_deferred("disabled", true)
	if finder == null:
		_open = 1.0
		_grow = 1.0
		_pose()
		return
	Sfx.play("crate_open", global_position, 0.0, 0.85)
	Sfx.play("squeak", global_position, -10.0, 0.6)
	var card := _loot_visual()
	add_child(card)
	card.position = _chest.transform * _point(_chest, "slot")
	launch(card, Vector3.UP * 0.75, finder)


## Die Schaufel trifft Holz: Kiste liegt frei.
func _reveal() -> void:
	Sfx.play("thud", global_position, 2.0, 1.25)
	Sfx.play("sparkle", global_position, -5.0)
	if Fx._on():
		Fx.stage.burst(FxParticles.Form.STAR, 12, global_position + Vector3.UP * 0.35, {"colors": Fx.GOLD, "dir": Vector3.UP, "spread": 0.55,
			"speed": Vector2(1.6, 3.4), "gravity": 5.0, "life": Vector2(0.7, 1.2), "size": Vector2(0.08, 0.15), "ground": global_position.y})
		Fx.stage.word(tr("CLONK!"), global_position + Vector3.UP * 0.9, UiKit.BUTTER, 0.22)
		Fx.stage.shake(0.18, global_position)


func _live(dt: float) -> void:
	var want := 1.0 if taken else 0.0
	if absf(_grow - share()) < 0.001 and absf(_open - want) < 0.001 and _pop.value.length() < 0.001 and _pop.speed.length() < 0.01:
		return
	_grow = lerpf(_grow, share(), 1.0 - exp(-9.0 * dt))
	_open = move_toward(_open, want, dt * 2.2)
	_pop.step(dt)
	_pose()


# --- Aufbau ---------------------------------------------------------------------------------------

func _build() -> void:
	_hole = _take(&"loch")
	_heap = _take(&"erdhaufen")
	_cross = _take(&"kreuz")
	_chest = _take(&"kiste")
	_lid = _chest.get_node("KisteDeckel")
	print_on(_chest, "front", tr("PROPERTY OF C."), Color("4a2f22"))
	print_on(_lid, "note", tr(LID[id]), Palette.INK, Vector3.DOWN, Vector3.FORWARD)
	var post := _take(&"grabschild")
	post.position = _ground(Vector2(1.05, 0.55))
	post.rotation.y = 0.28
	print_on(post, "head", tr("DIG HERE"), Color("b03a2e"))
	print_on(post, "line", tr("(or don't)"), Palette.INK)
	_post = post
	set_note(world.finds.note_after(id))
	# Boden zum Anvisieren und die Kiste, an der man hängen bleibt
	var area := Area3D.new()
	area.collision_layer = SolidBuilder.LAYER
	area.collision_mask = 0
	area.monitoring = false
	var pad := CollisionShape3D.new()
	var flat := CylinderShape3D.new()
	flat.radius = 0.95
	flat.height = 0.5
	pad.shape = flat
	pad.position.y = 0.05
	area.add_child(pad)
	add_child(area)
	var body := _body()
	_solid = _box(body, Vector3(0.68, 0.34, 0.44), Transform3D(Basis(Vector3.UP, 0.35), Vector3(0, 0.13, 0)))
	_box(body, Vector3(0.12, 1.5, 0.12), Transform3D(Basis(), post.position + Vector3.UP * 0.75))
	add_child(body)


func _pose() -> void:
	var g := _grow
	var bump := _pop.value.y * 0.10
	var size := maxf(lerpf(0.30, 1.0, sqrt(g)), 0.01)
	_hole.visible = g > 0.001
	_heap.visible = g > 0.001
	_hole.scale = Vector3(size, maxf(lerpf(0.45, 1.0, g) * (1.0 + bump), 0.01), size)
	_heap.scale = Vector3.ONE * maxf(lerpf(0.25, 1.0, g) * (1.0 + bump), 0.01)
	_heap.position = _ground(Vector2(-1.18, 0.28))
	# Das X liegt erst über der Stelle und landet mit dem ersten Stich daneben
	var aside := smoothstep(0.0, 1.0 / FindLog.STABS, g)
	_cross.transform = Transform3D(Basis.from_euler(Vector3(0.10 * aside, 0.5 * aside, -0.12 * aside)),
		Vector3(0, 0.012, 0).lerp(_ground(Vector2(0.35, -1.25)) + Vector3.UP * 0.05, aside) + Vector3.UP * sin(aside * PI) * 0.5)
	var out := smoothstep(PEEK, 1.0, g)
	_chest.visible = g > PEEK * 0.9
	_chest.transform = Transform3D(Basis.from_euler(Vector3(0.10, 0.35, -0.07)), Vector3(0, lerpf(DEEP, UP, out) + _pop.value.y * 0.02 * out, 0))
	_solid.disabled = not done() or taken
	_lid.rotation.x = ease(_open, 0.45) * 1.95
