class_name PropRescue
extends Node
## Fängt Gegenstände auf, die durch den Boden gerutscht sind. Das Gelände ist nur eine Fläche ohne
## Dicke: Drückt etwas Schweres ein flaches Teil hindurch, fiele es sonst endlos weiter.
## Verloren ist, was unter dem Gelände liegt und auch dort keinen Boden mehr unter sich hat; im
## Tunnel oder unter einer Brücke ist also nichts zu retten. Jeder Rechner rettet, was er simuliert.

const EVERY := 0.4               ## Sekunden zwischen zwei Prüfungen
const DEPTH := 0.12              ## so tief unter dem Gelände wird es verdächtig
const PROBE := 80.0              ## so weit nach unten wird nach Boden gesucht

var world: Node3D
var _t := 0.0


func _init(w: Node3D = null) -> void:
	world = w
	name = "PropRescue"


func _physics_process(delta: float) -> void:
	_t += delta
	if _t < EVERY:
		return
	_t = 0.0
	for p: Prop in world.all_props():
		if p.is_inside_tree() and not p.is_carried() and world.sync.owns(p):
			check(p)


## Prüft einen Gegenstand und legt ihn notfalls zurück auf den Boden.
func check(p: Prop) -> bool:
	var at := p.global_position
	if at.y < BoardSync.LOST_Y and p.data is BoardToolData:
		return false                       # Stifte holt sich das Whiteboard selbst auf die Ablage zurück
	var ground := ground_height(at)
	if at.y > ground - DEPTH or has_floor(at):
		return false
	var place := Transform3D(Basis(), Vector3(at.x, ground, at.z))
	p.linear_velocity = Vector3.ZERO
	p.angular_velocity = Vector3.ZERO
	p.global_transform = world.free_place(place, p.data.size)
	p.reset_physics_interpolation()
	p.sleeping = false
	return true


func ground_height(at: Vector3) -> float:
	var h: float = world.terrain.data.get_height(at) if world.terrain and world.terrain.data else NAN
	return h if is_finite(h) else world.valley.height(at.x, at.z)


func has_floor(at: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * PROBE, 1 | 8)
	return not world.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
