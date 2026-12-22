class_name TownPartyPlan
extends RefCounted
## Wo die Stadt ihre Stromfeier aufbaut, ohne Szene testbar: Bühne und Publikum auf dem Platz vor dem
## Rathaus, Banner an den Laternen ringsum, Tücher an der Fassade, Wimpelketten und die Tafel vor dem
## Umspannwerk. Alles hängt an den Parzellen und Laternen der Karte; Freiraum prüft DecorSpots, nachdem die
## übrige Deko ihre Plätze hat. Vorderseiten zeigen wie in den Modellen nach -Z.

const STAGE := Vector3(6.0, 0.6, 3.2)          ## wie in tools/blender/build_town_power.py
const STEPS := 0.65                            ## so weit steht die Treppe vor
const PIT := 5.2                               ## Platz fürs Publikum vor der Bühne (m)
const SIDES: Array[float] = [13.5, 12.0, 15.0, -13.5, 10.5, -12.0, 0.0]     ## Bühne neben der Tür, von der Rathausmitte aus
const OUTS: Array[float] = [21.5, 22.5, 20.5, 23.5, 19.5]
const BANNER_REACH := 60.0
const BANNER_Y := 3.02                         ## Stange unter dem Lampenglas
const ROPE_Y := 3.10
const ROPE_MAX := 16.0
const DRAPES := [Vector3(-6.35, 7.6, 7.02), Vector3(6.35, 7.6, 7.02)]       ## zwischen Säulen und Fenstern (Rathaus-Koordinaten)
const ARCH := Vector3(2.84, 2.62, 1.44)        ## oberes Ende der Bogenrohre auf der Bühne
const BOARD_SIDES: Array[float] = [10.5, 12.5, 14.5, 8.5, -16.5, -14.5]
const BOARD_OUT := 1.9

var hall := Transform3D()                      ## Rathaus, Vorderseite +Z
var stage := Transform3D()
var crowd: Array[Transform3D] = []             ## Blick (-Z) zur Bühne
var banners: Array[Transform3D] = []           ## Tuch zeigt nach +X von der Laterne weg
var drapes: Array[Transform3D] = []
var ropes: Array[Dictionary] = []              ## {"a", "b" (Welt), "sag"}: hängen ab Stufe 3
var arch_ropes: Array[Dictionary] = []         ## … von der Bühne zu den nächsten Laternen
var board := Transform3D()
var has_square := false
var has_board := false

var _spots: DecorSpots


func _init(spots: DecorSpots) -> void:
	_spots = spots
	for lot in spots.town.lots:
		if lot.kind == &"townhall":
			_square(lot)
		elif lot.kind == &"substation":
			_substation(lot)
	_spots = null


# --- Rathausplatz -----------------------------------------------------------------------

func _square(lot: Dictionary) -> void:
	has_square = true
	hall = TownLife.house_transform(lot)
	stage = _best_stage()
	_seats()
	for d: Vector3 in DRAPES:
		drapes.append(hall * Transform3D(Basis(Vector3.UP, PI), d))
	var lamps: Array[Vector3] = []
	for p in Landmarks.lantern_spots(_spots.town):
		if p.distance_to(Vector2(hall.origin.x, hall.origin.z)) < BANNER_REACH:
			lamps.append(Vector3(p.x, _spots.layout.height(p.x, p.y), p.y))
	for l in lamps:
		banners.append(_banner(l))
	_hang_ropes(lamps)


## Erster freier Platz für Bühne samt Publikum; sonst der mit den wenigsten Hindernissen.
func _best_stage() -> Transform3D:
	var best := Transform3D()
	var least := 1 << 20
	for out in OUTS:
		for side in SIDES:
			var xf := hall * Transform3D(Basis(Vector3.UP, PI), Vector3(-side, 0.0, out))
			xf.origin.y = _spots.layout.height(xf.origin.x, xf.origin.z)
			var hits := _blocked(xf)
			if hits < least:
				least = hits
				best = xf
			if hits == 0:
				return xf
	return best


## Wie viele Messpunkte der Fläche (Bühne, Treppe, Publikum) belegt sind.
func _blocked(xf: Transform3D) -> int:
	var hits := 0
	var z := -STAGE.z * 0.5 - PIT
	while z <= STAGE.z * 0.5 + 0.3:
		var x := -STAGE.x * 0.5 - 0.3
		while x <= STAGE.x * 0.5 + 0.3:
			var p := xf * Vector3(x, 0.0, z)
			if not _spots.is_free(Vector2(p.x, p.z), 0.3, 0.4, 0.2):
				hits += 1
			x += 0.6
		z += 0.6
	return hits


