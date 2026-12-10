extends Node2D

const PLAYER_SCENE := preload("res://scenes/player/player.tscn")
const LEVEL_LIGHT_SCRIPT := preload("res://scripts/level_light.gd")
const LEVEL_SCENES: Array[PackedScene] = [
	preload("res://scenes/levels/level_1.tscn"),
	preload("res://scenes/levels/level_2.tscn"),
	preload("res://scenes/levels/level_3.tscn"),
	preload("res://scenes/levels/level_4.tscn"),
	preload("res://scenes/levels/level_5.tscn"),
]
const MAP_SIZE := Vector2(1152, 648)
const SAVE_PATH := "user://lights_out_progress.cfg"
const GUARD_SYNC_INTERVAL := 0.1 # guard snapshots are sent 10 times a second (unreliable)

var current_level := 0
var level_root: Node2D
var players: Array[CharacterBody2D] = []
var co_op_enabled: bool = false
var guards: Array[Node2D] = []
var walls: Array[Rect2] = []
var exit_area := Rect2()
var caught := false
var completed := false
var unlocked_level := 1

var key_positions: Array[Vector2] = []
var collected_keys := 0
var locked_doors: Array[Rect2] = []
var objective_positions: Array[Vector2] = []
var completed_objectives := 0
var _base_walls: Array[Rect2] = []
var _walls_node_ref: Node = null

var title_label: Label
var status_label: Label
var info_label: Label
var help_label: Label
var coop_disconnect_label: Label
var esc_layer: CanvasLayer
var esc_panel: PanelContainer
var esc_open := false
var _level_segments: Array = []
var all_doors: Array[Rect2] = []
var door_unlocked := false
var _door_colliders_root: Node2D = null
var eliminated_players: Array[CharacterBody2D] = []
var coop_switch_pos: Vector2 = Vector2.ZERO
var coop_switch_pos_2: Vector2 = Vector2.ZERO
var coop_switch_radius: float = 26.0
var coop_door_rect: Rect2 = Rect2()
var coop_switch_held: bool = false
var _last_coop_mode: bool = false
var _guard_sync_timer: float = 0.0
var _last_status_broadcast: String = ""
var _remote_ready: bool = false # host: the client has loaded this level and can receive state
var _got_server_state: bool = false # client: the host has sent us its first state for this level
var _ready_ping_timer: float = 0.0

var ambient_canvas_modulate: CanvasModulate = null
var ambient_light_level: float = 0.20
var stress_test_enabled: bool = true
var stress_light_count: int = 20
var _stress_lights_root: Node2D = null

var settings_panel: PanelContainer = null
var ambient_slider: HSlider = null
var ambient_value_label: Label = null
var stress_toggle_btn: Button = null
var stress_count_spin: SpinBox = null
var fps_label: Label = null
var settings_open := false
var master_volume: float = 1.0
var volume_slider: HSlider = null
var volume_value_label: Label = null
var day_mode: bool = false
var day_night_btn: Button = null
var baked_light_map_enabled: bool = false
var baked_light_btn: Button = null
var _baked_light_sprite: Sprite2D = null
var _static_lamp_lights: Array[PointLight2D] = []

func _ready() -> void:
	randomize()
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_restart_input_action()
	_build_hud()
	_load_progress()
	var flow_node := get_node_or_null("/root/GameFlow")
	if flow_node != null:
		current_level = clampi(int(flow_node.get("current_level_index")), 0, LEVEL_SCENES.size() - 1)
		co_op_enabled = bool(flow_node.get("co_op_enabled"))
	else:
		current_level = 0
		co_op_enabled = CoopNetwork.is_coop_enabled()

	_last_coop_mode = co_op_enabled

	_load_level(current_level)
	_wire_level_multiplayer()

func _ensure_restart_input_action() -> void:
	if not InputMap.has_action("restart"):
		InputMap.add_action("restart")
	var has_r := false
	for ev in InputMap.action_get_events("restart"):
		if ev is InputEventKey and ((ev as InputEventKey).keycode == KEY_R or (ev as InputEventKey).physical_keycode == KEY_R):
			has_r = true
			break
	if not has_r:
		var ev := InputEventKey.new()
		ev.keycode = KEY_R
		ev.physical_keycode = KEY_R
		InputMap.action_add_event("restart", ev)

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	title_label = Label.new()
	title_label.position = Vector2(24, 14)
	title_label.add_theme_font_size_override("font_size", 23)
	title_label.add_theme_color_override("font_color", Color("#e0eaf7"))
	layer.add_child(title_label)

	status_label = Label.new()
	status_label.position = Vector2(24, 48)
	status_label.add_theme_font_size_override("font_size", 17)
	layer.add_child(status_label)

	info_label = Label.new()
	info_label.position = Vector2(24, 76)
	info_label.add_theme_font_size_override("font_size", 14)
	info_label.add_theme_color_override("font_color", Color("#b9c7d8"))
	layer.add_child(info_label)

	coop_disconnect_label = Label.new()
	coop_disconnect_label.position = Vector2(24, 102)
	coop_disconnect_label.visible = false
	coop_disconnect_label.process_mode = Node.PROCESS_MODE_ALWAYS
	coop_disconnect_label.add_theme_font_size_override("font_size", 15)
	coop_disconnect_label.add_theme_color_override("font_color", Color("#ff6b6b"))
	layer.add_child(coop_disconnect_label)

	help_label = Label.new()
	help_label.position = Vector2(24, 610)
	help_label.add_theme_font_size_override("font_size", 14)
	help_label.add_theme_color_override("font_color", Color("#d0d8e3"))
	layer.add_child(help_label)

	fps_label = Label.new()
	fps_label.text = "FPS: --"
	fps_label.position = Vector2(620, 18)
	fps_label.process_mode = Node.PROCESS_MODE_ALWAYS
	fps_label.add_theme_font_size_override("font_size", 16)
	fps_label.add_theme_color_override("font_color", Color("#8fd3ff"))
	layer.add_child(fps_label)

	_build_settings_panel(layer)
	_build_esc_menu(layer)

func _show_coop_disconnect_alert(msg: String) -> void:
	if coop_disconnect_label != null:
		coop_disconnect_label.text = msg
		coop_disconnect_label.visible = true
	if status_label != null:
		status_label.text = msg

func _build_settings_panel(layer: CanvasLayer) -> void:
	settings_panel = PanelContainer.new()
	settings_panel.visible = false
	settings_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	settings_panel.set_anchors_preset(Control.PRESET_CENTER)
	settings_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	settings_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	settings_panel.custom_minimum_size = Vector2(300, 220)
	layer.add_child(settings_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	settings_panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	margin.add_child(vbox)

	var heading := Label.new()
	heading.text = "SETTINGS / STRESS"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 18)
	vbox.add_child(heading)

	day_night_btn = Button.new()
	day_night_btn.text = "TIME OF DAY: NIGHT"
	day_night_btn.pressed.connect(_on_day_night_toggle_pressed)
	vbox.add_child(day_night_btn)

	baked_light_btn = Button.new()
	baked_light_btn.text = "BAKED LIGHT MAP: OFF"
	baked_light_btn.pressed.connect(_on_baked_light_toggle_pressed)
	vbox.add_child(baked_light_btn)

	var amb_header := HBoxContainer.new()
	var amb_title := Label.new()
	amb_title.text = "Ambient Light:"
	amb_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ambient_value_label = Label.new()
	ambient_value_label.text = "%.2f" % ambient_light_level
	amb_header.add_child(amb_title)
	amb_header.add_child(ambient_value_label)
	vbox.add_child(amb_header)

	ambient_slider = HSlider.new()
	ambient_slider.min_value = 0.05
	ambient_slider.max_value = 1.0
	ambient_slider.step = 0.05
	ambient_slider.value = ambient_light_level
	ambient_slider.value_changed.connect(_on_ambient_slider_changed)
	vbox.add_child(ambient_slider)

	stress_toggle_btn = Button.new()
	stress_toggle_btn.text = "STRESS LIGHTS: ON"
	stress_toggle_btn.pressed.connect(_on_stress_toggle_pressed)
	vbox.add_child(stress_toggle_btn)

	var count_row := HBoxContainer.new()
	var count_lbl := Label.new()
	count_lbl.text = "Light Count:"
	count_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stress_count_spin = SpinBox.new()
	stress_count_spin.min_value = 1
	stress_count_spin.max_value = 200
	stress_count_spin.step = 1
	stress_count_spin.value = stress_light_count
	stress_count_spin.value_changed.connect(_on_stress_count_changed)
	count_row.add_child(count_lbl)
	count_row.add_child(stress_count_spin)
	vbox.add_child(count_row)

	var vol_header := HBoxContainer.new()
	var vol_title := Label.new()
	vol_title.text = "Master Volume:"
	vol_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	volume_value_label = Label.new()
	volume_value_label.text = "%d%%" % int(roundf(master_volume * 100.0))
	vol_header.add_child(vol_title)
	vol_header.add_child(volume_value_label)
	vbox.add_child(vol_header)

	volume_slider = HSlider.new()
	volume_slider.min_value = 0.0
	volume_slider.max_value = 1.0
	volume_slider.step = 0.05
	volume_slider.value = master_volume
	volume_slider.value_changed.connect(_on_volume_slider_changed)
	vbox.add_child(volume_slider)

	var back_btn := Button.new()
	back_btn.text = "BACK (ESC)"
	back_btn.custom_minimum_size = Vector2(0, 34)
	back_btn.pressed.connect(_return_to_pause_menu)
	vbox.add_child(back_btn)

