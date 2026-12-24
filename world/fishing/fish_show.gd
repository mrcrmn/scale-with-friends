class_name FishShow
extends Node3D
## Der Fang fliegt aus dem Wasser ins Boot, je Stufe lauter gefeiert: Common platscht nur, Uncommon glitzert,
## Rare knallt mit Ring und Sternen, Epic steht in einem Lichtkegel, und Legendary steigt auf einer goldenen
## Wassersäule auf, hält in der Luft kurz an und fällt dann in einem Konfettiregen herunter.
## Nur Bild und Ton; der Gegenstand entsteht danach auf dem Host.

const FLY_S: Array[float] = [0.9, 1.0, 1.2, 1.7, 2.8]
const HIGH: Array[float] = [1.3, 1.6, 2.0, 2.5, 3.4]
const OUT: Array[float] = [1.0, 1.0, 1.0, 0.34, 0.24]     ## Anteil des Wegs bis zum höchsten Punkt …
const HANG: Array[float] = [0.0, 0.0, 0.0, 0.30, 0.50]    ## … und wie lange er dort schwebt
const STAY := 0.10                                        ## s: Bild bleibt, bis der Gegenstand da ist
const GLOW := preload("res://world/fishing/catch_beam.gdshader")

var sync: FishingSync
var _flights: Array[Dictionary] = []


func _init(s: FishingSync) -> void:
	sync = s
	name = "Fang"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


static func fly_s(tier: int) -> float:
	return FLY_S[clampi(tier, 0, FLY_S.size() - 1)]


## boat = null: to gilt in der Welt, sonst an Deck.
func fly(f: FishData, from: Vector3, boat: Boat, to: Transform3D, who: Blob, mine: bool) -> void:
	var v := ItemVisual.build(f)
	add_child(v)
	var start := Vector3(from.x, ValleyLayout.WATER_LEVEL, from.z)
	v.global_position = start - Vector3.UP * 0.3
	var tail := v.find_child("Tail_*", true, false) as Node3D
	var up_down := String((v.get_meta("extras", {}) as Dictionary).get("tail_axis", "y")) == "x"
	var stage_at := _stage(f, start, who, mine)
	var d := {"f": f, "stage": stage_at, "node": v, "tail": tail, "axis": Vector3.RIGHT if up_down else Vector3.UP, "from": start, "boat": boat, "to": to, "t": 0.0, "mine": mine, "peak": false,
		"beam": null, "light": null}
	if f.rarity >= FishRarity.Tier.EPIC:
		d.beam = _beam(f.rarity)
	if f.rarity >= FishRarity.Tier.RARE:
		d.light = _light(f.rarity)
	_flights.append(d)
	_burst_out(f, start, mine)


## Wo Epic und Legendary schweben: ein Stück vor dem Angler. Wer ihn selbst fängt und aus den Augen seines Blobs
## schaut, hat ihn mitten im Bild; für alle anderen steht er in Richtung der Schnur.
func _stage(f: FishData, from: Vector3, who: Blob, mine: bool) -> Vector3:
	var far := 3.4 if f.rarity == FishRarity.Tier.EPIC else 4.6
	if who == null:
		return from + Vector3.UP * HIGH[f.rarity]
	var cam := get_viewport().get_camera_3d()
	if mine and cam and cam.global_position.distance_to(who.global_position) < 2.5:
		var ahead := -cam.global_basis.z
		ahead.y = 0.0
		if ahead.length() > 0.1:
			return cam.global_position + ahead.normalized() * far + Vector3.UP * (0.35 if f.rarity == FishRarity.Tier.EPIC else 0.45)
	var way := from - who.global_position
	way.y = 0.0
	way = way.normalized() if way.length() > 0.2 else Basis(Vector3.UP, who.look_yaw) * Vector3.FORWARD
	return who.global_position + way * far + Vector3.UP * HIGH[f.rarity]


func _process(dt: float) -> void:
	for d in _flights.duplicate():
		_step(d, dt)


