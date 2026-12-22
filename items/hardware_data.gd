class_name HardwareData
extends ItemData
## Hardware wie Server und GPUs.

## server oder gpu
@export var hardware_kind: StringName
## Höheneinheiten im Rack (nur Server)
@export var height_units := 0
## Schrauben in den Rack-Schienen (nur Server)
@export var screw_count := 0
## Freie GPU-Plätze (nur Server)
@export var gpu_slots := 0
## Empfindlich gegen statische Entladung (GPU, RAM)
@export var esd_sensitive := false
## Grundausfallrate pro Spieltag, wird mit der Einbauqualität multipliziert
@export var base_failure_rate := 0.01
## Rechenleistung in Compute-Einheiten (nur GPU)
@export var compute_ce := 0.0
## Stromaufnahme im Leerlauf und unter Volllast (kW)
@export var idle_kw := 0.0
@export var max_kw := 0.0


func kind() -> StringName:
	return hardware_kind