func _on_ambient_slider_changed(val: float) -> void:
	ambient_light_level = val
	_apply_ambient_light()
	_save_progress()
	if _is_online_server():
		_broadcast_coop_state()

func _on_stress_toggle_pressed() -> void:
	stress_test_enabled = not stress_test_enabled
	if stress_toggle_btn != null:
		stress_toggle_btn.text = "STRESS LIGHTS: OFF" if not stress_test_enabled else "STRESS LIGHTS: ON"
	_rebuild_stress_lights()
	if _is_online_server():
		_broadcast_coop_state()

func _on_stress_count_changed(val: float) -> void:
	stress_light_count = int(val)
	if stress_test_enabled:
		_rebuild_stress_lights()
	if _is_online_server():
		_broadcast_coop_state()

func _on_volume_slider_changed(val: float) -> void:
	var bus_idx := AudioServer.get_bus_index(&"Master")
	if bus_idx >= 0:
		AudioServer.set_bus_mute(bus_idx, val <= 0.01)
		AudioServer.set_bus_volume_db(bus_idx, linear_to_db(maxf(val, 0.001)))
	master_volume = val
	_apply_master_volume()
	_save_progress()

func _build_esc_menu(layer: CanvasLayer) -> void:
	esc_layer = layer
	layer.process_mode = Node.PROCESS_MODE_ALWAYS

	esc_panel = PanelContainer.new()
	esc_panel.visible = false
	esc_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	esc_panel.set_anchors_preset(Control.PRESET_CENTER)
	esc_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	esc_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	esc_panel.custom_minimum_size = Vector2(300, 170)
	layer.add_child(esc_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	esc_panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)

	var heading := Label.new()
	heading.text = "PAUSED"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 22)
	vbox.add_child(heading)

	var resume_btn := Button.new()
	resume_btn.text = "RESUME (ESC)"
	resume_btn.custom_minimum_size = Vector2(0, 38)
	resume_btn.pressed.connect(_close_esc_menu)
	vbox.add_child(resume_btn)

	var settings_btn := Button.new()
	settings_btn.text = "SETTINGS / STRESS"
	settings_btn.custom_minimum_size = Vector2(0, 38)
	settings_btn.pressed.connect(_open_settings_panel)
	vbox.add_child(settings_btn)

	var exit_btn := Button.new()
	exit_btn.text = "EXIT TO MAIN SCREEN"
	exit_btn.custom_minimum_size = Vector2(0, 38)
	exit_btn.pressed.connect(_exit_to_main_screen)
	vbox.add_child(exit_btn)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE):
		if completed or caught:
			return
		if settings_open:
			_return_to_pause_menu()
		elif esc_open:
			_close_esc_menu()
		else:
			_open_esc_menu()
		get_viewport().set_input_as_handled()

func _open_esc_menu() -> void:
	esc_open = true
	settings_open = false
	if settings_panel != null:
		settings_panel.visible = false
	if esc_panel != null:
		esc_panel.visible = true
	get_tree().paused = true
	SoundManager.play_ui()

func _close_esc_menu() -> void:
	esc_open = false
	settings_open = false
	if settings_panel != null:
		settings_panel.visible = false
	if esc_panel != null:
		esc_panel.visible = false
	get_tree().paused = false
	SoundManager.play_ui()

func _open_settings_panel() -> void:
	settings_open = true
	if esc_panel != null:
		esc_panel.visible = false
	if settings_panel != null:
		settings_panel.visible = true
	get_tree().paused = true
	SoundManager.play_ui()

func _return_to_pause_menu() -> void:
	settings_open = false
	if settings_panel != null:
		settings_panel.visible = false
	if esc_panel != null:
		esc_panel.visible = true
	get_tree().paused = true
	SoundManager.play_ui()

func _exit_to_main_screen() -> void:
	get_tree().paused = false
	esc_open = false
	CoopNetwork.stop_online_session(self)
	var flow_node := get_node_or_null("/root/GameFlow")
	if flow_node != null:
		flow_node.call("go_to_start_screen")
	else:
		get_tree().change_scene_to_file("res://scenes/ui/start_screen.tscn")
	SoundManager.play_ui()

func _clear_level_nodes() -> void:
	if _stress_lights_root != null and is_instance_valid(_stress_lights_root):
		_stress_lights_root.queue_free()
	_stress_lights_root = null
	ambient_canvas_modulate = null

	if level_root != null:
		level_root.name = &"ClearedLevel"
		level_root.queue_free()
	level_root = null
	guards.clear()
	walls.clear()
	key_positions.clear()
	collected_keys = 0
	locked_doors.clear()
	objective_positions.clear()
	completed_objectives = 0
	_base_walls.clear()
	_walls_node_ref = null
	all_doors.clear()
	door_unlocked = false
	_door_colliders_root = null
	for p in players:
		if is_instance_valid(p):
			p.queue_free()
	players.clear()
	eliminated_players.clear()
	coop_switch_pos = Vector2.ZERO
	coop_switch_pos_2 = Vector2.ZERO
	coop_door_rect = Rect2()
	coop_switch_held = false
	_last_status_broadcast = ""
	_baked_light_sprite = null
	_static_lamp_lights.clear()

func _get_active_door_rects() -> Array[Rect2]:
	var active: Array[Rect2] = []
	for d in locked_doors:
		active.append(d)
	if co_op_enabled and coop_door_rect.size != Vector2.ZERO and not coop_switch_held:
		active.append(coop_door_rect)
	return active

func _rebuild_active_walls_and_segments() -> void:
	walls.clear()
	for r in _base_walls:
		walls.append(r)

	var blocking_rects: Array[Rect2] = []
	for r in _base_walls:
		blocking_rects.append(r)
	for door_rect in _get_active_door_rects():
		blocking_rects.append(door_rect)

	_level_segments = VisibilityPolygon2DHelper.build_segments(
		Rect2(Vector2.ZERO, MAP_SIZE),
		blocking_rects,
		_walls_node_ref
	)
	_rebuild_door_colliders()
	_sync_guard_blocked_doors()
	if level_root != null and not _static_lamp_lights.is_empty():
		_sync_baked_light_state()

func _build_wall_occluders() -> void:
	if _walls_node_ref == null or not is_instance_valid(_walls_node_ref):
		return

	var parent_2d := _walls_node_ref as Node2D
	if parent_2d == null:
		parent_2d = level_root
	if parent_2d == null or not is_instance_valid(parent_2d):
		return

	for child in _walls_node_ref.get_children():
		if child is ColorRect:
			var cr := child as ColorRect
			if cr.size.x <= 0.5 or cr.size.y <= 0.5:
				continue
			var occ := LightOccluder2D.new()
			var poly := OccluderPolygon2D.new()
			poly.polygon = PackedVector2Array([
				Vector2.ZERO,
				Vector2(cr.size.x, 0.0),
				Vector2(cr.size.x, cr.size.y),
				Vector2(0.0, cr.size.y),
			])
			poly.closed = true
			occ.occluder = poly
			occ.position = cr.position
			occ.occluder_light_mask = 1
			parent_2d.add_child(occ)

