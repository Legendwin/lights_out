extends Control

@onready var title_label: Label = $CenterContainer/VBoxContainer/TitleLabel
@onready var detail_label: Label = $CenterContainer/VBoxContainer/DetailLabel
@onready var next_button: Button = $CenterContainer/VBoxContainer/NextLevelButton
@onready var retry_button: Button = $CenterContainer/VBoxContainer/RetryButton
@onready var congrats_label: Label = $CenterContainer/VBoxContainer/CongratsLabel
@onready var menu_button: Button = $CenterContainer/VBoxContainer/MenuButton

func _ready() -> void:
	next_button.pressed.connect(func() -> void: GameFlow.next_level())
	retry_button.pressed.connect(func() -> void: GameFlow.retry_level())
	menu_button.pressed.connect(func() -> void: GameFlow.go_to_start_screen())

	var level_num := GameFlow.last_run_level_index + 1
	if GameFlow.last_run_escaped:
		title_label.text = "ESCAPED — LEVEL %d CLEAR" % level_num
		title_label.add_theme_color_override("font_color", Color("#75ef9a"))
		if GameFlow.has_next_level():
			detail_label.text = "Level %d unlocked." % (level_num + 1)
			next_button.visible = true
			congrats_label.visible = false
		else:
			congrats_label.text = "CONGRATULATIONS — YOU HAVE WON
			🎉🎉🎉"
			congrats_label.add_theme_color_override("font_color", Color("#75ef9a"))
			detail_label.text = "All levels completed!"
			next_button.visible = false
			retry_button.visible = false
	else:
		
		title_label.text = "CAUGHT — LEVEL %d FAILED" % level_num
		title_label.add_theme_color_override("font_color", Color("#ff6666"))
		detail_label.text = "Stay out of guard vision cones and keep light levels low."
		next_button.visible = false
		congrats_label.visible = false
