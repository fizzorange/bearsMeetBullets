extends Node
## Autoload "Net": hosting, joining and leaving multiplayer sessions, and the
## switches between the main menu and the game.
##
## Works like a Minecraft server: whoever presses Start hosts the world.
## - With Steam running, Start opens a Steam lobby (see SteamNet) and friends
##   join it from the Join menu or Steam's "Join Game"; no port forwarding.
## - Otherwise Start opens an IP server on port 7777 and others join with the
##   host's address and port. You can also run a dedicated IP server with no
##   local player:  godot --headless --path . -- --server [--port=7777]
## For testing you can skip the menu with `-- --host` or `-- --join=ADDRESS:PORT`,
## and force IP instead of Steam with `-- --no-steam`. `-- --seed=TEXT` picks
## the world seed for --host and --server (otherwise it's random).
##
## Joining: once connected, the client waits for the host to send the world
## (its seed and generated layout, see WorldGen), then loads the game.

signal join_failed(reason: String)
## A join started outside the Join screen (e.g. a Steam invite was accepted).
signal join_started(description: String)

const DEFAULT_PORT := 7777
const MAX_CLIENTS := 7
const MENU_SCENE := "res://scenes/main_menu.tscn"
const GAME_SCENE := "res://scenes/main.tscn"

## True while this instance runs the world for other players.
var hosting := false
## Hosting or joined through a Steam lobby rather than IP.
var using_steam := false
## Hosting without a local player (started with --server).
var dedicated := false
var port := DEFAULT_PORT
## Shown once by the main menu, e.g. why we got disconnected.
var message := ""
## Shown in the HUD, e.g. if the server couldn't be opened.
var game_notice := ""


var _steam_pending := ""  # "host" or "join" while waiting on Steam
## Server: peers that connected before the world finished generating.
var _waiting_for_world: Array[int] = []
var _world_ready := false


func _ready() -> void:
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	multiplayer.peer_connected.connect(_on_peer_connected)
	SteamNet.lobby_hosted.connect(_on_steam_lobby_hosted)
	SteamNet.lobby_joined.connect(_on_steam_lobby_joined)
	SteamNet.lobby_failed.connect(_on_steam_lobby_failed)
	SteamNet.join_requested.connect(join_steam)
	var args := OS.get_cmdline_user_args()
	var seed_text := ""
	for arg in args:
		if arg.begins_with("--seed="):
			seed_text = arg.trim_prefix("--seed=")
	if "--server" in args:
		dedicated = true
		for arg in args:
			if arg.begins_with("--port="):
				port = int(arg.trim_prefix("--port="))
		if host(port) != OK:
			push_error("Could not open a server on port %d." % port)
			get_tree().quit(1)
			return
		Game.world_seed = WorldGen.parse_seed(seed_text)
		print("Bears Meet Bullets server running on port %d (seed %d)." % [port, Game.world_seed])
		_start_game.call_deferred()
	elif "--host" in args:
		start_local_game.call_deferred(seed_text)
	else:
		for arg in args:
			if arg.begins_with("--join="):
				var target := arg.trim_prefix("--join=")
				var p := DEFAULT_PORT
				if target.contains(":"):
					p = int(target.get_slice(":", 1))
					target = target.get_slice(":", 0)
				join(target, p)


func is_server() -> bool:
	return multiplayer.is_server()


## Opens a server on `p`. Returns an error if the port is unavailable.
func host(p: int = DEFAULT_PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(p, MAX_CLIENTS)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	hosting = true
	port = p
	return OK


func steam_enabled() -> bool:
	return SteamNet.available and not "--no-steam" in OS.get_cmdline_user_args()


## Start button: host a new world from `seed_text` (empty = random) that
## others can join (through Steam when it's running, otherwise by IP), or
## play offline if neither works.
func start_local_game(seed_text: String = "") -> void:
	game_notice = ""
	_go_offline()
	Game.world_seed = WorldGen.parse_seed(seed_text)
	if steam_enabled():
		_steam_pending = "host"
		SteamNet.host_lobby()
		return
	_host_ip_or_offline()


func _host_ip_or_offline() -> void:
	if host(DEFAULT_PORT) != OK:
		_go_offline()
		game_notice = "Port %d is busy, so this game is offline (nobody can join)." % DEFAULT_PORT
	_start_game()


## Joins a Steam lobby; the game loads once connected, otherwise join_failed fires.
func join_steam(lobby_id: int) -> void:
	if not SteamNet.available:
		return
	_go_offline()
	_steam_pending = "join"
	join_started.emit("Joining Steam game...")
	SteamNet.join_lobby(lobby_id)


## Starts connecting; the game scene loads once connected, otherwise join_failed fires.
func join(address: String, p: int) -> Error:
	_go_offline()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, p)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	return OK


