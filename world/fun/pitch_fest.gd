class_name PitchFest
extends RefCounted
## Feierlaune bei Pitch & Guess: Aus dem Unterschied zwischen zwei Ständen (PitchTable.seen) werden
## Klang, Konfetti und Worte über den Köpfen. Läuft auf jedem Rechner für sich, übertragen wird nichts.

const S := PitchRound.Stage
const VERDICTS := ["Back to the garage!", "Seed money!", "Series A!", "Unicorn!"]
const WORD_S := 4.0

var table: PitchTable
var _wrong := 0


func _init(t: PitchTable) -> void:
	table = t


## Neuer Stand ist da, was war der vorige.
func react(was: Dictionary) -> void:
	var now := table.seen
	var mine: bool = table.plays(table.me())
	var before: int = was.get("stage", S.LOBBY)
	if now.stage != before or now.turn != was.get("turn", 0):
		_wrong = 0
		match int(now.stage):
			S.READY:
				if mine:
					Sfx.play("bell" if table.draws(table.me()) else "ui_notify", null, -8.0)
			S.DRAW:
				if mine:
					Sfx.play("cap_off", null, -6.0)
			S.REVEAL:
				_reveal()
			S.OVER:
				_winners()
		if now.stage != S.REVEAL:
			return
	elif (now.players as Array).size() != (was.get("players", []) as Array).size() and table.board >= 0:
		Sfx.play("pop", _head(now.players[-1]), -4.0)
	for peer: int in _fresh("solved", was):
		if peer != now.drawer:
			_cheer(peer, 3.0)
			Sfx.play("sparkle", _head(peer), 0.0)
			_word(table.tr("Got it!"), _head(peer), UiKit.MINT, 0.2, 1.6)
	for peer: int in _fresh("out", was):
		Sfx.play("fail", _head(peer), -6.0)
		_word(table.tr("No idea!"), _head(peer), UiKit.ALARM, 0.18, 1.6)
	var missed := (now.get("wrong", []) as PackedInt32Array).size() if now.has("wrong") else 0
	if missed > _wrong:
		Sfx.play("ui_deny", null, -2.0)
	_wrong = missed


func tick(second: int) -> void:
	if second > 0 and second <= 5:
		Sfx.play("ui_hover", null, 2.0, 1.3)
	elif second == int(PitchTable.HURRY_S):
		Sfx.play("bell", null, -10.0, 1.2)


func _fresh(key: String, was: Dictionary) -> Array:
	var old: Array = was.get(key, []) if was.get("turn") == table.seen.turn else []
	return (table.seen.get(key, []) as Array).filter(func(p: int) -> bool: return not (p in old))


## Der Begriff springt über das Board, die Punkte über die Köpfe.
func _reveal() -> void:
	var now := table.seen
	var hits: int = (now.solved as Array).size()
	var b := table.place()
	if b:
		_word(table.tr(now.word), b.to_global(Vector3(0, 0.72, 0.12)), UiKit.BUTTER if hits > 0 else UiKit.MUTE, 0.26, WORD_S)
	for peer: int in now.gains:
		if now.gains[peer] > 0:
			_word("+%d" % now.gains[peer], _head(peer) + Vector3.UP * 0.75, UiKit.BUTTER, 0.24, 2.4)
			_cheer(peer, 3.0)
	if hits == 0:
		Sfx.play("fail", null, -6.0)
		return
	Sfx.play("success", null, -4.0)
	if hits == (now.players as Array).size() - 1:
		Sfx.play("confetti", null, -8.0)
		_confetti(b, 130)
	else:
		_confetti(b, 56)


## Aus den oberen Ecken des Boards, damit das Bild frei bleibt.
func _confetti(b: Whiteboard, count: int) -> void:
	if b == null or not Fx._on():
		return
	var ground := Fx.stage.ground_below(b.to_global(Vector3(0, 0, 0.6)))
	for s: float in [-1.0, 1.0]:
		var at := b.to_global(Vector3(s * 0.9, 0.45, 0.1))
		var dir := b.global_basis * Vector3(-s * 0.25, 1.0, 0.55)
		Fx.stage.burst(FxParticles.Form.CONFETTI, count / 2, at, {"colors": Fx.PARTY, "dir": dir, "spread": 0.35, "speed": Vector2(1.8, 5.0),
			"gravity": 4.6, "life": Vector2(1.6, 2.8), "size": Vector2(0.04, 0.075), "ground": ground, "over": 0.1})
		Fx.stage.burst(FxParticles.Form.STAR, 9, at, {"colors": Fx.GOLD, "dir": dir, "spread": 0.4, "speed": Vector2(1.4, 3.0),
			"gravity": 4.0, "life": Vector2(0.8, 1.4), "size": Vector2(0.06, 0.11), "ground": ground})


## Schluss: Alle erfahren, was die Investoren dazu sagen, die Sieger stehen im Konfetti.
func _winners() -> void:
	var now := table.seen
	var winners: Array = now.winners
	if winners.is_empty():
		return
	var rank := verdict()
	var places: Array[Vector3] = []
	for peer: int in winners:
		_cheer(peer, 6.0)
		var blob: Variant = table.world.blobs.get(peer)
		if is_instance_valid(blob):
			places.append((blob as Node3D).global_position)
	var great := rank == 3
	Sfx.play("fanfare_big" if great else "fanfare" if rank > 0 else "success", null, -3.0)
	if not Fx._on():
		return
	var names := winners.map(table.name_of)
	var line: String = table.tr("%s wins") % names[0] if names.size() == 1 else table.tr("%s win") % " & ".join(names)
	Fx.stage.overlay.banner(line, table.tr(VERDICTS[rank]), UiKit.BUTTER if rank > 0 else UiKit.LILAC,
		Milestones.Tier.HUGE if great else Milestones.Tier.BIG)
	Fx.party(places, 120 if great else 60 if rank > 0 else 24, great)


## Urteil über die beste Punktzahl, siehe PitchRound.verdict().
func verdict() -> int:
	var best := 0
	for p: int in table.seen.players:
		best = maxi(best, table.seen.scores.get(p, 0))
	return PitchRound.verdict(best, table.seen.get("turns", 0))


func _head(peer: int) -> Vector3:
	var blob: Variant = table.world.blobs.get(peer)
	return (blob as Node3D).global_position + Vector3.UP * 1.45 if is_instance_valid(blob) else Vector3.ZERO


func _cheer(peer: int, seconds: float) -> void:
	var blob: Variant = table.world.blobs.get(peer)
	if is_instance_valid(blob) and blob is Blob and (blob as Blob).visual:
		(blob as Blob).visual.face.cheer(seconds)


## Über dem eigenen Kopf wäre es nicht zu sehen.
func _word(text: String, at: Vector3, color: Color, size: float, life: float) -> void:
	if Fx._on() and at != Vector3.ZERO and at.distance_to(Fx.stage.view().global_position) > 0.7:
		Fx.stage.word(text, at, color, size, life)
