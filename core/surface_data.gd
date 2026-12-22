class_name SurfaceData
extends Resource
## Woraus etwas besteht (Holz, Putz, Beton …): gemalte Struktur, die ModelLib über die Farbe eines
## Materials legt. Die Bilder erzeugt tools/build_surfaces.gd, sie sind grau und kacheln nahtlos.

@export var id: StringName
@export var albedo: Texture2D            ## helle Struktur, wird mit der Farbe multipliziert
@export var normal: Texture2D
@export var tile_m := 1.0                ## Kantenlänge einer Kachel in Metern
@export_range(0.0, 1.0) var bump := 0.3  ## Stärke der Normalen
@export var mean := 1.0                  ## mittlere Helligkeit (linear), damit die Farbe gleich bleibt


## Fassung eines Materials mit dieser Struktur. Projiziert wird von allen drei Seiten, die Modelle
## brauchen deshalb keine Texturkoordinaten. in_world: über aneinandergesetzte Bauteile hinweg
## durchlaufend, nur für Dinge, die sich nie bewegen. tile: andere Kachelgröße in Metern.
func dress(plain: StandardMaterial3D, in_world := false, tile := 0.0) -> StandardMaterial3D:
	var m := plain.duplicate() as StandardMaterial3D
	var c := plain.albedo_color.srgb_to_linear()
	var lift := minf(1.0 / mean, 1.0 / maxf(maxf(c.r, c.g), maxf(c.b, 0.001)))
	m.albedo_color = Color(c.r * lift, c.g * lift, c.b * lift, c.a).linear_to_srgb()
	m.albedo_texture = albedo
	m.uv1_triplanar = true
	m.uv1_triplanar_sharpness = 6.0
	m.uv1_world_triplanar = in_world
	m.uv1_scale = Vector3.ONE / (tile if tile > 0.0 else tile_m)
	if normal and bump > 0.0:
		m.normal_enabled = true
		m.normal_texture = normal
		m.normal_scale = bump
	return m
