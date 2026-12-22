class_name MopHand
extends Node
## Fensterwischer des eigenen Blobs: Wer LMB hält und auf ein verstaubtes Paneel schaut, schrubbt den Tisch
## vor sich; geht man dabei die Reihe entlang, folgt einer auf den anderen. Führt die Hand in der Ich-Ansicht
## so, dass der Wischer wirklich auf dem Glas liegt.

const ITEM := &"mop"
const TABLE_S := 0.32            ## so lange schrubbt man an einem ganz verstaubten Tisch
const DUSTY := 0.04              ## darunter gilt ein Tisch als blank
const HEAD := Vector3(0, 0.495, -0.076)      ## Wischfläche im Modell (Unterteil „Slide“ eingeschoben)
const GRIP_Y := -0.23            ## hier greift die Hand (wie in data/grips/mop.tres)
const HAND := Vector3(0.23, -0.27, -0.42)    ## Hand in Kamerakoordinaten
const SLIDE_MAX := 0.62          ## so weit fährt der Teleskopstiel aus
const SWING := 0.42              ## m, die der Wischer dabei auf und ab fährt
const COMBO_S := 2.5             ## Pause, nach der die Tonleiter wieder unten beginnt

var park: RenewablesWorld
## Prüfläufe drücken hier statt auf der Maus
var bot_use := false

var _left := 0.0                 ## Rest am laufenden Tisch
var _key := Vector2i(-1, -1)
var _work := 0.0
var _scrub := 0.0
var _time := 0.0
var _puff := 0.0
var _combo := Combo.new(COMBO_S, 12)
var _pose := Transform3D()
var _slide := 0.0
var _await := false              ## Wischer ist bestellt und soll gleich in die Hand


func _init(p: RenewablesWorld) -> void:
	park = p
	name = "Wischer"
	process_priority = 1             # nach der Kamera (Blob), vor dem Viewmodel


static func holds_mop(blob: Blob) -> bool:
	if blob == null or not is_instance_valid(blob):
		return false
	var it := blob.inventory.selected_item()
	return it != null and it.data.id == ITEM


## Wischer in der Tasche auswählen; false, wenn keiner da ist
func select_mop() -> bool:
	var bar: Array = park.world.local_blob.inventory.hotbar
	for i in bar.size():
		var it: ItemInstance = bar[i]
		if it and it.data.id == ITEM:
			park.world.local_blob.inventory.select(i)
			return true
	return false


## Der Host reicht gleich einen Wischer herüber.
func expect_mop() -> void:
	_await = true


func _process(delta: float) -> void:
	var blob: Blob = park.world.local_blob
	if blob == null or blob.viewmodel == null:
		return
	_time += delta
	if _await and select_mop():
		_await = false
	var row := blob.focus as SolarRow if is_instance_valid(blob.focus) else null
	var ready := holds_mop(blob) and blob.carried == null and blob.vehicle == null and not blob.is_ragdoll() and not blob.phone_open
	var down := bot_use or (blob.input_enabled and Input.is_action_pressed("use") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
	var works := ready and down and row != null and SolarFarm.source() != null and row.seen_from(blob.camera.global_position)
	if works:
		_wipe(row, blob.focus_point, delta)
		_reach(blob, row, delta)
	else:
		_key = Vector2i(-1, -1)
		if _work > 0.0:
			_work = move_toward(_work, 0.0, delta / 0.2)
			_slide = move_toward(_slide, 0.0, delta * 3.0)
			_show(blob)


func _wipe(row: SolarRow, at: Vector3, delta: float) -> void:
	var farm := park.farm
	var key := Vector2i(row.row, farm.plan.table_at(at.x))
	if key.y < 0:
		return
	var dust := farm.dust_at(key.x, key.y)
	if key != _key:
		_key = key
		_left = TABLE_S * clampf(dust * 1.4, 0.25, 1.0)
	_puff -= delta
	if _puff <= 0.0:
		_puff = 0.11
		var clean := dust < DUSTY
		if clean:
			Sfx.play("squeak", at, -16.0, randf_range(1.3, 1.6))
		elif Fx._on():
			Fx.stage.burst(FxParticles.Form.PUFF, 5, at + Vector3.UP * 0.08, {"colors": Fx.DUST_SAND, "box": Vector3(0.25, 0.05, 0.15),
				"dir": Vector3(0, 0.5, 1), "spread": 0.7, "speed": Vector2(0.5, 1.8), "gravity": 1.2, "life": Vector2(0.5, 1.0), "size": Vector2(0.14, 0.32), "alpha": 0.85})
	if dust < DUSTY:
		return
	_left -= delta
	if _left <= 0.0:
		var gain := dust * RenewablesData.current().dust_loss * RenewablesData.current().row_kw / RenewablesPlan.tables()
		var step := _combo.hit(Time.get_ticks_msec() / 1000.0)
		Sfx.play("squeak", at, -5.0, Combo.pitch(step) * 0.9)
		if Fx._on():
			Fx.stage.word(tr("+%s kW") % ("%.1f" % gain), at + Vector3.UP * 0.35, UiKit.BUTTER, 0.16, 0.9)
		park.wipe(key.x, key.y)


## Hand so stellen, dass der Kopf des Wischers flach auf dem Glas liegt und mit der Schräge auf und ab fährt.
func _reach(blob: Blob, row: SolarRow, delta: float) -> void:
	_scrub += delta * 9.0
	var glass := row.glass()
	var local := glass.affine_inverse() * blob.focus_point
	local.y = 0.0
	local.z = clampf(local.z + sin(_scrub) * SWING, -1.35, 1.3)
	var cam := blob.camera.global_transform.affine_inverse()
	var normal := (cam.basis * glass.basis.y).normalized()
	# Je steiler der Stiel steht, desto weiter muss der Kopf vom Glas weg, sonst taucht eine Kante ein
	local.y = 0.012 + 0.055 * absf((cam * (glass * local) - HAND).normalized().dot(normal))
	var spot := cam * (glass * local)
	# Der Stiel zeigt von der Hand zum Glas; was fehlt, fährt aus
	var along := spot - HAND
	var need := along.length() - (HEAD.y - GRIP_Y)
	var up := along.normalized()
	var hand := HAND if need >= 0.0 else spot - up * (HEAD.y - GRIP_Y)
	_slide = lerpf(_slide, clampf(need, 0.0, SLIDE_MAX), 1.0 - exp(-22.0 * delta))
	var back := (normal - up * normal.dot(up)).normalized()       # +Z des Wischers zeigt vom Glas weg
	var basis := Basis(up.cross(back), up, back)
	var held := blob.viewmodel.held_pose()
	var turn := basis * held.basis.orthonormalized().inverse()
	if _work > 0.0:
		turn = _pose.basis.slerp(turn.orthonormalized(), 1.0 - exp(-20.0 * delta))
	var size := held.basis.x.length()
	_pose = Transform3D(turn, hand - turn * (held * Vector3(0, GRIP_Y / maxf(size, 0.01), 0)))
	_work = move_toward(_work, 1.0, delta / 0.14)
	_show(blob)


func _show(blob: Blob) -> void:
	blob.viewmodel.work = smoothstep(0.0, 1.0, _work)
	blob.viewmodel.work_pose = _pose
	var item := blob.viewmodel.held()
	var slide := item.find_child("Slide*", true, false) as Node3D if item else null
	if slide:
		slide.position.y = _slide
