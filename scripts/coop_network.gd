extends Node
class_name CoopNetwork

enum CoopMode {
	OFF = 0,
	LOCAL_2P = 1,
	ONLINE_HOST = 2,
	ONLINE_CLIENT = 3,
}

const DEFAULT_PORT := 7777
const MAX_PORT_SCAN_ATTEMPTS := 20

static var selected_mode: int = CoopMode.OFF
static var host_ip: String = "127.0.0.1"
static var host_port: int = DEFAULT_PORT
static var last_error_message: String = ""
static var last_status_note: String = ""

static func is_coop_enabled() -> bool:
	return selected_mode != CoopMode.OFF

static func is_online_mode() -> bool:
	return selected_mode == CoopMode.ONLINE_HOST or selected_mode == CoopMode.ONLINE_CLIENT

static func is_online_active(context_node: Node) -> bool:
	if context_node == null or context_node.multiplayer == null or context_node.multiplayer.multiplayer_peer == null:
		return false
	return context_node.multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_DISCONNECTED

static func start_online_session(context_node: Node, mode: int, ip: String, port: int) -> Error:
	last_error_message = ""
	last_status_note = ""
	var prev_mode := selected_mode
	stop_online_session(context_node)
	var clean_ip := ip.strip_edges()
	var target_ip := clean_ip if not clean_ip.is_empty() else "127.0.0.1"
	var target_port := clampi(port, 1024, 65535)

	var peer: ENetMultiplayerPeer = null
	var err: Error = FAILED
	var bound_port := target_port

	if mode == CoopMode.ONLINE_HOST:
		var max_attempts := mini(MAX_PORT_SCAN_ATTEMPTS, 65535 - target_port + 1)
		for offset in range(max_attempts):
			var candidate_port := target_port + offset
			var attempt_peer := ENetMultiplayerPeer.new()
			var attempt_err := attempt_peer.create_server(candidate_port, 1)
			if attempt_err == OK:
				peer = attempt_peer
				err = OK
				bound_port = candidate_port
				if offset > 0:
					last_status_note = "Port %d was busy — hosting on free port %d instead." % [target_port, bound_port]
				break
			attempt_peer.close()
			err = attempt_err
			if attempt_err != ERR_ALREADY_IN_USE and attempt_err != ERR_CANT_CREATE:
				break

		if err != OK:
			selected_mode = prev_mode
			if err == ERR_ALREADY_IN_USE or err == ERR_CANT_CREATE:
				last_error_message = "Ports %d-%d are already in use. Choose another port." % [target_port, target_port + max_attempts - 1]
			else:
				last_error_message = "Could not host starting at port %d (error %d)." % [target_port, err]
			return err
	else:
		peer = ENetMultiplayerPeer.new()
		err = peer.create_client(target_ip, target_port)
		if err != OK:
			peer.close()
			selected_mode = prev_mode
			last_error_message = "Could not connect to %s:%d (error %d)." % [target_ip, target_port, err]
			return err

	host_ip = target_ip
	host_port = bound_port
	selected_mode = mode

	var flow := context_node.get_node_or_null(^"/root/GameFlow") if context_node != null else null
	if flow != null:
		flow.set("co_op_enabled", true)

	if context_node != null and context_node.multiplayer != null:
		context_node.multiplayer.multiplayer_peer = peer
	return OK

static func stop_online_session(context_node: Node) -> void:
	if context_node != null and context_node.multiplayer != null and context_node.multiplayer.multiplayer_peer != null:
		context_node.multiplayer.multiplayer_peer.close()
		context_node.multiplayer.multiplayer_peer = null
	selected_mode = CoopMode.OFF
	var flow := context_node.get_node_or_null(^"/root/GameFlow") if context_node != null else null
	if flow != null:
		flow.set("co_op_enabled", false)
