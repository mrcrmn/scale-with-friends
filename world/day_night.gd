class_name DayNight
extends Node
## Himmel mit Tag-Nacht-Zyklus über Sky3D (Addon in addons/sky_3d).
## Die Zeit zählt DayClock; sie folgt der Uhr der Simulation (beim Gast deren Spiegel),
## läuft aber jedes Bild weich weiter, damit die Sonne nicht im Simulationstakt springt.

## Wie oft der Himmel neu berechnet wird (Sekunden). Die Sonne wandert ca. 0,3° pro Sekunde.
const SKY_UPDATE := 0.1

var clock := DayClock.new(9.0, 20.0)
var sky: Sky3D
var _accum := 0.0


func _ready() -> void:
	sky = Sky3D.new()
	sky.name = "Sky3D"
	add_child(sky)
	# Sky3D soll nicht selbst weiterzählen, wir setzen die Zeit von außen
	sky.game_time_enabled = false
	sky.minutes_per_day = clock.minutes_per_day
	if Game.sim:
		clock.hours = Game.sim.clock.hours
		clock.day = Game.sim.clock.day
	elif Args.start_hour >= 0.0:
		clock.hours = fposmod(Args.start_hour, DayClock.HOURS)
	_style()
	_push_time()


## Weicher, leicht pastelliger Look passend zu „Soft Toy Tech“.
func _style() -> void:
	sky.tonemap_exposure = 1.0
	sky.cloud_intensity = 0.8
	sky.ambient_energy = 1.2
	sky.night_ambient_boost = true
	sky.wind_speed = 2.0
	if sky.sky:
		var dome: SkyDome = sky.sky
		dome.ground_color = Color(0.55, 0.62, 0.5)
		dome.atm_day_tint = Color(0.82, 0.9, 1.0)
		dome.atm_horizon_light_tint = Color(1.0, 0.72, 0.6)
		dome.cumulus_coverage = 0.5
		dome.cirrus_coverage = 0.4
		# Sky3D-Nebel bleibt aus: Er liegt als Bildschirm-Quad über allem (auch über dem
		# Wasser). Den Dunst in der Ferne macht der Tiefennebel der Umgebung (_haze).
		dome.fog_visible = false
	_haze()
	# Ort und Datum: Mitteldeutschland Anfang Juni (Sommerzeit), Sonne ca. 5–21:30 Uhr
	if sky.tod:
		sky.tod.latitude = deg_to_rad(51.0)
		sky.tod.longitude = deg_to_rad(10.0)
		sky.tod.utc = 2.0
		sky.tod.month = 6
		sky.tod.day = 1
	if sky.sun:
		sky.sun.shadow_enabled = true
		# Vier Kaskaden: scharf am Blob, Bäume und Häuser bis 220 m mit Schatten
		sky.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		sky.sun.directional_shadow_max_distance = 220.0
		sky.sun.directional_shadow_split_1 = 0.06
		sky.sun.directional_shadow_split_2 = 0.18
		sky.sun.directional_shadow_split_3 = 0.45
		sky.sun.directional_shadow_blend_splits = true
		sky.sun.directional_shadow_fade_start = 0.85


## Dunst in der Ferne: Tiefennebel ab 180 m, der die Farbe des Himmels annimmt (Luftperspektive),
## damit Randgebirge und Wälder weich ausblenden statt hart vor dem Himmel zu stehen.
func _haze() -> void:
	var env := sky.environment
	if env == null:
		return
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.78, 0.86, 0.96)
	env.fog_light_energy = 1.0
	env.fog_density = 1.0
	env.fog_depth_begin = 180.0
	env.fog_depth_end = 2000.0
	env.fog_depth_curve = 1.1
	env.fog_aerial_perspective = 0.75
	env.fog_sky_affect = 0.0
	env.fog_sun_scatter = 0.15


func _process(delta: float) -> void:
	clock.advance(delta * Game.speed)
	if Game.sim:
		clock.sync_to(Game.sim.clock.hours, Game.sim.clock.day)
	_accum += delta
	if _accum >= SKY_UPDATE:
		_accum = 0.0
		_push_time()


func _push_time() -> void:
	if sky:
		sky.current_time = clock.hours


func set_time(hours: float, day: int = -1) -> void:
	clock.sync_to(hours, day)
	_push_time()


func is_night() -> bool:
	return clock.is_night()
