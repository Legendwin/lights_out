
extends Sprite2D
class_name SheetAnimator

# Plays the idle / walk rows of a character sprite sheet.
# Town Guards sheets: 8 columns x 2 rows of 96x96 frames
#   row 0 = idle (4 frames), row 1 = walk (8 frames)
# Set Sprite2D "Hframes" = 8 and "Vframes" = 2 in the Inspector.
# The normal map is stored in the CanvasTexture, so the lighting shader reads it
# through NORMAL and one normal-map sheet covers every frame.

@export var idle_frames: int = 4
@export var walk_frames: int = 8
@export var idle_fps: float = 5.0
@export var walk_fps: float = 10.0
@export var move_threshold: float = 8.0 # px/s: faster than this counts as walking

var _time: float = 0.0
var _body: CharacterBody2D


func _ready() -> void:
	_body = get_parent() as CharacterBody2D
	# Each character gets its own copy of the material.
	if material is ShaderMaterial:
		material = material.duplicate()


# Swap in a character sheet and its normal map.
func use_sheet(diffuse: Texture2D, normal: Texture2D) -> void:
	var tex := CanvasTexture.new()
	tex.diffuse_texture = diffuse
	tex.normal_texture = normal
	texture = tex


func _process(delta: float) -> void:
	# The art is a front-facing view, so keep it upright even though the player's
	# body rotates to face its movement direction.
	global_rotation = 0.0
	var moving := _body != null and _body.velocity.length() > move_threshold
	_time += delta
	var frames := maxi(walk_frames if moving else idle_frames, 1)
	var fps := walk_fps if moving else idle_fps
	var column := int(_time * fps) % frames
	var row := 1 if moving else 0
	frame = row * maxi(hframes, 1) + column
