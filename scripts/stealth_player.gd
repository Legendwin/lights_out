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
@export var sprint_ring_radius: float = 15.0
@export var sprint_ring_offset: Vector2 = Vector2(0.0, 16.0)
@export var sprint_ring_color: Color = Color(0.25, 0.72, 1.0, 0.85)
@export var turn_speed: float = 16.0

@onready var sprite: Node2D = get_node_or_null("Sprite2D")
@onready var torch_light: PointLight2D = get_node_or_null("TorchLight")

var facing: Vector2 = Vector2.RIGHT
var _torch_poly: PackedVector2Array = PackedVector2Array()
var _is_sprinting := false
var is_eliminated := false
var allow_arrow_fallback: bool = true

func _ready() -> void:
	if torch_light != null and not torch_light.is_in_group("lights"):
		torch_light.add_to_group("lights")
	if sprite != null:
		sprite.rotation = sprite_angle_offset
	if torch_light != null:
		torch_light.rotation = sprite_angle_offset
	_ensure_p1_input_actions()
	_rebuild_torch_polygon()
	queue_redraw()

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

func _physics_process(delta: float) -> void:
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
	move_and_slide()

	# Keep player strictly within level boundaries
	global_position = Vector2(
		clampf(global_position.x, bounds_rect.position.x + boundary_margin, bounds_rect.end.x - boundary_margin),
		clampf(global_position.y, bounds_rect.position.y + boundary_margin, bounds_rect.end.y - boundary_margin)
	)

	if torch_light != null:
		torch_light.rotation = sprite_angle_offset

	_rebuild_torch_polygon()
	queue_redraw()

func _rebuild_torch_polygon() -> void:
	_torch_poly.clear()
	_torch_poly.append(Vector2.ZERO)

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

func _draw() -> void:
	if _torch_poly.size() >= 3:
		draw_colored_polygon(_torch_poly, Color(0.95, 0.96, 0.88, 0.14))

	draw_set_transform(Vector2.ZERO, -rotation, Vector2.ONE)

	var tag := "P1" if player_index == 1 else "P2"
	var tag_color := Color("#ffffff") if player_index == 1 else Color("#8be0ff")
	draw_string(ThemeDB.fallback_font, Vector2(-8, -22), tag, HORIZONTAL_ALIGNMENT_CENTER, -1, 12, tag_color)

	if _is_sprinting:
		var fill := Color(sprint_ring_color.r, sprint_ring_color.g, sprint_ring_color.b, 0.28)
		draw_circle(sprint_ring_offset, sprint_ring_radius, fill)
		draw_arc(sprint_ring_offset, sprint_ring_radius, 0.0, TAU, 24, sprint_ring_color, 2.0)
