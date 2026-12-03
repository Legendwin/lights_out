extends Control

@onready var play_button: Button = $CenterContainer/VBoxContainer/PlayButton
@onready var mode_toggle_btn: Button = find_child("ModeToggleButton", true, false) as Button
@onready var quit_btn: Button = find_child("QuitButton", true, false) as Button

func _ready() -> void:
	if play_button != null and not play_button.pressed.is_connected(_on_play_pressed):
		play_button.pressed.connect(_on_play_pressed)

	if mode_toggle_btn != null and not mode_toggle_btn.pressed.is_connected(_on_mode_toggle_button_pressed):
		mode_toggle_btn.pressed.connect(_on_mode_toggle_button_pressed)

	if quit_btn != null and not quit_btn.pressed.is_connected(_on_quit_pressed):
		quit_btn.pressed.connect(_on_quit_pressed)

	_sync_mode_toggle_button()

func _get_game_flow() -> Node:
	return get_node_or_null("/root/GameFlow")

func _on_mode_toggle_button_pressed() -> void:
	var flow_node := _get_game_flow()
	if flow_node != null:
		var next_coop := not bool(flow_node.get("co_op_enabled"))
		flow_node.set("co_op_enabled", next_coop)
	_sync_mode_toggle_button()

func _sync_mode_toggle_button() -> void:
	if mode_toggle_btn == null:
		return
	var flow_node := _get_game_flow()
	var is_coop := flow_node != null and bool(flow_node.get("co_op_enabled"))
	mode_toggle_btn.text = "MODE: 2P CO-OP" if is_coop else "MODE: 1P SOLO"

func _on_play_pressed() -> void:
	var flow_node := _get_game_flow()
	if flow_node != null and flow_node.has_method("start_new_game"):
		flow_node.call("start_new_game")
	elif flow_node != null and flow_node.has_method("go_to_level"):
		flow_node.call("go_to_level", 0)
	else:
		get_tree().change_scene_to_file("res://scenes/levels/game.tscn")

func _on_quit_pressed() -> void:
	get_tree().quit()