func _rebuild_door_colliders() -> void:
	if _door_colliders_root != null and is_instance_valid(_door_colliders_root):
		_door_colliders_root.queue_free()
		_door_colliders_root = null

	var active_doors := _get_active_door_rects()
	if level_root == null or active_doors.is_empty():
		return

	_door_colliders_root = Node2D.new()
	_door_colliders_root.name = "DoorColliders"
	_door_colliders_root.process_mode = Node.PROCESS_MODE_PAUSABLE
	level_root.add_child(_door_colliders_root)

	for door_rect in active_doors:
		var body := StaticBody2D.new()
		body.position = door_rect.position + door_rect.size * 0.5
		var shape := RectangleShape2D.new()
		shape.size = door_rect.size
		var col := CollisionShape2D.new()
		col.shape = shape
		body.add_child(col)
		_door_colliders_root.add_child(body)

func _sync_guard_blocked_doors() -> void:
	var doors_to_block: Array[Rect2] = []
	for d in locked_doors:
		if d.size != Vector2.ZERO:
			doors_to_block.append(d)
	for d in all_doors:
		if d.size != Vector2.ZERO and not doors_to_block.has(d):
			doors_to_block.append(d)
	for guard in guards:
		if is_instance_valid(guard):
			guard.set("blocked_doors", doors_to_block.duplicate())

func _safe_p2_spawn(spawn_pos: Vector2) -> Vector2:
	var offset_x := -36.0 if spawn_pos.x > 110.0 else 36.0
	var candidate := spawn_pos + Vector2(offset_x, 0.0)
	return Vector2(
		clampf(candidate.x, 48.0, MAP_SIZE.x - 48.0),
		clampf(candidate.y, 48.0, MAP_SIZE.y - 48.0)
	)

func _load_level(index: int) -> void:
	_clear_level_nodes()
	_close_esc_menu()
	caught = false
	completed = false
	_remote_ready = false
	_got_server_state = false
	_ready_ping_timer = 0.0
	_guard_sync_timer = 0.0

	var flow_node := get_node_or_null("/root/GameFlow")
	if flow_node != null:
		co_op_enabled = bool(flow_node.get("co_op_enabled"))
	else:
		co_op_enabled = CoopNetwork.is_coop_enabled()

	var scene_res: PackedScene = LEVEL_SCENES[index]
	var instance := scene_res.instantiate() as Node2D
	instance.name = "ActiveLevel"
	instance.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(instance)
	level_root = instance
	_spawn_level_lights(index)

	var level_name: String = str(instance.get_meta("level_name", "LEVEL %d" % [index + 1]))
	var difficulty: String = str(instance.get_meta("difficulty", "NORMAL"))
	var spawn_pos: Vector2 = instance.get_meta("spawn", Vector2(105, 330))
	var spawn_node := instance.get_node_or_null("SpawnPoint") as Marker2D
	if spawn_node != null:
		spawn_pos = spawn_node.global_position
	exit_area = instance.get_meta("exit_rect", Rect2(1050, 50, 78, 82))

	if instance.has_meta("doors"):
		for d in instance.get_meta("doors"):
			if d is Rect2:
				locked_doors.append(d)
	else:
		locked_doors.append_array(_build_l_door_for_exit(exit_area))

	for d in locked_doors:
		all_doors.append(d)

	_walls_node_ref = instance.get_node_or_null("Walls")
	if _walls_node_ref != null:
		for child in _walls_node_ref.get_children():
			if child is ColorRect:
				var cr := child as ColorRect
				_base_walls.append(Rect2(cr.position, cr.size))
		_build_wall_occluders()

	if co_op_enabled:
		if instance.has_meta("coop_switch_pos") and instance.has_meta("coop_door_rect"):
			coop_switch_pos = instance.get_meta("coop_switch_pos")
			coop_door_rect = instance.get_meta("coop_door_rect")
		else:
			coop_switch_pos = Vector2(540.0, 210.0)
			coop_door_rect = Rect2(760.0, 120.0, 22.0, 150.0)

		if instance.has_meta("coop_switch_pos_2"):
			coop_switch_pos_2 = instance.get_meta("coop_switch_pos_2")
		elif coop_switch_pos != Vector2.ZERO:
			coop_switch_pos_2 = Vector2(coop_switch_pos.x + 280.0, coop_switch_pos.y)
	else:
		coop_switch_pos = Vector2.ZERO
		coop_switch_pos_2 = Vector2.ZERO
		coop_door_rect = Rect2()

	var used_positions: Array[Vector2] = []

	if instance.has_meta("keys"):
		for v in instance.get_meta("keys"):
			if v is Vector2:
				key_positions.append(v)
				used_positions.append(v)
	else:
		var key_count := 1 if index < 3 else 2
		for _i in range(key_count):
			var kp := _pick_random_clear_pos(used_positions, spawn_pos, 42.0)
			key_positions.append(kp)
			used_positions.append(kp)

	if instance.has_meta("objectives"):
		for o in instance.get_meta("objectives"):
			if o is Vector2:
				objective_positions.append(o)
				used_positions.append(o)
	else:
		var term_count := 1 if index < 2 else 2
		for _i in range(term_count):
			var tp := _pick_random_clear_pos(used_positions, spawn_pos, 42.0)
			objective_positions.append(tp)
			used_positions.append(tp)

	_rebuild_active_walls_and_segments()

	var p1 := PLAYER_SCENE.instantiate() as CharacterBody2D
	p1.name = "Player1"
	p1.position = spawn_pos
	p1.process_mode = Node.PROCESS_MODE_PAUSABLE
	if p1.has_method("set"):
		p1.set("player_index", 1)
		p1.set("allow_arrow_fallback", not co_op_enabled)
	p1.modulate = Color(1.0, 1.0, 1.0, 1.0)
	level_root.add_child(p1)
	players.append(p1)

	if co_op_enabled:
		var p2 := PLAYER_SCENE.instantiate() as CharacterBody2D
		p2.name = "Player2"
		p2.position = _safe_p2_spawn(spawn_pos)
		p2.process_mode = Node.PROCESS_MODE_PAUSABLE
		if p2.has_method("set"):
			p2.set("player_index", 2)
			p2.set("allow_arrow_fallback", true)
		p2.modulate = Color(0.68, 0.88, 1.0, 1.0)
		level_root.add_child(p2)
		players.append(p2)

	_apply_coop_selection_to_level()

	var is_client_peer := CoopNetwork.is_online_active(self) and not _is_online_server()
	var guards_node := instance.get_node_or_null("Guards")
	if guards_node != null:
		for child in guards_node.get_children():
			if child is Node2D:
				var guard := child as Node2D
				guard.process_mode = Node.PROCESS_MODE_PAUSABLE
				guard.set("target", p1)
				guard.set("exit_zone", exit_area)
				guard.set_physics_process(not is_client_peer)
				guards.append(guard)
		_sync_guard_blocked_doors()

	var total_levels := LEVEL_SCENES.size()
	title_label.text = "LIGHTS OUT  |  LEVEL %d: %s" % [index + 1, level_name]
	status_label.text = "UNDETECTED — stay out of the guards' sight"
	_refresh_info_label(difficulty, total_levels)
	help_label.text = "WASD / Arrows: move    Shift / CTRL: sprint    R: reset level    ESC: pause    F: torch"
	queue_redraw()
	_apply_ambient_light()
	if ambient_slider != null:
		ambient_slider.set_value_no_signal(ambient_light_level)
	_apply_master_volume()
	if _is_online_server():
		_broadcast_coop_state()

func _sync_unlocked_level_to_flow() -> void:
	var flow_node := get_node_or_null("/root/GameFlow")
	if flow_node != null:
		flow_node.set("unlocked_level", unlocked_level)

func _build_l_door_for_exit(r: Rect2) -> Array[Rect2]:
	var thickness := 20.0
	var gap := 38.0

	var door_x := clampf(r.position.x - gap - thickness + 20.0, 0.0, MAP_SIZE.x - thickness)
	var top_y := clampf(r.position.y - gap - thickness, 0.0, MAP_SIZE.y - thickness)
	var bottom_y := clampf(r.end.y + gap, 0.0, MAP_SIZE.y - thickness)
	var right_edge := minf(r.end.x + gap, MAP_SIZE.x)

	var top_bar := Rect2(door_x, top_y, maxf(0.0, right_edge - door_x) + 10.0, thickness)
	var bottom_bar := Rect2(door_x, bottom_y, maxf(0.0, right_edge - door_x) + 10.0, thickness)
	var left_bar := Rect2(door_x - 20.0, top_y, thickness, maxf(0.0, (bottom_y + thickness) - top_y))

	return [top_bar, left_bar, bottom_bar]

