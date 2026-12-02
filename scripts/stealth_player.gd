extends CharacterBody2D

@export var walk_speed: float = 175.0
@export var sprint_speed: float = 270.0
@export var torch_range: float = 280.0
@export var torch_cone_degrees: float = 55.0
@export var wall_collision_mask: int = 1
@export var bounds_rect: Rect2 = Rect2(0, 0, 1152, 648)
@export var boundary_margin: float = 14.0
@export var sprite_angle_offset: float = 0.0

@onready var sprite: Node2D = get_node_or_null("Sprite2D")
@onready var torch_light: PointLight2D = get_node_or_null("TorchLight")

var facing: Vector2 = Vector2.RIGHT
var _torch_poly: PackedVector2Array = PackedVector2Array()

func _ready() -> void:
	if torch_light != null and not torch_light.is_in_group("lights"):
		torch_light.add_to_group("lights")
	_rebuild_torch_polygon()

func _physics_process(_delta: float) -> void:
	var input_dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if input_dir == Vector2.ZERO:
		input_dir = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")

	if input_dir.length() > 0.001:
		input_dir = input_dir.normalized()
		facing = input_dir
		if sprite != null:
			sprite.rotation = facing.angle() + sprite_angle_offset

	var speed := sprint_speed if Input.is_action_pressed("sprint") else walk_speed
	velocity = input_dir * speed
	move_and_slide()

	# Keep player strictly within level boundaries
	global_position = Vector2(
		clampf(global_position.x, bounds_rect.position.x + boundary_margin, bounds_rect.end.x - boundary_margin),
		clampf(global_position.y, bounds_rect.position.y + boundary_margin, bounds_rect.end.y - boundary_margin)
	)

	if torch_light != null:
		torch_light.rotation = facing.angle()

	_rebuild_torch_polygon()
	queue_redraw()

func _rebuild_torch_polygon() -> void:
	_torch_poly.clear()
	_torch_poly.append(Vector2.ZERO)

	var segments := 20
	var half_cone := deg_to_rad(torch_cone_degrees * 0.5)
	var base_angle := facing.angle()
	var space_state := get_world_2d().direct_space_state

	for i in range(segments + 1):
		var t := float(i) / float(segments)
		var angle := lerpf(base_angle - half_cone, base_angle + half_cone, t)
		var dir := Vector2.from_angle(angle)
		var end_pt := global_position + dir * torch_range

		var query := PhysicsRayQueryParameters2D.create(global_position, end_pt, wall_collision_mask)
		query.exclude = [self]
		var hit := space_state.intersect_ray(query)
		if not hit.is_empty():
			end_pt = hit.position

		_torch_poly.append(to_local(end_pt))

func _draw() -> void:
	if _torch_poly.size() >= 3:
		draw_colored_polygon(_torch_poly, Color(0.95, 0.96, 0.88, 0.14))
