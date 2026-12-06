extends Node
## Autoload "Net": hosting, joining and leaving multiplayer sessions, and the
## switches between the main menu and the game.
##
## Works like a Minecraft server: whoever presses Start hosts the world (other
## players join with the host's IP address and port), or run a dedicated server
## with no local player:
##     godot --headless --path . -- --server [--port=7777]
## For testing you can also skip the menu with `-- --host` or `-- --join=ADDRESS:PORT`.

signal join_failed(reason: String)

const DEFAULT_PORT := 7777
const MAX_CLIENTS := 7
const MENU_SCENE := "res://scenes/main_menu.tscn"
const GAME_SCENE := "res://scenes/main.tscn"

## True while this instance runs the world for other players.
var hosting := false
## Hosting without a local player (started with --server).
var dedicated := false
var port := DEFAULT_PORT
## Shown once by the main menu, e.g. why we got disconnected.
var message := ""
## Shown in the HUD, e.g. if the server couldn't be opened.
var game_notice := ""


func _ready() -> void:
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	var args := OS.get_cmdline_user_args()
	if "--server" in args:
		dedicated = true
		for arg in args:
			if arg.begins_with("--port="):
				port = int(arg.trim_prefix("--port="))
		if host(port) != OK:
			push_error("Could not open a server on port %d." % port)
			get_tree().quit(1)
			return
		print("Bears Meet Bullets server running on port %d." % port)
		_start_game.call_deferred()
	elif "--host" in args:
		start_local_game.call_deferred()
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


## Start button: host a world others can join, or play offline if the port is taken.
func start_local_game() -> void:
	game_notice = ""
	if host(DEFAULT_PORT) != OK:
		_go_offline()
		game_notice = "Port %d is busy, so this game is offline (nobody can join)." % DEFAULT_PORT
	_start_game()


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


func _start_game() -> void:
	get_tree().change_scene_to_file(GAME_SCENE)


func _on_connected() -> void:
	game_notice = ""
	_start_game()


func _on_connection_failed() -> void:
	_go_offline()
	join_failed.emit("Couldn't connect. Check the address and port, and that the server is running.")


func _on_server_disconnected() -> void:
	leave("Lost connection to the server.")
