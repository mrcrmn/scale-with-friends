class_name HardwareData
extends ItemData
## Hardware wie Server und GPUs.

## server, gpu oder turnkey (schlüsselfertiges Rack, siehe TurnkeyFloor)
@export var hardware_kind: StringName
## Höheneinheiten im Rack (nur Server)
@export var height_units := 0
## Schrauben in den Rack-Schienen (nur Server)
@export var screw_count := 0
## Freie GPU-Plätze (Server) bzw. Zahl der Einschübe (turnkey)
@export var gpu_slots := 0
## Empfindlich gegen statische Entladung (GPU, RAM)
@export var esd_sensitive := false
## Grundausfallrate pro Spieltag, wird mit der Einbauqualität multipliziert
@export var base_failure_rate := 0.01
## Rechenleistung in Compute-Einheiten (GPU, turnkey: das ganze Rack)
@export var compute_ce := 0.0
## Stromaufnahme im Leerlauf und unter Volllast (kW)
@export var idle_kw := 0.0
@export var max_kw := 0.0
## Anteil der Abwärme, der im Raum bleibt (nur turnkey; der Rest geht mit dem Kühlwasser nach draußen)
@export var heat_share := 1.0


func kind() -> StringName:
	return hardware_kind
