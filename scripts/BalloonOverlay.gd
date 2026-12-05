extends Control

class BalloonItem:
	var pos: Vector2
	var speed: float
	var sway_phase: float
	var sway_amp: float
	var radius: float
	var color: Color

var _balloons: Array[BalloonItem] = []
var _palette: Array[Color] = [
	Color("#ff5c5c"),
	Color("#ffd447"),
	Color("#45e882"),
	Color("#5ce1ff"),
	Color("#b388ff"),
	Color("#ff9d5c"),
]

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var flow := get_node_or_null("/root/GameFlow")
	var won := false
	var level_num := 1
	var flow_final := false
	if flow != null:
		won = type_convert(flow.get("last_run_escaped"), TYPE_BOOL)
		level_num = int(flow.get("last_run_level_index")) + 1
		flow_final = type_convert(flow.get("is_final_win"), TYPE_BOOL)

	var is_final_win := won and (flow_final or level_num >= 5)
	if not is_final_win:
		visible = false
		set_process(false)
		return

	var view_size := get_viewport_rect().size
	if view_size == Vector2.ZERO:
		view_size = Vector2(1152, 648)
	if size == Vector2.ZERO:
		size = view_size

	randomize()
	for i in range(18):
		var b := BalloonItem.new()
		b.radius = randf_range(16.0, 28.0)
		b.pos = Vector2(randf_range(40.0, view_size.x - 40.0), randf_range(60.0, view_size.y + 120.0))
		b.speed = randf_range(48.0, 105.0)
		b.sway_phase = randf_range(0.0, TAU)
		b.sway_amp = randf_range(14.0, 34.0)
		b.color = _palette[i % _palette.size()]
		_balloons.append(b)

	visible = true
	if visible:
		_sync_balloon_sound(true)
	set_process(true)
	queue_redraw()

func _process(delta: float) -> void:
	var view_size := get_viewport_rect().size
	if view_size == Vector2.ZERO:
		view_size = Vector2(1152, 648)

	for b in _balloons:
		b.sway_phase += delta * 2.2
		b.pos.y -= b.speed * delta
		b.pos.x += cos(b.sway_phase) * b.sway_amp * delta
		if b.pos.y < -b.radius * 3.0:
			b.pos.y = view_size.y + b.radius * 2.5
			b.pos.x = randf_range(40.0, view_size.x - 40.0)
	queue_redraw()
	
func _sync_balloon_sound(should_play: bool) -> void:
	var sm := get_node_or_null("/root/SoundManager")
	if sm == null:
		return
	if should_play and sm.has_method("play_win_persistent"):
		var win_stream: AudioStream = null
		for path in ["res://assets/audio/win.mp3", "res://assets/audio/win.wav", "res://assets/audio/win.ogg"]:
			if ResourceLoader.exists(path):
				win_stream = load(path) as AudioStream
				break
		sm.call("play_win_persistent", win_stream, true)
	elif not should_play and sm.has_method("stop_win_persistent"):
		sm.call("stop_win_persistent")
		
func _exit_tree() -> void:
	_sync_balloon_sound(false)

func _draw() -> void:
	for b in _balloons:
		var string_start := b.pos + Vector2(0.0, b.radius * 1.15)
		var string_end := string_start + Vector2(sin(b.sway_phase) * 8.0, 34.0)
		draw_line(string_start, string_end, Color(0.85, 0.88, 0.92, 0.55), 1.5, true)

		draw_circle(b.pos, b.radius, Color(b.color.r, b.color.g, b.color.b, 0.85))
		var knot := PackedVector2Array([
			b.pos + Vector2(0.0, b.radius * 0.95),
			b.pos + Vector2(-4.0, b.radius * 1.18),
			b.pos + Vector2(4.0, b.radius * 1.18),
		])
		draw_colored_polygon(knot, b.color.darkened(0.15))
		draw_circle(b.pos + Vector2(-b.radius * 0.32, -b.radius * 0.32), b.radius * 0.22, Color(1.0, 1.0, 1.0, 0.45))
