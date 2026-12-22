class_name DayNight
extends Node
## Himmel mit Tag-Nacht-Zyklus über Sky3D (Addon in addons/sky_3d).
## Die Zeit zählt DayClock; sie folgt der Uhr der Simulation (beim Gast deren Spiegel),
## läuft aber jedes Bild weich weiter, damit die Sonne nicht im Simulationstakt springt.

## Wie oft der Himmel neu berechnet wird (Sekunden). Die Sonne wandert ca. 0,3° pro Sekunde.
const SKY_UPDATE := 0.1

## Farbe des Sonnenlichts am Horizont und nach Sonnenuntergang (färbt auch Wolken und Grundlicht)
const DUSK := Color(1.0, 0.7, 0.46)
const NIGHT := Color(0.4, 0.5, 0.74)
## Grundlicht aus dem Himmel: niedrig, damit Schatten Tiefe haben
const AMBIENT_DAY := 0.62
const AMBIENT_NOON := 0.48
const AMBIENT_NIGHT := 3.2
## Helligkeit des Dunstes in der Nacht: sonst leuchten die Berge am Horizont
const HAZE_NIGHT := 0.1
## Belichtung wie bei einer Kamera: bei hoher Sonne wird abgeblendet, sonst bleicht der Mittag aus
const EXPOSURE := 1.0
const EXPOSURE_NOON := 0.72
## Himmelsrand bei tiefer Sonne und in der Nacht
const HORIZON := Color(1.0, 0.76, 0.58)
const HORIZON_NIGHT := Color(0.3, 0.36, 0.5)

var clock := DayClock.new(9.0, 20.0)
var sky: Sky3D
var look := LookData.new()   ## Licht und Farben des Looks; die leere Fassung ändert nichts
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


## Natürliches Tageslicht: kräftige Sonne, wenig Grundhelligkeit, Kontaktschatten in Ecken.
func _style() -> void:
	sky.tonemap_exposure = EXPOSURE
	sky.sky_contribution = 0.6   # Rest in Sonnenfarbe, sonst sind alle Schatten blau
	sky.cloud_intensity = 0.7
	sky.ambient_energy = AMBIENT_DAY
	sky.night_ambient_boost = true
	sky.wind_speed = 2.0
	if sky.sky:
		var dome: SkyDome = sky.sky
		dome.ground_color = Color(0.55, 0.62, 0.5)
		dome.atm_horizon_light_tint = HORIZON
		dome.atm_darkness = 0.3
		# Sky3D-Nebel bleibt aus: Er liegt als Bildschirm-Quad über allem (auch über dem
		# Wasser). Den Dunst in der Ferne macht der Tiefennebel der Umgebung (_haze).
		dome.fog_visible = false
	_tint()
	_grade()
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


## Anderer Look (LookSwitch): dieselben Werte, mit seinen Faktoren neu gesetzt.
func use_look(data: LookData) -> void:
	look = data
	if sky == null:
		return
	_tint()
	_grade()
	_haze()
	if sky.sky:
		sky.sky.sun_horizon_light_color = Color.BLACK   # _follow_sun setzt die Farben sicher neu
	_push_time()


## Kraft und Farbe von Sonne, Mond, Himmel und Wolken.
func _tint() -> void:
	sky.sun_energy = 2.3 * look.sun
	sky.moon_energy = 0.35 * look.moon
	if sky.sky:
		sky.sky.atm_day_tint = Color(0.88, 0.93, 1.0) * look.sky_tint
		sky.sky.sun_light_color = Color(1.0, 0.965, 0.9) * look.sun_tint
		sky.sky.cumulus_coverage = 0.5 * look.clouds
		sky.sky.cirrus_coverage = 0.4 * look.veil


## Bildstimmung: filmische Tonwerte und Umgebungsverdeckung (dunkle Ecken unter Möbeln, Autos, Bäumen).
func _grade() -> void:
	var env := sky.environment
	if env == null:
		return
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_white = 6.0
	env.tonemap_agx_contrast = 1.3 * look.contrast
	env.ssao_enabled = true
	env.ssao_radius = 0.9 * look.corner_radius
	env.ssao_intensity = 1.8 * look.corners
	env.ssao_power = 1.5
	env.ssao_light_affect = 0.1 * look.corners_in_sun
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12 * look.saturation


## Dunst in der Ferne: Tiefennebel ab 180 m, der die Farbe des Himmels annimmt (Luftperspektive),
## damit Randgebirge und Wälder weich ausblenden statt hart vor dem Himmel zu stehen.
func _haze() -> void:
	var env := sky.environment
	if env == null:
		return
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.78, 0.86, 0.96) * look.haze_tint
	env.fog_light_energy = 1.0
	env.fog_density = 1.0
	env.fog_depth_begin = 180.0 * look.haze_begin
	env.fog_depth_end = 2000.0 * look.haze_end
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
		_follow_sun()


## Licht passend zum Sonnenstand: mittags abgeblendet, nach Sonnenuntergang bläulich (Sky3D ließe
## Wolken und Grundlicht orange).
func _follow_sun() -> void:
	if sky.sun == null or sky.sky == null:
		return
	var height := sky.sun.global_basis.z.normalized().y
	var night := night_amount(height)
	var light := DUSK.lerp(NIGHT, night) * look.dusk_tint
	if not light.is_equal_approx(sky.sky.sun_horizon_light_color):
		sky.sky.sun_horizon_light_color = light
		sky.sky.atm_horizon_light_tint = HORIZON.lerp(HORIZON_NIGHT, night)
	var noon := noon_amount(height)
	sky.ambient_energy = lerpf(lerpf(AMBIENT_DAY, AMBIENT_NOON, noon) * look.ambient, AMBIENT_NIGHT * look.ambient_night, night)
	sky.tonemap_exposure = lerpf(EXPOSURE, EXPOSURE_NOON, noon) * lerpf(look.exposure, look.exposure_night, night)
	if sky.environment:
		sky.environment.fog_light_energy = lerpf(1.0, HAZE_NIGHT, night)


## 0 am Tag bis 1 in der Nacht, je nach Höhe der Sonne (Sinus des Winkels über dem Horizont).
static func night_amount(sun_height: float) -> float:
	return 1.0 - smoothstep(-0.14, 0.0, sun_height)


## 0 bei schräger bis 1 bei hoher Mittagssonne.
static func noon_amount(sun_height: float) -> float:
	return smoothstep(0.5, 0.88, sun_height)


func set_time(hours: float, day: int = -1) -> void:
	clock.sync_to(hours, day)
	_push_time()


func is_night() -> bool:
	return clock.is_night()
