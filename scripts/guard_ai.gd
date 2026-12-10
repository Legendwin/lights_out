extends CharacterBody2D

@export var patrol_points: PackedVector2Array = PackedVector2Array()
@export var patrol_speed: float = 115.0
@export var chase_speed: float = 195.0
@export var view_distance: float = 320.0
@export var fov_degrees: float = 65.0
@export var detection_rate: float = 1.0
@export var ambient_light_level: float = 0.35
@export var wall_collision_mask: int = 1
@export var sprite_angle_offset: float = 0.0
@export_range(1, 6) var guard_type: int = 1
@export var exit_margin: float = 18.0
@export var patrol_color: Color = Color("#ff5c5c")
@export var suspicious_color: Color = Color("#ffaa33")
@export var chase_color: Color = Color("#ff2424")
@export var guard_body_radius: float = 14.0
@export var sprite_brightness_boost: float = 2.0
@export var enable_guard_footsteps: bool = true
@export var guard_step_distance: float = 64.0
@export var guard_hearing_radius: float = 420.0
@export var guard_torch_energy: float = 2.6
@export var guard_torch_color: Color = Color(1.0, 0.92, 0.76, 1.0)
@export var bar_offset_y: float = -40.0
@export var shader_light_radius: float = 250.0
@export var shader_falloff_power: float = 1.4
@export var torch_detection_cone_degrees: float = 55.0

@onready var sprite: Node2D = get_node_or_null("Sprite2D")
@onready var guard_torch: PointLight2D = get_node_or_null("TorchLight")
var _animator: SheetAnimator

var target: Node2D = null
var exit_zone: Rect2 = Rect2()
var state: String = "PATROL"
var detection: float = 0.0
var patrol_index: int = 0
var facing: Vector2 = Vector2.RIGHT
var _last_seen_pos: Vector2 = Vector2.ZERO
var _suspicious_timer: float = 0.0
var _stuck_timer: float = 0.0
var _last_pos: Vector2 = Vector2.ZERO
var _cone_points: PackedVector2Array = PackedVector2Array()
var _guard_step_dist: float = 0.0
var blocked_doors: Array[Rect2] = []

func _ready() -> void:
	_last_pos = global_position
	_setup_guard_torch()
	if not patrol_points.is_empty():
		var dir := patrol_points[patrol_index] - global_position
		if dir.length() > 1.0:
			facing = dir.normalized()
	_animator = sprite as SheetAnimator
	if _animator != null:
		_animator.use_sheet(
			load("res://assets/sprites/town_guards/guard_%02d.png" % guard_type),
			load("res://assets/normals/town_guards/guard_%02d_n.png" % guard_type))
	_apply_guard_color()
	_update_vision_cone()
	if _animator == null:
		_enable_additive_sprite(sprite)

func _physics_process(delta: float) -> void:
	var seen_player := _can_see_target()
	var light_factor := _get_target_light_level()
	_sync_guard_torch()

	if seen_player:
		_last_seen_pos = target.global_position
		_suspicious_timer = 2.5
		var effective_rate := detection_rate * (0.35 + light_factor * 2.2)
		detection = clampf(detection + effective_rate * delta, 0.0, 1.0)
		if detection >= 1.0:
			state = "CHASE"
		elif state != "CHASE":
			state = "SUSPICIOUS"
	else:
		detection = maxf(detection - 0.45 * delta, 0.0)
		if state == "CHASE":
			_suspicious_timer -= delta
			if _suspicious_timer <= 0.0:
				state = "SUSPICIOUS"
				_suspicious_timer = 2.0
		elif state == "SUSPICIOUS":
			_suspicious_timer -= delta
			if _suspicious_timer <= 0.0 and detection <= 0.05:
				state = "PATROL"

	match state:
		"CHASE":
			if target != null and is_instance_valid(target):
				_move_towards(_clamp_point_outside_blocked(target.global_position), chase_speed, delta)
			else:
				state = "PATROL"
		"SUSPICIOUS":
			var safe_seen := _clamp_point_outside_blocked(_last_seen_pos)
			if global_position.distance_to(safe_seen) > 10.0:
				_move_towards(safe_seen, patrol_speed * 0.9, delta)
			else:
				velocity = Vector2.ZERO
				move_and_slide()
		_:
			_patrol_step(delta)

	_eject_from_exit_zone()
	_apply_guard_color()
	_update_vision_cone()
	queue_redraw()

