class_name TurnkeyRack
extends Node3D
## Ein Stellplatz für ein schlüsselfertiges Rack in Halle oder Rechenzentrum (plan): Markierung am Boden, Transportkiste,
## Rack mit Lüftern und Lichtern. Zeigt nur den Zustand aus TurnkeyFloor; jeder Handgriff geht als
## Befehl an die Simulation. Ursprung = Mitte des Platzes am Boden, Vorderseite nach +Z.

const HOLD_S := 1.2                        ## X so lange halten: in Zahlung geben
const SPIN_UP := 3.5                       ## Sekunden, bis Lüfter und Lichter voll laufen
const ALARM := Color("ff3b30")

var plan := TurnkeyPlan.new()              ## Größen und Modelle des Standorts, vor dem Einhängen setzen
var spot := 0
var item := &""
var state := &""
var dead := 0
var powered := false

var _model: MeshInstance3D
var _crate: Node3D
var _body: StaticBody3D
var _shape: BoxShape3D
var _hold := HoldPress.new(HOLD_S)
var _fans: Array = []          ## [Knoten, Drehzahl]
var _lamps: Array = []         ## [Material, Leuchtkraft, Farbe, ist Statuslicht]
var _light: OmniLight3D
var _screen: Label3D           ## Bediendisplay am Schrank
var _screen_w := 0.2
var _hum: AudioStreamPlayer3D
var _run := 0.0                ## 0 = aus, 1 = läuft voll
var _alarm := 0.0


func _ready() -> void:
	_body = Garage.solid(self, Vector3.ONE, Vector3.ZERO)
	_shape = (_body.get_child(0) as CollisionShape3D).shape
	_set_solid(Vector3.ZERO)
	_build_mark()


## Klebeband mit Platznummer, damit man sieht, wie viel noch in die Halle passt.
func _build_mark() -> void:
	var tape := Palette.mat(Palette.TAPE, 0.15)
	for s: float in [-1.0, 1.0]:
		for part: Array in [[Vector3(plan.mark.x, 0.006, 0.06), Vector3(0, 0.016, s * (plan.mark.y * 0.5 - 0.03))],
				[Vector3(0.06, 0.006, plan.mark.y - 0.12), Vector3(s * (plan.mark.x * 0.5 - 0.03), 0.016, 0)]]:
			var strip := Shapes.box(part[0], Palette.TAPE, 0.0)
			strip.material_override = tape
			strip.position = part[1]
			strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(strip)
	var number := Shapes.label("%02d" % plan.number(spot), 110, Palette.TAPE)
	number.outline_size = 0
	number.pixel_size = 0.003
	number.rotation.x = -PI * 0.5
	number.position = Vector3(0, 0.02, 0)
	add_child(number)


# --- Zustand ---------------------------------------------------------------------

## Gleicht die Anzeige ab. animate = der Wechsel passiert gerade, sonst steht alles sofort da.
func apply(s: Dictionary, dead_trays: int, has_power: bool, ce: float, animate: bool) -> void:
	var new_item := StringName(s.get("item", &""))
	var new_state := StringName(s.get("state", &""))
	if new_item != item or new_state == TurnkeyFloor.CRATE and state != TurnkeyFloor.CRATE:
		_clear(animate)
		if new_item != &"":
			_put(new_item, new_state, animate)
	elif state == TurnkeyFloor.CRATE and new_state != TurnkeyFloor.CRATE:
		_open_crate(animate)
	if animate and dead_trays > dead:
		Sfx.play("zap", _middle(), -2.0)
	elif animate and dead_trays < dead and new_state == TurnkeyFloor.ON:
		Sfx.play("gpu_in", _middle())
	if animate and new_state == TurnkeyFloor.ON and has_power != powered:
		Sfx.play("power_up" if has_power else "power_down", _middle())
	item = new_item
	state = new_state
	dead = dead_trays
	powered = has_power and state == TurnkeyFloor.ON
	if not animate:
		_run = 1.0 if powered else 0.0
	_update_hum()
	_write_screen(ce)


func occupied() -> bool:
	return item != &""


func _middle() -> Vector3:
	return global_position + Vector3.UP * 1.2


func _put(id: StringName, st: StringName, animate: bool) -> void:
	_model = ModelShelf.take(plan.file, id)
	if _model == null:
		_model = Shapes.box(plan.fallback, Palette.RACK, 0.05)
		_model.position.y = plan.fallback.y * 0.5
	add_child(_model)
	_fade_out(_model)
	_collect_parts()
	if st == TurnkeyFloor.CRATE:
		_model.visible = false
		_build_crate()
		_set_solid(plan.crate_size)
		if animate:
			Sfx.play("set_heavy", _middle())
			_crate.scale = Vector3(1.0, 0.75, 1.0)
			create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT).tween_property(_crate, "scale", Vector3.ONE, 0.9)
	else:
		_set_solid(_model_size())


