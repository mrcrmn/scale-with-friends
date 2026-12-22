class_name DialogLine
extends Resource
## Ein Satz, den jemand sagen kann, und wann er passt. Leere Bedingungen gelten immer.
## Welcher Satz drankommt, entscheidet Conversation: der genaueste passende, bei mehreren reihum.

## HELLO eröffnet das Gespräch, CHAT ist der Satz danach, HINT hängt sich an, sobald „need“ erfüllt ist.
enum Kind { HELLO, CHAT, HINT }

@export var kind := Kind.CHAT
@export_multiline var text := ""
## Person des Haushalts, die das sagt (wie in Stories „people“); -1 = jeder
@export var who := -1
## Uhrzeit von bis (0–24, auch über Mitternacht); gleich = den ganzen Tag
@export_range(0.0, 24.0) var from := 0.0
@export_range(0.0, 24.0) var to := 0.0
## Erst ab dieser Stufe des Ärgers über die Garage (0–3, Footprint)
@export_range(0, 3) var stage := 0
## Nur bis zu dieser Stufe
@export_range(0, 3) var stage_max := 3
## Bedingung mit Namen, z. B. training oder ein Fund (TalkSync.conditions); leer = keine
@export var need: StringName


func fits(ctx: Dictionary) -> bool:
	if who >= 0 and who != int(ctx.get("who", 0)):
		return false
	var now := int(ctx.get("stage", 0))
	if now < stage or now > stage_max:
		return false
	if not is_equal_approx(from, to) and not Household.within(float(ctx.get("hours", 12.0)), from, to):
		return false
	if need == &"":
		return true
	var holds: Callable = ctx.get("holds", Callable())
	return holds.is_valid() and bool(holds.call(need))


## Wie genau der Satz zur Lage passt: Wer mehr verlangt, geht vor.
func weight() -> int:
	return int(who >= 0) + 2 * int(not is_equal_approx(from, to)) + 4 * int(stage > 0) + 8 * int(need != &"")
