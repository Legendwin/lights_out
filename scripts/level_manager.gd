extends Node2D

const PLAYER_SCENE := preload("res://scenes/player/player.tscn")
const LEVEL_SCENES: Array[PackedScene] = [
	preload("res://scenes/levels/level_1.tscn"),
	preload("res://scenes/levels/level_2.tscn"),
	preload("res://scenes/levels/level_3.tscn"),
	preload("res://scenes/levels/level_4.tscn"),
	preload("res://scenes/levels/level_5.tscn"),
]
const MAP_SIZE := Vector2(1152, 648)
const SAVE_PATH := "user://lights_out_progress.cfg"

var current_level := 0
var level_root: Node2D
var player: CharacterBody2D
var guards: Array[Node2D] = []
var walls: Array[Rect2] = []
var exit_area := Rect2()
var caught := false
var completed := false
var unlocked_level := 1
var title_label: Label
var status_label: Label
var info_label: Label
var help_label: Label
var esc_layer: CanvasLayer
var esc_panel: PanelContainer
var esc_open := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_progress()
	_build_hud()
	var flow_node := get_node_or_null("/root/GameFlow")
	if flow_node != null:
		current_level = clampi(int(flow_node.get("current_level_index")), 0, LEVEL_SCENES.size() - 1)
	else:
		current_level = 0

	if current_level == 0:
		unlocked_level = 1
		_save_progress()

	_load_level(current_level)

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
	help_label = Label.new()
	help_label.position = Vector2(24, 610)
	help_label.add_theme_font_size_override("font_size", 14)
	help_label.add_theme_color_override("font_color", Color("#d0d8e3"))
	layer.add_child(help_label)
	_build_esc_menu(layer)
	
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

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	esc_panel.add_child(vbox)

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

	var exit_btn := Button.new()
	exit_btn.text = "EXIT TO MAIN SCREEN"
	exit_btn.custom_minimum_size = Vector2(0, 38)
	exit_btn.pressed.connect(_exit_to_main_screen)
	vbox.add_child(exit_btn)
	
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE):
		if completed or caught:
			return
		if esc_open:
			_close_esc_menu()
		else:
			_open_esc_menu()
		get_viewport().set_input_as_handled()

func _open_esc_menu() -> void:
	esc_open = true
	if esc_panel != null:
		esc_panel.visible = true
	get_tree().paused = true

func _close_esc_menu() -> void:
	esc_open = false
	if esc_panel != null:
		esc_panel.visible = false
	get_tree().paused = false

func _exit_to_main_screen() -> void:
	get_tree().paused = false
	esc_open = false
	var flow_node := get_node_or_null("/root/GameFlow")
	if flow_node != null:
		flow_node.call("go_to_start_screen")
	else:
		get_tree().change_scene_to_file("res://scenes/ui/start_screen.tscn")

func _clear_level_nodes() -> void:
	# Only the level's own container is removed, so nodes you place in
	# game.tscn by hand (lights, CanvasModulate...) are not deleted.
	if level_root != null:
		level_root.queue_free()
	level_root = null
	guards.clear()
	walls.clear()

