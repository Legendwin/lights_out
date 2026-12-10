extends Control

var coop_toggle_btn: Button
var online_box: HBoxContainer
var ip_input: LineEdit
var port_input: LineEdit
var host_btn: Button
var join_btn: Button
var net_status_label: Label

@onready var play_button: Button = $CenterContainer/VBoxContainer/PlayButton
@onready var mode_toggle_btn: Button = find_child("ModeToggleButton", true, false) as Button
@onready var quit_btn: Button = find_child("QuitButton", true, false) as Button
@onready var menu_vbox: VBoxContainer = $CenterContainer/VBoxContainer

func _ready() -> void:
	CoopNetwork.stop_online_session(self)

	if play_button != null and not play_button.pressed.is_connected(_on_play_pressed):
		play_button.pressed.connect(_on_play_pressed)

	if mode_toggle_btn != null and not mode_toggle_btn.pressed.is_connected(_on_mode_toggle_button_pressed):
		mode_toggle_btn.pressed.connect(_on_mode_toggle_button_pressed)

	if quit_btn != null and not quit_btn.pressed.is_connected(_on_quit_pressed):
		quit_btn.pressed.connect(_on_quit_pressed)

	if menu_vbox != null:
		_setup_coop_ui(menu_vbox)

	_sync_mode_toggle_button()
	_wire_multiplayer_signals()

func _get_game_flow() -> Node:
	return get_node_or_null("/root/GameFlow")

func _set_game_flow_coop(enabled: bool) -> void:
	var flow_node := _get_game_flow()
	if flow_node != null:
		flow_node.set("co_op_enabled", enabled)

func _on_mode_toggle_button_pressed() -> void:
	var next_mode: int
	if CoopNetwork.is_coop_enabled():
		next_mode = CoopNetwork.CoopMode.OFF
		CoopNetwork.stop_online_session(self)
	else:
		next_mode = CoopNetwork.CoopMode.LOCAL_2P

	CoopNetwork.selected_mode = next_mode
	_set_game_flow_coop(CoopNetwork.is_coop_enabled())
	_sync_mode_toggle_button()
	_refresh_coop_ui()

func _sync_mode_toggle_button() -> void:
	if mode_toggle_btn == null:
		return
	var is_coop := CoopNetwork.is_coop_enabled()
	_set_game_flow_coop(is_coop)
	if CoopNetwork.is_online_mode():
		mode_toggle_btn.text = "MODE: ONLINE CO-OP"
	elif is_coop:
		mode_toggle_btn.text = "MODE: 2P CO-OP"
	else:
		mode_toggle_btn.text = "MODE: 1P SOLO"

func _on_play_pressed() -> void:
	_set_game_flow_coop(CoopNetwork.is_coop_enabled())
	var flow_node := _get_game_flow()
	if flow_node != null and flow_node.has_method("start_new_game"):
		flow_node.call("start_new_game")
	elif flow_node != null and flow_node.has_method("go_to_level"):
		flow_node.call("go_to_level", 0)
	else:
		get_tree().change_scene_to_file("res://scenes/levels/game.tscn")

func _on_quit_pressed() -> void:
	CoopNetwork.stop_online_session(self)
	get_tree().quit()

