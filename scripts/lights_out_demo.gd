extends Node2D

@onready var player: StealthPlayer = $Player
@onready var guard: GuardAI = $Guard
@onready var status_label: Label = $CanvasLayer/HUD/Status
@onready var help_label: Label = $CanvasLayer/HUD/Help
@onready var reset_label: Label = $CanvasLayer/HUD/Reset

var caught: bool = false
var win: bool = false

func _ready() -> void:
	guard.target = player
	help_label.text = "WASD / Arrows: move     Shift: sprint     R: restart"
	reset_label.text = "Reach the GREEN EXIT without filling the guard's detection meter."

func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("restart"):
		get_tree().reload_current_scene()
	if not caught and not win and player.global_position.distance_to(guard.global_position) < 25.0:
		caught = true
	if not caught and not win and Rect2(1035, 505, 78, 88).has_point(player.global_position):
		win = true
	if caught:
		status_label.text = "CAUGHT! Press R to try again"
		status_label.add_theme_color_override("font_color", Color("#ff6666"))
	elif win:
		status_label.text = "ESCAPED! Press R to play again"
		status_label.add_theme_color_override("font_color", Color("#75ef9a"))
	elif guard.state == "CHASE":
		status_label.text = "ALERT! GUARD IS CHASING YOU"
		status_label.add_theme_color_override("font_color", Color("#ff5b50"))
	elif guard.state == "SUSPICIOUS":
		status_label.text = "SUSPICIOUS... stay out of sight"
		status_label.add_theme_color_override("font_color", Color("#ffc45c"))
	else:
		status_label.text = "UNDETECTED — move carefully"
		status_label.add_theme_color_override("font_color", Color("#a9e6c0"))
	player.set_physics_process(not caught and not win)
	guard.set_process(not caught and not win)
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(0, 0, 1152, 648), Color("#111923"))
	# Floor tiles
	for x in range(0, 1152, 48):
		for y in range(75, 648, 48):
			draw_rect(Rect2(x, y, 47, 47), Color("#172330" if ((int(x / 48) + int(y / 48)) % 2 == 0) else "#192735"))
	# Walls (matching StaticBody2D collision geometry)
	draw_rect(Rect2(340, 180, 34, 250), Color("#536170"))
	draw_rect(Rect2(560, 75, 34, 225), Color("#536170"))
	draw_rect(Rect2(560, 390, 34, 258), Color("#536170"))
	draw_rect(Rect2(780, 270, 210, 30), Color("#536170"))
	draw_rect(Rect2(780, 300, 30, 150), Color("#536170"))
	# Exit zone
	draw_rect(Rect2(1035, 505, 78, 88), Color(0.15, 0.72, 0.36, 0.28))
	draw_rect(Rect2(1035, 505, 78, 88), Color("#55e58b"), false, 3.0)
	draw_string(ThemeDB.fallback_font, Vector2(1043, 550), "EXIT", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#9affb9"))
	draw_string(ThemeDB.fallback_font, Vector2(24, 105), "GUARD PATROL ZONE", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#8194a7"))

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		get_tree().reload_current_scene()
