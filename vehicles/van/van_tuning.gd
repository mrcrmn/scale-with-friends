class_name VanTuning
extends Resource
## Alle Stellschrauben des Fahrgefühls an einer Stelle: Lenkung, Reifen, Federung, Antrieb, Hilfen,
## Ladung und Kamera. Jeder Wert ist hier voreingestellt und erklärt; der Van liest ihn laufend.
##
## Ausprobieren, ohne etwas zu ändern: --tune <wert>=<zahl>,<wert>=<zahl> beim Start, z. B.
##   $GODOT --path . -- --host --seat 0 --carcam --tune steer_room=0.12,rear_grip=0.95
## Nach jeder Änderung den Prüfstand laufen lassen (tools/drive_bench.gd), die Grenzen stehen in
## tests/unit/test_van_handling.gd.
##
## Womit anfangen, wenn sich etwas falsch anfühlt:
##   zu träge / zu nervös in der Stadt      steer_fast_slow_car, max_steer
##   zu nervös auf der Landstraße           steer_fast_quick_car, steer_room kleiner
##   schiebt über die Vorderräder           front_grip größer oder arb_front kleiner
##   Heck kommt zu leicht                   rear_grip größer, arb_rear kleiner, stability größer
##   Drift endet zu früh / zu spät          drift_rear_grip, drift_time, countersteer
##   wirkt schwer wie ein Boot              arb_front/arb_rear größer, roll_center größer
##   wirkt wie ein Kart                     umgekehrt; damp_* kleiner für mehr Nachwippen
##   Kamera zu unruhig                      cam_* (oder im Spiel „Camera shake“)

@export_group("Lenkung")
## Größter Einschlag der Vorderräder (rad), beim Rangieren.
@export var max_steer := 0.6
## Bei Tempo reicht der volle Einschlag nur so weit, wie die Reifen folgen können: Winkel für die
## Kurve mit steer_g (in g) plus steer_room (rad) Schräglauf. Mehr steer_room = bissiger, aber die
## Vorderräder radieren eher.
@export var steer_g := 0.95
@export var steer_room := 0.09
## Tasten: So schnell läuft die Lenkung aus der Mitte zum Anschlag (Anschläge je Sekunde),
## im Schritttempo und ab 90 km/h.
@export var steer_fast_slow_car := 4.6
@export var steer_fast_quick_car := 1.8
## Zurück zur Mitte und auf die andere Seite; schneller, damit man einen Schlenker sofort abfängt.
@export var steer_return := 7.0
## Gamepad: Stick folgt fast direkt; stick_curve > 1 macht ihn um die Mitte feiner.
@export var stick_speed := 11.0
@export var stick_curve := 1.6
## Gegenlenk-Hilfe: Anteil des Schwimmwinkels, um den die Räder von selbst in die Rutschrichtung
## drehen (0 = aus, 1 = ganz). Zählt erst ab countersteer_from (rad), sonst wirkt die Lenkung taub.
@export var countersteer := 0.75
@export var countersteer_from := 0.05

@export_group("Reifen")
## Steilheit der Kennlinie längs und quer: größer = weniger Schlupf bis zum vollen Grip.
@export var slip_b_long := 15.0
@export var slip_b_lat := 12.5
## Form hinter der Spitze: 1,45 lässt etwa ein Viertel des Grips verloren gehen, wenn er rutscht.
@export var slip_c := 1.45
@export var front_grip := 1.0
@export var rear_grip := 1.04
## Doppelte Radlast gibt nicht doppelten Grip: So viel geht je Vielfachem der Ruhelast verloren.
@export var load_sensitivity := 0.09
## Auf losem Boden (Schotter, Gras, Sand) greift der Reifen weicher und rutscht weiter.
@export var loose_softness := 0.45
@export var wheel_inertia := 1.2

