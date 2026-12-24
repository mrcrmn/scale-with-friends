class_name CurlingCrew
extends Node3D
## Figuren auf der Bahn: stellt für jeden Bot einen Vereinskollegen hin und gibt allen, die mitspielen,
## einen Besen in die Hand. Wer gerade schiebt, braucht beide Hände am Stuhl.

const WHO := [["Petra", Color("d98cb3"), &"headset"], ["Dev", Color("6fb7d6"), &"cap"], ["Quinn", Color("a5c96a"), &"beanie"], ["Milo", Color("f0a65e"), &"propeller"]]

var sync: CurlingSync
var mates := {}                ## Bot → GameMate


func _init(s: CurlingSync) -> void:
	sync = s
	name = "Verein"
	process_priority = 20


static func title(bot: int) -> String:
	return WHO[(-bot - 1) % WHO.size()][0]


func where(bot: int) -> Vector2:
	var m: GameMate = mates.get(bot)
	return Vector2(m.position.x, -m.position.z) if m else Vector2.INF


func _physics_process(delta: float) -> void:
	var wanted := sync.game.state.players.filter(CurlMatch.is_bot)
	for id: int in mates.keys():
		if not wanted.has(id):
			(mates[id] as GameMate).go()
			mates.erase(id)
	for id: int in wanted:
		if not mates.has(id):
			var side := 1.9 if id % 2 else -1.9
			mates[id] = GameMate.new(id, WHO[(-id - 1) % WHO.size()], CurlingPlace.local(Vector2(side, 0.6 - 0.5 * id)), PI * 0.5 * signf(side))
			add_child(mates[id])
			dress()
		var post := sync.post_of(id)
		if not post.is_empty():
			post = [CurlingPlace.local(post[0]), CurlingPlace.local(post[1])]
		(mates[id] as GameMate).step(delta, post, sync.world.intern.wears(InternSync.CURLING + id))
	for who in sync.game.state.players:
		var v := visual_of(who)
		if v and v.broom_arm:
			v.broom_arm.sweeping = sync.brooms.has(who)


func visual_of(who: int) -> BlobVisual:
	if CurlMatch.is_bot(who):
		return (mates[who] as GameMate).visual if mates.has(who) else null
	var blob: Variant = sync.world.blobs.get(who)
	return (blob as Blob).visual if is_instance_valid(blob) and (blob as Blob).vehicle == null else null


## Besen verteilen und einsammeln; nach jeder Änderung und ab und zu.
func dress() -> void:
	var game := sync.game
	for who: int in sync.world.blobs:
		_equip(visual_of(who), game.state.has(who) and not (game.playing() and not game.rolling and who == game.current()))
	for id: int in mates:
		_equip(visual_of(id), not (game.playing() and not game.rolling and id == game.current()))


static func _equip(v: BlobVisual, on: bool) -> void:
	if v == null:
		return
	if on and v.broom_arm == null:
		v.broom_arm = BroomArm.new(v)
	elif not on and v.broom_arm:
		v.broom_arm.drop()
		v.broom_arm = null


## Nach den Blobs (process_priority): Wer schiebt, hat die Hände an der Lehne.
func _process(_delta: float) -> void:
	var game := sync.game
	var chair := sync.place.next
	var v := visual_of(game.current()) if chair and game.playing() and not game.rolling else null
	if v == null or v.model == null or v.ragdoll:
		return
	var back := v.model.pivot.global_transform.affine_inverse()
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var at: Vector3 = back * (chair.global_transform * Vector3(s * 0.17, 0.90, 0.34))
		var far := at.distance_to(v.model.arms[i].position)
		if far > 1.0:
			return
		var hand := Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN).scaled(Vector3.ONE * HandShape.get_shape().scale)
		var arm := v.model.arms[i]
		arm.reach(arm.transform.affine_inverse() * Transform3D(hand, at), arm.basis.inverse() * Vector3(s * 0.7, -0.1, -0.7))
		arm.pose_fingers(FingerPose.relaxed())
		if arm.item:
			arm.item.visible = false