func _step(d: Dictionary, dt: float) -> void:
	var f: FishData = d.f
	var tier := f.rarity as int
	d.t += dt
	var t := clampf(float(d.t) / fly_s(tier), 0.0, 1.0)
	var boat: Boat = d.boat if is_instance_valid(d.boat) else null
	var end: Transform3D = boat.deck() * (d.to as Transform3D) if boat else d.to
	var node: Node3D = d.node
	var from: Vector3 = d.from
	var p := Vector3.ZERO
	var spin := 0.0
	var home := t                               # 1 = liegt so, wie er landet
	if HANG[tier] <= 0.0:
		p = from.lerp(end.origin, t) + Vector3.UP * sin(t * PI) * HIGH[tier]
		spin = t * TAU
	else:
		var top: Vector3 = d.stage
		var a := OUT[tier]
		var b := a + HANG[tier]
		if t < a:
			var k := t / a
			p = from.lerp(top, 1.0 - pow(1.0 - k, 2.4))
		elif t < b:
			p = top + Vector3.UP * sin((t - a) / HANG[tier] * PI) * 0.18
			if not d.peak:
				d.peak = true
				_burst_peak(f, top, d.mine)
		else:
			var k := (t - b) / (1.0 - b)
			p = top.lerp(end.origin, k * k)
		spin = TAU * (1.4 if tier == FishRarity.Tier.EPIC else 2.0) * smoothstep(0.0, b, t)
		home = smoothstep(b, 1.0, t)
	var way := end.origin - from
	way.y = 0.0
	var face := Basis.looking_at(way.normalized() if way.length() > 0.1 else Vector3.FORWARD, Vector3.UP)
	var pitch := lerpf(0.9, 0.0, smoothstep(0.0, 0.5, t))
	var air := face * Basis(Vector3.UP, spin) * Basis(Vector3.RIGHT, pitch)
	node.global_transform = Transform3D(Basis(air.get_rotation_quaternion().slerp(end.basis.get_rotation_quaternion(), smoothstep(0.75, 1.0, home))), p)
	if d.tail:
		(d.tail as Node3D).basis = Basis(d.axis, sin(float(d.t) * 26.0) * 0.5)
	if d.light:
		var l: OmniLight3D = d.light
		l.global_position = p + Vector3.UP * 0.4
		l.light_energy = (1.0 + tier) * (1.0 - smoothstep(0.85, 1.0, t))
	if d.beam:
		var m: MeshInstance3D = d.beam
		m.global_position = Vector3(p.x, ValleyLayout.WATER_LEVEL, p.z)
		(m.material_override as ShaderMaterial).set_shader_parameter(&"power", smoothstep(0.02, 0.2, t) * (1.0 - smoothstep(0.6, 0.85, t)))
	if tier >= FishRarity.Tier.UNCOMMON and Fx._on():
		Fx.stage.burst(FxParticles.Form.SPARK, 1 if tier < FishRarity.Tier.EPIC else 2, p, {"colors": [FishRarity.color(tier), Color.WHITE], "speed": Vector2(0.1, 0.7),
			"life": Vector2(0.4, 0.9), "size": Vector2(0.03, 0.06), "spread": 1.0, "gravity": 0.8, "box": Vector3(0.2, 0.1, 0.2)})
	if t >= 1.0 and not d.get("down", false):
		d.down = true
		_land(f, end.origin, d.mine)
	if d.t >= fly_s(tier) + STAY:
		node.queue_free()
		for k: String in ["beam", "light"]:
			if d[k]:
				(d[k] as Node).queue_free()
		_flights.erase(d)


# --- Feiern ---------------------------------------------------------------------------------------

func _burst_out(f: FishData, at: Vector3, mine: bool) -> void:
	var tier := f.rarity as int
	var c := FishRarity.color(tier)
	Sfx.play("catch_%s" % FishRarity.title(tier).to_lower(), null if mine else at, -3.0 if mine else 0.0)
	FishLine.splash(at, 0.5 + 0.35 * tier)
	for i in 1 + tier:
		SwimRings.at(self, at, 0.8 + 0.7 * i)
	if not Fx._on():
		return
	var st := Fx.stage
	if tier == FishRarity.Tier.UNCOMMON:
		st.burst(FxParticles.Form.STAR, 7, at + Vector3.UP * 0.3, _stars(c, 2.4))
	if tier >= FishRarity.Tier.RARE:
		st.wave(at + Vector3.UP * 0.08, c, 1.8 + 1.1 * tier, 0.6)
		st.flash(at + Vector3.UP * 0.6, c, 2.0 + tier, 6.0 + 2.0 * tier, 0.35)
		st.burst(FxParticles.Form.STAR, 9 + 5 * tier, at + Vector3.UP * 0.3, _stars(c, 3.2 + 0.6 * tier))
	if tier >= FishRarity.Tier.EPIC:
		st.shake(0.25 + 0.2 * (tier - 3), at)
		if mine:
			st.punch(2.0 + 2.0 * (tier - 3))
	if tier == FishRarity.Tier.LEGENDARY:                       # Wassersäule
		for k in 3:
			st.burst(FxParticles.Form.DOT, 34, at, {"colors": [Color("e6f6fb"), Color("ffe9a8"), Color.WHITE], "speed": Vector2(6.0 + 2.0 * k, 9.5 + 2.0 * k), "life": Vector2(0.9, 1.6),
				"size": Vector2(0.06, 0.15), "spread": 0.10, "gravity": 8.5, "ground": at.y, "box": Vector3(0.5, 0.0, 0.5), "delay": 0.10 * k})
		st.wave(at + Vector3.UP * 0.1, Color.WHITE, 8.0, 0.9, 0.15)


