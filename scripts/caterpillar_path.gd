class_name CaterpillarPath
extends Resource


@export var points: PackedVector3Array = PackedVector3Array()
@export var ups: PackedVector3Array = PackedVector3Array()
@export var lead_z: PackedFloat32Array = PackedFloat32Array()
@export var lead_s: PackedFloat32Array = PackedFloat32Array()


func size() -> int:
	return points.size()


func get_frame(s: float) -> Transform3D:
	var last := points.size() - 3
	var c := clampf(s, 1.0, float(last) - 0.01)
	var i := int(floor(c))
	var f := c - float(i)
	var a := points[i - 1]
	var b := points[i]
	var d := points[i + 1]
	var e := points[i + 2]
	var ahead := (d - a).lerp(e - b, f).normalized()
	var up := ups[i].lerp(ups[i + 1], f)
	var side := ahead.cross(up).normalized()
	up = side.cross(ahead)
	return Transform3D(Basis(side, up, -ahead), b.lerp(d, f) + ahead * (s - c))


func get_nearest(at: Vector3) -> float:
	var best := 0
	var gap := INF
	for i in points.size():
		var d := points[i].distance_squared_to(at)
		if d < gap:
			gap = d
			best = i
	return float(best)


func get_lead(z: float) -> float:
	if lead_z.is_empty():
		return 0.0
	if z >= lead_z[0]:
		return lead_s[0]
	for i in range(1, lead_z.size()):
		if z >= lead_z[i]:
			return lerpf(lead_s[i - 1], lead_s[i], (lead_z[i - 1] - z) / maxf(lead_z[i - 1] - lead_z[i], 0.001))
	return lead_s[lead_s.size() - 1]