func _is_position_clear(pos: Vector2, placed: Array[Vector2], spawn_pos: Vector2, min_clearance: float = 42.0) -> bool:
	var margin := 56.0
	if pos.x < margin or pos.x > MAP_SIZE.x - margin or pos.y < margin or pos.y > MAP_SIZE.y - margin:
		return false

	var hud_safe_zone := Rect2(10.0, 8.0, 580.0, 115.0)
	if hud_safe_zone.grow(min_clearance).has_point(pos):
		return false

	if pos.distance_to(spawn_pos) < 90.0:
		return false
	if exit_area.grow(min_clearance).has_point(pos):
		return false

	var pickup_box := Rect2(pos - Vector2(12.0, 12.0), Vector2(24.0, 24.0)).grow(min_clearance)

	for r in _base_walls:
		if r.intersects(pickup_box):
			return false
	for d in locked_doors:
		if d.intersects(pickup_box):
			return false
	for d in all_doors:
		if d.intersects(pickup_box):
			return false
	if co_op_enabled and coop_door_rect.size != Vector2.ZERO and coop_door_rect.intersects(pickup_box):
		return false

	if co_op_enabled:
		if coop_switch_pos != Vector2.ZERO and pos.distance_to(coop_switch_pos) < coop_switch_radius + 28.0:
			return false
		if coop_switch_pos_2 != Vector2.ZERO and pos.distance_to(coop_switch_pos_2) < coop_switch_radius + 28.0:
			return false

	for p in placed:
		if pos.distance_to(p) < 72.0:
			return false

	return true

func _pick_random_clear_pos(placed: Array[Vector2], spawn_pos: Vector2, min_clearance: float = 34.0) -> Vector2:
	for _attempt in range(120):
		var candidate := Vector2(
			randf_range(56.0, MAP_SIZE.x - 56.0),
			randf_range(56.0, MAP_SIZE.y - 56.0)
		)
		if _is_position_clear(candidate, placed, spawn_pos, min_clearance):
			return candidate

	for gx in range(64, int(MAP_SIZE.x) - 64, 32):
		for gy in range(64, int(MAP_SIZE.y) - 64, 32):
			var pt := Vector2(float(gx), float(gy))
			if _is_position_clear(pt, placed, spawn_pos, min_clearance * 0.75):
				return pt

	return spawn_pos + Vector2(80, 0)

func _refresh_info_label(difficulty: String, total_levels: int) -> void:
	var total_keys := collected_keys + key_positions.size()
	var total_objs := completed_objectives + objective_positions.size()
	info_label.text = "DIFFICULTY: %s     GUARDS: %d     KEYS: %d/%d     TERMINALS: %d/%d     UNLOCKED: %d/%d" % [
		difficulty,
		guards.size(),
		collected_keys,
		total_keys,
		completed_objectives,
		total_objs,
		unlocked_level,
		total_levels
	]

func _spawn_level_lights(index: int) -> void:
	if level_root == null:
		return

	var lights_container := Node2D.new()
	lights_container.name = "DynamicLights"
	lights_container.process_mode = Node.PROCESS_MODE_PAUSABLE
	level_root.add_child(lights_container)

	ambient_canvas_modulate = CanvasModulate.new()
	ambient_canvas_modulate.name = "AmbientModulate"
	lights_container.add_child(ambient_canvas_modulate)
	_apply_ambient_light()

	var lamp_positions: Array[Vector2] = []
	var lamp_meta: Variant = level_root.get_meta("lamps", null)
	if lamp_meta is PackedVector2Array:
		for lp in lamp_meta:
			lamp_positions.append(lp)
	else:
		lamp_positions = [Vector2(360, 180), Vector2(760, 460)]
		if index >= 2:
			lamp_positions.append(Vector2(560, 320))

	var tex := GradientTexture2D.new()
	var grad := Gradient.new()
	grad.set_color(0, Color.WHITE)
	grad.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)

	_static_lamp_lights.clear()
	for pos in lamp_positions:
		var lamp := PointLight2D.new()
		lamp.script = LEVEL_LIGHT_SCRIPT
		lamp.set("mode", 0)
		lamp.set("base_energy", 1.1)
		lamp.set("flicker_amount", 0.3)
		lamp.position = pos
		lamp.texture = tex
		lamp.texture_scale = 1.4
		lamp.add_to_group("lights")
		lights_container.add_child(lamp)
		_static_lamp_lights.append(lamp)

	var alarm := PointLight2D.new()
	alarm.script = LEVEL_LIGHT_SCRIPT
	alarm.set("mode", 1)
	alarm.set("base_energy", 2.1)
	alarm.set("alarm_color", Color(1.0, 0.14, 0.14, 1.0))
	alarm.position = Vector2(
		clampf(exit_area.get_center().x - 160.0, 80.0, MAP_SIZE.x - 80.0),
		clampf(exit_area.get_center().y, 80.0, MAP_SIZE.y - 80.0)
	)
	alarm.texture = tex
	alarm.texture_scale = 2.2
	lights_container.add_child(alarm)

	alarm.add_to_group("lights")
	_rebuild_stress_lights(tex)
	_bake_level_light_map()
	_sync_baked_light_state()

func _on_day_night_toggle_pressed() -> void:
	day_mode = not day_mode
	ambient_light_level = 0.85 if day_mode else 0.20
	if ambient_slider != null:
		ambient_slider.set_value_no_signal(ambient_light_level)
	_apply_ambient_light()
	_save_progress()
	SoundManager.play_ui()
	if _is_online_server():
		_broadcast_coop_state()

func _apply_ambient_light() -> void:
	var v := clampf(ambient_light_level, 0.05, 1.0)
	var tint := Color(1.0, 0.96, 0.88, 1.0) if day_mode else Color(0.82, 0.88, 1.0, 1.0)

	if ambient_canvas_modulate != null and is_instance_valid(ambient_canvas_modulate):
		ambient_canvas_modulate.color = Color(v * tint.r, v * tint.g, v * tint.b, 1.0)

	if ambient_value_label != null:
		ambient_value_label.text = "%.2f" % v

	if day_night_btn != null:
		day_night_btn.text = "TIME OF DAY: DAY" if day_mode else "TIME OF DAY: NIGHT"

	var nodes_to_sync: Array[Node] = []
	for p in players:
		if is_instance_valid(p):
			nodes_to_sync.append(p)
	for g in guards:
		if is_instance_valid(g):
			nodes_to_sync.append(g)

	for unit in nodes_to_sync:
		var spr := unit.get_node_or_null("Sprite2D") as CanvasItem
		if spr != null and spr.material is ShaderMaterial:
			var mat := spr.material as ShaderMaterial
			mat.set_shader_parameter("ambient_color", tint)
			mat.set_shader_parameter("ambient_strength", maxf(v, 0.15))

	for guard in guards:
		if is_instance_valid(guard):
			guard.set("ambient_light_level", lerpf(0.25, 0.90, v))

func _on_baked_light_toggle_pressed() -> void:
	baked_light_map_enabled = not baked_light_map_enabled
	if baked_light_map_enabled and (_baked_light_sprite == null or not is_instance_valid(_baked_light_sprite)):
		_bake_level_light_map()
	_sync_baked_light_state()
	_save_progress()
	SoundManager.play_ui()
	if _is_online_server():
		_broadcast_coop_state()

func _sync_baked_light_state() -> void:
	if baked_light_btn != null:
		baked_light_btn.text = "BAKED LIGHT MAP: ON" if baked_light_map_enabled else "BAKED LIGHT MAP: OFF"
	if _baked_light_sprite != null and is_instance_valid(_baked_light_sprite):
		_baked_light_sprite.visible = baked_light_map_enabled
	for lamp in _static_lamp_lights:
		if lamp != null and is_instance_valid(lamp):
			lamp.visible = not baked_light_map_enabled

func _segment_intersects_rect(p1: Vector2, p2: Vector2, rect: Rect2) -> bool:
	if rect.size == Vector2.ZERO:
		return false
	var t0 := 0.0
	var t1 := 1.0
	var dx := p2.x - p1.x
	var dy := p2.y - p1.y
	var checks := [
		[-dx, p1.x - rect.position.x],
		[dx, rect.end.x - p1.x],
		[-dy, p1.y - rect.position.y],
		[dy, rect.end.y - p1.y],
	]
	for pair in checks:
		var p: float = pair[0]
		var q: float = pair[1]
		if absf(p) < 0.00001:
			if q < 0.0:
				return false
		else:
			var r := q / p
			if p < 0.0:
				if r > t1:
					return false
				if r > t0:
					t0 = r
			else:
				if r < t0:
					return false
				if r < t1:
					t1 = r
	return t0 <= t1