func cancel_join() -> void:
	_go_offline()


## Back to the main menu, closing any connection or server.
func leave(reason: String = "") -> void:
	message = reason
	_go_offline()
	get_tree().change_scene_to_file(MENU_SCENE)


## LAN addresses other players can use to reach this machine.
static func local_addresses() -> PackedStringArray:
	var out := PackedStringArray()
	for addr in IP.get_local_addresses():
		if addr.begins_with("192.168.") or addr.begins_with("10."):
			out.append(addr)
		elif addr.begins_with("172."):
			var second := int(addr.get_slice(".", 1))
			if second >= 16 and second <= 31:
				out.append(addr)
	return out


func _go_offline() -> void:
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	hosting = false
	using_steam = false
	_world_ready = false
	_waiting_for_world.clear()
	_steam_pending = ""
	SteamNet.leave_lobby()


func _start_game() -> void:
	_world_ready = false
	get_tree().change_scene_to_file(GAME_SCENE)


## Server: WorldGen finished; send the world to anyone waiting for it.
func world_ready() -> void:
	_world_ready = true
	for peer in _waiting_for_world:
		if peer in multiplayer.get_peers():
			_send_world(peer)
	_waiting_for_world.clear()


func _on_peer_connected(peer: int) -> void:
	if not multiplayer.is_server():
		return
	if _world_ready:
		_send_world(peer)
	else:
		_waiting_for_world.append(peer)


func _send_world(peer: int) -> void:
	_receive_world.rpc_id(peer, Game.world_seed, Game.world_data)


@rpc("authority", "call_remote", "reliable")
func _receive_world(world_seed: int, data: PackedByteArray) -> void:
	Game.world_seed = world_seed
	Game.world_data = data
	_start_game()


func _on_connected() -> void:
	game_notice = ""
	# The game loads when the host sends the world (_receive_world).


func _on_connection_failed() -> void:
	var steam := using_steam
	_go_offline()
	_fail_join("Couldn't connect to that Steam game." if steam
		else "Couldn't connect. Check the address and port, and that the server is running.")


## Reports a failed join on the menu (or returns to it if we were in a game).
func _fail_join(reason: String) -> void:
	if get_tree().current_scene and get_tree().current_scene.scene_file_path == GAME_SCENE:
		leave(reason)
	else:
		join_failed.emit(reason)


func _on_steam_lobby_hosted(_lobby_id: int) -> void:
	if _steam_pending != "host":
		return
	_steam_pending = ""
	var peer := SteamNet.make_peer(true)
	if peer == null:
		SteamNet.leave_lobby()
		_host_ip_or_offline()
		return
	multiplayer.multiplayer_peer = peer
	hosting = true
	using_steam = true
	_start_game()


func _on_steam_lobby_joined(_lobby_id: int) -> void:
	if _steam_pending != "join":
		return
	_steam_pending = ""
	var peer := SteamNet.make_peer(false)
	if peer == null:
		_go_offline()
		_fail_join("Couldn't connect to that Steam game.")
		return
	multiplayer.multiplayer_peer = peer
	using_steam = true
	# The game scene loads when connected_to_server fires.


func _on_steam_lobby_failed(reason: String) -> void:
	var was := _steam_pending
	_steam_pending = ""
	if was == "host":
		# Fall back to hosting by IP.
		_host_ip_or_offline()
		game_notice = "Steam lobby failed (%s) Hosting by IP instead." % reason
	elif was == "join":
		_go_offline()
		_fail_join(reason)


func _on_server_disconnected() -> void:
	leave("Lost connection to the server.")