func refresh_remote_visuals() -> void:
	if sprite != null:
		sprite.rotation = facing.angle() + sprite_angle_offset
	_sync_guard_torch()
	_apply_guard_color()
	_update_vision_cone()
	queue_redraw()

func _get_blocked_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	if exit_zone.size != Vector2.ZERO:
		rects.append(exit_zone.grow(exit_margin))
	for d in blocked_doors:
		if d.size != Vector2.ZERO:
			rects.append(d.grow(guard_body_radius + 4.0))
	return rects

func _clamp_point_outside_blocked(pt: Vector2) -> Vector2:
	for rect in _get_blocked_rects():
		if not rect.has_point(pt):
			continue
		var left_d := absf(pt.x - rect.position.x)
		var right_d := absf(rect.end.x - pt.x)
		var top_d := absf(pt.y - rect.position.y)
		var bottom_d := absf(rect.end.y - pt.y)
		var min_d := minf(minf(left_d, right_d), minf(top_d, bottom_d))

		if min_d == left_d:
			pt.x = rect.position.x
		elif min_d == right_d:
			pt.x = rect.end.x
		elif min_d == top_d:
			pt.y = rect.position.y
		else:
			pt.y = rect.end.y
	return pt

func _eject_from_exit_zone() -> void:
	var blocked_rects := _get_blocked_rects()
	if blocked_rects.is_empty():
		return
	var clamped := _clamp_point_outside_blocked(global_position)
	if clamped != global_position:
		global_position = clamped
		velocity = Vector2.ZERO

func _patrol_step(delta: float) -> void:
	if patrol_points.is_empty():
		velocity = Vector2.ZERO
		move_and_slide()
		return

	var dest := _clamp_point_outside_blocked(patrol_points[patrol_index])
	if global_position.distance_to(dest) <= 8.0:
		patrol_index = (patrol_index + 1) % patrol_points.size()
		dest = _clamp_point_outside_blocked(patrol_points[patrol_index])

	_move_towards(dest, patrol_speed, delta)

func _create_cone_light_texture(cone_degrees: float = fov_degrees, size: int = 256) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var center := Vector2(size * 0.5, size * 0.5)
	var max_r := size * 0.5
	var effective_deg := maxf(4.0, cone_degrees - 2.0)
	var half_rad := deg_to_rad(effective_deg * 0.5)
	var feather := deg_to_rad(2.0)

	for y in range(size):
		for x in range(size):
			var offset := Vector2(x, y) - center
			var dist := offset.length()
			if dist > max_r or dist <= 0.001:
				continue
			var ang := absf(atan2(offset.y, offset.x))
			if ang > half_rad + feather:
				continue
			var radial_atten := pow(clampf(1.0 - (dist / max_r), 0.0, 1.0), 0.9)
			var edge_atten := 1.0 - smoothstep(maxf(0.0, half_rad - feather), half_rad + feather, ang)
			var alpha := clampf(radial_atten * edge_atten * 1.15, 0.0, 1.0)
			if alpha > 0.001:
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))

	return ImageTexture.create_from_image(img)

func _setup_guard_torch() -> void:
	if guard_torch == null or not is_instance_valid(guard_torch):
		return
	if not guard_torch.is_in_group("lights"):
		guard_torch.add_to_group("lights")
	guard_torch.texture = _create_cone_light_texture(fov_degrees, 256)
	guard_torch.enabled = true
	_sync_guard_torch()

func _sync_guard_torch() -> void:
	if guard_torch == null or not is_instance_valid(guard_torch):
		return
	if guard_torch.texture == null:
		guard_torch.texture = _create_cone_light_texture(fov_degrees, 256)

	guard_torch.texture_scale = view_distance / 128.0
	guard_torch.energy = guard_torch_energy
	guard_torch.color = guard_torch_color
	guard_torch.rotation = facing.angle()

