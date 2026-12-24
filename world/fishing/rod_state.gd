class_name RodState
extends RefCounted
## Was die anderen von einem Angler sehen: Phase, Pose oder Fisch im Wasser und wie die Rute steht. Der
## eigene Stand kommt aus RodHand, der von Mitspielern aus dem Netz (geglättet).

const FOLLOW := 12.0

var phase := Angler.Phase.READY
var at := Vector3.INF            ## Pose bzw. Fisch
var dip := 0.0
var wind := 0.0
var tension := 0.0
var lean := 0.0
var side := 0.0
var reel := 0.0
var pull := 0.0                  ## Kraft des Fischs, 0 bis gut 1 (zieht am Boot)
var tier := -1                   ## Stufe dessen, was dranhängt, −1 = noch nichts
var calm := false
var fresh := 0.0                 ## s seit dem letzten Paket

var _want := Vector3.INF
var _tension := 0.0


func fighting() -> bool:
	return phase == Angler.Phase.FIGHT or phase == Angler.Phase.NET


func pack() -> Array:
	return [phase, at, PackedFloat32Array([dip, wind, tension, lean, side, reel, pull]), tier, calm]


## Paket eines Mitspielers; Unsinn wird verworfen.
func unpack(a: Array) -> void:
	if a.size() != 5 or not a[0] is int or not a[1] is Vector3 or not a[2] is PackedFloat32Array or (a[2] as PackedFloat32Array).size() != 7:
		return
	var v: PackedFloat32Array = a[2]
	for f in v:
		if not is_finite(f):
			return
	phase = clampi(a[0], 0, Angler.Phase.NET) as Angler.Phase
	_want = a[1]
	if not at.is_finite() or not _want.is_finite() or at.distance_to(_want) > 12.0:
		at = _want
	dip = clampf(v[0], 0.0, 1.0)
	wind = clampf(v[1], 0.0, 1.0)
	_tension = clampf(v[2], 0.0, 1.5)
	lean = clampf(v[3], -1.0, 1.0)
	side = clampf(v[4], -1.0, 1.0)
	reel = clampf(v[5], -4.0, 4.0)
	pull = clampf(v[6], 0.0, 1.5)
	tier = clampi(int(a[3]), -1, FishRarity.Tier.LEGENDARY)
	calm = bool(a[4])
	fresh = 0.0


func follow(dt: float) -> void:
	fresh += dt
	var a := 1.0 - exp(-FOLLOW * dt)
	if _want.is_finite() and at.is_finite():
		at = at.lerp(_want, a)
	tension = lerpf(tension, _tension, a)
	if fresh > 2.5:                       # nichts mehr gehört
		phase = Angler.Phase.READY
