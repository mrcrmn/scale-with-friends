class_name Conversation
extends RefCounted
## Ein Gespräch als Folge von Sätzen, ohne Nodes. Der Host führt es und verteilt nur den aktuellen Satz.
##
## Satz: {"text", "args" (für tr(text) % args), "choices": [Antwort], "act", "id"}
## Antwort: {"text", "args", "act", "id"}; act sagt dem Host, was zu tun ist (siehe Act).
##
## Lage (ctx): "who" Person des Haushalts, "hours", "stage" Ärger über die Garage, "visit" wie oft schon
## gesprochen, "holds" Callable(Bedingung) -> bool, "has" Callable(Gefallen) -> bool: hat der Spieler
## dabei, was gebraucht wird?, "asks" bittet diese Person um Gefallen (bei mehreren gleichen Haushalten
## nur der nächste zur Garage)
## "rumor" Gerücht {"text", "args"}, das jeder weitererzählen kann; leer = keins

const ACCEPT := &"accept"
const DECLINE := &"decline"
const GIVE := &"give"          ## Gegenstand übergeben oder Werkzeug zeigen
const REWARD := &"reward"      ## Dank abholen (beim Zeigen des Satzes)
const TOLD := &"told"          ## ausgerichtet (beim Zeigen des Satzes)
const BUY := &"buy"
const BYE := &"bye"

var data: DialogData
var who := 0
var beats: Array[Dictionary] = []
var _i := 0


func _init(dialog: DialogData, ctx: Dictionary, book: FavorBook) -> void:
	data = dialog
	who = int(ctx.get("who", 0))
	if ctx.has("line"):
		beats.append(say(ctx.line))
		return
	var news := book.message_for(data.id)
	var favor := book.asked_by(data.id, who) if ctx.get("asks", true) else null
	if news:
		_tell(news)
	elif favor and book.state(favor.id) != FavorBook.State.DONE:
		_favor(favor, book.state(favor.id), ctx)
	else:
		_small_talk(ctx, favor)


## Ein einzelner Satz, den jemand von sich aus sagt (z. B. an der Haustür).
static func single(dialog: DialogData, person: int, text: String) -> Conversation:
	return Conversation.new(dialog, {"who": person, "line": text}, null)


# --- Ablauf ---------------------------------------------------------------------------------------

func beat() -> Dictionary:
	return beats[_i] if _i < beats.size() else {}


func over() -> bool:
	return _i >= beats.size()


## Weiter mit E. Steht eine Frage im Raum, passiert nichts. Gibt zurück, ob ein neuer Satz kam.
func next() -> bool:
	if over() or not (beat().choices as Array).is_empty():
		return false
	_i += 1
	return not over()


## Antwort wählen (ab 0). Gibt sie zurück oder {}, wenn es sie nicht gibt.
func choose(n: int) -> Dictionary:
	if over():
		return {}
	var choices: Array = beat().choices
	return choices[n] if n >= 0 and n < choices.size() else {}


## Reaktion auf eine Antwort: Diese Sätze kommen jetzt, der Rest ist damit erledigt.
func answer(lines: Array) -> void:
	beats = beats.slice(0, _i + 1)
	for l: Variant in lines:
		beats.append(l if l is Dictionary else say(String(l)))
	_i += 1


static func say(text: String, choices: Array = [], act := &"", id := &"", args: Array = []) -> Dictionary:
	return {"text": text, "args": args, "choices": choices, "act": act, "id": id}


static func reply(text: String, act: StringName, id := &"", args: Array = []) -> Dictionary:
	return {"text": text, "args": args, "act": act, "id": id}


# --- Aufbau ---------------------------------------------------------------------------------------

func _add(lines: Array) -> void:
	for l: String in lines:
		if l != "":
			beats.append(say(l))


func _favor(f: FavorData, state: FavorBook.State, ctx: Dictionary) -> void:
	match state:
		FavorBook.State.NEW:
			_add(Array(f.ask))
			beats.back().choices = [reply(f.yes, ACCEPT, f.id), reply(f.no, DECLINE, f.id)]
		FavorBook.State.READY:
			_thank(f)
			beats[0].act = REWARD
		_:
			beats.append(say(f.waiting))
			var has: Callable = ctx.get("has", Callable())
			if f.hand_over != "" and has.is_valid() and bool(has.call(f)):
				beats.back().choices = [reply(f.hand_over, GIVE, f.id), reply("Not yet", BYE)]


func _thank(f: FavorData) -> void:
	_add(Array(f.thanks))
	beats[0].id = f.id


func _tell(f: FavorData) -> void:
	_add(Array(f.message))
	beats[0].act = TOLD
	beats[0].id = f.id


## Gruß, ein Satz zum Tag und was sonst gerade zu sagen ist. Beim nächsten Mal kommen andere Sätze.
func _small_talk(ctx: Dictionary, done: FavorData) -> void:
	var visit := int(ctx.get("visit", 0))
	if done and visit % 2 == 0:
		_add([done.after])
	else:
		_add([pick(data.lines, DialogLine.Kind.HELLO, ctx, visit)])
	_add([pick(data.lines, DialogLine.Kind.CHAT, ctx, visit)])
	for l in data.lines:
		if l.kind == DialogLine.Kind.HINT and l.fits(ctx):
			_add([l.text])
			break
	var rumor: Dictionary = ctx.get("rumor", {})
	if not rumor.is_empty():
		beats.append(say(rumor.text, [], &"", &"", rumor.args))
	if data.wares.is_empty():
		return
	if beats.is_empty():
		_add(["Yes?"])
	var choices := []
	for w in data.wares:
		choices.append(reply("%s, please (%s)", BUY, w.item.id, [w.item.display_name, w.price()]))
	choices.append(reply("Nothing, thanks", BYE))
	beats.back().choices = choices


## Satz einer Art zur Lage: Es zählen nur die genauesten, unter ihnen geht es mit jedem Besuch reihum.
## Jeder zweite Besuch mischt auch die allgemeinen wieder ein.
static func pick(lines: Array[DialogLine], kind: DialogLine.Kind, ctx: Dictionary, visit: int) -> String:
	var fitting := lines.filter(func(l: DialogLine) -> bool: return l.kind == kind and l.fits(ctx))
	if fitting.is_empty():
		return ""
	var top: int = fitting.map(func(l: DialogLine) -> int: return l.weight()).max()
	var best := fitting.filter(func(l: DialogLine) -> bool: return l.weight() == top)
	var pool: Array = best if visit % 2 == 0 else fitting
	return (pool[(visit / 2) % pool.size()] as DialogLine).text
