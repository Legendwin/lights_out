extends Node

const START_SCREEN_PATH := "res://scenes/ui/start_screen.tscn"
const END_SCREEN_PATH := "res://scenes/ui/end_screen.tscn"
const PLAY_SCENE_PATH := "res://scenes/levels/game.tscn"
const SAVE_PATH := "user://lights_out_progress.cfg"

@export var levels: Array[String] = [
	"res://scenes/levels/level_1.tscn",
	"res://scenes/levels/level_2.tscn",
	"res://scenes/levels/level_3.tscn",
	"res://scenes/levels/level_4.tscn",
	"res://scenes/levels/level_5.tscn",
]

var current_level_index: int = 0
var unlocked_level: int = 1
var last_run_escaped: bool = false
var last_run_level_index: int = 0
var last_level_escaped: bool = false
var co_op_enabled: bool = false
var is_final_win: bool = false

func _is_online_peer_active() -> bool:
	if multiplayer == null or multiplayer.multiplayer_peer == null:
		return false
	return multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_DISCONNECTED

func _has_connected_peers() -> bool:
	return _is_online_peer_active() and not multiplayer.get_peers().is_empty()

func request_next_level() -> void:
	if _has_connected_peers():
		rpc("_rpc_next_level")
	else:
		next_level()

func request_retry_level() -> void:
	if _has_connected_peers():
		rpc("_rpc_retry_level")
	else:
		retry_level()

func request_start_screen() -> void:
	if _has_connected_peers():
		rpc("_rpc_go_to_start_screen")
	CoopNetwork.stop_online_session(self)
	go_to_start_screen()

@rpc("any_peer", "call_local", "reliable")
func _rpc_next_level() -> void:
	next_level()

@rpc("any_peer", "call_local", "reliable")
func _rpc_retry_level() -> void:
	retry_level()

@rpc("any_peer", "call_local", "reliable")
func _rpc_go_to_start_screen() -> void:
	CoopNetwork.stop_online_session(self)
	go_to_start_screen()

func go_to_start_screen() -> void:
	CoopNetwork.stop_online_session(self)
	current_level_index = 0
	last_level_escaped = false
	is_final_win = false
	co_op_enabled = false
	get_tree().change_scene_to_file(START_SCREEN_PATH)

func reset_progress() -> void:
	unlocked_level = 1
	var config := ConfigFile.new()
	config.set_value("progress", "unlocked_level", 1)
	config.save(SAVE_PATH)

func start_game(level_index: int = 0) -> void:
	if level_index == 0 and not _is_online_peer_active():
		reset_progress()
	current_level_index = clampi(level_index, 0, max(levels.size() - 1, 0))
	is_final_win = false
	get_tree().change_scene_to_file(PLAY_SCENE_PATH)

func start_new_game() -> void:
	current_level_index = 0
	last_level_escaped = false
	last_run_escaped = false
	is_final_win = false
	reset_progress()
	get_tree().change_scene_to_file(PLAY_SCENE_PATH)

func finish_level(escaped: bool) -> void:
	last_run_escaped = escaped
	last_level_escaped = escaped
	last_run_level_index = clampi(current_level_index, 0, max(levels.size() - 1, 0))
	get_tree().change_scene_to_file(END_SCREEN_PATH)

func retry_level() -> void:
	start_game(last_run_level_index)

func next_level() -> void:
	if current_level_index + 1 < levels.size():
		start_game(current_level_index + 1)
	else:
		go_to_start_screen()
