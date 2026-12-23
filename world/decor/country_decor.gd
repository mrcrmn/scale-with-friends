class_name CountryDecor
extends DecorSet
## Land und Landstraße: Höfe mit Vieh, Rastplätze, Notrufsäulen und kleine Geschichten am Weg. Was wo steht,
## rechnet CountryPlan aus den Daten der Karte; hier wird es gezeichnet und beschriftet, je Schauplatz ein
## Netz (MergedMesh). Alles Bewegte übernimmt CountryLife.

const SIGHT := 160.0
const FAR_SIGHT := 480.0         ## Funkmast, Silo und Windpumpe: Landmarken
const TEXT_SIGHT := 60.0
const PATCH_SIGHT := 120.0
const LIFT := 0.02               ## so hoch liegt ausgetretener Boden über dem Gelände

var spots: DecorSpots
var plan: CountryPlan
var life: CountryLife


func _init(free_spots: DecorSpots) -> void:
	name = "Land"
	spots = free_spots


func _ready() -> void:
	_claim_bushes()
	plan = CountryPlan.new(spots)
	for cluster: Array in plan.clusters():
		_draw(cluster)
	for s in plan.solids:
		block(s.xf, s.size)
	for t in plan.texts:
		_label(t)
	for t in plan.trees:
		var tree := Instances.batch(t.piece, [t], Vector3.ZERO, Instances.material.callv(PlantWind.material_args(t.piece)))
		if tree:
			add_child(tree)
	_draw_ground()
	life = CountryLife.new(plan)
	add_child(life)
	MergedMesh.forget()


## Büsche stehen nur im Naturplan; der hängt neben der Deko in der Welt (in Tests fehlt er).
func _claim_bushes() -> void:
	var world := get_parent().get_parent() if get_parent() else null
	if world == null:
		return
	for n in world.get_children():
		if n is Nature:
			for it: Dictionary in n.plan.items:
				if it.kind == &"bush":
					spots.claim(Vector2(it.pos.x, it.pos.z), 1.3 * float(it.scale))


func _draw(cluster: Array) -> void:
	var center := Vector3.ZERO
	for it: Dictionary in cluster:
		center += it.xf.origin / cluster.size()
	_show(MergedMesh.build(cluster, center), center, FAR_SIGHT if cluster[0].far else SIGHT)


func _show(mesh: Mesh, at: Vector3, far: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = at
	mi.visibility_range_end = far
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


# --- Boden ----------------------------------------------------------------------------------------

## Ausgetretene Erde und Kies, je Schauplatz ein Netz. Gemalt wird mit dem Material der Wege: Es lässt den
## Rand ausfransen und geht in dieselbe Wiese über wie das Gelände.
func _draw_ground() -> void:
	var paving := spots.paving if spots.paving else GroundLook.new().paved
	var by := {}
	for p in plan.patches:
		by.get_or_add(p.scene, []).append(p)
	var nets := WorldBake.nets("country/ground", func() -> Array[GroundMesh]:
		var out: Array[GroundMesh] = []
		for key: String in by:
			out.append(GroundMesh.new())
			for p: Dictionary in by[key]:
				_patch(out[-1], p, _origin(by[key]))
		return out)
	for i in nets.size():
		var mi := nets[i].instance(paving, by.keys()[i])
		mi.position = _origin(by.values()[i])
		mi.visibility_range_end = PATCH_SIGHT
		add_child(mi)


## Ursprung des Bodennetzes eines Schauplatzes: sein erster Fleck.
func _origin(patches: Array) -> Vector3:
	var first: Vector2 = patches[0].pos
	return Vector3(first.x, plan.ground_at(first), first.y)


## Ein Fleck mit unruhigem Rand als Band rund um die Mitte, mit "hole" als Rundweg. Der Saum taucht unter die Wiese.
func _patch(g: GroundMesh, p: Dictionary, origin: Vector3) -> void:
	var half: Vector2 = p.half
	var hole: Vector2 = p.get("hole", Vector2.ZERO)
	var ring := hole != Vector2.ZERO
	var n := clampi(ceili((half.x + half.y) * 6.0), 28, 84)
	var noise := FastNoiseLite.new()
	noise.seed = 300 + int(p.seed)
	noise.frequency = 0.32
	g.paint(p.surface, 0.5, GroundMesh.Rim.GRASS)
	for i in n + 1:
		var dir := Vector2.from_angle((i % n) * TAU / n)
		var outer := (half * dir).length()
		outer *= 1.0 + noise.get_noise_2d(half.x * dir.x, half.y * dir.y) * (0.1 if ring else 0.3)
		var inner := (hole * dir).length()
		var steps: Array[float] = [0.0, outer * 0.5, outer, outer + WayPlan.MARGIN]
		if ring:
			steps = [inner - WayPlan.MARGIN, inner, (inner + outer) * 0.5, outer, outer + WayPlan.MARGIN]
		var out := (half * dir).normalized()
		var pts := PackedVector3Array()
		var norms := PackedVector3Array()
		var uv := PackedVector2Array()
		var edge := PackedVector2Array()
		for d in steps:
			var w := Vector2(p.pos) + (out * d).rotated(-float(p.yaw))
			var to_rim := minf(outer - d, d - inner) if ring else outer - d
			pts.append(Vector3(w.x, plan.ground_at(w) + (LIFT if to_rim >= 0.0 else -WayPlan.SINK), w.y) - origin)
			norms.append(plan.normal_at(w))
			uv.append(w)
			edge.append(Vector2(to_rim, GroundMesh.FAR))
		g.row(pts, norms, uv, edge, out.rotated(-float(p.yaw)))