func _clear(animate: bool) -> void:
	if animate and occupied():
		Sfx.play("whoosh", _middle())
	for n: Node in [_model, _crate, _light]:
		if n:
			n.queue_free()
	_model = null
	_crate = null
	_light = null
	_screen = null
	_fans.clear()
	_lamps.clear()
	_run = 0.0
	_set_solid(Vector3.ZERO)


## Palette mit Wänden, Deckel und Gurten; der Schrank steht darin auf der Palette.
func _build_crate() -> void:
	_crate = ModelShelf.take(plan.file, StringName(plan.crate + "_base"))
	if _crate == null:
		_crate = Shapes.box(plan.crate_size, Palette.CARDBOARD, 0.02)
		_crate.position.y = plan.crate_size.y * 0.5
	add_child(_crate)
	_fade_out(_crate)


## Ein Raum voller Reihen ist teuer: Aus der Ferne sieht man ohnehin nur das Gebäude, und unter dem
## geschlossenen Dach braucht niemand Schatten der Sonne.
func _fade_out(root: Node3D) -> void:
	if plan.view_end <= 0.0:
		return
	for mi: MeshInstance3D in ModelLib.meshes(root):
		mi.visibility_range_end = plan.view_end
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Gurte springen, der Deckel fliegt, die Front fällt in die Gasse, der Rest sackt zusammen. Seiten
## und Rückwand kippen nicht, denn zur Nachbarkiste ist nur eine Handbreit Platz.
func _open_crate(animate: bool) -> void:
	_model.visible = true
	_set_solid(_model_size())
	var box := _crate
	_crate = null
	if box == null:
		return
	if not animate:
		box.queue_free()
		return
	Sfx.play("crate_open", _middle(), 2.0, 0.8)
	var tw := create_tween().set_parallel()
	for mi: Node3D in box.get_children():
		match String(mi.name).trim_prefix(String(plan.crate) + "_"):
			"straps":
				tw.tween_property(mi, "scale", Vector3(1.25, 1.02, 1.25), 0.12)
				tw.tween_callback(mi.hide).set_delay(0.12)
			"top":
				tw.tween_property(mi, "position:y", mi.position.y + 0.9, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).set_delay(0.1)
				tw.tween_property(mi, "rotation", Vector3(0.35, 0.8, -0.2), 0.7).set_delay(0.1)
				tw.tween_property(mi, "scale", Vector3.ONE * 0.01, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN).set_delay(0.55)
			"front":
				tw.tween_property(mi, "rotation:x", PI * 0.5, 0.75).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT).set_delay(0.2)
				tw.tween_property(mi, "position:y", 0.06, 0.4).set_delay(0.2)
				tw.tween_property(mi, "scale", Vector3(1.0, 0.8, 1.0), 0.3).set_delay(0.2)
				tw.tween_callback(func() -> void: Sfx.play("thud", _middle(), 0.0, 0.8)).set_delay(0.47)
				tw.tween_property(mi, "scale", Vector3(0.01, 0.8, 0.01), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN).set_delay(1.7)
			_:
				tw.tween_property(mi, "scale", Vector3(1.0, 0.01, 1.0), 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).set_delay(0.75)
	tw.tween_property(box, "scale", Vector3(1.0, 0.01, 1.0), 0.35).set_delay(1.75)
	tw.chain().tween_callback(box.queue_free)
	_model.position.y = _floor_of(box)
	create_tween().tween_property(_model, "position:y", 0.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).set_delay(1.75)


static func _floor_of(box: Node3D) -> float:
	return float((box.get_meta("extras", {}) as Dictionary).get("floor", 0.0))


# --- Teile -----------------------------------------------------------------------

## Lüfter und Leuchtflächen dieses einen Racks; die Leuchtmaterialien gehören ihm allein.
func _collect_parts() -> void:
	var own := {}
	var glow := Color.WHITE
	for mi: MeshInstance3D in ModelLib.meshes(_model):
		if "_fan_" in String(mi.name):
			_fans.append([mi, float((mi.get_meta("extras", {}) as Dictionary).get("spin", 14.0))])
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			var key := src.resource_name.trim_prefix("swf_") if src else ""
			if not (key == "ai_led" or key.begins_with("ai_glow_") or key.begins_with("ai_stain_")):
				continue
			if not own.has(key):
				var m := ModelLib.material(key).duplicate() as StandardMaterial3D
				own[key] = m
				_lamps.append([m, m.emission_energy_multiplier, m.albedo_color, key == "ai_led", m.emission])
				if key.begins_with("ai_glow_"):
					glow = m.albedo_color
			mi.set_surface_override_material(i, own[key])
	_light = OmniLight3D.new()
	_light.light_color = glow
	_light.omni_range = plan.light_range
	_light.light_energy = 0.0
	_light.shadow_enabled = false
	_light.position = plan.light_at
	add_child(_light)
	_build_screen(glow)


