extends CharacterBody2D

@export var player_index: int = 1
@export var walk_speed: float = 175.0
@export var sprint_speed: float = 270.0
@export var torch_range: float = 280.0
@export var torch_cone_degrees: float = 55.0
@export var wall_collision_mask: int = 1
@export var bounds_rect: Rect2 = Rect2(0, 0, 1152, 648)
@export var boundary_margin: float = 14.0
@export var sprite_angle_offset: float = 0.0
@export_range(1, 6) var character_type: int = 3
@export_range(1, 6) var p2_character_type: int = 5
@export var sprint_ring_radius: float = 15.0
@export var sprint_ring_offset: Vector2 = Vector2(0.0, 16.0)
@export var sprint_ring_color: Color = Color(0.25, 0.72, 1.0, 0.85)
@export var turn_speed: float = 16.0
@export var torch_light_energy: float = 3.6
@export var torch_light_color: Color = Color(1.0, 0.95, 0.82, 1.0)
@export var enable_footsteps: bool = true
@export var walk_step_distance: float = 56.0
@export var sprint_step_distance: float = 74.0
@export var torch_enabled: bool = false
@export var torch_toggle_keycode: Key = KEY_F
@export var tag_offset_y: float = -40.0

@onready var sprite: Node2D = get_node_or_null("Sprite2D")
var _animator: SheetAnimator
@onready var torch_light: PointLight2D = get_node_or_null("TorchLight")

var facing: Vector2 = Vector2.RIGHT
var _torch_poly: PackedVector2Array = PackedVector2Array()
var _is_sprinting := false
var is_eliminated := false
var allow_arrow_fallback: bool = true
var _step_dist: float = 0.0
var _net_sync_timer: float = 0.0
const NET_SYNC_INTERVAL := 0.06
var _was_moving: bool = false

func _ready() -> void:
	_animator = sprite as SheetAnimator
	if _animator != null:
		var which := character_type if player_index == 1 else p2_character_type
		_animator.use_sheet(
			load("res://assets/sprites/town_guards/guard_%02d.png" % which),
			load("res://assets/normals/town_guards/guard_%02d_n.png" % which))
	if torch_light != null and not torch_light.is_in_group("lights"):
		torch_light.add_to_group("lights")
	if sprite != null:
		sprite.rotation = sprite_angle_offset
	if torch_light != null:
		torch_light.energy = maxf(torch_light.energy, 3)
		torch_light.texture_scale = maxf(torch_light.texture_scale, 4)
		torch_light.rotation = sprite_angle_offset
	_ensure_p1_input_actions()
	_rebuild_torch_polygon()
	queue_redraw()
	_sync_torch_light()

func _ensure_p1_input_actions() -> void:
	_register_key_action("move_left_p1", KEY_A)
	_register_key_action("move_right_p1", KEY_D)
	_register_key_action("move_up_p1", KEY_W)
	_register_key_action("move_down_p1", KEY_S)

func _register_key_action(action_name: StringName, keycode: Key) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	var has_key := false
	for ev in InputMap.action_get_events(action_name):
		if ev is InputEventKey and ((ev as InputEventKey).keycode == keycode or (ev as InputEventKey).physical_keycode == keycode):
			has_key = true
			break
	if not has_key:
		var ev := InputEventKey.new()
		ev.keycode = keycode
		ev.physical_keycode = keycode
		InputMap.action_add_event(action_name, ev)

func _unhandled_input(event: InputEvent) -> void:
	if is_eliminated or not _is_locally_controlled():
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == torch_toggle_keycode:
		torch_enabled = not torch_enabled
		_sync_torch_light()
		var sm := get_node_or_null("/root/SoundManager")
		if sm != null:
			if sm.has_method("play_torch"):
				sm.call("play_torch", torch_enabled)
			elif sm.has_method("play_ui"):
				sm.call("play_ui")
		queue_redraw()
		if _can_send_online_state():
			_net_sync_timer = 0.0
			_send_online_player_state_rpc(true)

