@tool
extends Node2D

@export var switch_radius: float = 26.0

var co_op_enabled: bool = true

func _ready() -> void:
	if Engine.is_editor_hint():
		queue_redraw()

func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		queue_redraw()

func _draw() -> void:
	if not Engine.is_editor_hint():
		return

	var host := get_parent()
	if host == null:
		return

	var sw1: Vector2 = host.get_meta("coop_switch_pos", Vector2.ZERO)
	var sw2: Vector2 = host.get_meta("coop_switch_pos_2", Vector2.ZERO)
	var gate: Rect2 = host.get_meta("coop_door_rect", Rect2())

	if sw1 != Vector2.ZERO:
		_draw_switch_preview(sw1, "SW 1")
	if sw2 != Vector2.ZERO:
		_draw_switch_preview(sw2, "SW 2")

	if gate.size != Vector2.ZERO:
		draw_rect(gate, Color(0.25, 0.65, 1.0, 0.25))
		draw_rect(gate, Color("#59b2ff"), false, 2.5)
		draw_string(ThemeDB.fallback_font, gate.position + Vector2(4, -6), "CO-OP GATE", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#8ccaff"))

func _draw_switch_preview(pos: Vector2, label: String) -> void:
	var col := Color("#4da6ff")
	draw_circle(pos, switch_radius, Color(col.r, col.g, col.b, 0.22))
	draw_arc(pos, switch_radius, 0.0, TAU, 24, col, 2.5)
	draw_string(ThemeDB.fallback_font, pos + Vector2(-20, -14), label, HORIZONTAL_ALIGNMENT_CENTER, -1, 12, col)
