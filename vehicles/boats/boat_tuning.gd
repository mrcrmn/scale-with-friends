class_name BoatTuning
extends Resource
## Eine Bootsart: Rumpf, Antrieb, Gewichte, Plätze und Fahrgefühl an einer Stelle. Je Art eine Datei in
## data/boats/. Längen in m, Kräfte in N, alles im Boot gemessen: Ursprung auf der Wasserlinie in der Mitte,
## Bug nach −Z. Die Rechnung dazu steht in HullModel und BoatDrive, die Grenzen in test_boat_handling.gd.
##
## Womit anfangen, wenn sich etwas falsch anfühlt:
##   kommt nicht ins Gleiten          thrust größer, der Buckel in resist kleiner, plate größer
##   Bug steigt zu hoch               squat kleiner, com.z nach vorn (kleiner)
##   hüpft bei Tempo (Tümmler)        com.z nach vorn, heave_damp größer
##   rutscht zu weit nach außen       side_grip größer
##   krängt zu stark, kippelt         com.y tiefer, roll_radius größer
##   dreht zu eng, bricht aus         steer_quick kleiner, side_grip größer

enum Kind { OUTBOARD, SHAFT, PEDAL }

@export var id: StringName
@export var title := ""                       ## Art, englisch
@export var boat_name := ""                   ## steht am Rumpf
@export var slogan := ""                      ## Satz im Hinweis beim Einsteigen
@export var model := ""                       ## Datei in assets/models/boats/
@export var kind := Kind.OUTBOARD

@export_group("Rumpf")
@export var length := 4.0                     ## in der Wasserlinie
@export var beam := 1.6                       ## Breite des Bodens
@export var keel_y := -0.16                   ## Unterkante in der Mitte
@export var chine_y := -0.02                  ## Unterkante außen (Kimm): je höher, desto steiler das V
@export var bow_y := 0.3                      ## so hoch steigt der Kiel am Bug
@export var bow_from := 0.45                  ## ab diesem Teil der Länge (vom Heck) steigt er
@export var bow_narrow := 0.35                ## Breite am Bug als Anteil
@export var deck_y := 0.4                     ## Oberkante, darüber trägt nichts mehr
@export var twin := 0.0                       ## zwei Rümpfe: Abstand von der Mitte (0 = einer)
@export var twin_width := 0.4
## Schläuche oder ausgestellte Bordwand: tragen erst, wenn das Boot sich neigt oder tief liegt
@export var tube_x := 0.0                     ## Abstand von der Mitte (0 = keine)
@export var tube_y := 0.02                    ## Unterkante
@export var tube_width := 0.3

@export_group("Gewicht")
@export var mass := 130.0                     ## leer, mit Motor und Tank
@export var com := Vector3(0, 0.12, 0.35)
@export var roll_radius := 0.42               ## Trägheitsradius als Anteil der Breite
@export var pitch_radius := 0.27              ## … der Länge
@export var person := 75.0                    ## kg je Blob an Bord
@export var max_load := 200.0                 ## kg Ladung, ab denen es gefährlich tief liegt

@export_group("Wasser")
## Wellenwiderstand als Anteil des Gewichts über der Froude-Zahl (Tempo durch Wurzel aus g mal Länge).
## Der Buckel um 0,5 ist die eigene Bugwelle, über die ein Gleiter hinausmuss.
@export var resist: Array[Vector2] = []
@export var friction := 0.005                 ## Reibung je benetzter Fläche
@export var plate := 0.27                     ## dynamischer Auftrieb des Bodens
@export var slam := 0.5                       ## Stoß beim Eintauchen
@export var squat := 0.03                     ## so zieht die eigene Welle das Heck herunter
@export var heave_damp := 0.32                ## Anteil der kritischen Dämpfung
@export var side_grip := 1.0                  ## Kiel: Widerstand gegen seitliches Rutschen
@export var side_cut := 0.8                   ## … der mit dem Tempo wächst
@export var yaw_damp := 1.2                    ## bremst das Drehen, wächst mit dem Tempo
@export var side_y := -0.1                    ## Höhe, in der er angreift: tief = legt sich nach außen

@export_group("Antrieb")
@export var prop := Vector3(0, -0.42, 2.1)    ## Ort der Schraube
@export var prop_radius := 0.12
@export var thrust := 1500.0                  ## Schub im Stand
@export var pitch_speed := 18.0               ## m/s: so schnell liefe die Schraube ohne Schlupf
@export var reverse := 0.4                    ## Schub rückwärts
@export var spool := 0.5                      ## s, bis die Drehzahl folgt
@export var idle_rpm := 850.0
@export var max_rpm := 5600.0
@export var steer_max := 0.62                 ## größter Einschlag (rad) im Stand …
@export var steer_quick := 0.2                ## … und bei voller Fahrt
@export var steer_rate := 2.6                 ## Anschläge je Sekunde
@export var fin := 0.035                      ## m² Ruderblatt oder Schaft im Wasser
@export var wash := 0.0                       ## Schraubenstrahl auf das Ruder (nur Kind.SHAFT)
@export var walk := 0.0                       ## Radeffekt: rückwärts zieht das Heck zur Seite

@export_group("Wind")
@export var wind_front := 1.2                 ## m²
@export var wind_side := 2.4
@export var wind_back := 0.2                  ## Lage der Fläche hinter der Mitte: dreht den Bug

@export_group("An Bord")
@export var seats: Array[Vector3] = []        ## Sitzfläche je Platz, 0 steuert
@export var seat_yaw := PackedFloat32Array()  ## Blickrichtung je Platz (Grad), leer = nach vorn
@export var seat_eye := 0.62                  ## Augen über der Sitzfläche
@export var stands := false                   ## Steuermann steht
@export var pedals := 0                       ## so viele Plätze treten
@export var hold := AABB()                    ## Ladefläche: was hier zur Ruhe kommt, wird festgezurrt
@export var lead := 3.0                       ## Festmacher reicht so weit

@export_group("Kamera")
@export var cam_distance := 6.5
@export var cam_height := 1.5
@export var cam_pitch := -0.26


## Wellenwiderstand (Anteil des Gewichts) bei dieser Froude-Zahl.
func resistance(fn: float) -> float:
	var last := Vector2.ZERO
	for p in resist:
		if fn <= p.x:
			return lerpf(last.y, p.y, (fn - last.x) / maxf(p.x - last.x, 0.0001))
		last = p
	return last.y


func froude(speed: float) -> float:
	return speed / sqrt(9.81 * length)


## Höchstes Tempo laut Schraube (m/s), für Lenkung und Anzeigen.
func top() -> float:
	return pitch_speed * 0.75