func _physics_process(delta: float) -> void:
	if CoopNetwork.is_online_active(self) and not _is_locally_controlled():
		_sync_torch_light()
		_rebuild_torch_polygon()
		queue_redraw()
		return

	var input_dir := Vector2.ZERO
	var wants_sprint := false

	if player_index == 1:
		input_dir.x = Input.get_axis("move_left_p1", "move_right_p1")
		input_dir.y = Input.get_axis("move_up_p1", "move_down_p1")
		if allow_arrow_fallback and input_dir.length_squared() < 0.001:
			input_dir.x = Input.get_axis("ui_left", "ui_right")
			input_dir.y = Input.get_axis("ui_up", "ui_down")
		wants_sprint = Input.is_key_pressed(KEY_SHIFT)
	else:
		input_dir.x = Input.get_axis("ui_left", "ui_right")
		input_dir.y = Input.get_axis("ui_up", "ui_down")
		wants_sprint = Input.is_key_pressed(KEY_CTRL)

	if input_dir.length() > 1.0:
		input_dir = input_dir.normalized()

	if input_dir.length_squared() > 0.001:
		facing = input_dir.normalized()
		var target_angle := facing.angle() + sprite_angle_offset
		rotation = lerp_angle(rotation, target_angle, minf(1.0, turn_speed * delta))

	var now_sprinting := wants_sprint and input_dir.length() > 0.05
	if now_sprinting != _is_sprinting:
		_is_sprinting = now_sprinting

	var speed := sprint_speed if _is_sprinting else walk_speed
	velocity = input_dir * speed
	var prev_pos := global_position
	move_and_slide()

	if enable_footsteps and not is_eliminated:
		var moved := global_position.distance_to(prev_pos)
		if moved > 0.25 and velocity.length() > 10.0:
			_step_dist += moved
			var threshold := sprint_step_distance if _is_sprinting else walk_step_distance
			if _step_dist >= threshold:
				_step_dist = 0.0
				var sm := get_node_or_null("/root/SoundManager")
				if sm != null and sm.has_method("play_footstep"):
					sm.call("play_footstep", _is_sprinting, 1.0)
		else:
			_step_dist = 0.0

	global_position = Vector2(
		clampf(global_position.x, bounds_rect.position.x + boundary_margin, bounds_rect.end.x - boundary_margin),
		clampf(global_position.y, bounds_rect.position.y + boundary_margin, bounds_rect.end.y - boundary_margin)
	)

	_sync_torch_light()
	_rebuild_torch_polygon()
	queue_redraw()
	_sync_online_player_state(delta)

	var moving_now := velocity.length() >= 1.0
	if _was_moving and not moving_now and _can_send_online_state():
		_net_sync_timer = 0.0
		_send_online_player_state_rpc(true)
	_was_moving = moving_now

func _rebuild_torch_polygon() -> void:
	_torch_poly.clear()
	_torch_poly.append(Vector2.ZERO)
	if not is_inside_tree() or get_world_2d() == null:
		return

	var segments := 20
	var half_cone := deg_to_rad(torch_cone_degrees * 0.5)
	var base_angle := 0.0
	var space_state := get_world_2d().direct_space_state

	for i in range(segments + 1):
		var t := float(i) / float(segments)
		var local_angle := lerpf(base_angle - half_cone, base_angle + half_cone, t)
		var world_angle := global_rotation + local_angle
		var dir := Vector2.from_angle(world_angle)
		var end_pt := global_position + dir * torch_range

		var query := PhysicsRayQueryParameters2D.create(global_position, end_pt, wall_collision_mask)
		query.exclude = [self]
		var hit := space_state.intersect_ray(query)
		if not hit.is_empty():
			end_pt = hit.position

		_torch_poly.append(to_local(end_pt))

func _create_cone_light_texture(cone_degrees: float, size: int = 256) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var center := Vector2(size * 0.5, size * 0.5)
	var max_r := size * 0.5
	var half_rad := deg_to_rad(cone_degrees * 0.5)
	var feather := deg_to_rad(7.0)

	for y in range(size):
		for x in range(size):
			var offset := Vector2(x, y) - center
			var dist := offset.length()
			if dist > max_r or dist <= 0.001:
				continue
			var ang := absf(atan2(offset.y, offset.x))
			if ang > half_rad + feather:
				continue
			var radial_atten := pow(clampf(1.0 - (dist / max_r), 0.0, 1.0), 0.85)
			var edge_atten := 1.0 - smoothstep(maxf(0.0, half_rad - feather), half_rad + feather, ang)
			var alpha := clampf(radial_atten * edge_atten * 1.25, 0.0, 1.0)
			if alpha > 0.001:
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))

	return ImageTexture.create_from_image(img)

func _ensure_torch_texture(light: PointLight2D) -> void:
	if light.texture != null and not (light.texture is GradientTexture2D):
		return
	light.texture = _create_cone_light_texture(torch_cone_degrees, 256)

func _sync_torch_light() -> void:
	if torch_light == null or not is_instance_valid(torch_light):
		return
	_ensure_torch_texture(torch_light)
	torch_light.energy = torch_light_energy
	torch_light.texture_scale = (torch_range * 2.0) / 256.0
	torch_light.color = torch_light_color
	torch_light.rotation = 0.0
	torch_light.enabled = (not is_eliminated) and torch_enabled

func get_torch_world_polygon() -> PackedVector2Array:
	var poly := PackedVector2Array()
	for pt in _torch_poly:
		poly.append(to_global(pt))
	if poly.size() >= 3 and not Geometry2D.is_polygon_clockwise(poly):
		var reversed_poly := PackedVector2Array()
		for i in range(poly.size() - 1, -1, -1):
			reversed_poly.append(poly[i])
		return reversed_poly
	return poly

func is_point_in_torch(world_pt: Vector2) -> bool:
	if is_eliminated or not torch_enabled or _torch_poly.size() < 3:
		return false
	if global_position.distance_to(world_pt) > torch_range + 8.0:
		return false
	var poly := get_torch_world_polygon()
	if Geometry2D.is_point_in_polygon(world_pt, poly):
		return true
	for offset in [Vector2(4, 0), Vector2(-4, 0), Vector2(0, 4), Vector2(0, -4)]:
		if Geometry2D.is_point_in_polygon(world_pt + offset, poly):
			return true
	return false

