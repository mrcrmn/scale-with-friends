class_name SuspensionModel
extends RefCounted
## Kinematik der Aufhängung ohne Nodes (testbar). Aus dem Federweg der vier Räder folgt die Lage
## jedes Bauteils: vorn Dreieckslenker und Federbein je Seite, hinten Starrachse an Blattfedern.
## Alle Punkte in Fahrzeugkoordinaten für die rechte Seite, links gespiegelt; dieselben Zahlen
## stehen in tools/blender/build_van.py.

const ARM_IN := Vector3(0.40, 0.31, VanBody.WHEEL_FRONT_Z)
const ARM_OUT := Vector3(0.70, 0.28, VanBody.WHEEL_FRONT_Z)
const STRUT_TOP := Vector3(0.60, 0.94, VanBody.WHEEL_FRONT_Z + 0.02)
const STRUT_LOW := Vector3(0.635, 0.33, VanBody.WHEEL_FRONT_Z)
const STRUT_SEAT := 0.30        ## Federteller über dem unteren Lager
const SHAFT_IN := Vector3(0.27, 0.44, VanBody.WHEEL_FRONT_Z + 0.02)
const SHAFT_OUT := Vector3(0.74, VanBody.WHEEL_RADIUS, VanBody.WHEEL_FRONT_Z)
const LEAF_FRONT := Vector3(0.52, 0.44, 0.92)
const LEAF_REAR := Vector3(0.52, 0.45, 2.10)
const LEAF_SEAT := Vector3(0.52, 0.415, VanBody.WHEEL_REAR_Z)
const SHOCK_TOP := Vector3(0.30, 0.50, 1.04)
const SHOCK_LOW := Vector3(0.36, 0.33, VanBody.WHEEL_REAR_Z - 0.04)


## Bewegung eines Bauteils, das von a0 nach b0 reichte und jetzt von a nach b reicht.
## stretch: längt sich mit (Federn, Lenker); sonst dreht es nur (Rohr und Stange eines Dämpfers).
static func link(a0: Vector3, b0: Vector3, a: Vector3, b: Vector3, stretch := true) -> Transform3D:
	var n := (b0 - a0).normalized()
	var basis := Basis(Quaternion(n, (b - a).normalized()))
	if stretch:
		var k := a.distance_to(b) / a0.distance_to(b0) - 1.0
		basis *= Basis(Vector3.RIGHT + n * (k * n.x), Vector3.UP + n * (k * n.y), Vector3.BACK + n * (k * n.z))
	return Transform3D(basis, a - basis * a0)


## Starrachse hinten: hebt sich im Mittel beider Räder und neigt sich mit dem Unterschied.
static func axle(lift_left: float, lift_right: float) -> Transform3D:
	var center := Vector3(0, VanBody.WHEEL_RADIUS, VanBody.WHEEL_REAR_Z)
	var roll := Basis(Vector3.BACK, atan2(lift_right - lift_left, VanBody.WHEEL_X * 2.0))
	var mean := Vector3.UP * (lift_left + lift_right) * 0.5
	return Transform3D(roll, center + mean - roll * center)


## Bewegung aller Bauteile gegenüber der Ruhelage: Name → Transform3D (Fahrzeugkoordinaten).
## lifts: wie weit jedes Rad über seiner Ruhelage steht (Meter), Reihenfolge VL, VR, HL, HR.
static func poses(lifts: PackedFloat32Array) -> Dictionary:
	var out := {}
	var ax := axle(lifts[2], lifts[3])
	out[&"AxleRear"] = ax
	for i in 2:
		var m := Vector3(-1.0 if i == 0 else 1.0, 1.0, 1.0)
		var side := "L" if i == 0 else "R"
		var up := Vector3.UP * lifts[i]
		out[StringName("Arm" + side)] = link(ARM_IN * m, ARM_OUT * m, ARM_IN * m, ARM_OUT * m + up)
		out[StringName("Shaft" + side)] = link(SHAFT_IN * m, SHAFT_OUT * m, SHAFT_IN * m, SHAFT_OUT * m + up)
		var top := STRUT_TOP * m
		var low := STRUT_LOW * m
		out[StringName("StrutTube" + side)] = link(low, top, low + up, top, false)
		out[StringName("StrutRod" + side)] = link(top, low, top, low + up, false)
		var seat0 := low + (top - low).normalized() * STRUT_SEAT
		var seat := low + up + (top - low - up).normalized() * STRUT_SEAT
		out[StringName("Spring" + side)] = link(top, seat0, top, seat)
		var leaf := LEAF_SEAT * m
		for e: Array in [["LeafFront", LEAF_FRONT * m], ["LeafRear", LEAF_REAR * m]]:
			out[StringName(e[0] + side)] = link(e[1], leaf, e[1], ax * leaf)
		top = SHOCK_TOP * m
		low = SHOCK_LOW * m
		out[StringName("ShockTube" + side)] = link(low, top, ax * low, top, false)
		out[StringName("ShockRod" + side)] = link(top, low, top, ax * low, false)
	return out