func _move_towards(destination: Vector2, speed: float, delta: float) -> void:
	var offset := destination - global_position
	var distance := offset.length()
	if distance <= 2.0:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	var desired_dir := offset / distance
	var move_dir := _steer_around_walls_and_exit(desired_dir)

	if move_dir.length_squared() > 0.0001:
		facing = move_dir.normalized()
		if sprite != null:
			sprite.rotation = facing.angle() + sprite_angle_offset

	var prev_pos := global_position
	velocity = move_dir * minf(speed, distance / maxf(delta, 0.001))
	move_and_slide()
	var moved := global_position.distance_to(prev_pos)

	if enable_guard_footsteps and moved > 0.25:
		_guard_step_dist += moved
		if _guard_step_dist >= guard_step_distance:
			_guard_step_dist = 0.0
			var vol_scale := 0.0
			if target != null and is_instance_valid(target):
				var d := global_position.distance_to(target.global_position)
				if d < guard_hearing_radius:
					var ratio := 1.0 - (d / guard_hearing_radius)
					vol_scale = ratio * ratio * 0.65
			if vol_scale > 0.03:
				var sm := get_node_or_null("/root/SoundManager")
				if sm != null and sm.has_method("play_footstep"):
					sm.call("play_footstep", state == "CHASE", vol_scale)

	if get_slide_collision_count() > 0 and velocity.length() < speed * 0.2:
		var normal := get_slide_collision(0).get_normal()
		var tangent := Vector2(-normal.y, normal.x)
		if tangent.dot(desired_dir) < 0.0:
			tangent = -tangent
		if tangent.length_squared() > 0.0001:
			facing = tangent.normalized()
			if sprite != null:
				sprite.rotation = facing.angle() + sprite_angle_offset
			velocity = facing * minf(speed * 0.85, distance / maxf(delta, 0.001))
			move_and_slide()

	if global_position.distance_to(_last_pos) < 1.0 and get_slide_collision_count() > 0:
		_stuck_timer += delta
		if _stuck_timer >= 0.25:
			_stuck_timer = 0.0
			var hit_normal := get_slide_collision(0).get_normal()
			if hit_normal.length_squared() > 0.001:
				global_position += hit_normal.normalized() * 6.0
			if state == "PATROL" and not patrol_points.is_empty():
				patrol_index = (patrol_index + 1) % patrol_points.size()
			elif state == "SUSPICIOUS":
				state = "PATROL"
				detection = 0.0
	else:
		_stuck_timer = 0.0
	_last_pos = global_position

func _would_enter_exit(dir: Vector2, feeler_dist: float) -> bool:
	var blocked_rects := _get_blocked_rects()
	if blocked_rects.is_empty():
		return false
	for rect in blocked_rects:
		for step_ratio in [0.5, 1.0]:
			if rect.has_point(global_position + dir * feeler_dist * step_ratio):
				return true
	return false

func _steer_around_walls_and_exit(desired_dir: Vector2) -> Vector2:
	if not is_inside_tree() or get_world_2d() == null:
		return desired_dir
	var feeler_dist := 28.0
	var space_state := get_world_2d().direct_space_state

	var front_query := PhysicsRayQueryParameters2D.create(
		global_position,
		global_position + desired_dir * feeler_dist,
		wall_collision_mask
	)
	front_query.exclude = [self]
	if space_state.intersect_ray(front_query).is_empty() and not _would_enter_exit(desired_dir, feeler_dist):
		return desired_dir

	for ang in [0.6, -0.6, 1.2, -1.2]:
		var candidate := desired_dir.rotated(ang).normalized()
		var q := PhysicsRayQueryParameters2D.create(
			global_position,
			global_position + candidate * feeler_dist,
			wall_collision_mask
		)
		q.exclude = [self]
		if space_state.intersect_ray(q).is_empty() and not _would_enter_exit(candidate, feeler_dist):
			return candidate

	return Vector2.ZERO if _would_enter_exit(desired_dir, feeler_dist) else desired_dir

func _can_see_target() -> bool:
	if target == null or not is_instance_valid(target):
		return false
	if not is_inside_tree() or get_world_2d() == null:
		return false

	var to_target := target.global_position - global_position
	var dist := to_target.length()
	if dist > view_distance or dist <= 0.001:
		return false

	var dir := to_target / dist
	var half_fov_rad := deg_to_rad(fov_degrees * 0.5)
	if facing.angle_to(dir) > half_fov_rad or facing.angle_to(dir) < -half_fov_rad:
		return false

	var space_state := get_world_2d().direct_space_state
	var query := PhysicsRayQueryParameters2D.create(global_position, target.global_position, wall_collision_mask)
	query.exclude = [self, target]
	return space_state.intersect_ray(query).is_empty()

