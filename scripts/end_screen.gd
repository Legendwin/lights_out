extends Control

@onready var title_label: Label = $CenterContainer/VBoxContainer/TitleLabel
@onready var detail_label: Label = $CenterContainer/VBoxContainer/DetailLabel
@onready var next_button: Button = $CenterContainer/VBoxContainer/NextLevelButton
@onready var retry_button: Button = $CenterContainer/VBoxContainer/RetryButton
@onready var congrats_label: Label = $CenterContainer/VBoxContainer/CongratsLabel
@onready var menu_button: Button = $CenterContainer/VBoxContainer/MenuButton

func _ready() -> void:
	if next_button != null:
		next_button.pressed.connect(func() -> void:
			_set_win_screen_audio(false)
			GameFlow.request_next_level()
		)
	if retry_button != null:
		retry_button.pressed.connect(func() -> void:
			_set_win_screen_audio(false)
			GameFlow.request_retry_level()
		)
	if menu_button != null:
		menu_button.pressed.connect(func() -> void:
			_set_win_screen_audio(false)
			GameFlow.request_start_screen()
		)

	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	congrats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var vbox := title_label.get_parent() as VBoxContainer
	if vbox != null:
		vbox.add_theme_constant_override("separation", 14)

	var level_num := GameFlow.last_run_level_index + 1
	if GameFlow.last_run_escaped:
		title_label.text = "ESCAPED — LEVEL %d CLEAR" % level_num
		title_label.add_theme_color_override("font_color", Color("#75ef9a"))
		var flow_final: bool = type_convert(GameFlow.get("is_final_win"), TYPE_BOOL)
		var is_final: bool = flow_final or (level_num >= 5)
		if not is_final:
			detail_label.text = "Level %d unlocked." % (level_num + 1)
			detail_label.add_theme_color_override("font_color", Color("#cbd6e2"))
			if next_button != null:
				next_button.visible = true
			congrats_label.visible = false
		else:
			congrats_label.text = "CONGRATULATIONS — YOU HAVE WON 🎉🎉🎉"
			congrats_label.add_theme_color_override("font_color", Color("#ffd447"))
			detail_label.text = "All levels completed!"
			detail_label.add_theme_color_override("font_color", Color("#b9c7d8"))
			congrats_label.visible = true
			if next_button != null:
				next_button.visible = false
			if retry_button != null:
				retry_button.visible = false
			_set_win_screen_audio(true)
	else:
		title_label.text = "CAUGHT — LEVEL %d FAILED" % level_num
		title_label.add_theme_color_override("font_color", Color("#ff6666"))
		detail_label.text = "Stay out of guard vision cones and keep light levels low."
		if next_button != null:
			next_button.visible = false
		congrats_label.visible = false

func _set_win_screen_audio(active: bool) -> void:
	var sm := get_node_or_null("/root/SoundManager")
	if sm == null:
		return
	if active and sm.has_method("play_win_persistent"):
		var win_stream: AudioStream = null
		for path in ["res://assets/audio/win.mp3", "res://assets/audio/win.wav", "res://assets/audio/win.ogg"]:
			if ResourceLoader.exists(path):
				win_stream = load(path) as AudioStream
				break
		sm.call("play_win_persistent", win_stream, true)
	elif not active and sm.has_method("stop_win_persistent"):
		sm.call("stop_win_persistent")