func is_rect_in_torch(rect: Rect2) -> bool:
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
		if is_point_in_torch(pt):
			return true
	return false

func set_eliminated(value: bool) -> void:
	is_eliminated = value
	visible = not value
	set_physics_process(not value)
	set_process(not value)
	velocity = Vector2.ZERO
	_is_sprinting = false
	var col := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if col != null:
		col.set_deferred("disabled", value)
	queue_redraw()
	_sync_torch_light()

func _get_torch_enabled() -> bool:
	return torch_enabled

func _set_torch_enabled(on: bool) -> void:
	if torch_enabled == on:
		return
	torch_enabled = on
	_sync_torch_light()
	queue_redraw()

func _get_facing_vector() -> Vector2:
	return facing

func _set_facing_vector(vec: Vector2) -> void:
	if vec.length_squared() > 0.0001:
		facing = vec.normalized()
		rotation = facing.angle() + sprite_angle_offset

func _is_locally_controlled() -> bool:
	if not CoopNetwork.is_online_active(self):
		return true
	if multiplayer == null or multiplayer.multiplayer_peer == null:
		return true
	return is_multiplayer_authority()

func _can_send_online_state() -> bool:
	if is_eliminated or not is_inside_tree() or not CoopNetwork.is_online_active(self):
		return false
	if not _is_locally_controlled():
		return false
	var parent_node := get_parent()
	if parent_node == null or not is_instance_valid(parent_node) or parent_node.name != &"ActiveLevel":
		return false
	var cur_scene := get_tree().current_scene
	if cur_scene == null or not is_instance_valid(cur_scene):
		return false
	if cur_scene.has_method("is_net_ready") and not bool(cur_scene.call("is_net_ready")):
		return false
	return true

func _sync_online_player_state(delta: float) -> void:
	if not _can_send_online_state():
		return
	_net_sync_timer += delta
	if _net_sync_timer < NET_SYNC_INTERVAL:
		return
	_net_sync_timer = 0.0
	_send_online_player_state_rpc(false)

func _send_online_player_state_rpc(reliable: bool = false) -> void:
	var torch_on := _get_torch_enabled()
	var face_vec := _get_facing_vector()
	if reliable:
		rpc("apply_remote_player_state_reliable", global_position, velocity, face_vec, torch_on, is_eliminated)
	else:
		rpc("apply_remote_player_state", global_position, velocity, face_vec, torch_on, is_eliminated)

@rpc("any_peer", "reliable")
func apply_remote_player_state_reliable(pos: Vector2, vel: Vector2, face_vec: Vector2, torch_on: bool, eliminated: bool) -> void:
	apply_remote_player_state(pos, vel, face_vec, torch_on, eliminated)

@rpc("any_peer", "unreliable")
func apply_remote_player_state(pos: Vector2, vel: Vector2, face_vec: Vector2, torch_on: bool, eliminated: bool) -> void:
	if _is_locally_controlled():
		return
	if multiplayer != null and multiplayer.multiplayer_peer != null:
		var sender := multiplayer.get_remote_sender_id()
		if sender != 0 and sender == multiplayer.get_unique_id():
			return
	if eliminated != is_eliminated:
		set_eliminated(eliminated)
	if is_eliminated:
		return
	velocity = vel
	if vel.length() < 5.0 or global_position.distance_to(pos) < 20.0:
		global_position = pos
	else:
		global_position = global_position.lerp(pos, 0.85)
	_set_facing_vector(face_vec)
	_set_torch_enabled(torch_on)
	_sync_torch_light()
	_rebuild_torch_polygon()
	queue_redraw()

@rpc("any_peer", "reliable")
func sync_reliable_player_state(pos: Vector2, vel: Vector2, face_vec: Vector2, torch_on: bool, eliminated: bool) -> void:
	apply_remote_player_state(pos, vel, face_vec, torch_on, eliminated)

func _draw() -> void:
	if torch_enabled and _torch_poly.size() >= 3:
		draw_colored_polygon(_torch_poly, Color(1.0, 0.98, 0.88, 0.28))
		var closed_torch := _torch_poly.duplicate()
		closed_torch.append(_torch_poly[0])
		draw_polyline(closed_torch, Color(1.0, 0.97, 0.82, 0.48), 2.0, true)

	draw_set_transform(Vector2.ZERO, -rotation, Vector2.ONE)

	var tag := "P1" if player_index == 1 else "P2"
	var tag_color := Color("#ffffff") if player_index == 1 else Color("#8be0ff")
	draw_string(ThemeDB.fallback_font, Vector2(-8, tag_offset_y), tag, HORIZONTAL_ALIGNMENT_CENTER, -1, 12, tag_color)
	if _is_sprinting:
		var fill := Color(sprint_ring_color.r, sprint_ring_color.g, sprint_ring_color.b, 0.28)
		draw_circle(sprint_ring_offset, sprint_ring_radius, fill)
		draw_arc(sprint_ring_offset, sprint_ring_radius, 0.0, TAU, 24, sprint_ring_color, 2.0)
