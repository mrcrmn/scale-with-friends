class_name PoolRules
extends RefCounted
## Regeln am Billardtisch, getrennt von der Rechnung: Jede Seite hat drei eigene Kugeln, danach die
## schwarze. Wer eine eigene versenkt, bleibt dran. Nach einem Foul liegt die Weiße wieder auf dem
## Startpunkt und die anderen sind dran. Schwarz zu früh oder mit Foul versenkt heißt verloren.

const SIDES := 2
const PER_SIDE := 3

## Wie ein Stoß ausging (id für Text und Klang)
const MISS := &"miss"               ## nichts gefallen, die anderen sind dran
const GOOD := &"good"               ## eigene Kugel versenkt, noch einmal
const SCRATCH := &"scratch"         ## Foul: Weiße gefallen
const WRONG := &"wrong"             ## Foul: falsche Kugel zuerst
const AIR := &"air"                 ## Foul: nichts getroffen
const WON := &"won"                 ## Schwarz sauber versenkt
const EARLY := &"early"             ## Schwarz zu früh oder mit Foul
const FOULS: Array[StringName] = [SCRATCH, WRONG, AIR]


## Seite, zu der die Kugel gehört: 0 oder 1, −1 für Weiß und Schwarz.
static func side_of(ball: int) -> int:
	return (ball - 1) / PER_SIDE if ball >= 1 and ball <= SIDES * PER_SIDE else -1


## Kugeln dieser Seite, die noch liegen.
static func left(table: PoolTable, side: int) -> Array[int]:
	var out: Array[int] = []
	for i in range(1 + side * PER_SIDE, 1 + (side + 1) * PER_SIDE):
		if table.down[i] == 0:
			out.append(i)
	return out


## Kugeln, die diese Seite jetzt anspielen darf: die eigenen, danach nur noch die schwarze.
static func targets(table: PoolTable, side: int) -> Array[int]:
	var out := left(table, side)
	if out.is_empty():
		out.append(PoolTable.BLACK)
	return out


## Fertigen Stoß werten. before: erlaubte Kugeln vor dem Stoß (targets). Ergebnis: {"kind": …,
## "foul": bool, "again": bool, "winner": Seite oder −1, "fallen": Kugeln}
static func judge(table: PoolTable, side: int, before: Array[int]) -> Dictionary:
	var fallen := table.fallen.duplicate()
	var kind := MISS
	if PoolTable.WHITE in fallen:
		kind = SCRATCH
	elif table.first_hit < 0:
		kind = AIR
	elif table.first_hit not in before:
		kind = WRONG
	elif fallen.any(func(i: int) -> bool: return side_of(i) == side):
		kind = GOOD
	var out := {"kind": kind, "foul": kind in FOULS, "again": kind == GOOD, "winner": -1, "fallen": fallen}
	if PoolTable.BLACK in fallen:
		var clean: bool = not out.foul and before == ([PoolTable.BLACK] as Array[int])
		out.kind = WON if clean else EARLY
		out.again = false
		out.winner = side if clean else 1 - side
	return out
