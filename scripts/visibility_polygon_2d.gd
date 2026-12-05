class_name VisibilityPolygon2DHelper
extends RefCounted

static func build_segments(bounds_rect: Rect2, walls: Array[Rect2], extra_walls_parent: Node = null) -> Array:
	var segments: Array = []

	var tl := bounds_rect.position
	var t_val := Vector2(bounds_rect.end.x, bounds_rect.position.y)
	var br := bounds_rect.end
	var bl := Vector2(bounds_rect.position.x, bounds_rect.end.y)
	segments.append([tl, t_val])
	segments.append([t_val, br])
	segments.append([br, bl])
	segments.append([bl, tl])

	for r in walls:
		var c0 := r.position
		var c1 := Vector2(r.end.x, r.position.y)
		var c2 := r.end
		var c3 := Vector2(r.position.x, r.end.y)
		segments.append([c0, c1])
		segments.append([c1, c2])
		segments.append([c2, c3])
		segments.append([c3, c0])

	if extra_walls_parent != null:
		for child in extra_walls_parent.get_children():
			if child is ColorRect:
				var cr := child as ColorRect
				var r := Rect2(cr.global_position, cr.size)
				segments.append([r.position, Vector2(r.end.x, r.position.y)])
				segments.append([Vector2(r.end.x, r.position.y), r.end])
				segments.append([r.end, Vector2(r.position.x, r.end.y)])
				segments.append([Vector2(r.position.x, r.end.y), r.position])
			elif child is Polygon2D:
				var p := child as Polygon2D
				if p.polygon.size() >= 2:
					for i in range(p.polygon.size()):
						var a: Vector2 = p.to_global(p.polygon[i])
						var b: Vector2 = p.to_global(p.polygon[(i + 1) % p.polygon.size()])
						segments.append([a, b])

	return segments

static func compute_visibility_polygon(
	origin: Vector2,
	segments: Array,
	max_range: float = 320.0,
	angle_epsilon: float = 0.0001,
	min_angle: float = -PI,
	max_angle: float = PI,
	include_origin_for_cone: bool = false
) -> PackedVector2Array:
	var angles: Array[float] = []

	if include_origin_for_cone:
		angles.append(min_angle)
		angles.append(max_angle)

	for seg in segments:
		for pt in seg:
			var base_angle: float = atan2(pt.y - origin.y, pt.x - origin.x)
			for cand in [base_angle - angle_epsilon, base_angle, base_angle + angle_epsilon]:
				if include_origin_for_cone:
					if _angle_in_range(cand, min_angle, max_angle):
						angles.append(cand)
				else:
					angles.append(cand)

	var hits: Array[Dictionary] = []
	for ang in angles:
		var dir := Vector2(cos(ang), sin(ang))
		var hit_pt := cast_ray(origin, dir, segments, max_range)
		hits.append({"angle": ang, "pos": hit_pt})

	hits.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["angle"] < b["angle"])

	var poly := PackedVector2Array()
	if include_origin_for_cone:
		poly.append(origin)
	for h in hits:
		poly.append(h["pos"])
	return poly

static func cast_ray(origin: Vector2, dir: Vector2, segments: Array, max_range: float) -> Vector2:
	var best_t: float = max_range
	var best_pt: Vector2 = origin + dir * max_range

	for seg in segments:
		var a: Vector2 = seg[0]
		var b: Vector2 = seg[1]
		var s: Vector2 = b - a
		var denom: float = dir.x * s.y - dir.y * s.x
		if abs(denom) < 1e-6:
			continue

		var q_minus_p: Vector2 = a - origin
		var t: float = (q_minus_p.x * s.y - q_minus_p.y * s.x) / denom
		var u: float = (q_minus_p.x * dir.y - q_minus_p.y * dir.x) / denom

		if t >= 0.0 and u >= 0.0 and u <= 1.0 and t < best_t:
			best_t = t
			best_pt = origin + dir * t

	return best_pt

static func _angle_in_range(ang: float, min_a: float, max_a: float) -> bool:
	return ang >= min_a and ang <= max_a