func _is_occluded_by_static_or_doors(from_pos: Vector2, to_pos: Vector2) -> bool:
	for r in _base_walls:
		if _segment_intersects_rect(from_pos, to_pos, r):
			return true
	for d in _get_active_door_rects():
		if _segment_intersects_rect(from_pos, to_pos, d):
			return true
	return false

func _bake_level_light_map() -> void:
	if level_root == null or not is_instance_valid(level_root):
		return

	if _baked_light_sprite != null and is_instance_valid(_baked_light_sprite):
		_baked_light_sprite.queue_free()
		_baked_light_sprite = null

	var scale_factor := 0.5
	var w := maxi(1, int(round(MAP_SIZE.x * scale_factor)))
	var h := maxi(1, int(round(MAP_SIZE.y * scale_factor)))
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	var radius := 250.0
	var radius_sq := radius * radius

	var lamp_positions: Array[Vector2] = []
	for lamp in _static_lamp_lights:
		if lamp != null and is_instance_valid(lamp):
			lamp_positions.append(lamp.position)

	for y in range(h):
		var wy := (float(y) + 0.5) / scale_factor
		for x in range(w):
			var wx := (float(x) + 0.5) / scale_factor
			var world_pt := Vector2(wx, wy)
			var acc := Color(0.0, 0.0, 0.0, 0.0)

			for lp in lamp_positions:
				var d_sq := world_pt.distance_squared_to(lp)
				if d_sq > radius_sq:
					continue
				if _is_occluded_by_static_or_doors(lp, world_pt):
					continue
				var dist := sqrt(d_sq)
				var falloff := pow(clampf(1.0 - dist / radius, 0.0, 1.0), 1.4)
				var strength := falloff * 0.65
				acc.r = minf(1.0, acc.r + strength * 1.0)
				acc.g = minf(1.0, acc.g + strength * 0.94)
				acc.b = minf(1.0, acc.b + strength * 0.82)
				acc.a = minf(0.75, acc.a + strength * 0.70)

			img.set_pixel(x, y, acc)

	var tex := ImageTexture.create_from_image(img)
	var spr := Sprite2D.new()
	spr.name = "BakedLightMapSprite"
	spr.centered = false
	spr.texture = tex
	spr.scale = Vector2(MAP_SIZE.x / float(w), MAP_SIZE.y / float(h))
	spr.z_index = 1
	spr.visible = baked_light_map_enabled
	level_root.add_child(spr)
	_baked_light_sprite = spr

func _rebuild_stress_lights(light_tex: Texture2D = null) -> void:
	if _stress_lights_root != null and is_instance_valid(_stress_lights_root):
		_stress_lights_root.queue_free()
		_stress_lights_root = null

	if not stress_test_enabled or level_root == null or not is_instance_valid(level_root):
		return

	var tex := light_tex
	if tex == null:
		var gtex := GradientTexture2D.new()
		var grad := Gradient.new()
		grad.set_color(0, Color.WHITE)
		grad.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
		gtex.gradient = grad
		gtex.fill = GradientTexture2D.FILL_RADIAL
		gtex.fill_from = Vector2(0.5, 0.5)
		gtex.fill_to = Vector2(1.0, 0.5)
		tex = gtex

	_stress_lights_root = Node2D.new()
	_stress_lights_root.name = "StressTestLights"
	_stress_lights_root.process_mode = Node.PROCESS_MODE_PAUSABLE
	level_root.add_child(_stress_lights_root)

	var count := maxi(1, stress_light_count)
	for i in range(count):
		var sl := PointLight2D.new()
		sl.script = LEVEL_LIGHT_SCRIPT
		sl.set("mode", i % 2)
		sl.set("base_energy", 1.35)
		sl.set("flicker_amount", 0.25)
		sl.set("casts_shadows", false)
		sl.light_mask = 1
		sl.range_item_cull_mask = 1
		sl.position = Vector2(
			randf_range(80.0, MAP_SIZE.x - 80.0),
			randf_range(80.0, MAP_SIZE.y - 80.0)
		)
		sl.texture = tex
		sl.texture_scale = 1.4
		sl.add_to_group("lights")
		_stress_lights_root.add_child(sl)

func _nearest_player(from_pos: Vector2, active_players: Array[CharacterBody2D]) -> CharacterBody2D:
	var best: CharacterBody2D = active_players[0]
	var best_dist := from_pos.distance_squared_to(best.global_position)
	for i in range(1, active_players.size()):
		var p := active_players[i]
		var d := from_pos.distance_squared_to(p.global_position)
		if d < best_dist:
			best_dist = d
			best = p
	return best

func _process(delta: float) -> void:
	if fps_label != null:
		fps_label.text = "FPS: %d" % Engine.get_frames_per_second()

	# Client: tell the host this level is loaded, and keep asking until its first state arrives.
	if CoopNetwork.is_online_active(self) and not _is_online_server() and not _got_server_state:
		_ready_ping_timer -= delta
		if _ready_ping_timer <= 0.0:
			_ready_ping_timer = 0.5
			rpc_id(1, "client_level_ready")

	if esc_open or get_tree().paused:
		return
	if Input.is_action_just_pressed("restart"):
		_request_restart()
		return

	_keep_guards_out_of_exit()
	queue_redraw()

	var flow_node := get_node_or_null("/root/GameFlow")
	if flow_node != null:
		var latest_coop := bool(flow_node.get("co_op_enabled"))
		if latest_coop != _last_coop_mode:
			_last_coop_mode = latest_coop
			co_op_enabled = latest_coop
			_load_level(current_level)
			return

	var is_client_peer := CoopNetwork.is_online_active(self) and not _is_online_server()
	for guard in guards:
		if is_instance_valid(guard):
			guard.set_physics_process(not is_client_peer)

	var living_players: Array[CharacterBody2D] = []
	for p in players:
		if is_instance_valid(p) and not bool(p.get("is_eliminated")) and not living_players.has(p):
			living_players.append(p)

	if living_players.is_empty():
		if not caught:
			caught = true
			for enemy in guards:
				if is_instance_valid(enemy):
					enemy.set_physics_process(false)
			_finish_caught()
		return

	for guard in guards:
		if is_instance_valid(guard):
			guard.set("target", _nearest_player(guard.global_position, living_players))

	if not is_client_peer:
		var any_eliminated := false
		for guard in guards:
			if not is_instance_valid(guard):
				continue
			for p in living_players:
				if p.global_position.distance_to(guard.global_position) < 24.0:
					p.call("set_eliminated", true)
					if not eliminated_players.has(p):
						eliminated_players.append(p)
					any_eliminated = true
		if any_eliminated and _is_online_server():
			_broadcast_coop_state()

	living_players.clear()
	for p in players:
		if is_instance_valid(p) and not bool(p.get("is_eliminated")) and not living_players.has(p):
			living_players.append(p)

	if living_players.is_empty():
		caught = true
		for enemy in guards:
			if is_instance_valid(enemy):
				enemy.set_physics_process(false)
		_finish_caught()
		return

	if co_op_enabled and coop_door_rect.size != Vector2.ZERO and not is_client_peer:
		var held_now := false
		for p in living_players:
			var on_sw1 := coop_switch_pos != Vector2.ZERO and p.global_position.distance_to(coop_switch_pos) <= coop_switch_radius
			var on_sw2 := coop_switch_pos_2 != Vector2.ZERO and p.global_position.distance_to(coop_switch_pos_2) <= coop_switch_radius
			if on_sw1 or on_sw2:
				held_now = true
				break
		if held_now != coop_switch_held:
			coop_switch_held = held_now
			SoundManager.play_switch(coop_switch_held)
			_rebuild_active_walls_and_segments()
			queue_redraw()
			if _is_online_server():
				_broadcast_coop_state()

	if not is_client_peer:
		var pickup_radius := 28.0
		var remaining_keys: Array[Vector2] = []
		var keys_changed := false
		for k_pos in key_positions:
			var picked := false
			for p in living_players:
				if p.global_position.distance_to(k_pos) <= pickup_radius:
					picked = true
					break
			if picked:
				collected_keys += 1
				keys_changed = true
			else:
				remaining_keys.append(k_pos)

		if keys_changed:
			key_positions = remaining_keys
			if not locked_doors.is_empty():
				locked_doors.clear()
				_sync_guard_blocked_doors()
				door_unlocked = true
				_rebuild_active_walls_and_segments()
			queue_redraw()
			SoundManager.play_pickup(false)

		var remaining_objs: Array[Vector2] = []
		var objs_changed := false
		for o_pos in objective_positions:
			var done := false
			for p in living_players:
				if p.global_position.distance_to(o_pos) <= pickup_radius:
					done = true
					break
			if done:
				completed_objectives += 1
				objs_changed = true
			else:
				remaining_objs.append(o_pos)

		if objs_changed:
			objective_positions = remaining_objs
			queue_redraw()
			SoundManager.play_pickup(true)

		if keys_changed or objs_changed:
			var diff_str := str(level_root.get_meta("difficulty", "NORMAL")) if level_root != null else "NORMAL"
			_refresh_info_label(diff_str, LEVEL_SCENES.size())
			if _is_online_server():
				_broadcast_coop_state()

	var total_keys := collected_keys + key_positions.size()
	var total_objs := completed_objectives + objective_positions.size()
	var objectives_done := (collected_keys >= total_keys) and (completed_objectives >= total_objs)

	var exit_check_rect := exit_area.grow(10.0)
	var players_in_exit := 0
	for p in living_players:
		var player_box := Rect2(p.global_position - Vector2(13.0, 13.0), Vector2(26.0, 26.0))
		if exit_check_rect.intersects(player_box):
			players_in_exit += 1

	if not is_client_peer:
		if players_in_exit > 0:
			if not objectives_done:
				status_label.text = "LOCKED EXIT — collect keys & complete terminals first"
			elif players_in_exit >= living_players.size():
				for pl in living_players:
					pl.set_physics_process(false)
				if _is_online_server():
					_broadcast_coop_state()
					_complete_level()
				elif not CoopNetwork.is_online_active(self):
					_complete_level()
				return
			else:
				status_label.text = "WAITING AT EXIT (%d/%d active players inside)" % [players_in_exit, living_players.size()]
		else:
			var chasing := false
			var suspicious := false
			for guard in guards:
				if is_instance_valid(guard):
					chasing = chasing or guard.get("state") == "CHASE"
					suspicious = suspicious or guard.get("state") == "SUSPICIOUS"
			if chasing:
				status_label.text = "ALERT! A GUARD IS CHASING YOU"
				SoundManager.play_alert()
			elif suspicious:
				status_label.text = "SUSPICIOUS... MOVE TO COVER"
			else:
				status_label.text = "UNDETECTED — complete objectives & reach the green exit"

		if _is_online_server() and status_label != null and status_label.text != _last_status_broadcast:
			_last_status_broadcast = status_label.text
			_broadcast_coop_state()

	_keep_guards_out_of_exit()

	if _is_online_server():
		_guard_sync_timer += delta
		if _guard_sync_timer >= GUARD_SYNC_INTERVAL:
			_guard_sync_timer = 0.0
			_broadcast_guard_snapshot()

