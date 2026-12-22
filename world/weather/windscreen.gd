class_name Windscreen
extends Node
## Regen auf den Scheiben des Vans und die Scheibenwischer. Die Tropfen sind ein zweiter Durchgang auf
## dem Glas (windscreen.gdshader); er hängt nur dran, solange es etwas zu sehen gibt. Die Wischer laufen,
## wenn jemand am Steuer sitzt und es draußen regnet, bei starkem Regen schneller.

const GLASS: Array[StringName] = [&"Windscreen", &"GlassDoorL", &"GlassDoorR", &"GlassTailgate"]
const WIPERS: Array[StringName] = [&"WiperL", &"WiperR"]
const SWEEP := 1.45               ## rad, von der Ruhelage bis zum Umkehrpunkt
## Neigung der Scheibe wie PROFILE in tools/blender/build_van.py: nach oben und nach außen
const UP := Vector3(0, 0.8072, 0.5903)
const OUT := Vector3(0, 0.5903, -0.8072)
const PERIOD := Vector2(2.4, 1.1) ## s je Hin und Her bei Niesel und bei Gewitter
const SOAK := 2.5                 ## s, bis die Scheibe im Regen voll ist
const DRY := 14.0                 ## s, bis sie danach trocken ist
const RANGE := 40.0               ## weiter weg sieht man die Tropfen nicht (m)
const START := 0.12               ## ab diesem Regen wird gewischt

var wet := 0.0                    ## Tropfen auf dem Glas 0–1
var phase := 0.0                  ## Stand der Wischer 0–TAU, 0 = Ruhelage

var _van: Van
var _drops: Array[ShaderMaterial] = []
var _glass: Array[Dictionary] = []   ## {mesh, drops, on, surface, dry, coat}: Netz, auf dem die Tropfen gerade liegen, seine Glasfläche,
                                     ## die Überschreibung ohne Regen und das Glas mit Tropfen
var _shown := false
var _clock := 0.0


func _init() -> void:
	name = "Windscreen"


func mount(van: Van) -> void:
	_van = van
	for part in GLASS:
		var mi := van.model.part(part)
		if mi == null or mi.mesh == null:
			continue
		var drops := ShaderMaterial.new()
		drops.shader = preload("res://world/weather/windscreen.gdshader")
		drops.render_priority = 1
		if part == &"Windscreen":
			drops.set_shader_parameter(&"wiped", true)
			for i in WIPERS.size():
				var w := van.model.part(WIPERS[i])
				var at := van.model.rest(WIPERS[i]).origin if w else Vector3.ZERO
				drops.set_shader_parameter(&"pivot_%d" % i, Vector2(at.x, at.dot(UP)))
			drops.set_shader_parameter(&"sweep", SWEEP)
		_drops.append(drops)
		if _pane(mi) >= 0:
			_glass.append({"mesh": mi, "drops": drops, "on": null, "surface": -1, "dry": null, "coat": null})


## rain: Regen, der den Van gerade trifft (0–1).
func advance(delta: float, rain: float, eye: Vector3, night: float) -> void:
	if _van == null:
		return
	wet = move_toward(wet, 1.0 if rain > 0.02 else 0.0, delta / (SOAK if rain > 0.02 else DRY))
	var wiping := rain > START and _van.seats.driver() != 0
	if wiping or phase > 0.0:
		phase += delta * TAU / lerpf(PERIOD.x, PERIOD.y, rain)
		if phase >= TAU:
			phase = fmod(phase, TAU) if wiping else 0.0
		var turn := angle(phase)
		for w in WIPERS:
			_van.model.turn(w, Basis(OUT, -turn))
	_show(wet > 0.0 and eye.distance_to(_van.global_position) < RANGE)
	if not _shown:
		return
	_clock += delta * lerpf(0.15, 1.0, rain)
	for m in _drops:
		m.set_shader_parameter(&"wet", wet * lerpf(0.45, 1.0, sqrt(rain)) if rain > 0.02 else wet * 0.45)
		m.set_shader_parameter(&"clock", _clock)
		m.set_shader_parameter(&"wipe", phase if wiping or phase > 0.0 else -1.0)
		m.set_shader_parameter(&"night", night)


## Winkel der Wischer über der Ruhelage (rad).
static func angle(at: float) -> float:
	return SWEEP * (0.5 - 0.5 * cos(at))


## Tropfen auf die Scheiben oder wieder herunter. Eine Beule tauscht das Netz der Scheibe samt Glas
## (VanDamage), auch mitten im Regen: Dann kommen die Tropfen auf das neue.
func _show(on: bool) -> void:
	for g in _glass:
		var mi: MeshInstance3D = g.mesh
		var laid: bool = g.coat != null and g.on == mi.mesh and mi.get_surface_override_material(g.surface) == g.coat
		if on == laid:
			continue
		if g.coat:
			_van.damage.skin.release(g.coat)
			if laid:
				mi.set_surface_override_material(g.surface, g.dry)
			g.coat = null
		if on:
			_lay(g, mi)
	_shown = on


func _lay(g: Dictionary, mi: MeshInstance3D) -> void:
	g.on = mi.mesh
	g.surface = _pane(mi)
	if g.surface < 0:
		return
	g.dry = mi.get_surface_override_material(g.surface)
	g.coat = _van.damage.skin.twin(mi.get_active_material(g.surface))
	g.coat.next_pass = g.drops
	mi.set_surface_override_material(g.surface, g.coat)


## Fläche mit dem Glas; Gummi und Rahmen bleiben ohne Tropfen.
static func _pane(mi: MeshInstance3D) -> int:
	for i in mi.mesh.get_surface_count():
		var m := mi.get_active_material(i)
		if m is BaseMaterial3D and (m as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			return i
		if m is ShaderMaterial and (m as ShaderMaterial).shader == DentSkin.GLASS:
			return i
	return -1
