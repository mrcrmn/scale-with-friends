class_name PitchDeck
extends Resource
## Begriffe für Pitch & Guess (data/pitch/words.tres), nach Themen sortiert. Die falschen Antworten
## kommen zur Hälfte aus dem Thema des gesuchten Begriffs und zur anderen aus einem zweiten: So sind
## sie ähnlich, und kein Begriff fällt als Einzelgänger auf.

const OPTIONS := 6
const PATH := "res://data/pitch/words.tres"

## Thema → Begriffe (englisch, übersetzt wird erst beim Anzeigen)
@export var topics: Dictionary[StringName, PackedStringArray] = {}


static func standard() -> PitchDeck:
	return load(PATH) as PitchDeck


func words() -> PackedStringArray:
	var out := PackedStringArray()
	for t in topics:
		out.append_array(topics[t])
	return out


func topic_of(word: String) -> StringName:
	for t in topics:
		if topics[t].has(word):
			return t
	return &""


## Nächster Begriff, der noch nicht dran war. allowed: nur diese (leer = alle). Sind alle verbraucht,
## fängt die Liste von vorn an; used wird dann geleert.
func draw_word(rng: RandomNumberGenerator, used: Dictionary, allowed := PackedStringArray()) -> String:
	var pool := allowed if not allowed.is_empty() else words()
	var fresh := _without(pool, used)
	if fresh.is_empty():
		for w in pool:
			used.erase(w)
		fresh = pool.duplicate()
	var word := fresh[rng.randi() % fresh.size()]
	used[word] = true
	return word


## Sechs Antworten in zufälliger Reihenfolge, je drei aus zwei Themen. Was schon einmal gesucht war,
## taucht nur auf, wenn es nicht anders geht: Jeder wüsste sofort, dass es das nicht sein kann.
func options_for(rng: RandomNumberGenerator, word: String, used: Dictionary) -> PackedStringArray:
	var home := topic_of(word)
	var others: Array[StringName] = []
	for t in topics:
		if t != home:
			others.append(t)
	var out := PackedStringArray([word])
	out.append_array(_some(rng, topics[home], OPTIONS / 2 - 1, used, word))
	out.append_array(_some(rng, topics[others[rng.randi() % others.size()]], OPTIONS / 2, used, word))
	return _shuffled(rng, out)


func _some(rng: RandomNumberGenerator, from: PackedStringArray, count: int, used: Dictionary, not_this: String) -> PackedStringArray:
	var rest := from.duplicate()
	if rest.has(not_this):
		rest.remove_at(rest.find(not_this))
	var fresh := _shuffled(rng, _without(rest, used))
	for w in _shuffled(rng, rest):
		if not fresh.has(w):
			fresh.append(w)
	return fresh.slice(0, count)


static func _without(list: PackedStringArray, used: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for w in list:
		if not used.has(w):
			out.append(w)
	return out


static func _shuffled(rng: RandomNumberGenerator, list: PackedStringArray) -> PackedStringArray:
	var out := list.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var k := rng.randi_range(0, i)
		var w := out[i]
		out[i] = out[k]
		out[k] = w
	return out
