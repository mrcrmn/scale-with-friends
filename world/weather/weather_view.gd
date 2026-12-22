class_name WeatherView
extends Node3D
## Wetter in der Welt: liest die Lage aus der Simulation (Host rechnet, Gäste spiegeln, siehe
## core/sim/weather.gd) und verteilt sie an alles, was man davon sieht, hört und spürt: Himmel
## (SkyWeather über DayNight), nasse Böden und Wind (globale Shader-Parameter), Regen, Blitz, Ton,
## Scheibe und Haftung des Vans. Reine Optik; bei klarem Wetter läuft fast nichts davon.

const STEP := 0.1                 ## s zwischen zwei Blicken in die Simulation
const SHELTER_STEP := 0.2         ## s zwischen zwei Blicken nach oben
const NEAR_CELL := 0.75           ## Feldgrößen der Dachkarten (m)
const FAR_CELL := 3.0
const RAYS := 90                  ## Strahlen je Bild und Karte beim Nachmessen
const RAYS_FIRST := 700           ## solange die Karte noch leer ist
const DAMP := 0.004               ## ab hier gilt der Boden als nass
const CALM := 0.18                ## Wind, bei dem Laub und Gras so schwanken wie ohne Wetter
const GUST := 2.1                 ## Ausschlag je Windstärke
const HURRY := 1.3                ## so viel schneller schwankt es bei vollem Wind
const LEAN := 0.9                 ## so weit legt es sich in den Wind
const STRIKE_NEAR := 260.0        ## näher an der Kamera schlägt nichts ein (m)
const SOUND_SPEED := 340.0        ## m/s
const DIP_RANGE := 1000.0         ## bis hier zucken bei einem Einschlag die Lampen (m)
const DIP := 0.55                 ## so weit gehen sie herunter
const DIP_TIME := 0.7             ## s
const LAMP_GLEAM := 1.6           ## so stark spiegeln sich Straßenlampen in nassem Boden (trocken 0,2)

var world: Node
var now := {}                     ## Weather.at() von eben
var outside := 1.0                ## Kamera: 0 unter Dach bis 1 unter freiem Himmel
var cabin := 0.0                  ## Kamera im Van 0–1
var rain := Rain.new()
var lightning := Lightning.new()
var sound := WeatherSound.new()
var windscreen := Windscreen.new()

var _near := ShelterMap.new(NEAR_CELL)
var _far := ShelterMap.new(FAR_CELL)
var _mapped := false
var _wait := 0.0
var _look_wait := 0.0
var _van_open := 1.0              ## 1 = Van im Freien
var _open_goal := 1.0
var _heard := -1.0                ## bis zu dieser Spielstunde sind die Blitze abgespielt
var _breeze := 0.0
var _dip := INF
var _roof_gap := 0.0              ## Abstand der Kamera zum Dach darüber (m)
var _ray := PhysicsRayQueryParameters3D.new()
var _lamps := {}                  ## Lampen im Freien → ihr Glanz ohne Nässe
var _gleam := 0.0


func _init(game_world: Node) -> void:
	world = game_world
	name = "Weather"
	_ray.collision_mask = ShelterMap.LAYER


func _ready() -> void:
	add_child(rain)
	add_child(lightning)
	add_child(sound)
	add_child(windscreen)
	var van: Van = world.get("van")
	if van:
		van.wet_grip = van_grip
		windscreen.mount(van)


func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set(&"weather_ground", Vector4.ZERO)
	RenderingServer.global_shader_parameter_set(&"weather_roof_at", Vector4.ZERO)
	RenderingServer.global_shader_parameter_set(&"weather_wind", Vector4(1, 0, 0, 0))


func _process(delta: float) -> void:
	var sim: GameSim = Game.sim
	var cam := get_viewport().get_camera_3d()
	if sim == null or cam == null:
		return
	var eye := cam.global_position
	_wait -= delta
	if _wait <= 0.0:
		_wait = STEP
		_read(sim)
	_look_up(delta, eye)
	_sway(delta)
	_storm(sim, delta, eye)
	var night: float = world.day_night.weather.night
	var damp: float = sim.weather.wet + sim.weather.puddles + now.rain
	_map(damp > DAMP, eye)
	rain.visible = float(now.rain) > 0.01 and _mapped
	if rain.visible:
		rain.advance(delta, eye, now.wind, night, world.van)
	sound.advance(delta, now, outside, cabin, _roof_gap)
	windscreen.advance(delta, float(now.rain) * _van_open, eye, night)


## Haftung des Vans: Faktor auf den Grip des Belags. Unter Dach und im Tunnel ist es trocken.
func van_grip(looseness: float) -> float:
	return Weather.grip(Game.sim.weather.wet * _van_open, looseness) if Game.sim else 1.0


## Liegt über diesem Punkt ein Dach, eine Brücke oder ein Berg? Rückgabe: Abstand (m), INF = frei.
func roof_above(at: Vector3) -> float:
	_ray.from = at
	_ray.to = at + Vector3.UP * 200.0
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	return at.distance_to(hit.position) if hit else INF


func _read(sim: GameSim) -> void:
	now = sim.weather.at(sim.clock.total_hours())
	if Args.wind >= 0.0:
		now.wind = maxf(CALM + (Args.wind - 1.0) / GUST, 0.0)       # --wind
	world.day_night.weather.now = now
	world.day_night.weather.indoors = 1.0 - outside
	RenderingServer.global_shader_parameter_set(&"weather_ground", Vector4(sim.weather.wet, sim.weather.puddles, now.rain, now.veil))
	_shine(maxf(sim.weather.wet, sim.weather.puddles))


