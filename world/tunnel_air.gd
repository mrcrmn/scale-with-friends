class_name TunnelAir
extends Node
## Hall im Tunnel: legt über alle Geräusche der Welt einen Nachhall, solange die Kamera in einer
## Röhre steckt. Der direkte Klang bleibt, wie er ist; der Hall kommt nur dazu und blendet über
## viele Meter ein und aus.

const WET := 0.4                 ## Stärke des Halls tief im Tunnel
const EASE := 2.0                ## so schnell folgt der Hall dem Ort (1/s), auch nach einem Sprung
const OFF := 0.002               ## darunter ist nichts mehr zu hören, der Effekt geht aus

var tubes: Array[TunnelTube] = []
var _amount := 0.0
var _bus := -1
var _slot := -1


func _init() -> void:
	name = "Tunnelhall"


func _ready() -> void:
	_bus = AudioServer.get_bus_index(Sfx.BUS_WORLD)
	for i in AudioServer.get_bus_effect_count(_bus):
		if AudioServer.get_bus_effect(_bus, i) is AudioEffectReverb:
			_slot = i
	if _slot < 0:
		_slot = AudioServer.get_bus_effect_count(_bus)
		var hall := AudioEffectReverb.new()
		hall.room_size = 0.8
		hall.damping = 0.45
		hall.spread = 0.8
		hall.hipass = 0.05
		hall.predelay_msec = 30.0
		hall.predelay_feedback = 0.2
		hall.dry = 1.0
		AudioServer.add_bus_effect(_bus, hall)
	_apply(0.0)


func _exit_tree() -> void:
	_apply(0.0)


func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	follow(at(cam.global_position) if cam else 0.0, dt)


## Wie sehr es an diesem Ort nach Tunnel klingt (0–1), über alle Tunnel der Karte.
func at(p: Vector3) -> float:
	var most := 0.0
	for tube in tubes:
		most = maxf(most, tube.closeness(p))
	return most


## Hall ein Stück weiter auf den Zielwert ziehen.
func follow(target: float, dt: float) -> void:
	_apply(lerpf(_amount, target, 1.0 - exp(-dt * EASE)))


func _apply(amount: float) -> void:
	_amount = amount if amount > OFF else 0.0
	reverb().wet = WET * _amount
	var on := _amount > 0.0
	if AudioServer.is_bus_effect_enabled(_bus, _slot) != on:
		AudioServer.set_bus_effect_enabled(_bus, _slot, on)


func reverb() -> AudioEffectReverb:
	return AudioServer.get_bus_effect(_bus, _slot)


func slot() -> int:
	return _slot
