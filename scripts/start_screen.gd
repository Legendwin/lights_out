extends Control

@onready var play_button: Button = $CenterContainer/VBoxContainer/PlayButton

func _ready() -> void:
	play_button.pressed.connect(func() -> void: GameFlow.start_game(0))
