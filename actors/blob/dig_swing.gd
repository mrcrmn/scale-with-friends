class_name DigSwing
extends RefCounted
## Ein Spatenstich: ausholen, einstechen, hebeln, Erde zur Seite werfen. Liefert die Lage der rechten Hand
## in Kamera- bzw. Körperkoordinaten (x rechts, y oben, −z vorn), dazu die linke Hand am Stiel. Ich- und
## Außenansicht teilen sich den Ablauf, nicht aber den Weg: Die Kamera schaut beim Graben schon nach unten.

## Rechte Hand mit der Schaufel in der Ich-Ansicht (Kamera) und am Körper (Körpermaß, zusätzlich geneigt)
const VIEW_AT := Vector3(0.27, -0.29, -0.42)
const BODY_AT := Vector3(0.30, 0.60, -0.38)
const BODY_TILT := -0.6
const TIME := 0.62             ## s je Stich
const HIT := 0.40              ## Anteil, bei dem das Blatt in der Erde steckt
## [Anteil, Verschiebung (m), Neigung um x (rad, positiv = Blatt hoch), Drehung um y (rad, negativ = nach rechts)]
const VIEW := [
	[0.0, Vector3.ZERO, 0.0, 0.0],
	[0.20, Vector3(0.03, 0.10, 0.12), 0.26, -0.06],
	[0.40, Vector3(-0.06, 0.02, -0.34), -0.42, 0.04],
	[0.50, Vector3(-0.06, -0.02, -0.32), -0.34, 0.02],
	[0.70, Vector3(-0.03, -0.07, -0.10), 0.12, 0.0],
	[0.84, Vector3(0.05, 0.06, 0.02), 0.30, -0.75],
	[1.0, Vector3.ZERO, 0.0, 0.0],
]
const BODY := [
	[0.0, Vector3.ZERO, 0.0, 0.0],
	[0.20, Vector3(0.02, 0.12, 0.10), 0.35, -0.10],
	[0.40, Vector3(-0.08, -0.06, -0.10), -0.35, 0.05],
	[0.50, Vector3(-0.08, -0.09, -0.08), -0.24, 0.03],
	[0.70, Vector3(-0.04, 0.04, -0.02), 0.35, 0.0],
	[0.84, Vector3(0.06, 0.14, 0.05), 0.75, -0.80],
	[1.0, Vector3.ZERO, 0.0, 0.0],
]

var _t := INF


func start() -> void:
	_t = 0.0


func busy() -> bool:
	return _t < TIME


## Einen Schritt weiter; true genau dann, wenn das Blatt einsticht.
func step(delta: float) -> bool:
	if not busy():
		return false
	var before := _t
	_t += delta
	return before < TIME * HIT and _t >= TIME * HIT


## Lage der rechten Hand: Ort und Drehung vor der Haltung aus GripData.Style.FIST.
func in_view() -> Transform3D:
	var o := _offset(VIEW)
	return Transform3D(o.basis, VIEW_AT + o.origin)


func at_body() -> Transform3D:
	var o := _offset(BODY)
	return Transform3D(o.basis * Basis(Vector3.RIGHT, BODY_TILT), BODY_AT + o.origin)


func _offset(keys: Array) -> Transform3D:
	if not busy():
		return Transform3D()
	var at := _t / TIME
	for i in range(1, keys.size()):
		if at <= keys[i][0]:
			var a: Array = keys[i - 1]
			var b: Array = keys[i]
			var k := smoothstep(0.0, 1.0, (at - a[0]) / (b[0] - a[0]))
			var turn := Basis(Vector3.UP, lerpf(a[3], b[3], k)) * Basis(Vector3.RIGHT, lerpf(a[2], b[2], k))
			return Transform3D(turn, (a[1] as Vector3).lerp(b[1], k))
	return Transform3D()


# --- Zweite Hand ----------------------------------------------------------------------------------

const LEFT_GRIP := "res://data/grips/schaufel_links.tres"

static var _left: GripSolver.Result


## Hält der Blob gerade eine Schaufel?
static func holds(it: ItemInstance) -> bool:
	return it != null and it.data is ToolData and (it.data as ToolData).tool_kind == &"shovel"


## Linke Hand an den Stiel legen. at: Lage der Schaufel, in denselben Koordinaten wie das Ergebnis.
static func left_hand(at: Transform3D) -> Transform3D:
	return at * HandShape.mirrored(left_grip().item).affine_inverse()


static func left_grip() -> GripSolver.Result:
	if _left == null:
		var grip: GripData = load(LEFT_GRIP)
		var model := ModelShelf.take("finds.glb", &"schaufel")
		_left = GripSolver.solve(Grips.scan(model, grip.at, GripSolver.REACH / grip.scale, Grips.STEP / grip.scale), grip, HandShape.get_shape())
		model.free()
	return _left