func _setup_coop_ui(parent_container: Control) -> void:
	coop_toggle_btn = Button.new()
	coop_toggle_btn.pressed.connect(_on_coop_toggle_pressed)
	coop_toggle_btn.custom_minimum_size = Vector2(220, 46)
	parent_container.add_child(coop_toggle_btn)

	if mode_toggle_btn != null and mode_toggle_btn.get_parent() == parent_container:
		var idx := mode_toggle_btn.get_index() + 1
		parent_container.move_child(coop_toggle_btn, idx)

	online_box = HBoxContainer.new()
	online_box.alignment = BoxContainer.ALIGNMENT_CENTER
	online_box.visible = false
	parent_container.add_child(online_box)

	ip_input = LineEdit.new()
	ip_input.text = CoopNetwork.host_ip
	ip_input.placeholder_text = "Host IP"
	ip_input.custom_minimum_size = Vector2(200, 46)
	online_box.add_child(ip_input)

	port_input = LineEdit.new()
	port_input.text = str(CoopNetwork.host_port)
	port_input.placeholder_text = "Port"
	port_input.custom_minimum_size = Vector2(70, 0)
	online_box.add_child(port_input)

	host_btn = Button.new()
	host_btn.text = "HOST"
	host_btn.pressed.connect(_on_host_pressed)
	online_box.add_child(host_btn)

	join_btn = Button.new()
	join_btn.text = "JOIN"
	join_btn.pressed.connect(_on_join_pressed)
	online_box.add_child(join_btn)

	net_status_label = Label.new()
	net_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	net_status_label.visible = false
	parent_container.add_child(net_status_label)

	if menu_vbox != null and online_box.get_parent() == menu_vbox:
		var after_toggle := coop_toggle_btn.get_index() + 1
		menu_vbox.move_child(online_box, after_toggle)
		menu_vbox.move_child(net_status_label, after_toggle + 1)

	_refresh_coop_ui()

func _on_coop_toggle_pressed() -> void:
	match CoopNetwork.selected_mode:
		CoopNetwork.CoopMode.OFF:
			CoopNetwork.selected_mode = CoopNetwork.CoopMode.LOCAL_2P
			CoopNetwork.stop_online_session(self)
			CoopNetwork.selected_mode = CoopNetwork.CoopMode.LOCAL_2P
		CoopNetwork.CoopMode.LOCAL_2P:
			CoopNetwork.selected_mode = CoopNetwork.CoopMode.ONLINE_HOST
		_:
			CoopNetwork.stop_online_session(self)
			CoopNetwork.selected_mode = CoopNetwork.CoopMode.LOCAL_2P

	_set_game_flow_coop(CoopNetwork.is_coop_enabled())
	_sync_mode_toggle_button()
	_refresh_coop_ui()

func _on_host_pressed() -> void:
	var port := int(port_input.text.to_int()) if port_input.text.is_valid_int() else CoopNetwork.DEFAULT_PORT
	var err := CoopNetwork.start_online_session(self, CoopNetwork.CoopMode.ONLINE_HOST, ip_input.text, port)
	if err == OK and port_input != null:
		port_input.text = str(CoopNetwork.host_port)
	if net_status_label != null:
		net_status_label.visible = true
		if err == OK:
			net_status_label.remove_theme_color_override("font_color")
			if not CoopNetwork.last_status_note.is_empty():
				net_status_label.text = "%s Waiting for P2..." % CoopNetwork.last_status_note
			else:
				net_status_label.text = "Hosting on port %d — waiting for P2..." % CoopNetwork.host_port
		else:
			net_status_label.add_theme_color_override("font_color", Color("#ff6b6b"))
			net_status_label.text = CoopNetwork.last_error_message if not CoopNetwork.last_error_message.is_empty() else "ALERT: Port %d is already in use or unavailable (error %d)." % [port, err]
	if err == OK:
		CoopNetwork.selected_mode = CoopNetwork.CoopMode.ONLINE_HOST
		_set_game_flow_coop(true)
	_sync_mode_toggle_button()
	_refresh_coop_ui()
	_wire_multiplayer_signals()