## Höchster Punkt bei Epic und Legendary: Er schwebt, alles schaut hin.
func _burst_peak(f: FishData, at: Vector3, mine: bool) -> void:
	if not Fx._on():
		return
	var st := Fx.stage
	var tier := f.rarity as int
	var c := FishRarity.color(tier)
	st.flash(at, c, 5.0, 12.0, 0.5)
	st.wave(at, c, 3.5 if tier == FishRarity.Tier.EPIC else 6.0, 0.7)
	st.burst(FxParticles.Form.STAR, 16 if tier == FishRarity.Tier.EPIC else 30, at, _stars(c, 5.0))
	st.word(Fmt.t(FishRarity.title(tier)).to_upper() + "!", at + Vector3.UP * 0.85, c.lightened(0.12) if tier == FishRarity.Tier.EPIC else Color("ffcd5c"), 0.28 if tier == FishRarity.Tier.EPIC else 0.4, 1.8)
	if tier < FishRarity.Tier.LEGENDARY:
		return
	st.burst(FxParticles.Form.COIN, 36, at, {"colors": Fx.GOLD, "speed": Vector2(2.5, 6.0), "life": Vector2(1.4, 2.6), "size": Vector2(0.07, 0.12), "spread": 1.0,
		"gravity": 6.0, "ground": ValleyLayout.WATER_LEVEL})
	st.burst(FxParticles.Form.RING, 6, at, {"colors": [c, Color.WHITE], "speed": Vector2(0.3, 1.0), "life": Vector2(0.8, 1.3), "size": Vector2(0.5, 1.1), "spread": 1.0, "gravity": 0.0})
	st.shake(0.5, at)
	var places: Array[Vector3] = []
	for id: int in sync.world.blobs:
		var b: Blob = sync.world.blobs[id]
		if is_instance_valid(b) and b.global_position.distance_to(at) < 40.0:
			places.append(b.global_position)
	Fx.party(places, 90, mine)


func _land(f: FishData, at: Vector3, mine: bool) -> void:
	var tier := f.rarity as int
	var big := not f.is_small()
	Sfx.play("thud" if big else "fish_flap", at, -4.0, 0.8 if big else 1.0)
	if big:
		Sfx.play("fish_flap", at, -2.0, 0.7)
	if mine and big:
		Rumble.thump()
	if not Fx._on():
		return
	Fx.stage.burst(FxParticles.Form.DOT, 8 + 5 * tier, at, {"colors": [Color("e6f6fb"), Color("bfe3ee")], "speed": Vector2(0.8, 2.2), "life": Vector2(0.3, 0.7),
		"size": Vector2(0.02, 0.05), "spread": 0.8, "gravity": 8.0, "ground": at.y - 0.05})
	if tier >= FishRarity.Tier.EPIC:
		Fx.stage.shake(0.35, at)
		Fx.stage.wave(at, FishRarity.color(tier), 2.4, 0.4)


static func _stars(c: Color, speed: float) -> Dictionary:
	return {"colors": [c, c.lightened(0.4), Color.WHITE], "speed": Vector2(speed * 0.5, speed), "life": Vector2(0.7, 1.4), "size": Vector2(0.09, 0.19), "spread": 0.8, "gravity": 3.5}


func _light(tier: int) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = FishRarity.color(tier)
	l.omni_range = 4.0 + 2.0 * tier
	l.shadow_enabled = false
	add_child(l)
	return l


## Lichtkegel aus dem Wasser bis weit nach oben
func _beam(tier: int) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.55 if tier == FishRarity.Tier.EPIC else 0.95
	c.bottom_radius = c.top_radius * 0.8
	c.height = 14.0 if tier == FishRarity.Tier.EPIC else 26.0
	c.radial_segments = 28
	c.rings = 1
	c.cap_top = false
	c.cap_bottom = false
	m.mesh = c
	var mat := ShaderMaterial.new()
	mat.shader = GLOW
	mat.set_shader_parameter(&"tint", FishRarity.color(tier))
	mat.set_shader_parameter(&"high", c.height)
	mat.set_shader_parameter(&"power", 0.0)
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	return m
