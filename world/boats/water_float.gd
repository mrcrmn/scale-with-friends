class_name WaterFloat
extends Node
## Gegenstände gehen im Wasser nicht unter: Sie treiben, schaukeln in den Wellen und wandern mit der Strömung.
## Jeder Rechner trägt, was er selbst simuliert. Treibt etwas lange allein herum, fischt es das Hafenbüro
## heraus (Host) und legt es an die Fundkiste „Cloud Backup“ in der Marina.

const LOOK := 0.3                ## s zwischen zwei Blicken, was im Wasser liegt
const ALONE := 30.0              ## m: so weit ist niemand in der Nähe
const FETCH_S := 40.0            ## s allein im Wasser, dann wird es geholt
const DRAG := 1.7                ## 1/s

var world: Node
var boats: BoatSync
var wet := {}                    ## uid → Sekunden im Wasser ohne jemanden in der Nähe
var _t := 0.0
var _valley: ValleyLayout


func _init(w: Node, sync: BoatSync) -> void:
	world = w
	boats = sync
	name = "Treibgut"
	_valley = w.valley


func _physics_process(dt: float) -> void:
	_t -= dt
	if _t <= 0.0:
		_t = LOOK
		_find()
	for uid: int in wet:
		var p: Prop = world.prop(uid)
		if p and not p.freeze and not p.is_carried():
			_lift(p, dt)


func _find() -> void:
	var now := {}
	for p: Prop in world.all_props():
		var at := p.global_position
		if at.y > ValleyLayout.WATER_LEVEL + 0.6 or p.is_carried() or boats.stowed.has(p.uid()) or not in_water(at):
			continue
		if world.van and world.van.in_cargo(at):
			continue
		if p.data is FishData and not (p.data as FishData).junk:
			continue                              # schwimmt selbst davon (FishingSync)
		var uid := p.uid()
		if not wet.has(uid) and p.linear_velocity.y < -1.0:
			Sfx.play("splash", at, clampf(linear_to_db(clampf(p.mass / 25.0, 0.05, 1.0)), -18.0, -2.0), 1.2 if p.mass < 3.0 else 0.95)
			SwimRings.at(p, at, clampf(p.data.size.length(), 0.3, 1.4))
		now[uid] = float(wet.get(uid, 0.0)) + LOOK if not _someone(at) else 0.0
		p.sleeping = false
		if now[uid] > FETCH_S and boats._decides() and world.sync.owner_of(uid) == 1:
			_fetch(p)
			now.erase(uid)
	wet = now


func in_water(at: Vector3) -> bool:
	return _valley.water_weight(at.x, at.z) > 0.0 and is_equal_approx(_valley.water_level(at.x, at.z), ValleyLayout.WATER_LEVEL) \
		and _valley.height(at.x, at.z) < ValleyLayout.WATER_LEVEL - 0.1


## Auftrieb an vier Ecken, damit es sich flach legt. Schweres liegt tiefer, sinkt aber nie ganz.
func _lift(p: Prop, dt: float) -> void:
	var s := p.data.size.max(Vector3.ONE * 0.08)
	var volume := s.x * s.y * s.z * 1000.0
	var ride := clampf(p.mass / maxf(volume, 0.1), 0.25, 0.8)     # so weit taucht es ein (Anteil der Höhe)
	var xf := p.global_transform
	var tall := absf(xf.basis.x.y) * s.x + absf(xf.basis.y.y) * s.y + absf(xf.basis.z.y) * s.z
	var under := 0.0
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var arm := xf.basis * Vector3(c.x * s.x * 0.4, 0, c.y * s.z * 0.4)
		var at := xf.origin + arm
		var level := ValleyLayout.WATER_LEVEL + Waves.height(at.x, at.z) + WakeField.here(at.x, at.z)
		var share := clampf((level - (at.y - tall * 0.5)) / tall, 0.0, 1.0)
		under += share * 0.25
		p.apply_force(Vector3.UP * p.mass * 9.81 * 0.25 * minf(share / ride, 2.2), arm)
	if under <= 0.0:
		return
	var flow := Boat.stream.at(xf.origin.x, xf.origin.z) if Boat.stream else Vector2.ZERO
	var push := Vector3(flow.x + Waves.air.x * 0.012, 0, flow.y + Waves.air.y * 0.012)
	var keep := 1.0 - exp(-DRAG * dt * minf(under * 2.0, 1.0))
	p.linear_velocity = p.linear_velocity.lerp(Vector3(push.x, p.linear_velocity.y * 0.4, push.z), keep)
	p.angular_velocity *= 1.0 - keep


func _someone(at: Vector3) -> bool:
	for id: int in world.blobs:
		var b: Blob = world.blobs[id]
		if is_instance_valid(b) and b.global_position.distance_squared_to(at) < ALONE * ALONE:
			return true
	return false


## An die Fundkiste legen und Bescheid sagen.
func _fetch(p: Prop) -> void:
	p.linear_velocity = Vector3.ZERO
	p.angular_velocity = Vector3.ZERO
	p.global_transform = world.free_place(HarborPlan.lost_spot(), p.data.size)
	p.reset_physics_interpolation()
	_tell(p.data.display_name)
	if Net.is_online():
		_tell.rpc(p.data.display_name)


@rpc("authority", "call_remote", "reliable")
func _tell(what: String) -> void:
	if world.hud:
		world.hud.toast(Fmt.t("Fished out: %s. It is at the Cloud Backup box in the marina.") % tr(what), UiKit.SKY)
