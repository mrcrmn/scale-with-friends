class_name BarCheck
extends Node
## --bartest: Host und Gast in der Bar. Der Host wirft schon allein, bevor der Gast beitritt; der Gast
## versucht Verbotenes, bestellt am Tresen, dann spielen beide 301 gegeneinander, einer steht dabei im
## Weg. Am Ende vergleichen sie den Stand, die Bestmarken überstehen den Spielstand, und der Gast geht
## mitten in der Revanche. Mit --load: Bestmarken aus dem Spielstand nennen. Exit-Code 0/1.

const TIMEOUT := 110.0            ## s, ohne die Ladezeit des Gasts
const LOADING := 90.0             ## s, die der Host auf den Gast wartet: Der baut seine Welt erst nach dem Beitritt auf

var world: Node
var bot: DartBot
var _t := 0.0
var _alone := false                ## Host: wartet noch auf den ladenden Gast
var _over := false
var _step := "Start"
var _said := {}                    ## was die Gegenseite gemeldet hat → Wert


func _init(w: Node) -> void:
	world = w
	name = "BarCheck"


func _ready() -> void:
	if Args.load_name != "":
		_loaded.call_deferred()
	elif Net.is_host():
		_host.call_deferred()
	else:
		_guest.call_deferred()


func _process(delta: float) -> void:
	_t += delta
	if _t > (LOADING if _alone else TIMEOUT) and not _over:
		_finish(false, "Zeitüberschreitung bei „%s“" % _step)


func _darts() -> DartsSync:
	return world.darts


func _shown() -> MatchState:
	return _darts().shown.state


## Alles, was bei beiden gleich sein muss (die Uhr läuft auf jedem Rechner für sich).
func _state() -> Array:
	var d := _darts().shown.to_dict()
	d.match.erase("time")
	d.erase("rest")
	return [d, _darts().records.to_dict()]


# --- Host ----------------------------------------------------------------------------------

func _host() -> void:
	if not await _start():
		return
	_step = "allein werfen"
	_darts().ask(&"join")
	_darts().ask(&"start")
	bot.on = true
	if not await _until(func() -> bool: return _darts().shown.hits.size() >= 2):
		return
	bot.on = false
	print("BARTEST Host wirft allein: noch %d Punkte, Gäste: %d" % [_shown().score(_darts().me()), Net.players.size() - 1])
	_step = "Gast vergleicht den Snapshot"
	_alone = true
	if not await _until(func() -> bool: return _said.has("snapshot")):
		return
	_alone = false
	_t = 0.0
	if not _same(_state(), _said.snapshot, "spät beigetreten"):
		return
	_step = "Verbotenes und Tresen"
	if not await _until(func() -> bool: return _said.has("bier")):
		return
	if not _same(_state(), _said.snapshot, "nach verbotenen Anfragen"):
		return
	# Der Host hört auf, dann spielen beide
	_darts().ask(&"leave")
	_darts().ask(&"join")
	_say("neu", true)
	_step = "zu zweit anfangen"
	if not await _until(func() -> bool: return _shown().players.size() == 2):
		return
	_darts().ask(&"start")
	if not await _first_round():
		return
	# Kurz vor dem Ende weiter, sonst dauert die Prüfung zu lange
	_step = "ausmachen"
	var g := _darts().game
	for p in g.state.players:
		g.state.set_score(p, 40)
	g.before = 40
	_darts()._tell({})
	if not await _until(func() -> bool: return _shown().phase == MatchState.Phase.OVER):
		return
	if _shown().winners.size() != 1 or _shown().score(_shown().winners[0]) != 0:
		_finish(false, "kein klarer Sieger: %s %s" % [_shown().winners, _shown().scores])
		return
	_step = "Endstand vergleichen"
	if not await _until(func() -> bool: return _said.has("ende")):
		return
	if not _same(_state(), _said.ende, "Partie zu Ende"):
		return
	if not _check_save():
		return
	# Revanche, der Gast geht mittendrin
	_step = "Revanche"
	_darts().ask(&"start")
	if not await _until(func() -> bool: return Net.players.size() == 1 and _shown().players.size() == 1):
		return
	if not await _until(func() -> bool: return _shown().is_turn(_darts().me())):
		return
	_finish(true, "Host: gleicher Stand, Tresen und Spielstand stimmen, die Partie geht ohne den Gast weiter")


func _check_save() -> bool:
	var before := _darts().records.to_dict()
	if int(before.turn) <= 0 or int(before.darts) <= 0:
		_finish(false, "keine Bestmarken nach der Partie: %s" % before)
		return false
	var d := SaveGame.decode(SaveGame.encode(world.saver.capture().merged({"version": 1})))
	var again := DartRecords.new()
	again.apply_dict((d.get("world", {}) as Dictionary).get("darts"))
	if again.to_dict() != before:
		_finish(false, "Spielstand: %s ≠ %s" % [before, again.to_dict()])
		return false
	if Args.save_name != "":
		world.saver.enabled = true
		world.saver.save()
	print("BARTEST Bestmarken %s" % [before.values()])
	return true


func _loaded() -> void:
	await get_tree().create_timer(0.5).timeout
	print("BARTEST Bestmarken %s" % [_darts().records.to_dict().values()])
	_finish(true, "geladen")