func _is_point_lit(pos: Vector2) -> bool:
	for p in players:
		if is_instance_valid(p) and not bool(p.get("is_eliminated")):
			if p.has_method("is_point_in_torch") and bool(p.call("is_point_in_torch", pos)):
				return true
	for g in guards:
		if is_instance_valid(g):
			if g.has_method("is_point_in_vision") and bool(g.call("is_point_in_vision", pos)):
				return true
	return false

func _is_rect_lit(rect: Rect2) -> bool:
	if rect.size == Vector2.ZERO:
		return false
	for p in players:
		if is_instance_valid(p) and not bool(p.get("is_eliminated")):
			if p.has_method("is_rect_in_torch") and bool(p.call("is_rect_in_torch", rect)):
				return true
	for g in guards:
		if is_instance_valid(g):
			if g.has_method("is_rect_in_vision") and bool(g.call("is_rect_in_vision", rect)):
				return true
	return false

func _apply_coop_selection_to_level() -> void:
	var flow_node := get_node_or_null("/root/GameFlow")
	var flow_coop := bool(flow_node.get("co_op_enabled")) if flow_node != null else false
	co_op_enabled = flow_coop or CoopNetwork.is_coop_enabled()
	if co_op_enabled and players.size() < 2:
		_spawn_second_player()
	elif not co_op_enabled and players.size() > 1:
		_remove_second_player()

	var p1_auth := 1
	var p2_auth := 1
	if CoopNetwork.is_online_active(self) and multiplayer != null and multiplayer.multiplayer_peer != null:
		if multiplayer.is_server():
			var peer_ids := multiplayer.get_peers()
			p2_auth = peer_ids[0] if not peer_ids.is_empty() else 1
		else:
			p2_auth = multiplayer.get_unique_id()

	if players.size() > 0 and is_instance_valid(players[0]):
		players[0].set_multiplayer_authority(p1_auth)
		if not bool(players[0].get("is_eliminated")):
			players[0].set_physics_process(true)
	if players.size() > 1 and is_instance_valid(players[1]):
		players[1].set_multiplayer_authority(p2_auth)
		if not bool(players[1].get("is_eliminated")):
			players[1].set_physics_process(true)

func _spawn_second_player() -> void:
	if players.is_empty() or not is_instance_valid(players[0]) or level_root == null:
		return
	var p1 := players[0]
	var p2 := PLAYER_SCENE.instantiate() as CharacterBody2D
	p2.name = "Player2"
	p2.global_position = _safe_p2_spawn(p1.global_position)
	p2.process_mode = Node.PROCESS_MODE_PAUSABLE
	p2.set("player_index", 2)
	p2.set("allow_arrow_fallback", true)
	p2.modulate = Color(0.68, 0.88, 1.0, 1.0)
	level_root.add_child(p2)
	players.append(p2)

func _is_online_server() -> bool:
	return CoopNetwork.is_online_active(self) and multiplayer != null and multiplayer.multiplayer_peer != null and multiplayer.is_server()

func _remove_second_player() -> void:
	while players.size() > 1:
		var extra: Variant = players.pop_back()
		if extra is Node and is_instance_valid(extra):
			(extra as Node).queue_free()

func _keep_guards_out_of_exit() -> void:
	if exit_area.size == Vector2.ZERO:
		return
	var margin := 18.0
	var zone := exit_area.grow(margin)
	for guard in guards:
		if not is_instance_valid(guard):
			continue
		var pos := guard.global_position
		if not zone.has_point(pos):
			continue

		var left_pen := absf(pos.x - zone.position.x)
		var right_pen := absf(zone.end.x - pos.x)
		var top_pen := absf(pos.y - zone.position.y)
		var bottom_pen := absf(zone.end.y - pos.y)
		var min_pen := minf(minf(left_pen, right_pen), minf(top_pen, bottom_pen))

		if min_pen == left_pen:
			pos.x = zone.position.x
		elif min_pen == right_pen:
			pos.x = zone.end.x
		elif min_pen == top_pen:
			pos.y = zone.position.y
		else:
			pos.y = zone.end.y

		guard.global_position = pos
		if guard is CharacterBody2D:
			(guard as CharacterBody2D).velocity = Vector2.ZERO

func _wire_level_multiplayer() -> void:
	if multiplayer == null:
		return
	if not multiplayer.peer_connected.is_connected(_on_level_peer_connected):
		multiplayer.peer_connected.connect(_on_level_peer_connected)
	if not multiplayer.peer_disconnected.is_connected(_on_level_peer_disconnected):
		multiplayer.peer_disconnected.connect(_on_level_peer_disconnected)
	if not multiplayer.server_disconnected.is_connected(_on_level_server_disconnected):
		multiplayer.server_disconnected.connect(_on_level_server_disconnected)

func _on_level_peer_connected(_peer_id: int) -> void:
	_apply_coop_selection_to_level()
	if _is_online_server():
		_broadcast_coop_state()

func _on_level_peer_disconnected(peer_id: int) -> void:
	if CoopNetwork.is_online_mode():
		_show_coop_disconnect_alert("CO-OP DISCONNECTED: Peer %d disconnected." % peer_id)

func _on_level_server_disconnected() -> void:
	if CoopNetwork.is_online_mode():
		CoopNetwork.stop_online_session(self)
		_show_coop_disconnect_alert("CO-OP DISCONNECTED: Lost connection to host.")