func _is_light_occluded(light_pos: Vector2, target_pos: Vector2, owner_node: Node) -> bool:
	if not is_inside_tree() or get_world_2d() == null:
		return false
	var space_state := get_world_2d().direct_space_state
	var query := PhysicsRayQueryParameters2D.create(light_pos, target_pos, wall_collision_mask)
	var excludes: Array[RID] = [get_rid()]
	if target != null and is_instance_valid(target) and target is CollisionObject2D:
		excludes.append((target as CollisionObject2D).get_rid())
	if owner_node is CollisionObject2D:
		excludes.append((owner_node as CollisionObject2D).get_rid())
	query.exclude = excludes
	return not space_state.intersect_ray(query).is_empty()

func _compute_light_cone_factor(light_node: Node2D, to_target: Vector2) -> float:
	if to_target.length_squared() <= 0.0001:
		return 1.0
	var dir_to_target := to_target.normalized()
	var parent_node := light_node.get_parent()

	if parent_node != null and parent_node.has_method("get_torch_world_polygon"):
		var cone_deg := float(parent_node.get("torch_cone_degrees")) if parent_node.get("torch_cone_degrees") != null else torch_detection_cone_degrees
		var half_cos := cos(deg_to_rad(cone_deg * 0.5))
		var edge_cos := cos(deg_to_rad(cone_deg * 0.5 + 8.0))
		var fwd := Vector2.from_angle(parent_node.global_rotation)
		var align := fwd.dot(dir_to_target)
		return clampf(smoothstep(edge_cos, half_cos, align), 0.0, 1.0)

	if parent_node != null and light_node.name == "TorchLight" and parent_node.get("facing") != null:
		var guard_facing: Vector2 = parent_node.get("facing")
		if guard_facing.length_squared() > 0.0001:
			var guard_fov := float(parent_node.get("fov_degrees")) if parent_node.get("fov_degrees") != null else fov_degrees
			var half_cos := cos(deg_to_rad(guard_fov * 0.5))
			var edge_cos := cos(deg_to_rad(guard_fov * 0.5 + 8.0))
			var align := guard_facing.normalized().dot(dir_to_target)
			return clampf(smoothstep(edge_cos, half_cos, align), 0.0, 1.0)

	return 1.0

func _get_effective_light_params() -> Vector2:
	var out_radius := maxf(shader_light_radius, 1.0)
	var out_falloff := maxf(shader_falloff_power, 0.01)

	if sprite != null and is_instance_valid(sprite) and sprite.material is ShaderMaterial:
		var mat := sprite.material as ShaderMaterial
		var mat_radius: Variant = mat.get_shader_parameter("light_radius")
		var mat_falloff: Variant = mat.get_shader_parameter("falloff_power")
		if mat_radius != null:
			out_radius = maxf(float(mat_radius), 1.0)
		if mat_falloff != null:
			out_falloff = maxf(float(mat_falloff), 0.01)

	return Vector2(out_radius, out_falloff)

func _get_target_light_level() -> float:
	if target == null or not is_instance_valid(target):
		return ambient_light_level

	var total_light := ambient_light_level
	var target_pos := target.global_position
	var params := _get_effective_light_params()
	var radius := params.x
	var falloff := params.y

	for light_node in get_tree().get_nodes_in_group("lights"):
		if not (light_node is CanvasItem):
			continue
		var ci := light_node as CanvasItem
		if not ci.visible:
			continue
		if light_node is Light2D and not (light_node as Light2D).enabled:
			continue

		var l2d := light_node as Node2D
		if l2d == null:
			continue

		var to_target := target_pos - l2d.global_position
		var dist := to_target.length()
		if dist >= radius:
			continue

		if _is_light_occluded(l2d.global_position, target_pos, l2d.get_parent()):
			continue

		var atten := pow(clampf(1.0 - (dist / radius), 0.0, 1.0), falloff)
		var cone_factor := _compute_light_cone_factor(l2d, to_target)

		var energy := float(l2d.get("energy")) if l2d.get("energy") != null else 1.0
		total_light += maxf(energy, 0.0) * atten * cone_factor

	return clampf(total_light, 0.0, 2.0)

func _get_current_guard_color() -> Color:
	match state:
		"CHASE":
			return chase_color
		"SUSPICIOUS":
			return suspicious_color
		_:
			return patrol_color

func _apply_bright_sprite_color(target_sprite: Node2D, base_color: Color, boost: float = 1.45) -> void:
	if target_sprite == null:
		return
	target_sprite.modulate = Color(
		base_color.r * boost,
		base_color.g * boost,
		base_color.b * boost,
		base_color.a
	)

func _enable_additive_sprite(target_sprite: CanvasItem) -> void:
	if target_sprite == null:
		return
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	target_sprite.material = mat

