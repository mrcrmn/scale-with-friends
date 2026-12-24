class_name TaxiDesk
extends RefCounted
## Bereitschaftsdienst für die Firma Pardon („Human in the Loop“, ohne Nodes): wann das nächste Robotaxi stehen
## bleibt, warum, und was es dafür gibt. Liegt in GameSim. Gezählt und bezahlt wird im GigBoard.

const PAUSE := Vector2(2.0, 3.5) ## Spielstunden von einem Einsatz bis zum nächsten
const FIRST := 1.0               ## … und bis zum ersten
const AGAIN := 0.4               ## hat es nicht geklappt (kein Platz, Weg versperrt), geht es bald noch einmal los
const HERO := 5                  ## nach so vielen Einsätzen gibt es den Pylonen-Hut

var on_call := true              ## Schalter in der App „Gigs“
var next_h := -1.0               ## frühestens dann (Spielstunden seit Beginn), −1 = noch nie dran gewesen
var helped := 0                  ## geholfen, seit Spielbeginn
var call: TaxiCall               ## laufender Einsatz, null = alle fahren
var _last: Array[int] = []       ## die letzten Ursachen, damit es abwechselt


## Ist es Zeit für den nächsten? Setzt beim ersten Mal nur die Uhr.
func due(board: GigBoard, now: float, day: int, hours: float) -> bool:
	if call != null or not on_call or not board.tipped or board.tours_left(GigBoard.TAXI, day, hours) == 0:
		return false
	if next_h < 0.0:
		next_h = now + FIRST
	return now >= next_h


## Ursache für den nächsten Einsatz: reihum in zufälliger Folge, der erste ist immer der Pylon auf der Haube.
func pick(rng: RandomNumberGenerator) -> TaxiCall.Cause:
	if _last.is_empty() and helped == 0:
		return TaxiCall.Cause.CONE
	var open: Array[int] = []
	for c: int in TaxiCall.Cause.values():
		if not c in _last:
			open.append(c)
	return open[rng.randi() % open.size()] as TaxiCall.Cause


func begin(cause: TaxiCall.Cause, car: int) -> TaxiCall:
	call = TaxiCall.new(cause)
	call.car = car
	return call


## Der Pylonenring ging nicht aufzustellen: Dann hat es eben ein anderes Problem.
func change(cause: TaxiCall.Cause) -> void:
	call.cause = cause


## Geholfen: {"pay", "tip", "each"}, je Helfer ein Eintrag im GigBoard. Buchen muss, wer aufruft.
func solve(board: GigBoard, now: float, day: int, hours: float, rng: RandomNumberGenerator) -> Dictionary:
	var job := board.find(GigBoard.TAXI)
	var tip := call.tip(job.tip, now)
	var crew := call.helpers.duplicate()
	if crew.is_empty():
		crew.append("Somebody")
	for who in crew:
		board.earn(GigBoard.TAXI, (job.pay + tip) / crew.size(), who, day, hours)
	board.count(GigBoard.TAXI, day, hours)
	call.stage = TaxiCall.Stage.FREE
	helped += 1
	_note(call.cause)
	next_h = now + rng.randf_range(PAUSE.x, PAUSE.y)
	return {"pay": float(job.pay), "tip": tip, "each": (job.pay + tip) / crew.size()}


## Niemand kam, oder das Taxi kam gar nicht erst an (soon): Der Einsatz ist weg, zählt aber nicht.
func drop(now: float, rng: RandomNumberGenerator, soon := false) -> void:
	if call and not soon:
		_note(call.cause)
	call = null
	next_h = now + (AGAIN if soon else rng.randf_range(PAUSE.x, PAUSE.y))


func close() -> void:
	call = null


func _note(cause: int) -> void:
	_last.append(cause)
	if _last.size() == TaxiCall.Cause.size():
		_last = [cause]              # alle einmal dran gewesen: von vorn, aber nicht gleich noch einmal dasselbe


func to_dict() -> Dictionary:
	return {"on_call": on_call, "next": next_h, "helped": helped, "last": _last.duplicate(), "call": call.to_dict() if call else {}}


func load_dict(d: Dictionary) -> void:
	on_call = bool(d.get("on_call", true))
	next_h = float(d.get("next", -1.0))
	helped = int(d.get("helped", 0))
	_last.assign((d.get("last", []) as Array).map(func(c: Variant) -> int: return int(c)))
	var c: Dictionary = d.get("call", {})
	call = TaxiCall.from_dict(c) if not c.is_empty() else null
