class_name BacksDecor
extends DecorSet
## Rückseiten und Seiten von Halle, Händler und Casino: Kühlung, Stehung und Dock hinter der Halle,
## Presse und Rückgaberegal am Händler, Automatenfriedhof und Notausgang am Casino.
## Was wo steht, sagt BacksPlan; hier wird es je Wand zu einem Netz verschmolzen.

const SIGHT := 130.0
const SMALL_SIGHT := 45.0
const TEXT_SIGHT := 40.0
const FONT_SIZE := 64
const SMALL: Array[StringName] = [&"cat_loaf", &"staff_bell", &"ash_stand", &"drip_bucket", &"board_small", &"MeetChair"]

var spots: DecorSpots
var plan: BacksPlan


func _init(free_spots: DecorSpots) -> void:
	name = "BacksDecor"
	spots = free_spots
	plan = BacksPlan.new(spots)


func _ready() -> void:
	var walls := {}              ## Wand → [große Stücke, Kleinkram]
	for it in plan.items:
		if not walls.has(it.wall):
			walls[it.wall] = [[], []]
		walls[it.wall][1 if it.model in SMALL else 0].append(it)
	for wall: StringName in walls:
		_draw(walls[wall][0], SIGHT)
		_draw(walls[wall][1], SMALL_SIGHT)
	MergedMesh.forget()
	for s in plan.solids:
		block(s.xf, s.size)
	for f in plan.footprints(spots.layout):
		_claim(f)
	for t in plan.texts:
		_label(t)
	if DisplayServer.get_name() != "headless":
		_light()


func _draw(list: Array, far: float) -> void:
	if list.is_empty():
		return
	var center := Vector3.ZERO
	for it: Dictionary in list:
		center += it.xf.origin / list.size()
	var mi := MeshInstance3D.new()
	mi.mesh = MergedMesh.build(list, center)
	for i in mi.mesh.get_surface_count():
		if mi.mesh.surface_get_material(i) == ModelLib.material("light"):
			mi.mesh.surface_set_material(i, PorchLights.glass())
	mi.position = center
	mi.visibility_range_end = far
	mi.visibility_range_end_margin = FADE
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	add_child(mi)


## Kein Gras und keine andere Deko unter dem, was auf dem Boden steht.
func _claim(f: Dictionary) -> void:
	var rect: Rect2 = f.rect
	var mid := rect.get_center()
	var xf := BacksPlan.at(spots.layout, f.wall, mid.x, mid.y, 0.0)
	var p := Vector2(xf.origin.x, xf.origin.z)
	spots.cover(p, rect.size * 0.5, Vector2(xf.basis.x.x, xf.basis.x.z))
	spots.claim(p, rect.size.length() * 0.5)


func _label(t: Dictionary) -> void:
	var l := Shapes.label(tr(t.text), FONT_SIZE, t.color)
	l.pixel_size = float(t.height) / FONT_SIZE
	if t.site == &"casino":
		l.font = UiKit.font(&"title")
	l.outline_size = 0
	l.double_sided = false
	l.shaded = not t.glow
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.line_spacing = -8.0
	var font := l.font if l.font else ThemeDB.fallback_font
	var wide := font.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_CENTER, -1, l.font_size).x * l.pixel_size
	if wide > float(t.width):
		l.pixel_size *= float(t.width) / wide
	l.transform = t.xf
	l.visibility_range_end = TEXT_SIGHT
	add_child(l)


func _light() -> void:
	var lamps := PorchLights.new()
	add_child(lamps)
	for wall: StringName in BacksPlan.LAMPS:
		var row: Array = BacksPlan.LAMPS[wall]
		_lamp(lamps, wall, row[0], row[1], row[2], row[3])
	var n: Array = BacksPlan.NEON
	_lamp(lamps, n[0], n[1], n[2], n[3], n[4])


func _lamp(lamps: PorchLights, wall: StringName, r: float, o: float, y: float, color: Color) -> void:
	var xf := BacksPlan.at(spots.layout, wall, r, o, y)
	lamps.add(xf.origin, -xf.basis.z, o, PorchLights.ON, PorchLights.OFF)
	(lamps.get_child(-1) as OmniLight3D).light_color = color
