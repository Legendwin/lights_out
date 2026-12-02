extends CharacterBody2D

@export var patrol_points: PackedVector2Array = PackedVector2Array()
@export var patrol_speed: float = 115.0
@export var chase_speed: float = 195.0
@export var view_distance: float = 320.0
@export var fov_degrees: float = 65.0
@export var detection_rate: float = 1.0
@export var ambient_light_level: float = 0.08
@export var wall_collision_mask: int = 1
@export var sprite_angle_offset: float = 0.0

@onready var sprite: Node2D = get_node_or_null("Sprite2D")

var target: Node2D = null
var state: String = "PATROL"
var detection: float = 0.0
var patrol_index: int = 0
var facing: Vector2 = Vector2.RIGHT
var _last_seen_pos: Vector2 = Vector2.ZERO
var _suspicious_timer: float = 0.0
var _stuck_timer: float = 0.0
var _last_pos: Vector2 = Vector2.ZERO
var _cone_points: PackedVector2Array = PackedVector2Array()

func _ready() -> void:
	_last_pos = global_position
	if not patrol_points.is_empty():
		var dir := patrol_points[patrol_index] - global_position
		if dir.length() > 1.0:
			facing = dir.normalized()
	_update_vision_cone()

func _physics_process(delta: float) -> void:
	var seen_player := _can_see_target()
	var light_factor := _get_target_light_level()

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
				_move_towards(target.global_position, chase_speed, delta)
			else:
				state = "PATROL"
		"SUSPICIOUS":
			if global_position.distance_to(_last_seen_pos) > 10.0:
				_move_towards(_last_seen_pos, patrol_speed * 0.9, delta)
			else:
				velocity = Vector2.ZERO
				move_and_slide()
		_:
			_patrol_step(delta)

	_update_vision_cone()
	queue_redraw()

func _patrol_step(delta: float) -> void:
	if patrol_points.is_empty():
		velocity = Vector2.ZERO
		move_and_slide()
		return

	var dest := patrol_points[patrol_index]
	if global_position.distance_to(dest) <= 8.0:
		patrol_index = (patrol_index + 1) % patrol_points.size()
		dest = patrol_points[patrol_index]

	_move_towards(dest, patrol_speed, delta)

func _move_towards(destination: Vector2, speed: float, delta: float) -> void:
	var offset := destination - global_position
	var distance := offset.length()
	if distance <= 2.0:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	var desired_dir := offset / distance
	var move_dir := _steer_around_walls(desired_dir)

	facing = move_dir
	if sprite != null:
		sprite.rotation = facing.angle() + sprite_angle_offset

	velocity = move_dir * minf(speed, distance / maxf(delta, 0.001))
	move_and_slide()

	# If blocked against a wall with minimal progress, slide tangentially and advance patrol if stuck
	if get_slide_collision_count() > 0 and velocity.length() < speed * 0.2:
		var normal := get_slide_collision(0).get_normal()
		var tangent := Vector2(-normal.y, normal.x)
		if tangent.dot(desired_dir) < 0.0:
			tangent = -tangent
		facing = tangent.normalized()
		if sprite != null:
			sprite.rotation = facing.angle() + sprite_angle_offset
		velocity = facing * minf(speed * 0.85, distance / maxf(delta, 0.001))
		move_and_slide()

	if global_position.distance_to(_last_pos) < 1.0 and get_slide_collision_count() > 0:
		_stuck_timer += delta
		if _stuck_timer >= 0.25:
			_stuck_timer = 0.0
			if state == "PATROL" and not patrol_points.is_empty():
				patrol_index = (patrol_index + 1) % patrol_points.size()
			elif state == "SUSPICIOUS":
				state = "PATROL"
				detection = 0.0
	else:
		_stuck_timer = 0.0
	_last_pos = global_position

func _steer_around_walls(desired_dir: Vector2) -> Vector2:
	var feeler_dist := 28.0
	var space_state := get_world_2d().direct_space_state

	var front_query := PhysicsRayQueryParameters2D.create(
		global_position,
		global_position + desired_dir * feeler_dist,
		wall_collision_mask
	)
	front_query.exclude = [self]
	if space_state.intersect_ray(front_query).is_empty():
		return desired_dir

	for ang in [0.6, -0.6, 1.2, -1.2]:
		var candidate := desired_dir.rotated(ang).normalized()
		var q := PhysicsRayQueryParameters2D.create(
			global_position,
			global_position + candidate * feeler_dist,
			wall_collision_mask
		)
		q.exclude = [self]
		if space_state.intersect_ray(q).is_empty():
			return candidate

	return desired_dir

func _can_see_target() -> bool:
	if target == null or not is_instance_valid(target):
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

func _get_target_light_level() -> float:
	if target == null or not is_instance_valid(target):
		return ambient_light_level

	var total_light := ambient_light_level
	for light_node in get_tree().get_nodes_in_group("lights"):
		if light_node is Node2D and light_node.visible:
			var l2d := light_node as Node2D
			var energy := float(l2d.get("energy")) if l2d.get("energy") != null else 1.0
			var texture_scale := float(l2d.get("texture_scale")) if l2d.get("texture_scale") != null else 1.0
			var effective_radius := 240.0 * texture_scale
			var d := l2d.global_position.distance_to(target.global_position)
			if d < effective_radius:
				var atten := 1.0 - (d / effective_radius)
				total_light += maxf(energy, 0.0) * atten * atten

	return clampf(total_light, 0.0, 2.0)

func _update_vision_cone() -> void:
	_cone_points.clear()
	_cone_points.append(Vector2.ZERO)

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

func _draw() -> void:
	if _cone_points.size() >= 3:
		var cone_fill := Color(0.85, 0.25, 0.22, 0.22) if state == "CHASE" else Color(0.75, 0.35, 0.32, 0.16)
		draw_colored_polygon(_cone_points, cone_fill)

	# Detection bar above guard
	var bar_size := Vector2(36, 5)
	var bar_pos := Vector2(-bar_size.x * 0.5, -26)
	draw_rect(Rect2(bar_pos, bar_size), Color(0.08, 0.08, 0.1, 0.85))
	if detection > 0.0:
		var fill_color := Color(1.0, 0.25, 0.2) if state == "CHASE" else Color(0.95, 0.75, 0.2)
		draw_rect(Rect2(bar_pos, Vector2(bar_size.x * detection, bar_size.y)), fill_color)
