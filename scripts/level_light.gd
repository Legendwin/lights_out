extends PointLight2D

enum LightMode {
	FLICKER_LAMP = 0,
	PULSING_ALARM = 1,
}

@export var mode: int = LightMode.FLICKER_LAMP
@export var base_energy: float = 2.0
@export_range(0.0, 2.0, 0.01) var flicker_amount: float = 0.28
@export var flicker_speed: float = 14.0
@export var pulse_speed: float = 3.0
@export var min_pulse_energy: float = 0.25
@export var pulse_peak_multiplier: float = 1.45
@export var alarm_color: Color = Color(1.0, 0.16, 0.16, 1.0)
@export var lamp_color: Color = Color(1.0, 0.94, 0.82, 1.0)
@export var pulse_amplitude: float = 0.75
@export var casts_shadows: bool = true

var _elapsed: float = 0.0
var _seed_offset: float = 0.0

func _ready() -> void:
	shadow_enabled = casts_shadows
	_seed_offset = randf_range(0.0, 100.0)
	var t := _elapsed + _seed_offset
	
	if mode == 1:
		color = alarm_color
		var wave := (sin(t * pulse_speed) + 1.0) * 0.5
		energy = lerpf(0.45, base_energy * 1.85, wave)
	else:
		color = lamp_color
	energy = base_energy

func _process(delta: float) -> void:
	_elapsed += delta
	var t := _elapsed + _seed_offset

	if mode == 1:
		color = alarm_color
		var wave := 0.5 + 0.5 * sin(t * pulse_speed)
		energy = base_energy + wave * pulse_amplitude
	else:
		color = lamp_color
		var jitter := sin(t * flicker_speed) * 0.55 + cos(t * flicker_speed * 2.13) * 0.3 + sin(t * flicker_speed * 4.71) * 0.15
		energy = maxf(0.05, base_energy + jitter * flicker_amount)