## Zwei versetzte Reihen mit einem Gang in der Mitte, damit man zur Treppe kommt.
func _seats() -> void:
	var front := -STAGE.z * 0.5 - STEPS
	for row in 2:
		for x: float in ([-2.7, -1.75, 1.6, 2.6] if row == 0 else [-3.1, -2.2, -1.25, 1.15, 2.1, 3.0]):
			var wobble := sin(x * 7.3 + row * 2.1)
			var at := stage * Vector3(x + wobble * 0.12, 0.0, front - 1.35 - row * 1.35 - wobble * 0.18)
			at.y = _spots.layout.height(at.x, at.z)
			var to := stage * Vector3(0.0, 0.0, 0.2) - at
			crowd.append(Transform3D(Basis.looking_at(Vector3(to.x, 0.0, to.z).normalized(), Vector3.UP), at))


## Das Tuch hängt längs der Straße, nie über der Fahrbahn.
func _banner(l: Vector3) -> Transform3D:
	var net := _spots.layout.roads
	var hit := net.nearest(l.x, l.z)
	var along := hall.basis.x
	if hit.road >= 0:
		var c := net.point_at(hit.road, hit.s)
		var out := Vector3(c.x - l.x, 0.0, c.y - l.z)
		if out.length() < 9.0 and out.length() > 0.5:
			along = out.normalized().cross(Vector3.UP)
	if along.dot(hall.basis.x) < 0.0:
		along = -along
	return Transform3D(Basis(along, Vector3.UP, along.cross(Vector3.UP)), l + Vector3.UP * BANNER_Y)


## Wimpel zwischen benachbarten Laternen auf dem Platz, dazu von der Bühne zu den beiden nächsten.
func _hang_ropes(lamps: Array[Vector3]) -> void:
	var near: Array[Vector3] = []
	var inv := hall.affine_inverse()
	for l in lamps:
		var q := inv * l
		if q.z > 14.0 and q.z < 36.0 and absf(q.x) < 26.0:
			near.append(l)
	near.sort_custom(func(a: Vector3, b: Vector3) -> bool: return (inv * a).x < (inv * b).x)
	for i in near.size() - 1:
		if near[i].distance_to(near[i + 1]) <= ROPE_MAX:
			ropes.append(_rope(near[i] + Vector3.UP * ROPE_Y, near[i + 1] + Vector3.UP * ROPE_Y))
	near.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(stage.origin) < b.distance_squared_to(stage.origin))
	var ends := near.slice(0, 2)
	ends.sort_custom(func(a: Vector3, b: Vector3) -> bool: return (stage.affine_inverse() * a).x < (stage.affine_inverse() * b).x)
	for i in ends.size():
		var side := -1.0 if i == 0 and ends.size() > 1 else 1.0
		arch_ropes.append(_rope(stage * Vector3(ARCH.x * side, ARCH.y, ARCH.z), ends[i] + Vector3.UP * ROPE_Y))


static func _rope(a: Vector3, b: Vector3) -> Dictionary:
	return {"a": a, "b": b, "sag": clampf(a.distance_to(b) * 0.035, 0.2, 0.5)}


## Punkt auf einer Leine, t von 0 bis 1.
static func rope_at(r: Dictionary, t: float) -> Vector3:
	return (r.a as Vector3).lerp(r.b, t) + Vector3.DOWN * float(r.sag) * (1.0 - pow(t * 2.0 - 1.0, 2.0))


# --- Umspannwerk ------------------------------------------------------------------------

## Tafel vor dem Zaun, auf der anderen Seite des Tors als das Schild des Netzbetreibers.
func _substation(lot: Dictionary) -> void:
	var b := TownLife.house_transform(lot)
	for x in BOARD_SIDES:
		var xf := b * Transform3D(Basis(Vector3.UP, PI), Vector3(x, 0.0, float(lot.size.y) * 0.5 + BOARD_OUT))
		if not _board_fits(xf):
			continue
		xf.origin.y = _spots.layout.height(xf.origin.x, xf.origin.z)
		board = xf
		has_board = true
		return


func _board_fits(xf: Transform3D) -> bool:
	for x: float in [-1.5, 0.0, 1.5]:
		var p := xf * Vector3(x, 0.0, 0.0)
		if not _spots.is_free(Vector2(p.x, p.z), 0.7, 0.8, -1.0):
			return false
	return true