# --- Gast ----------------------------------------------------------------------------------

func _guest() -> void:
	_step = "Snapshot"
	if not await _until(func() -> bool: return world.sync.has_snapshot and world.local_blob != null):
		return
	if not await _start():
		return
	_say("snapshot", _state())
	_step = "Verbotenes"
	var d := _darts()
	d._req_throw.rpc_id(1, Vector3(0, 0, 2.6), Vector2.ZERO)      # nicht dran
	d._req_throw.rpc_id(1, Vector3(NAN, 0, 2.6), Vector2(INF, 0))
	d._req.rpc_id(1, &"join")                                     # mitten in der Partie
	d._req.rpc_id(1, &"start")
	d._req.rpc_id(1, &"quatsch")
	var drink: StringName = BarTab.MENU[0]
	world.fun.order_drink(drink)                                  # von der Wurflinie aus: zu weit weg
	await _wait(0.8)
	if _has(drink):
		_finish(false, "Getränk quer durch den Raum bekommen")
		return
	_step = "Tresen"
	bot.on = false
	world.local_blob.global_position = world.bar.to_global(Vector3(3.85, 0.05, 7.1))
	await _wait(0.5)
	world.fun.order_drink(drink)
	if not await _until(func() -> bool: return _has(drink)):
		return
	print("BARTEST Gast: %s am Tresen bekommen" % drink)
	_say("bier", true)
	_step = "mitmachen"
	if not await _until(func() -> bool: return _said.has("neu") and _shown().phase != MatchState.Phase.PLAY and _shown().players.size() == 1):
		return
	bot.go(-0.2)
	await _wait(0.3)
	d.ask(&"join")
	if not await _until(func() -> bool: return _shown().phase == MatchState.Phase.PLAY and _shown().players.size() == 2):
		return
	if not await _first_round():
		return
	_step = "ausmachen"
	if not await _until(func() -> bool: return _shown().phase == MatchState.Phase.OVER):
		return
	await _wait(0.3)
	_say("ende", _state())
	_step = "Revanche"
	if not await _until(func() -> bool: return _shown().phase == MatchState.Phase.PLAY):
		return
	await _wait(1.0)
	_finish(true, "Gast: mitgespielt, bestellt, verglichen")


func _has(id: StringName) -> bool:
	return world.local_blob.inventory.hotbar.any(func(it: ItemInstance) -> bool: return it != null and it.data.id == id)


# --- Gemeinsames ---------------------------------------------------------------------------

## Erste Runde: Wer nicht anfängt, stellt sich in die Bahn und bekommt den ersten Pfeil ab.
func _first_round() -> bool:
	_step = "im Weg stehen"
	var me := _darts().me()
	if not await _until(func() -> bool: return _shown().phase == MatchState.Phase.PLAY):
		return false
	if _shown().is_turn(me):
		bot.on = false
		bot.go(0.2)
		if not await _until(func() -> bool: return _said.has("im weg")):
			return false
		await _wait(0.6)                   # bis die Stelle des anderen überall angekommen ist
		bot.on = true
		if not await _until(func() -> bool: return _said.has("getroffen")):
			return false
	else:
		bot.on = false
		bot.go(0.1, -1.2)
		await _wait(0.3)
		_say("im weg", true)
		if not await _until(func() -> bool: return _darts().corner.stuck_in(world.local_blob) > 0 and _shown().score(_shown().current()) < DartMatch.START):
			return false
		print("BARTEST %s hat einen Pfeil abbekommen, gezählt wurden %d Punkte" % ["Host" if Net.is_host() else "Gast", DartMatch.START - _shown().score(_shown().current())])
		_say("getroffen", true)
		bot.go(-0.2)
		bot.on = true
	_step = "erste Runde"
	return await _until(func() -> bool: return _shown().round_no >= 2)


func _start() -> bool:
	if not await _until(func() -> bool: return _darts() != null and _darts().hand != null):
		return false
	bot = DartBot.new(world)
	bot.on = false
	world.add_child(bot)
	bot.go(0.2 if Net.is_host() else -0.5)
	await _wait(0.3)
	return true


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


## Der Gegenseite etwas melden.
func _say(what: String, value: Variant) -> void:
	_heard.rpc(what, value)


@rpc("any_peer", "call_remote", "reliable")
func _heard(what: String, value: Variant) -> void:
	_said[what] = value


func _same(a: Array, b: Array, what: String) -> bool:
	if var_to_str(a) == var_to_str(b):
		print("BARTEST gleich (%s): Runde %d, Punkte %s, Pfeile in der Scheibe %d" % [what, a[0].match.round, a[0].match.scores.values(), a[0].hits.size()])
		return true
	_finish(false, "%s: %s ≠ %s" % [what, a, b])
	return false


func _until(ready: Callable) -> bool:
	while not ready.call():
		if _over:
			return false
		await get_tree().process_frame
	return not _over


func _finish(ok: bool, text: String) -> void:
	if _over:
		return
	_over = true
	print("BARTEST %s: %s" % ["ok" if ok else "FEHLER", text])
	await get_tree().create_timer(0.5).timeout
	get_tree().quit(0 if ok else 1)
