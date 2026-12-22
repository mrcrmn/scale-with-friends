class_name DigSwing
extends RefCounted
## Ein Spatenstich: ausholen, einstechen, hebeln, Erde über die Schulter werfen. Liefert die Lage der
## Hände relativ zur ruhigen Haltung, in Kamerakoordinaten (x rechts, y oben, −z vorn). Dieselbe Bewegung
## nutzen Ich- und Außenansicht.

## Rechte Hand mit der Schaufel in der Ich-Ansicht (Kamera) und am Körper (Körpermaß)
const VIEW_AT := Vector3(0.20, -0.21, -0.42)
const BODY_AT := Vector3(0.30, 0.50, -0.36)
const BODY_REACH := 1.25       ## am Körper holt sie weiter aus, dort sieht man sie von weitem
const TIME := 0.62             ## s je Stich
const HIT := 0.40              ## Anteil, bei dem das Blatt in der Erde steckt
## [Anteil, Verschiebung (m), Neigung um x (rad, positiv = Blatt nach vorn hoch), Drehung um y (rad)]
const KEYS := [
	[0.0, Vector3.ZERO, 0.0, 0.0],
	[0.20, Vector3(-0.03, 0.15, 0.05), 0.30, 0.10],
	[0.40, Vector3(-0.09, -0.13, -0.17), -0.34, 0.06],
	[0.50, Vector3(-0.09, -0.15, -0.15), -0.26, 0.04],
	[0.70, Vector3(-0.05, 0.06, -0.03), 0.50, 0.0],
	[0.84, Vector3(0.05, 0.13, 0.03), 0.62, -0.62],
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


## Verschiebung und Drehung zur ruhigen Haltung.
func offset() -> Transform3D:
	if not busy():
		return Transform3D()
	var at := _t / TIME
	for i in range(1, KEYS.size()):
		if at <= KEYS[i][0]:
			var a: Array = KEYS[i - 1]
			var b: Array = KEYS[i]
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