func _load_level(index: int) -> void:
	_clear_level_nodes()
	_close_esc_menu()
	caught = false
	completed = false

	var scene_res: PackedScene = LEVEL_SCENES[index]
	var instance := scene_res.instantiate() as Node2D
	instance.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(instance)
	level_root = instance

	var level_name: String = str(instance.get_meta("level_name", "LEVEL %d" % [index + 1]))
	var difficulty: String = str(instance.get_meta("difficulty", "NORMAL"))
	var spawn_pos: Vector2 = instance.get_meta("spawn", Vector2(105, 330))
	var spawn_node := instance.get_node_or_null("SpawnPoint") as Marker2D
	if spawn_node != null:
		spawn_pos = spawn_node.global_position
	exit_area = instance.get_meta("exit_rect", Rect2(1040, 520, 78, 82))

	# Collect wall rectangles from ColorRect children under Walls for _draw()
	var walls_node := instance.get_node_or_null("Walls")
	if walls_node != null:
		for child in walls_node.get_children():
			if child is ColorRect:
				var cr := child as ColorRect
				walls.append(Rect2(cr.position, cr.size))

	# Spawn the player
	player = PLAYER_SCENE.instantiate() as CharacterBody2D
	player.position = spawn_pos
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	level_root.add_child(player)

	var guards_node := instance.get_node_or_null("Guards")
	if guards_node != null:
		for child in guards_node.get_children():
			if child is Node2D:
				var guard := child as Node2D
				guard.process_mode = Node.PROCESS_MODE_PAUSABLE
				guard.set("target", player)
				guards.append(guard)

	var total_levels := LEVEL_SCENES.size()
	title_label.text = "LIGHTS OUT  |  LEVEL %d: %s" % [index + 1, level_name]
	status_label.text = "UNDETECTED — stay out of the guards' sight"
	info_label.text = "DIFFICULTY: %s     GUARDS: %d     LEVELS UNLOCKED: %d/%d" % [difficulty, guards.size(), unlocked_level, total_levels]
	help_label.text = "WASD / Arrows: move     Shift: sprint     R: retry level"
	queue_redraw()

func _process(_delta: float) -> void:
	if esc_open or get_tree().paused:
		return

	for guard in guards:
		if is_instance_valid(guard) and player.global_position.distance_to(guard.global_position) < 24.0:
			caught = true
			player.set_physics_process(false)
			for enemy in guards:
				enemy.set_physics_process(false)
			_go_to_end_screen(false)
			return

	if exit_area.has_point(player.global_position):
		_complete_level()
		return

	var chasing := false
	var suspicious := false
	for guard in guards:
		if is_instance_valid(guard):
			chasing = chasing or guard.get("state") == "CHASE"
			suspicious = suspicious or guard.get("state") == "SUSPICIOUS"
	if chasing:
		status_label.text = "ALERT! A GUARD IS CHASING YOU"
	elif suspicious:
		status_label.text = "SUSPICIOUS... MOVE TO COVER"
	else:
		status_label.text = "UNDETECTED — find the green exit"

func _complete_level() -> void:
	completed = true
	player.set_physics_process(false)
	for guard in guards:
		guard.set_physics_process(false)
	var total_levels := LEVEL_SCENES.size()
	if current_level + 2 > unlocked_level:
		unlocked_level = mini(current_level + 2, total_levels)
		_save_progress()
	_go_to_end_screen(true)
	
func _go_to_end_screen(escaped: bool) -> void:
	var flow_node := get_node_or_null("/root/GameFlow")
	if flow_node != null:
		flow_node.set("current_level_index", current_level)
		flow_node.call("finish_level", escaped)

func _load_progress() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) == OK:
		unlocked_level = clampi(int(config.get_value("progress", "unlocked_level", 1)), 1, LEVEL_SCENES.size())

func _save_progress() -> void:
	var config := ConfigFile.new()
	config.set_value("progress", "unlocked_level", unlocked_level)
	config.save(SAVE_PATH)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, MAP_SIZE), Color("#111923"))
	for x in range(0, 1152, 48):
		for y in range(0, 648, 48):
			var tile_color := Color("#172330") if (floori(x / 48.0) + floori(y / 48.0)) % 2 == 0 else Color("#192735")
			draw_rect(Rect2(x, y, 47, 47), tile_color)
	for wall_rect in walls:
		draw_rect(wall_rect, Color("#536170"))
		draw_rect(wall_rect, Color("#8291a1"), false, 2.0)
	draw_rect(exit_area, Color(0.15, 0.72, 0.36, 0.28))
	draw_rect(exit_area, Color("#55e58b"), false, 3.0)
	draw_string(ThemeDB.fallback_font, exit_area.position + Vector2(9, 49), "EXIT", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#9affb9"))