## Das Display liegt laut Modell auf [x, y, z, Drehung um y, Neigung um x, Breite, Höhe].
func _build_screen(glow: Color) -> void:
	var d: Array = (_model.get_meta("extras", {}) as Dictionary).get("display", [])
	if d.size() < 7:
		return
	_screen = Shapes.label("", 64, glow.lightened(0.35))
	_screen.outline_size = 0
	_screen.position = Vector3(d[0], d[1], d[2]) + Vector3(0, 0, 0.004)
	_screen.rotation = Vector3(d[4], d[3], 0)
	_screen_w = d[5]
	_model.add_child(_screen)


## Zeigt an, was das Rack gerade leistet oder braucht.
func _write_screen(ce: float) -> void:
	if _screen == null:
		return
	var text := Fmt.t("READY") if state != TurnkeyFloor.ON else Fmt.t("NO POWER") if not powered else "%s CE" % Fmt.count(ce)
	if dead > 0 and powered:
		text += "\n" + Fmt.t("%d DEAD") % dead
	if text == _screen.text:
		return
	_screen.text = text
	var font := _screen.font if _screen.font else ThemeDB.fallback_font
	var w := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, _screen.font_size).x
	_screen.pixel_size = minf(_screen_w * 0.82 / maxf(w, 1.0), 0.00085 if dead == 0 else 0.0006)


func _model_size() -> Vector3:
	var box := _model.get_aabb()
	return box.size.min(plan.rack_max)


## Größe 0 = der Platz ist frei und man läuft hindurch.
func _set_solid(size: Vector3) -> void:
	_body.collision_layer = 0 if size == Vector3.ZERO else 1
	if size != Vector3.ZERO:
		_shape.size = size
		_body.position.y = size.y * 0.5


func _process(delta: float) -> void:
	_step_hold(delta)
	if _model == null or not _model.visible:
		return
	_run = move_toward(_run, 1.0 if powered else 0.0, delta / SPIN_UP)
	for f: Array in _fans:
		(f[0] as Node3D).rotate_object_local(Vector3.BACK, float(f[1]) * _run * _run * delta)
	_alarm = fmod(_alarm + delta, 1.0) if dead > 0 and powered else 0.0
	var red := dead > 0 and powered and _alarm < 0.5
	for l: Array in _lamps:
		var m: StandardMaterial3D = l[0]
		var alarm: bool = red and bool(l[3])
		m.albedo_color = ALARM if alarm else (l[2] as Color).darkened(0.6 * (1.0 - _run))
		m.emission = ALARM if alarm else l[4]
		m.emission_energy_multiplier = 1.6 if alarm else float(l[1]) * _run
	_light.light_energy = plan.light_energy * _run
	_light.visible = _run > 0.01


func _update_hum() -> void:
	if _hum == null:
		_hum = AudioStreamPlayer3D.new()
		_hum.stream = Sfx.loop("hum")
		_hum.position.y = 1.2
		_hum.unit_size = 2.0
		_hum.max_distance = 18.0
		_hum.volume_db = plan.hum_db
		_hum.pitch_scale = 0.72 + 0.03 * (plan.index(spot) % 8)
		_hum.bus = Sfx.BUS_WORLD
		add_child(_hum)
	if _hum.playing != powered and _hum.stream:
		_hum.playing = powered


# --- Bedienung -------------------------------------------------------------------

func interaction_prompt(_blob: Node) -> String:
	if Game.sim == null or not occupied():
		return ""
	return "%s   %s" % [TurnkeyView.prompt(Game.sim, spot),
		Fmt.t("Hold X: Trade in · +%s") % Fmt.money(Game.sim.floor_racks.trade_in_value(spot))]


## E: der nächste sinnvolle Handgriff.
func interact(blob: Node) -> void:
	match state:
		TurnkeyFloor.CRATE:
			_run_command(blob, TurnkeyFloor.UNPACK)
		TurnkeyFloor.OPEN:
			_run_command(blob, TurnkeyFloor.POWER)
		TurnkeyFloor.ON:
			if dead > 0:
				_run_command(blob, TurnkeyFloor.SERVICE)


func hold_progress() -> float:
	return _hold.progress()


## X halten, solange der eigene Blob auf dieses Rack schaut.
func _step_hold(delta: float) -> void:
	var blob := _looking()
	if blob == null:
		_hold.cancel()
		return
	if _hold.step(delta, Input.is_action_pressed("inspect")) == HoldPress.HELD:
		Sfx.play("cash_big", _middle(), -4.0)
		_run_command(blob, TurnkeyFloor.TRADE_IN)


func _looking() -> Blob:
	var row := get_parent() as TurnkeyRow
	var blob: Blob = row.world.local_blob if row and row.world else null
	return blob if occupied() and is_instance_valid(blob) and blob.focus == self and blob.input_enabled and not blob.phone_open else null


func _run_command(blob: Node, what: StringName) -> void:
	var r := Game.command(AppCommands.turnkey(spot, what))
	var row := get_parent() as TurnkeyRow
	if r.get("ok", false):
		if row:
			row.refresh()
		return
	Sfx.play("ui_deny")
	if row and row.world and row.world.hud and blob == row.world.local_blob:
		row.world.hud.toast(Fmt.t(String(r.get("reason", ""))), Palette.ZONE)
