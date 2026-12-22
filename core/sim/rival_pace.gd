class_name RivalPace
extends RefCounted
## Tempo der Konkurrenz im Verhältnis zum eigenen Lab (ohne Zustand, siehe RivalMarket).
##
## - Welpenschutz: Liegt das eigene Modell hinter der Referenz, fallen die Sprünge der
##   Konkurrenz kleiner aus. Voll bis zur Seed-Runde, halb bis zur Series A, danach weg.
##   Er senkt nur neue Zuwächse und nimmt niemandem etwas weg: Wer besser baut, bleibt besser.
## - Aufholjagd: Liegt das eigene Modell vorn, holt jedes Lab mit jedem Release zusätzlich
##   einen Teil seines Rückstands auf (RivalData.chase). Platz 1 muss verteidigt werden.

## Kleinster Anteil des üblichen Sprungs bei vollem Schutz
const MERCY_FLOOR := 0.35
## Verhältnis eigene Qualität zu Referenz: darunter voller Schutz, darüber keiner
const MERCY_FROM := 0.75
const MERCY_TO := 1.15
## Schutz nach der Seed-Runde
const MERCY_STARTUP := 0.5


## Stärke des Schutzes je Finanzierungsstand (0–1)
static func mercy(seed_done: bool, series_a_done: bool) -> float:
	if series_a_done:
		return 0.0
	return MERCY_STARTUP if seed_done else 1.0


## Anteil des üblichen Sprungs. player = Qualität des eigenen Live-Modells (0 = noch keins).
static func pace(player: float, ref: float, strength: float) -> float:
	if player <= 0.0 or ref <= 0.0:
		return 1.0
	var behind := 1.0 - clampf(inverse_lerp(MERCY_FROM, MERCY_TO, player / ref), 0.0, 1.0)
	return 1.0 - (1.0 - MERCY_FLOOR) * behind * clampf(strength, 0.0, 1.0)


## Zusätzlicher Sprung eines Labs, das hinter dem eigenen Modell liegt
static func catch_up(player: float, rival: float, chase: float) -> float:
	return maxf(player - rival, 0.0) * clampf(chase, 0.0, 1.0)