func _apply_guard_color() -> void:
	var c := _get_current_guard_color()
	if _animator != null:
		_animator.modulate = Color.WHITE.lerp(c, 0.3)
		return
	if sprite != null:
		_apply_bright_sprite_color(sprite, c, sprite_brightness_boost)

func _update_vision_cone() -> void:
	_cone_points.clear()
	_cone_points.append(Vector2.ZERO)
	if not is_inside_tree() or get_world_2d() == null:
		return

	var segments := 24
	var half_fov := deg_to_rad(fov_degrees * 0.5)
	var base_angle := facing.angle()
	var space_state := get_world_2d().direct_space_state

	for i in range(segments + 1):
		var t := float(i) / float(segments)
		var angle := lerpf(base_angle - half_fov, base_angle + half_fov, t)
		var dir := Vector2.from_angle(angle)
		var end_pt := global_position + dir * view_distance

		var query := PhysicsRayQueryParameters2D.create(global_position, end_pt, wall_collision_mask)
		query.exclude = [self]
		var hit := space_state.intersect_ray(query)
		if not hit.is_empty():
			end_pt = hit.position

		_cone_points.append(to_local(end_pt))

func get_vision_world_polygon() -> PackedVector2Array:
	var poly := PackedVector2Array()
	for pt in _cone_points:
		poly.append(to_global(pt))
	if poly.size() >= 3 and not Geometry2D.is_polygon_clockwise(poly):
		var reversed_poly := PackedVector2Array()
		for i in range(poly.size() - 1, -1, -1):
			reversed_poly.append(poly[i])
		return reversed_poly
	return poly

func is_point_in_vision(world_pt: Vector2) -> bool:
	if _cone_points.size() < 3:
		return false
	if global_position.distance_to(world_pt) > view_distance + 8.0:
		return false
	var poly := get_vision_world_polygon()
	if Geometry2D.is_point_in_polygon(world_pt, poly):
		return true
	for offset in [Vector2(4, 0), Vector2(-4, 0), Vector2(0, 4), Vector2(0, -4)]:
		if Geometry2D.is_point_in_polygon(world_pt + offset, poly):
			return true
	return false

func is_rect_in_vision(rect: Rect2) -> bool:
	if rect.size == Vector2.ZERO:
		return false
	var cx := rect.position.x + rect.size.x * 0.5
	var cy := rect.position.y + rect.size.y * 0.5
	var samples := [
		Vector2(cx, cy),
		rect.position,
		Vector2(cx, rect.position.y),
		Vector2(rect.end.x, rect.position.y),
		Vector2(rect.end.x, cy),
		rect.end,
		Vector2(cx, rect.end.y),
		Vector2(rect.position.x, rect.end.y),
		Vector2(rect.position.x, cy),
	]
	for pt in samples:
		if is_point_in_vision(pt):
			return true
	return false

func _draw() -> void:
	if _cone_points.size() >= 3:
		var cone_fill := Color(0.95, 0.28, 0.24, 0.36) if state == "CHASE" else Color(0.92, 0.44, 0.38, 0.28)
		var cone_edge := Color(1.0, 0.45, 0.4, 0.55) if state == "CHASE" else Color(1.0, 0.62, 0.55, 0.38)
		draw_colored_polygon(_cone_points, cone_fill)
		var closed := _cone_points.duplicate()
		closed.append(_cone_points[0])
		draw_polyline(closed, cone_edge, 2.0, true)

	var bar_size := Vector2(36, 5)
	var bar_pos := Vector2(-bar_size.x * 0.5, bar_offset_y)
	draw_rect(Rect2(bar_pos, bar_size), Color(0.08, 0.08, 0.1, 0.85))
	if detection > 0.0:
		var fill_color := Color(1.0, 0.25, 0.2) if state == "CHASE" else Color(0.95, 0.75, 0.2)
		draw_rect(Rect2(bar_pos, Vector2(bar_size.x * detection, bar_size.y)), fill_color)

	var guard_col := _get_current_guard_color()
	if sprite == null:
		draw_circle(Vector2.ZERO, guard_body_radius, guard_col)
		draw_arc(Vector2.ZERO, guard_body_radius, 0.0, TAU, 24, guard_col.lightened(0.25), 2.0)
		var nose_tip := facing * (guard_body_radius + 6.0)
		draw_line(Vector2.ZERO, nose_tip, guard_col.lightened(0.35), 3.0)
