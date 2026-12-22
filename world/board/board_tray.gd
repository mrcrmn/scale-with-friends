class_name BoardTray
extends RefCounted
## Ablage eines Whiteboards: vier Stifte und ein Schwamm, je ein Platz. Der Host merkt sich, welches
## Exemplar (uid) gerade unterwegs ist, und holt es zurück, wenn es liegen bleibt oder verschwindet.
## Ein Stift existiert nur, solange seine uid hier eingetragen ist: So gibt es nie zwei davon.

enum Where { HELD, FAR, LOOSE, ALONE, GONE, LOST }

const SLOTS: Array[StringName] = [&"stift_schwarz", &"stift_blau", &"stift_rot", &"stift_gruen", &"schwamm"]
## Nach so vielen Sekunden findet ein Exemplar von selbst zurück
const LIMITS := {
	Where.FAR: 150.0,       ## steckt bei jemandem, der längst woanders ist
	Where.LOOSE: 180.0,     ## liegt herum, aber jemand ist in der Nähe
	Where.ALONE: 45.0,      ## liegt herum und keiner kümmert sich
	Where.GONE: 8.0,        ## weder in der Welt noch in einem Inventar (Besitzer weg)
	Where.LOST: 0.0,        ## unter die Welt gefallen
}

var out := PackedInt64Array([0, 0, 0, 0, 0])      ## je Platz: 0 = liegt da, sonst uid

var _wait := PackedFloat32Array([0, 0, 0, 0, 0])


static func slot_for(id: StringName) -> int:
	return SLOTS.find(id)


func is_home(slot: int) -> bool:
	return slot >= 0 and slot < SLOTS.size() and out[slot] == 0


## Platz, zu dem dieses Exemplar gehört, oder −1.
func slot_of(uid: int) -> int:
	return out.find(uid) if uid != 0 else -1


func give(slot: int, uid: int) -> bool:
	if not is_home(slot) or uid == 0:
		return false
	out[slot] = uid
	_wait[slot] = 0.0
	return true


func take_back(uid: int) -> int:
	var slot := slot_of(uid)
	if slot >= 0:
		out[slot] = 0
		_wait[slot] = 0.0
	return slot


## Fremdes Exemplar der gleichen Sorte hier ablegen: Die Boards tauschen ihre Zuständigkeit.
static func swap(here: BoardTray, there: BoardTray, slot: int) -> void:
	there.out[slot] = here.out[slot]
	there._wait[slot] = 0.0
	here.out[slot] = 0
	here._wait[slot] = 0.0


## Zeit vergeht. true = jetzt zurückholen. Die Uhr läuft als Anteil weiter, damit ein kurzer
## Besuch am liegenden Stift sie nicht zurückstellt; in der Hand beginnt sie von vorn.
func tick(slot: int, where: Where, delta: float) -> bool:
	if is_home(slot):
		return false
	if where == Where.HELD:
		_wait[slot] = 0.0
		return false
	var limit: float = LIMITS[where]
	_wait[slot] += delta / limit if limit > 0.0 else 1.0
	return _wait[slot] >= 1.0


func set_all(list: PackedInt64Array) -> void:
	if list.size() == SLOTS.size():
		out = list.duplicate()
