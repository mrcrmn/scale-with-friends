class_name ShelterMap
extends RefCounted
## Karte der Dachhöhen rings um die Kamera: Strahlen von oben auf die Welt sagen je Feld, wie hoch das
## Oberste liegt. Was tiefer liegt, bleibt trocken (Garage, Halle, Tunnel, unter Brücken und
## Vordächern). Die Karte läuft als Ring mit: Jedes Feld der Welt hat einen festen Platz im Bild,
## beim Gehen wird nur nachgemessen, was neu dazukommt.

const CELLS := 96
const TOP := 400.0           ## Start der Strahlen, über allen Bergen
const BOTTOM := -60.0
const OPEN := -1000.0        ## nichts getroffen: alles im Freien
const LAYER := 1             ## Physikebene „welt“
const STRIDE := 2            ## erst nach so vielen Feldern rückt die Karte nach
const NOWHERE := Vector2i(1 << 20, 0)

var cell: float              ## Feldgröße in m
var size: float              ## Kantenlänge in m
var texture: ImageTexture
var centre := Vector2.ZERO

var _image: Image
var _known := PackedInt64Array()   ## je Platz: welches Weltfeld dort steht
var _todo: Array[Vector2i] = []
var _at := NOWHERE
var _query := PhysicsRayQueryParameters3D.new()


func _init(cell_size: float) -> void:
	cell = cell_size
	size = cell * CELLS
	_image = Image.create_empty(CELLS, CELLS, false, Image.FORMAT_RH)
	_image.fill(Color(OPEN, 0, 0))
	texture = ImageTexture.create_from_image(_image)
	_known.resize(CELLS * CELLS)
	_known.fill(-1)
	_query.collision_mask = LAYER


## Misst bis zu rays Felder nach. Rückgabe: noch offene Felder.
func update(space: PhysicsDirectSpaceState3D, eye: Vector3, rays: int) -> int:
	var now := Vector2i(floori(eye.x / cell), floori(eye.z / cell))
	if maxi(absi(now.x - _at.x), absi(now.y - _at.y)) >= STRIDE:
		_collect(now)
	if _todo.is_empty():
		return 0
	while rays > 0 and not _todo.is_empty():
		if _measure(space, _todo.pop_back()):
			rays -= 1
	texture.update(_image)
	return _todo.size()


## Felder, die noch auf ihren Strahl warten.
func pending() -> int:
	return _todo.size()


## Alles vergessen, z. B. wenn der Regen neu beginnt (inzwischen kann ein Tor auf sein).
func forget() -> void:
	_known.fill(-1)
	_at = NOWHERE


func height(p: Vector2) -> float:
	return _image.get_pixelv(slot(Vector2i(floori(p.x / cell), floori(p.y / cell)))).r


## Platz eines Weltfelds im Bild. Der Shader liest mit Wiederholung bei Welt / size.
static func slot(at: Vector2i) -> Vector2i:
	return Vector2i(posmod(at.x, CELLS), posmod(at.y, CELLS))


static func key(at: Vector2i) -> int:
	return (at.x + 100000) * 1000000 + at.y + 100000


## Karte nach now verschieben: Neu sind nur die Streifen, die dabei dazukommen.
func _collect(now: Vector2i) -> void:
	var half := CELLS / 2
	var old := Rect2i(_at - Vector2i(half, half), Vector2i(CELLS, CELLS))
	var new := Rect2i(now - Vector2i(half, half), Vector2i(CELLS, CELLS))
	_at = now
	centre = (Vector2(now) + Vector2(0.5, 0.5)) * cell
	if not old.intersects(new):
		_todo.clear()
	for y in range(new.position.y, new.end.y):
		if y >= old.position.y and y < old.end.y:
			for x in range(new.position.x, mini(old.position.x, new.end.x)):
				_todo.append(Vector2i(x, y))
			for x in range(maxi(old.end.x, new.position.x), new.end.x):
				_todo.append(Vector2i(x, y))
		else:
			for x in range(new.position.x, new.end.x):
				_todo.append(Vector2i(x, y))
	if _todo.size() == CELLS * CELLS:   # erstes Füllen: von der Mitte nach außen
		_todo.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a - now).length_squared() > (b - now).length_squared())


## Rückgabe: ob dafür ein Strahl nötig war (sonst schon bekannt oder nicht mehr auf der Karte).
func _measure(space: PhysicsDirectSpaceState3D, at: Vector2i) -> bool:
	var s := slot(at)
	var i := s.y * CELLS + s.x
	var off := at - _at + Vector2i(CELLS / 2, CELLS / 2)
	if _known[i] == key(at) or off.x < 0 or off.y < 0 or off.x >= CELLS or off.y >= CELLS:
		return false
	var p := (Vector2(at) + Vector2(0.5, 0.5)) * cell
	_query.from = Vector3(p.x, TOP, p.y)
	_query.to = Vector3(p.x, BOTTOM, p.y)
	var hit := space.intersect_ray(_query)
	_known[i] = key(at)
	_image.set_pixelv(s, Color(hit.position.y if hit else OPEN, 0, 0))
	return true
