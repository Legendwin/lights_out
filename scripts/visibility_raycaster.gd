extends Node2D

# Brief 12: 2D shadows using visibility polygons from ray casting against walls
@export var bounds_rect: Rect2 = Rect2(0, 0, 1152, 648)
@export var angle_epsilon: float = 0.0001
@export var move_speed: float = 260.0
@export var max_range: float = 320.0

@onready var ray_origin: Marker2D = $RayOrigin
@onready var visibility_polygon: Polygon2D = $VisibilityPolygon
@onready var walls_parent: Node2D = $Walls

var _segments: Array[Array] = [] # Each entry is [Vector2_a, Vector2_b]

func _ready() -> void:
	_rebuild_segments()

func _process(delta: float) -> void:
	if ray_origin == null or visibility_polygon == null:
		return

	# Move RayOrigin with arrow keys or WASD while testing in the running scene
	var move_dir: Vector2 = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if move_dir != Vector2.ZERO:
		ray_origin.global_position += move_dir.normalized() * move_speed * delta
		ray_origin.global_position.x = clamp(ray_origin.global_position.x, bounds_rect.position.x, bounds_rect.end.x)
		ray_origin.global_position.y = clamp(ray_origin.global_position.y, bounds_rect.position.y, bounds_rect.end.y)

	var origin: Vector2 = ray_origin.global_position
	var angles: Array[float] = []

	# Collect angles to every segment endpoint, slightly offset left/right to graze corners
	for seg in _segments:
		for pt in seg:
			var base_angle: float = atan2(pt.y - origin.y, pt.x - origin.x)
			angles.append(base_angle - angle_epsilon)
			angles.append(base_angle)
			angles.append(base_angle + angle_epsilon)

	var hits: Array[Dictionary] = []
	for ang in angles:
		var dir: Vector2 = Vector2(cos(ang), sin(ang))
		var hit_pt: Vector2 = _cast_ray(origin, dir)
		hits.append({"angle": ang, "pos": visibility_polygon.to_local(hit_pt)})

	# Sort hits around the origin so the polygon stays ordered without crossing itself
	hits.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["angle"] < b["angle"])

	var poly_points: PackedVector2Array = PackedVector2Array()
	for h in hits:
		poly_points.append(h["pos"])
	visibility_polygon.polygon = poly_points

func _rebuild_segments() -> void:
	_segments.clear()

	# 1. Room boundary segments
	var top_left := bounds_rect.position
	var top_right := Vector2(bounds_rect.end.x, bounds_rect.position.y)
	var bottom_right := bounds_rect.end
	var bottom_left := Vector2(bounds_rect.position.x, bounds_rect.end.y)
	_segments.append([top_left, top_right])
	_segments.append([top_right, bottom_right])
	_segments.append([bottom_right, bottom_left])
	_segments.append([bottom_left, top_left])

	# 2. Add edges of any ColorRect or Polygon2D children inside $Walls
	for child in walls_parent.get_children():
		if child is ColorRect:
			var r := Rect2(child.global_position, child.size)
			var c0 := r.position
			var c1 := Vector2(r.end.x, r.position.y)
			var c2 := r.end
			var c3 := Vector2(r.position.x, r.end.y)
			_segments.append([c0, c1])
			_segments.append([c1, c2])
			_segments.append([c2, c3])
			_segments.append([c3, c0])
		elif child is Polygon2D and child.polygon.size() >= 2:
			var pts: PackedVector2Array = child.polygon
			for i in range(pts.size()):
				var a: Vector2 = child.to_global(pts[i])
				var b: Vector2 = child.to_global(pts[(i + 1) % pts.size()])
				_segments.append([a, b])

func _cast_ray(origin: Vector2, dir: Vector2) -> Vector2:
	# Ray: origin + t * dir (t >= 0); Segment: a + u * (b - a) (0 <= u <= 1)
	var best_t: float = max_range
	var best_pt: Vector2 = origin + dir * max_range

	for seg in _segments:
		var a: Vector2 = seg[0]
		var b: Vector2 = seg[1]
		var s: Vector2 = b - a
		var denom: float = dir.x * s.y - dir.y * s.x
		if abs(denom) < 1e-6:
			continue # Parallel ray and segment

		var q_minus_p: Vector2 = a - origin
		var t: float = (q_minus_p.x * s.y - q_minus_p.y * s.x) / denom
		var u: float = (q_minus_p.x * dir.y - q_minus_p.y * dir.x) / denom

		if t >= 0.0 and u >= 0.0 and u <= 1.0 and t < best_t:
			best_t = t
			best_pt = origin + dir * t

	return best_pt