@export_group("Federung")
@export var spring_k := 21000.0           ## N/m je Rad, etwa 1,2 Hz
@export var damp_bump := 1900.0           ## Ns/m beim Einfedern
@export var damp_rebound := 2900.0        ## … beim Ausfedern
@export var travel_up := 0.2
@export var droop := 0.22
@export var arb_front := 5500.0           ## Stabilisatoren: gegen das Wanken
@export var arb_rear := 2200.0
## Höhe über dem Boden, in der Seiten- und Längskräfte am Aufbau angreifen. Je tiefer unter dem
## Schwerpunkt, desto mehr wankt bzw. nickt er.
@export var roll_center := 0.24
@export var pitch_center := 0.05
@export var car_mass := 1550.0
@export var com_offset := Vector3(0.0, 0.64, -0.2)   ## Schwerpunkt (lokal, -Z = vorne)

@export_group("Antrieb und Bremse")
## Drehmoment des Motors (Nm). Gänge und Schaltpunkte stehen in Gearbox.
@export var peak_torque := 178.0
@export var drive_front := 1.0            ## Frontantrieb wie beim braven Lieferwagen
@export var lsd_k := 20.0
@export var drag_area := 1.25             ## Luftwiderstand (cw × Fläche), bestimmt die Endgeschwindigkeit
@export var downforce := 0.3
@export var brake_front := 1950.0         ## Nm je Rad
@export var brake_rear := 900.0
## So schnell baut sich der Bremsdruck auf (je Sekunde): kein Ruck beim Antippen von S.
@export var brake_rise := 6.5
@export var abs_enabled := true
## Niemand am Steuer: So stark (m/s²) bremst er von selbst bis zum Stand, bergab um das Gefälle mehr,
## und baut den Druck in park_soft Sekunden auf. 2,2 heißt: aus 15 km/h steht er nach zwei Sekunden.
@export var park_brake := 2.2
@export var park_soft := 0.3

@export_group("Handbremse und Drift")
@export var handbrake_torque := 1200.0
## Seitengrip der Hinterräder, solange die Handbremse gezogen ist, und so viele Sekunden danach
## kehrt er zurück. Damit reicht ein kurzer Zug für einen Drift, den man mit Gas halten kann.
@export var drift_rear_grip := 0.75
@export var drift_time := 0.9

@export_group("Stille Hilfen")
@export var traction_control := true
## Durchdrehende Vorderräder geben bis zu so viel Drehmoment nach hinten ab (Schotter, Berge).
@export var rear_help := 0.45
## Bremst Dreher ab, die über den Schwimmwinkel drift_angle (rad) hinausgehen; mit Handbremse erst
## beim Doppelten.
@export var stability := 0.9
@export var drift_angle := 0.3
## In der Luft: dämpft das Trudeln und dreht den Van sanft zurück auf die Räder.
@export var air_control := 1.0
## Hält im Stand (auch am Berg), bis man Gas gibt, und lässt beim Anfahren nicht zurückrollen.
@export var hill_hold := true

@export_group("Ladung")
## Gefühltes Gewicht der Ladung: Eine Serverkiste wiegt 33 kg, das merkt kein Van. Mit 1,8 fährt er
## sich mit vollem Laderaum träger, taucht hinten ein und braucht länger zum Bremsen.
@export var load_feel := 1.8

@export_group("Kamera")
## Alles hier wird mit der Einstellung für Kamerawackeln multipliziert (0 = ruhig).
@export var cam_look := 0.16              ## Blick in die Kurve (rad bei voller Kurvenfahrt)
@export var cam_sway := 0.05              ## Kopf gibt beim Bremsen und in Kurven nach (m bei 1 g)
@export var cam_level := 0.35             ## so viel von Wanken und Nicken gleicht der Kopf aus
@export var cam_rumble := 1.0             ## Rütteln nach Belag und Tempo
@export var cam_fov := 9.0                ## Grad mehr Blickfeld bei 120 km/h
@export var chase_lag := 4.2              ## Außenkamera: Nachlauf (größer = klebt fester)
@export var chase_slide := 0.45           ## Außenkamera schaut beim Driften in die Fahrtrichtung


## Werte aus --tune übernehmen. Unbekannte Namen meldet er, statt sie still zu schlucken.
func apply(line: String) -> void:
	for pair in line.split(",", false):
		var kv := pair.split("=")
		if kv.size() != 2 or not kv[0] in self or kv[0] == "script":
			push_warning("--tune: „%s“ gibt es nicht" % pair)
			continue
		set(kv[0], type_convert(str_to_var(kv[1]), typeof(get(kv[0]))))