func _can_broadcast_level_state() -> bool:
	if not _is_online_server():
		return false
	if not is_inside_tree() or completed or caught:
		return false
	if level_root == null or not is_instance_valid(level_root):
		return false
	if not _remote_ready:
		return false # the client has not loaded this level yet
	return true

func _broadcast_coop_state() -> void:
	if not _can_broadcast_level_state():
		return
	var p1 := players[0] if players.size() > 0 and is_instance_valid(players[0]) else null
	var p2 := players[1] if players.size() > 1 and is_instance_valid(players[1]) else null
	var state := {
		"level_index": current_level,
		"collected_keys": collected_keys,
		"completed_objectives": completed_objectives,
		"key_positions": key_positions.duplicate(),
		"objective_positions": objective_positions.duplicate(),
		"coop_switch_pos": coop_switch_pos,
		"coop_switch_pos_2": coop_switch_pos_2,
		"coop_door_rect": coop_door_rect,
		"coop_switch_held": coop_switch_held,
		"door_unlocked": door_unlocked,
		"completed": completed,
		"caught": caught,
		"status_text": status_label.text if status_label != null else "",
		"day_mode": day_mode,
		"ambient_light_level": ambient_light_level,
		"baked_light_map_enabled": baked_light_map_enabled,
		"stress_test_enabled": stress_test_enabled,
		"stress_light_count": stress_light_count,
		"p1_elim": bool(p1.get("is_eliminated")) if p1 != null else false,
		"p2_elim": bool(p2.get("is_eliminated")) if p2 != null else false,
		"exit_area": exit_area,
	}
	rpc("apply_coop_state", state)

@rpc("authority", "reliable")
func apply_coop_state(state: Dictionary) -> void:
	if _is_online_server():
		return
	_got_server_state = true
	if state.has("level_index") and int(state["level_index"]) != current_level:
		current_level = clampi(int(state["level_index"]), 0, LEVEL_SCENES.size() - 1)
		var flow_node := get_node_or_null("/root/GameFlow")
		if flow_node != null:
			flow_node.set("current_level_index", current_level)
		_load_level(current_level)
		_got_server_state = true
	if state.has("coop_switch_pos") and state["coop_switch_pos"] is Vector2:
		coop_switch_pos = state["coop_switch_pos"]
	if state.has("coop_switch_pos_2") and state["coop_switch_pos_2"] is Vector2:
		coop_switch_pos_2 = state["coop_switch_pos_2"]
	if state.has("coop_door_rect") and state["coop_door_rect"] is Rect2:
		coop_door_rect = state["coop_door_rect"]
	if state.has("collected_keys"):
		collected_keys = int(state["collected_keys"])
	if state.has("completed_objectives"):
		completed_objectives = int(state["completed_objectives"])
	if state.has("key_positions") and state["key_positions"] is Array:
		key_positions.clear()
		for v in state["key_positions"]:
			if v is Vector2:
				key_positions.append(v)
	if state.has("objective_positions") and state["objective_positions"] is Array:
		objective_positions.clear()
		for v in state["objective_positions"]:
			if v is Vector2:
				objective_positions.append(v)
	if state.has("door_unlocked"):
		door_unlocked = bool(state["door_unlocked"])
		if door_unlocked and not locked_doors.is_empty():
			locked_doors.clear()
			_sync_guard_blocked_doors()
			_rebuild_active_walls_and_segments()
	if state.has("coop_switch_held"):
		var next_held := bool(state["coop_switch_held"])
		if next_held != coop_switch_held:
			coop_switch_held = next_held
			_rebuild_active_walls_and_segments()
	if state.has("completed"):
		completed = bool(state["completed"])
	if state.has("caught"):
		caught = bool(state["caught"])

	for pi in range(mini(players.size(), 2)):
		var key := "p%d_elim" % (pi + 1)
		if is_instance_valid(players[pi]) and state.has(key):
			var want_elim := bool(state[key])
			if bool(players[pi].get("is_eliminated")) != want_elim:
				players[pi].call("set_eliminated", want_elim)

	if state.has("status_text") and status_label != null:
		status_label.text = str(state["status_text"])
	if state.has("day_mode"):
		day_mode = bool(state["day_mode"])
	if state.has("ambient_light_level"):
		ambient_light_level = float(state["ambient_light_level"])
		if ambient_slider != null:
			ambient_slider.set_value_no_signal(ambient_light_level)
	if state.has("baked_light_map_enabled"):
		var next_baked := bool(state["baked_light_map_enabled"])
		if next_baked != baked_light_map_enabled:
			baked_light_map_enabled = next_baked
			if baked_light_map_enabled and (_baked_light_sprite == null or not is_instance_valid(_baked_light_sprite)):
				_bake_level_light_map()
			_sync_baked_light_state()
	if state.has("stress_test_enabled") or state.has("stress_light_count"):
		var next_stress := bool(state.get("stress_test_enabled", stress_test_enabled))
		var next_count := int(state.get("stress_light_count", stress_light_count))
		if next_stress != stress_test_enabled or next_count != stress_light_count:
			stress_test_enabled = next_stress
			stress_light_count = next_count
			if stress_count_spin != null:
				stress_count_spin.set_value_no_signal(float(stress_light_count))
			if stress_toggle_btn != null:
				stress_toggle_btn.text = "STRESS LIGHTS: OFF" if not stress_test_enabled else "STRESS LIGHTS: ON"
			_rebuild_stress_lights()
	_apply_ambient_light()

	if state.has("exit_area") and state["exit_area"] is Rect2:
		exit_area = state["exit_area"]

	var diff_str := str(level_root.get_meta("difficulty", "NORMAL")) if level_root != null else "NORMAL"
	_refresh_info_label(diff_str, LEVEL_SCENES.size())
	queue_redraw()

# --- online co-op helpers -------------------------------------------------

@rpc("any_peer", "reliable")
func client_level_ready() -> void:
	if not _is_online_server():
		return
	var flow_node := get_node_or_null("/root/GameFlow")
	if flow_node != null:
		co_op_enabled = bool(flow_node.get("co_op_enabled"))
	_remote_ready = true
	_apply_coop_selection_to_level()
	_broadcast_coop_state()

func _broadcast_guard_snapshot() -> void:
	if not _can_broadcast_level_state():
		return
	var snapshot: Array = []
	for g in guards:
		if is_instance_valid(g):
			snapshot.append([
				g.global_position,
				g.get("velocity") if "velocity" in g else Vector2.ZERO,
				g.get("facing") if "facing" in g else Vector2.RIGHT,
				str(g.get("state")) if "state" in g else "PATROL",
				float(g.get("detection")) if "detection" in g else 0.0,
			])
		else:
			snapshot.append([])
	rpc("apply_guard_snapshot", snapshot)

@rpc("authority", "unreliable")
func apply_guard_snapshot(snapshot: Array) -> void:
	if _is_online_server() or not _got_server_state:
		return
	for i in range(mini(guards.size(), snapshot.size())):
		var g := guards[i]
		var gd: Array = snapshot[i]
		if not is_instance_valid(g) or gd.size() < 5:
			continue
		g.set_physics_process(false)
		g.global_position = g.global_position.lerp(gd[0], 0.6)
		if "velocity" in g:
			g.set("velocity", gd[1])
		g.set("facing", gd[2])
		g.set("state", str(gd[3]))
		g.set("detection", float(gd[4]))
		if g.has_method("refresh_remote_visuals"):
			g.call("refresh_remote_visuals")

func is_net_ready() -> bool:
	if not CoopNetwork.is_online_active(self):
		return true
	return _remote_ready if _is_online_server() else _got_server_state

func _request_restart() -> void:
	if CoopNetwork.is_online_active(self):
		if _is_online_server():
			rpc("rpc_restart_level")
		else:
			rpc_id(1, "request_restart_level")
	else:
		_load_level(current_level)

@rpc("any_peer", "reliable")
func request_restart_level() -> void:
	if _is_online_server():
		rpc("rpc_restart_level")

@rpc("authority", "call_local", "reliable")
func rpc_restart_level() -> void:
	_remote_ready = false
	_got_server_state = false
	_ready_ping_timer = 0.0
	_load_level(current_level)

