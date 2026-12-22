class_name SkyWeather
extends RefCounted
## Himmel, Licht und Dunst nach dem Wetter. DayNight rechnet weiter den heiteren Tag; danach ruft es
## apply() und bekommt ihn bewölkt, verregnet oder neblig zurück. Alle Zahlen für das Bild der
## Wetterlagen stehen hier, die Lagen selbst in data/weather/.

## Decke des Himmels: Bedeckung der Haufenwolken nach clouds (Weather)
const COVER := Vector2(0.2, 1.0)
## Sonnenlicht: bei sun = 0 bleibt dieser Anteil
const SUN_LEFT := 0.1
## Grundlicht aus dem Himmel wird unter Wolken kräftiger, weil die Schatten verschwinden
const AMBIENT_VEIL := 2.1
const AMBIENT_VEIL_NIGHT := 0.8
## Belichtung: unter einer Wolkendecke etwas dunkler, sonst sähe Regen wie ein heller Tag aus
const EXPOSURE_VEIL := 0.94
const NOON_VEIL := 1.18
const DAY_TINT := Color(0.88, 0.93, 1.0)    ## wie in DayNight._style
## Farbe des verhangenen Himmels: blaugrau, freundlich, nie schwarz
const VEIL_TINT := Color(0.72, 0.8, 0.9)
const VEIL_HORIZON := Color(0.8, 0.84, 0.9)
const SATURATION := Vector2(1.12, 1.0)
## Dunst: Beginn und Ende des Tiefennebels (m) heiter, im Regen (haze 0,4) und im Nebel (haze 1)
const HAZE_BEGIN := Vector3(180.0, 40.0, 3.0)
const HAZE_END := Vector3(2000.0, 750.0, 150.0)
const HAZE_COLOR := Color(0.78, 0.86, 0.96)
const HAZE_GREY := Color(0.74, 0.79, 0.85)

var now := {}          ## Weather.at() für dieses Bild; leer = heiterer Tag wie ohne Wetter
var night := 0.0       ## 0 am Tag bis 1 in der Nacht, wie zuletzt übergeben


func apply(sky: Sky3D, dark: float, noon: float) -> void:
	night = dark
	if now.is_empty() or sky.sky == null:
		return
	var dome: SkyDome = sky.sky
	var env := sky.environment
	var veil: float = now.veil
	var day := 1.0 - night

	dome.cumulus_coverage = lerpf(COVER.x, COVER.y, now.clouds)
	dome.cumulus_absorption = lerpf(2.0, 3.2, veil)
	dome.cumulus_thickness = lerpf(0.0243, 0.034, veil)
	dome.cirrus_coverage = lerpf(0.4, 0.8, veil)
	sky.cloud_intensity = lerpf(0.7, 0.62, veil)
	sky.wind_speed = lerpf(0.6, 9.0, now.wind)
	dome.atm_day_tint = DAY_TINT.lerp(VEIL_TINT, veil)
	dome.atm_sun_intensity = lerpf(18.0, 11.0, veil)

	sky.sun_energy = DayNight.SUN * lerpf(SUN_LEFT, 1.0, now.sun)
	sky.moon_energy = DayNight.MOON * lerpf(0.35, 1.0, now.sun)
	sky.ambient_energy *= lerpf(1.0, lerpf(AMBIENT_VEIL, AMBIENT_VEIL_NIGHT, night), veil)
	sky.tonemap_exposure *= lerpf(1.0, EXPOSURE_VEIL * lerpf(1.0, NOON_VEIL, noon), veil)
	if env == null:
		return
	env.adjustment_saturation = lerpf(SATURATION.x, SATURATION.y, veil * day)
	var haze: float = now.haze
	env.fog_depth_begin = _three(HAZE_BEGIN, haze)
	env.fog_depth_end = _three(HAZE_END, haze)
	env.fog_depth_curve = lerpf(1.1, 0.62, haze)
	env.fog_light_color = HAZE_COLOR.lerp(HAZE_GREY, maxf(veil, haze))
	env.fog_aerial_perspective = lerpf(0.75, 0.25, haze)
	env.fog_sky_affect = haze * haze * 0.85
	env.fog_light_energy *= lerpf(1.0, lerpf(0.86, 0.8, night), maxf(veil, haze))


## Zwischenwert auf drei Stützen: 0, 0,4 und 1.
static func _three(v: Vector3, x: float) -> float:
	return lerpf(v.x, v.y, x / 0.4) if x < 0.4 else lerpf(v.y, v.z, (x - 0.4) / 0.6)
