class_name LoserWatch
extends RefCounted
## Schaut einer Partie (MatchState) zu und sagt, wer sie gerade verloren oder gewonnen hat. Wer verliert,
## weiß das Spiel selbst (losers() in DartMatch und PoolMatch); hier kommt dazu, wer mittendrin
## aussteigt: Auch der hat verloren, sonst wäre Weglaufen der billigste Ausweg.

var _live := false
var _players: Array[int] = []      ## wer in der laufenden Partie noch dabei ist


## Nach jeder Änderung der Partie aufrufen; losers liefert die Verlierer am Ende. Gibt {} zurück, wenn
## nichts entschieden ist, sonst {"lost": Array[int], "won": Array[int]}.
func look(state: MatchState, losers: Callable) -> Dictionary:
	var lost: Array[int] = []
	var won: Array[int] = []
	if _live:
		if _people(_players).size() > 1:   # allein oder nur gegen einen Bot darf man einfach gehen
			for p in _people(_players):
				if not state.has(p):
					lost.append(p)
		if state.phase == MatchState.Phase.OVER:
			for p: int in losers.call():
				if not lost.has(p):
					lost.append(p)
			won = state.winners.duplicate()
	_live = state.phase == MatchState.Phase.PLAY
	_players = state.players.duplicate()
	return {} if lost.is_empty() and won.is_empty() else {"lost": lost, "won": won}


static func _people(list: Array[int]) -> Array[int]:
	return list.filter(func(p: int) -> bool: return p > 0)