func _finish_caught() -> void:
	caught = true
	for enemy in guards:
		if is_instance_valid(enemy):
			enemy.set_physics_process(false)
	if CoopNetwork.is_online_active(self):
		if _is_online_server():
			rpc("rpc_finish_level", false)
		return
	rpc_finish_level(false)

@rpc("authority", "call_local", "reliable")
func rpc_finish_level(escaped: bool) -> void:
	completed = escaped
	caught = not escaped
	for pl in players:
		if is_instance_valid(pl):
			pl.set_physics_process(false)
	for guard in guards:
		if is_instance_valid(guard):
			guard.set_physics_process(false)
	if escaped:
		var total_levels := LEVEL_SCENES.size()
		var next_unlocked := clampi(current_level + 2, 1, total_levels)
		if next_unlocked > unlocked_level:
			unlocked_level = next_unlocked
			_save_progress()
		SoundManager.play_win()
		_sync_unlocked_level_to_flow()
	_go_to_end_screen(escaped)

func _complete_level() -> void:
	if completed:
		return
	completed = true
	if CoopNetwork.is_online_active(self):
		if _is_online_server():
			rpc("rpc_finish_level", true)
		return
	rpc_finish_level(true)

func _apply_master_volume() -> void:
	var v := clampf(master_volume, 0.0, 1.0)
	var bus_idx := AudioServer.get_bus_index(&"Master")
	if bus_idx >= 0:
		AudioServer.set_bus_mute(bus_idx, v <= 0.001)
		AudioServer.set_bus_volume_db(bus_idx, linear_to_db(maxf(v, 0.0001)))
	if volume_value_label != null:
		volume_value_label.text = "%d%%" % int(roundf(v * 100.0))
	if volume_slider != null:
		volume_slider.set_value_no_signal(v)

func _go_to_end_screen(escaped: bool) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var flow_node := get_node_or_null("/root/GameFlow")
	if flow_node != null:
		flow_node.set("current_level_index", current_level)
		var is_last_level := current_level >= LEVEL_SCENES.size() - 1
		flow_node.set("is_final_win", escaped and is_last_level)
		flow_node.call("finish_level", escaped)
	if escaped == false:
		SoundManager.play_caught()

func _load_progress() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) == OK:
		unlocked_level = clampi(int(config.get_value("progress", "unlocked_level", 1)), 1, LEVEL_SCENES.size())
		ambient_light_level = clampf(float(config.get_value("settings", "ambient_light_level", ambient_light_level)), 0.05, 1.0)
		day_mode = bool(config.get_value("settings", "day_mode", false))
		baked_light_map_enabled = bool(config.get_value("settings", "baked_light_map_enabled", false))
	if ambient_slider != null:
		ambient_slider.set_value_no_signal(ambient_light_level)
	if ambient_value_label != null:
		ambient_value_label.text = "%.2f" % ambient_light_level
	master_volume = clampf(float(config.get_value("settings", "master_volume", master_volume)), 0.0, 1.0)
	_apply_master_volume()
	_sync_baked_light_state()

func _save_progress() -> void:
	var config := ConfigFile.new()
	config.load(SAVE_PATH)
	config.set_value("progress", "unlocked_level", unlocked_level)
	config.set_value("settings", "ambient_light_level", ambient_light_level)
	config.set_value("settings", "day_mode", day_mode)
	config.set_value("settings", "baked_light_map_enabled", baked_light_map_enabled)
	config.set_value("settings", "master_volume", master_volume)
	config.save(SAVE_PATH)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, MAP_SIZE), Color("#111923"))
	for x in range(0, 1152, 48):
		for y in range(0, 648, 48):
			var tile_color := Color("#172330") if (floori(x / 48.0) + floori(y / 48.0)) % 2 == 0 else Color("#192735")
			draw_rect(Rect2(x, y, 47, 47), tile_color)

	for wall_rect in walls:
		var w_lit := _is_rect_lit(wall_rect)
		draw_rect(wall_rect, Color("#8fa2b5") if w_lit else Color("#536170"))
		draw_rect(wall_rect, Color("#b8c8d8") if w_lit else Color("#8291a1"), false, 2.0)

	for door_rect in locked_doors:
		var d_lit := _is_rect_lit(door_rect)
		draw_rect(door_rect, Color(1.0, 0.56, 0.28, 0.92) if d_lit else Color(0.82, 0.36, 0.16, 0.65))
		draw_rect(door_rect, Color("#ff9d5c"), false, 2.5)

	for k_pos in key_positions:
		var k_lit := _is_point_lit(k_pos)
		var pts := PackedVector2Array([
			k_pos + Vector2(0, -10),
			k_pos + Vector2(10, 0),
			k_pos + Vector2(0, 10),
			k_pos + Vector2(-10, 0)
		])
		draw_colored_polygon(pts, Color("#fff380") if k_lit else Color("#ffd447"))
		draw_string(
			ThemeDB.fallback_font,
			k_pos + Vector2(-10, -14),
			"KEY",
			HORIZONTAL_ALIGNMENT_CENTER,
			-1,
			12,
			Color("#ffffff") if k_lit else Color("#ffe885")
		)

	for o_pos in objective_positions:
		var o_lit := _is_point_lit(o_pos)
		var box := Rect2(o_pos - Vector2(10, 10), Vector2(20, 20))
		draw_rect(box, Color(0.45, 0.9, 1.0, 0.92) if o_lit else Color(0.18, 0.72, 0.95, 0.45))
		draw_rect(box, Color("#5ce1ff"), false, 2.0)
		draw_string(
			ThemeDB.fallback_font,
			o_pos + Vector2(-28, -14),
			"TERMINAL",
			HORIZONTAL_ALIGNMENT_CENTER,
			-1,
			12,
			Color("#ffffff") if o_lit else Color("#9ceeff")
		)

	var exit_lit := _is_rect_lit(exit_area)
	draw_rect(exit_area, Color(0.32, 0.95, 0.55, 0.62) if exit_lit else Color(0.15, 0.72, 0.36, 0.28))
	draw_rect(exit_area, Color("#55e58b"), false, 3.0)
	draw_string(
		ThemeDB.fallback_font,
		exit_area.position + Vector2(22, 49),
		"EXIT",
		HORIZONTAL_ALIGNMENT_CENTER,
		-1,
		16,
		Color("#ffffff") if exit_lit else Color("#9affb9")
	)

	for door_rect in all_doors:
		var is_open := door_unlocked or locked_doors.is_empty()
		var d_lit := _is_rect_lit(door_rect)
		var fill_col := Color(0.28, 0.95, 0.52, 0.75) if (is_open and d_lit) else (Color(0.16, 0.78, 0.38, 0.42) if is_open else (Color(1.0, 0.35, 0.35, 0.88) if d_lit else Color(0.88, 0.20, 0.20, 0.58)))
		var border_col := Color("#45e882") if is_open else Color("#ff4d4d")
		draw_rect(door_rect, fill_col)
		draw_rect(door_rect, border_col, false, 2.5)

	if co_op_enabled and coop_door_rect.size != Vector2.ZERO:
		_draw_coop_switch(coop_switch_pos)
		_draw_coop_switch(coop_switch_pos_2)

		var gate_lit := _is_rect_lit(coop_door_rect)
		var gate_fill := Color(0.28, 0.95, 0.52, 0.55) if (coop_switch_held and gate_lit) else (Color(0.16, 0.78, 0.38, 0.22) if coop_switch_held else (Color(0.45, 0.8, 1.0, 0.78) if gate_lit else Color(0.25, 0.65, 1.0, 0.45)))
		var gate_border := Color("#45e882") if coop_switch_held else Color("#59b2ff")
		draw_rect(coop_door_rect, gate_fill)
		draw_rect(coop_door_rect, gate_border, false, 2.5)

func _draw_coop_switch(pos: Vector2) -> void:
	if pos == Vector2.ZERO:
		return
	var sw_lit := _is_point_lit(pos)
	var sw_col := Color("#45e882") if coop_switch_held else Color("#4da6ff")
	draw_circle(pos, coop_switch_radius, Color(sw_col.r, sw_col.g, sw_col.b, 0.55 if sw_lit else 0.25))
	draw_arc(pos, coop_switch_radius, 0.0, TAU, 24, sw_col, 2.5)
	draw_string(
		ThemeDB.fallback_font,
		pos + Vector2(-21, 3),
		"SWITCH",
		HORIZONTAL_ALIGNMENT_CENTER,
		-1,
		11,
		Color("#ffffff") if sw_lit else sw_col
	)
