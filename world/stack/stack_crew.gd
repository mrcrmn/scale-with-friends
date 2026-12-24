class_name StackCrew
extends Node3D
## Figuren am Turm: Stammgäste für die Bots, und wer den Teller hält, greift auch wirklich zu.

const WHO := [["Dot", Color("e58f8f"), &"party"], ["Gus", Color("7fb0d8"), &"cap"], ["Wanda", Color("b59ad8"), &"crown"], ["Chip", Color("9ccf7a"), &"beanie"]]

var sync: StackSync
var mates := {}                ## Bot → GameMate
var _reach := {}               ## Mitspieler → wie weit er schon zugreift (0..1)


func _init(s: StackSync) -> void:
	sync = s
	name = "Gaeste"
	process_priority = 20      # nach den Blobs


static func title(bot: int) -> String:
	return WHO[(-bot - 1) % WHO.size()][0]


func _physics_process(delta: float) -> void:
	var wanted := sync.game.state.players.filter(StackMatch.is_bot)
	for id: int in mates.keys():
		if not wanted.has(id):
			(mates[id] as GameMate).go()
			mates.erase(id)
	for id: int in wanted:
		if not mates.has(id):
			mates[id] = GameMate.new(id, WHO[(-id - 1) % WHO.size()], Vector3(1.9 + 0.4 * id, StackPlace.FLOOR, 1.9), PI)
			add_child(mates[id])
		(mates[id] as GameMate).step(delta, sync.post_of(id), sync.world.intern.wears(InternSync.STACK + id))


func visual_of(who: int) -> BlobVisual:
	if StackMatch.is_bot(who):
		return (mates[who] as GameMate).visual if mates.has(who) else null
	var blob: Variant = sync.world.blobs.get(who)
	return (blob as Blob).visual if is_instance_valid(blob) and (blob as Blob).vehicle == null else null


## Hände an den Tellerrand (halten) oder an den Hebel (dran).
func _process(delta: float) -> void:
	var game := sync.game
	for who: int in _reach.keys():
		if not game.state.has(who):
			_reach.erase(who)
	for who in game.state.players:
		var turn := game.playing() and who == game.current()
		var on := game.holds(who) or turn
		var k := move_toward(float(_reach.get(who, 0.0)), 1.0 if on else 0.0, delta * 6.0)
		_reach[who] = k
		var v := visual_of(who)
		if k <= 0.0 or v == null or v.model == null or v.ragdoll:
			continue
		var body := v.model.pivot.global_transform
		var back := body.affine_inverse()
		for i in 2:
			var s := -1.0 if i == 0 else 1.0
			if turn and i == 0:
				continue
			var goal := sync.place.lever.to_global(Vector3(0.0, 0.33, -0.10))
			if not turn:
				var hub := sync.place.to_global(Vector3(0, StackPlace.PLATE - 0.03, 0))
				var out := body.origin - hub
				out.y = 0.0
				out = out.normalized().rotated(Vector3.UP, -s * 0.38)
				goal = hub + out * 0.62
			var at: Vector3 = back * goal
			var arm := v.model.arms[i]
			if at.distance_to(arm.position) > 1.25:
				continue
			var hand := Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN).scaled(Vector3.ONE * HandShape.get_shape().scale)
			arm.reach_blend(arm.transform.affine_inverse() * Transform3D(hand, at), k, arm.basis.inverse() * Vector3(s * 0.8, -0.2, -0.5))
			arm.pose_fingers(FingerPose.relaxed())
			if arm.item:
				arm.item.visible = false