## Straßenlampen, Laternen und Hauslampen glänzen auf nassem Boden, trocken fast nicht.
func _shine(damp: float) -> void:
	if absf(damp - _gleam) < 0.05 and (damp > 0.0 or _gleam == 0.0):
		return
	_gleam = damp
	if _lamps.is_empty():
		for l: OmniLight3D in world.find_children("*", "OmniLight3D", true, false):
			if l.get_parent() is Street or l.get_parent() is PorchLights or l.get_parent() is Landmarks:
				_lamps[l] = l.light_specular
	for l: OmniLight3D in _lamps:
		l.light_specular = lerpf(_lamps[l], LAMP_GLEAM, damp)


## Was über der Kamera und über dem Van liegt. Am Rand eines Dachs zählt der Anteil von fünf Blicken.
func _look_up(delta: float, eye: Vector3) -> void:
	_look_wait -= delta
	var van: Van = world.van
	if _look_wait <= 0.0:
		_look_wait = SHELTER_STEP
		var free := 0
		_roof_gap = INF
		for off: Vector3 in [Vector3.ZERO, Vector3(2, 0, 0), Vector3(-2, 0, 0), Vector3(0, 0, 2), Vector3(0, 0, -2)]:
			var gap := roof_above(eye + off)
			_roof_gap = minf(_roof_gap, gap)
			free += 1 if gap == INF else 0
		_open_goal = free / 5.0
		if van:
			_van_open = 1.0 if roof_above(van.global_position + Vector3.UP * 0.6) == INF else 0.0
	outside = move_toward(outside, _open_goal, delta * 2.5)
	var inside := van != null and EngineSound.CABIN.has_point(van.to_local(eye))
	cabin = move_toward(cabin, 1.0 if inside else 0.0, delta * 5.0)


## Wind für alle Pflanzen-Shader (weather_wind): x Ausschlag (1 = normales Wetter, 0 = windstill),
## y Zusatzzeit in s (schnellerer Wind ohne Sprung), z Neigung in Windrichtung, w Drehung der Richtung
## in rad (bleibt 0: Der Wind im Tal kommt immer von derselben Seite).
func _sway(delta: float) -> void:
	var more := float(now.wind) - CALM
	_breeze += delta * maxf(more, 0.0) * HURRY
	RenderingServer.global_shader_parameter_set(&"weather_wind", Vector4(Args.wind if Args.wind >= 0.0 else maxf(1.0 + more * GUST, 0.5), _breeze, maxf(more, 0.0) * LEAN, 0.0))


## Dachkarten nur bei Nässe: Sie sagen Boden, Regen und Spritzern, was unter freiem Himmel liegt.
func _map(damp: bool, eye: Vector3) -> void:
	if not damp:
		if _mapped:
			_mapped = false
			_near.forget()
			_far.forget()
			RenderingServer.global_shader_parameter_set(&"weather_roof_at", Vector4.ZERO)
		return
	var space := get_world_3d().direct_space_state
	var left := _near.update(space, eye, _rays(_near)) + _far.update(space, eye, _rays(_far))
	if not _mapped:
		if left > 0:
			return
		_mapped = true
		RenderingServer.global_shader_parameter_set(&"weather_roof", _near.texture.get_rid())
		RenderingServer.global_shader_parameter_set(&"weather_roof_far", _far.texture.get_rid())
	# Beide Karten rücken unabhängig nach; die Mitte der nahen genügt, der Rand hat Reserve
	RenderingServer.global_shader_parameter_set(&"weather_roof_at", Vector4(_near.centre.x, _near.centre.y, _near.size, _far.size))


## Strahlen für dieses Bild: Nach einem Sprung (Einsteigen, Schnellfahrt) wird schneller nachgemessen.
func _rays(map: ShelterMap) -> int:
	return clampi(map.pending() / 8, RAYS, RAYS_FIRST) if _mapped else RAYS_FIRST


## Blitze der Simulation abspielen: Schein sofort, Donner nach Entfernung, Lampen zucken einmal.
func _storm(sim: GameSim, delta: float, eye: Vector3) -> void:
	var t := sim.clock.total_hours()
	if _heard < 0.0 or absf(t - _heard) > 0.5:
		_heard = t
	if t > _heard:
		for s in sim.weather.strikes(_heard, t):
			strike(s, eye)
		_heard = t
	lightning.advance(delta, outside)
	var env: Environment = world.day_night.sky.environment if world.day_night.sky else null
	if env:
		env.background_energy_multiplier = 1.0 + lightning.brightness * Lightning.SKY
	if _dip < DIP_TIME:
		_dip += delta
		var share := 1.0 - DIP * Lightning.pulse(_dip) * FxSettings.amount(&"lightning") if _dip < DIP_TIME else 1.0
		world.garage.dim(share)
		world.hall.dim(share)


## Ein Einschlag: {power 0–1, at (m, Weltkoordinaten), seed}.
func strike(s: Dictionary, eye: Vector3) -> void:
	var at: Vector2 = s.at
	var here := Vector2(eye.x, eye.z)
	if at.distance_to(here) < STRIKE_NEAR:
		at = here + (at - here).normalized() * STRIKE_NEAR if at != here else here + Vector2(STRIKE_NEAR, 0)
	var foot := Vector3(at.x, world.valley.height(at.x, at.y), at.y)
	var gone := foot.distance_to(eye)
	lightning.strike(s.power, foot, eye, s.seed, Time.get_ticks_msec() / 1000.0)
	sound.thunder(gone, s.power, gone / SOUND_SPEED)
	if at.length() < DIP_RANGE:
		_dip = 0.0