func _on_join_pressed() -> void:
	var port := int(port_input.text.to_int()) if port_input.text.is_valid_int() else CoopNetwork.DEFAULT_PORT
	var err := CoopNetwork.start_online_session(self, CoopNetwork.CoopMode.ONLINE_CLIENT, ip_input.text, port)
	if net_status_label != null:
		net_status_label.visible = true
		net_status_label.remove_theme_color_override("font_color")
	if err == OK:
		CoopNetwork.selected_mode = CoopNetwork.CoopMode.ONLINE_CLIENT
		_set_game_flow_coop(true)
		if net_status_label != null:
			net_status_label.text = "Connecting to %s:%d..." % [CoopNetwork.host_ip, CoopNetwork.host_port]
	elif net_status_label != null:
		net_status_label.add_theme_color_override("font_color", Color("#ff6b6b"))
		net_status_label.text = CoopNetwork.last_error_message if not CoopNetwork.last_error_message.is_empty() else "Join failed (error %d)" % err
	_sync_mode_toggle_button()
	_refresh_coop_ui()
	_wire_multiplayer_signals()

func _refresh_coop_ui() -> void:
	var is_online := CoopNetwork.is_online_mode()
	if online_box != null:
		online_box.visible = is_online
		online_box.custom_minimum_size = Vector2(0, 46) if is_online else Vector2.ZERO
	if net_status_label != null:
		net_status_label.visible = is_online and not net_status_label.text.is_empty()
		if not is_online:
			net_status_label.text = ""
	if menu_vbox != null:
		menu_vbox.queue_sort()
	if coop_toggle_btn == null:
		return
	match CoopNetwork.selected_mode:
		CoopNetwork.CoopMode.OFF:
			coop_toggle_btn.text = "CO-OP MODE: OFF (SOLO)"
		CoopNetwork.CoopMode.LOCAL_2P:
			coop_toggle_btn.text = "CO-OP MODE: LOCAL 2P"
		_:
			coop_toggle_btn.text = "CO-OP MODE: ONLINE"

func _wire_multiplayer_signals() -> void:
	if multiplayer == null:
		return
	if not multiplayer.peer_connected.is_connected(_on_peer_connected):
		multiplayer.peer_connected.connect(_on_peer_connected)
	if not multiplayer.peer_disconnected.is_connected(_on_peer_disconnected):
		multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	if not multiplayer.connected_to_server.is_connected(_on_connected_to_server):
		multiplayer.connected_to_server.connect(_on_connected_to_server)
	if not multiplayer.server_disconnected.is_connected(_on_server_disconnected):
		multiplayer.server_disconnected.connect(_on_server_disconnected)

func _on_peer_connected(peer_id: int) -> void:
	print("[Net] peer_connected: ", peer_id)
	if multiplayer != null and multiplayer.multiplayer_peer != null and multiplayer.is_server():
		CoopNetwork.selected_mode = CoopNetwork.CoopMode.ONLINE_HOST
		_set_game_flow_coop(true)
		_refresh_coop_ui()
		if net_status_label != null:
			net_status_label.visible = true
			net_status_label.text = "Peer %d joined — starting game..." % peer_id
		_launch_online_level.rpc()
	elif peer_id == 1:
		_on_connected_to_server()

func _on_peer_disconnected(peer_id: int) -> void:
	print("[Net] peer_disconnected: ", peer_id)
	if multiplayer != null and multiplayer.multiplayer_peer != null and multiplayer.is_server() and net_status_label != null:
		net_status_label.visible = true
		net_status_label.text = "Peer %d disconnected — waiting for P2..." % peer_id

func _on_connected_to_server() -> void:
	CoopNetwork.selected_mode = CoopNetwork.CoopMode.ONLINE_CLIENT
	_set_game_flow_coop(true)
	_refresh_coop_ui()
	if net_status_label != null:
		net_status_label.visible = true
		net_status_label.text = "Connected to host — starting game..."

func _on_server_disconnected() -> void:
	CoopNetwork.stop_online_session(self)
	if net_status_label != null:
		net_status_label.visible = true
		net_status_label.text = "CO-OP DISCONNECTED: Host closed or connection lost."

@rpc("authority", "call_local", "reliable")
func _launch_online_level() -> void:
	_set_game_flow_coop(true)
	_on_play_pressed()
