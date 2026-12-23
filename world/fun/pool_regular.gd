class_name PoolRegular
extends Node3D
## Stammgast der Kneipe, der für einen Bot am Billardtisch steht: läuft um den Tisch zu seinem Stoß,
## sonst dorthin, wo er niemandem im Weg steht. Nur Bild; gerechnet und gestoßen wird in PoolSync.

const WHO := [["Rusty", Color("c98a4b"), &"cap"], ["Lou", Color("5f9c94"), &"beanie"]]
const SPEED := 2.0
const ROOM := 1.9                         ## so viel Abstand hält er zu Spielern (m)

var visual: BlobVisual
var id := -1

var _view: PoolView
var _idle := Vector2.ZERO
var _look_t := 0.0
var _pace := 0.0


func _init(v: PoolView, bot: int) -> void:
	_view = v
	id = bot
	name = "Stammgast%d" % -bot


static func title(bot: int) -> String:
	return WHO[(-bot - 1) % WHO.size()][0]


static func tint(bot: int) -> Color:
	return WHO[(-bot - 1) % WHO.size()][1]


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var who: Array = WHO[(-id - 1) % WHO.size()]
	_idle = _free_spot()
	position = Vector3(_idle.x, 0.0, _idle.y)
	rotation.y = _yaw_to(Vector2.ZERO - _idle)
	visual = BlobVisual.new(who[1], self)
	visual.hat = who[2]
	add_child(visual)
	visual.set_name_tag(who[0])
	Sfx.play("pop", global_position + Vector3.UP, -8.0, 0.8)
	visual.squash(4.0)


func go() -> void:
	Sfx.play("pop", global_position + Vector3.UP, -10.0, 1.1)
	queue_free()


## Zielwinkel (rad um Y), damit −Z in diese Richtung zeigt.
static func _yaw_to(d: Vector2) -> float:
	return atan2(-d.x, -d.y)


func step(delta: float) -> void:
	var intern: InternSync = _view.sync.world.get("intern")
	visual.restyle(visual.color, InternSync.HAT if intern and intern.wears(id) else WHO[(-id - 1) % WHO.size()][2])
	var here := Vector2(position.x, position.z)
	var game := _view.sync.game
	var mine: bool = _view.holder() == id
	var goal := _idle
	if mine:
		goal = PoolView.stand(game.table.pos[PoolTable.WHITE], _view.aim_angle()) if _view.shooter() == id else here
	else:
		_look_t -= delta
		if _look_t <= 0.0:
			_look_t = 1.0
			if _nearest_player(_idle) < ROOM * 0.8:
				_idle = _free_spot()
		goal = _idle
	var next := PoolView.walk(here, goal)
	var far := here.distance_to(goal)
	_pace = move_toward(_pace, SPEED if far > 0.05 else 0.0, delta * 9.0)
	var moved := here.move_toward(next, minf(_pace, far * 6.0) * delta)
	position = Vector3(moved.x, 0.0, moved.y)
	var look := next - here if far > 0.5 else (Vector2.from_angle(_view.aim_angle()) if mine else -here)
	rotation.y = lerp_angle(rotation.y, _yaw_to(look), 1.0 - exp(-delta * 7.0))


## Platz am Rand mit dem meisten Abstand zu allen anderen.
func _free_spot() -> Vector2:
	var best := Vector2(0.0, -1.29)
	var most := -INF
	for k in 12:
		var p := PoolView.round_corner(Vector2.from_angle(k * TAU / 12.0 + 0.2) * 4.0)
		p = p.clamp(-(PoolView.OUT + Vector2.ONE * PoolView.RING), PoolView.OUT + Vector2.ONE * PoolView.RING)
		p = PoolView.round_corner(p)
		var room := minf(_nearest_player(p), 2.5) - 0.15 * p.distance_to(Vector2(position.x, position.z))
		if room > most:
			most = room
			best = p
	return best


func _nearest_player(p: Vector2) -> float:
	var out := INF
	for b: Node3D in get_tree().get_nodes_in_group("blobs"):
		var at := _view.to_local(b.global_position)
		out = minf(out, p.distance_to(Vector2(at.x, at.z)))
	for r: PoolRegular in _view.arms.regulars.values():
		if r != self:
			out = minf(out, p.distance_to(Vector2(r.position.x, r.position.z)))
	return out
