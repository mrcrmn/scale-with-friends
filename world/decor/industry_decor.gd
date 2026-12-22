class_name IndustryDecor
extends DecorSet
## Logistik und Industrie: Paletten, Fässer, Rohre, Stapler, Baustellen, Hafenkram. Was wo steht, rechnet
## IndustryPlan aus (Plätze nur über DecorSpots und die Daten der Karte); hier wird es gezeichnet,
## beschriftet und bewegt: Warnleuchten blinken, Bojen schaukeln. Jede Gruppe ist ein Netz (MergedMesh).

const SIGHT := 130.0
const TEXT_SIGHT := 55.0
const BLINK := 0.62               ## Sekunden an bzw. aus
const LAMP := &"ind_lamp"

var spots: DecorSpots
var plan: IndustryPlan
var _floating: Array[Dictionary] = []   ## {"node", "y", "phase"}
var _lamp: StandardMaterial3D
var _lamp_energy := 1.0
var _time := 0.0


func _init(free_spots: DecorSpots) -> void:
	spots = free_spots


func _ready() -> void:
	plan = IndustryPlan.new(spots)
	for cluster: Array in plan.clusters():
		var center := Vector3.ZERO
		for it: Dictionary in cluster:
			center += it.xf.origin / cluster.size()
			if it.solid != Vector3.ZERO:
				block(it.xf * Transform3D(Basis(), Vector3.UP * (float(it.solid.y) * 0.5 - float(IndustryPlan.LIFT.get(it.model, 0.0)))), it.solid)
		_draw(cluster, Transform3D(Basis(), center))
	for it: Dictionary in plan.items:
		if it.floats:
			var node := _draw([{"file": it.file, "model": it.model, "xf": Transform3D(), "tint": it.tint}], it.xf, Vector3.ZERO)
			_floating.append({"node": node, "y": it.xf.origin.y, "phase": it.xf.origin.x * 0.37 + it.xf.origin.z * 0.21})
	MergedMesh.forget()
	for t: Dictionary in plan.texts:
		_label(t)
	_lamp = ModelLib.material(LAMP)
	_lamp_energy = _lamp.emission_energy_multiplier


func _exit_tree() -> void:
	if _lamp:
		_lamp.emission_energy_multiplier = _lamp_energy


func _process(delta: float) -> void:
	_time += delta
	_lamp.emission_energy_multiplier = _lamp_energy if fmod(_time, BLINK * 2.0) < BLINK else 0.05
	for f in _floating:
		var node: Node3D = f.node
		var t: float = _time + float(f.phase)
		node.position.y = float(f.y) + sin(t * 1.1) * 0.05
		node.rotation.x = sin(t * 0.8) * 0.05
		node.rotation.z = sin(t * 0.93 + 1.0) * 0.06


## Eine Gruppe als ein Netz an xf; origin = Punkt in den Koordinaten der Teile, der dort liegen soll.
func _draw(list: Array, xf: Transform3D, origin := xf.origin) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = MergedMesh.build(list, origin)
	mi.transform = xf
	mi.visibility_range_end = SIGHT
	mi.visibility_range_end_margin = FADE
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	add_child(mi)
	return mi


func _label(t: Dictionary) -> void:
	var l := Shapes.label(tr(t.text), t.size, t.color)
	l.outline_size = 0
	l.double_sided = false
	l.shaded = true
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.visibility_range_end = TEXT_SIGHT
	l.transform = t.xf
	# Breite aus der Schrift: das Rechteck des Labels steht erst einen Frame später fest
	var font := l.font if l.font else ThemeDB.fallback_font
	var wide := font.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_CENTER, -1, l.font_size).x * l.pixel_size
	if wide > float(t.width):
		l.pixel_size *= float(t.width) / wide
	add_child(l)
