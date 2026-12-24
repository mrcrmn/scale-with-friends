class_name AnglerBot
extends Node
## Lässt den eigenen Blob von selbst angeln (Vorführung und Prüfung).

var hand: RodHand
var bot: FishBot
var rounds := 1                  ## so viele Fische, danach legt er die Hände in den Schoß
var quick := false               ## Vorführung: Der Fisch ist schon müde
var nets := true                 ## false: wartet am Boot, bis jemand den Kescher hält
var _was := Angler.Phase.READY


func _init(h: RodHand, skill := 0.95, how_many := 1) -> void:
	hand = h
	bot = FishBot.new(skill, 7)
	rounds = how_many
	name = "AnglerBot"


func _process(dt: float) -> void:
	var a := hand.angler
	if a.phase == Angler.Phase.READY and _was >= Angler.Phase.BITE:
		rounds -= 1
	if quick and a.phase == Angler.Phase.FIGHT and _was != a.phase:
		a.fight.energy = 0.2
		a.fight.distance = minf(a.fight.distance, 7.0)
	if a.phase != _was and OS.has_feature("editor"):
		print("ANGELN %.1f s: %s" % [Time.get_ticks_msec() / 1000.0, Angler.Phase.keys()[a.phase]])
	_was = a.phase
	if rounds <= 0 and a.phase == Angler.Phase.READY:
		hand.bot = {}
		queue_free()
		return
	var keys := bot.step(dt, a)
	if not nets:
		keys.net = false
	hand.bot = keys


func _exit_tree() -> void:
	if is_instance_valid(hand):
		hand.bot = {}
