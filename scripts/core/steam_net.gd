extends Node
## Autoload "SteamNet": Steam lobbies on top of GodotSteam (addons/godotsteam).
##
## Uses Valve's free test app Spacewar (app id 480) until the game has its own
## Steam app id. Because every developer testing on Spacewar shares the same
## lobby pool, our lobbies are tagged with LOBBY_TAG and searches filter on it.
##
## Everything goes through Engine.get_singleton / ClassDB so the game still
## runs (falling back to IP-based multiplayer) if the GodotSteam extension is
## missing or Steam isn't running.

signal lobby_hosted(lobby_id: int)
signal lobby_joined(lobby_id: int)
signal lobby_failed(reason: String)
signal lobby_list_received(lobbies: Array[Dictionary])
## A friend invited us, or we clicked "Join Game" on a friend in Steam.
signal join_requested(lobby_id: int)

const APP_ID := 480  # Spacewar, Valve's public test app.
const LOBBY_TAG_KEY := "game"
const LOBBY_TAG := "bears_meet_bullets"
const LOBBY_VERSION := "1"
const MAX_MEMBERS := 8

## Steam is initialised and the user is logged in.
var available := false
var init_error := ""
var steam_id := 0
var persona_name := ""
## The lobby we're in (0 = none).
var lobby_id := 0

var _steam: Object
var _hosting_pending := false


func _ready() -> void:
	if not Engine.has_singleton("Steam") or not ClassDB.class_exists("SteamMultiplayerPeer"):
		init_error = "GodotSteam isn't installed."
		return
	_steam = Engine.get_singleton("Steam")
	# Passing the app id lets this work without steam_appid.txt next to the game.
	var result: Dictionary = _steam.steamInitEx(APP_ID, false)
	if int(result.get("status", -1)) != 0:
		init_error = "Steam isn't running (%s)." % result.get("verbal", "unknown error")
		_steam = null
		return
	if not _steam.loggedOn():
		init_error = "Not logged in to Steam."
		return
	available = true
	steam_id = _steam.getSteamID()
	persona_name = _steam.getPersonaName()
	_steam.connect("lobby_created", _on_lobby_created)
	_steam.connect("lobby_joined", _on_lobby_joined)
	_steam.connect("lobby_match_list", _on_lobby_match_list)
	_steam.connect("join_requested", func(id: int, _friend: int) -> void: join_requested.emit(id))
	# Launched from a Steam invite while the game wasn't running.
	var args := OS.get_cmdline_args()
	var i := args.find("+connect_lobby")
	if i >= 0 and i + 1 < args.size() and args[i + 1].is_valid_int():
		join_requested.emit.call_deferred(int(args[i + 1]))


func _process(_delta: float) -> void:
	if _steam:
		_steam.run_callbacks()


## Creates a lobby; lobby_hosted or lobby_failed follows.
func host_lobby() -> void:
	leave_lobby()
	_hosting_pending = true
	_steam.createLobby(_const("LOBBY_TYPE_PUBLIC"), MAX_MEMBERS)


## Joins a lobby; lobby_joined or lobby_failed follows.
func join_lobby(id: int) -> void:
	leave_lobby()
	_hosting_pending = false
	_steam.joinLobby(id)


func leave_lobby() -> void:
	if _steam and lobby_id != 0:
		_steam.leaveLobby(lobby_id)
	lobby_id = 0


## Asks Steam for our game's open lobbies; lobby_list_received follows.
func request_lobbies() -> void:
	_steam.addRequestLobbyListDistanceFilter(_const("LOBBY_DISTANCE_FILTER_WORLDWIDE"))
	_steam.addRequestLobbyListStringFilter(LOBBY_TAG_KEY, LOBBY_TAG, _const("LOBBY_COMPARISON_EQUAL"))
	_steam.requestLobbyList()


## Opens Steam's "invite friends" overlay for our lobby (needs the overlay).
func invite_friends() -> void:
	if _steam and lobby_id != 0:
		_steam.activateGameOverlayInviteDialog(lobby_id)


## A SteamMultiplayerPeer hosting (or connected to) our current lobby.
func make_peer(hosting: bool) -> MultiplayerPeer:
	var peer: MultiplayerPeer = ClassDB.instantiate("SteamMultiplayerPeer")
	var err: int = peer.host_with_lobby(lobby_id) if hosting else peer.connect_to_lobby(lobby_id)
	if err != OK:
		return null
	return peer


func _on_lobby_created(result: int, id: int) -> void:
	if not _hosting_pending:
		return
	_hosting_pending = false
	if result != 1:  # 1 = k_EResultOK
		lobby_failed.emit("Steam couldn't create a lobby (error %d)." % result)
		return
	lobby_id = id
	_steam.setLobbyJoinable(id, true)
	_steam.setLobbyData(id, LOBBY_TAG_KEY, LOBBY_TAG)
	_steam.setLobbyData(id, "version", LOBBY_VERSION)
	_steam.setLobbyData(id, "name", "%s's world" % persona_name)
	lobby_hosted.emit(id)


func _on_lobby_joined(id: int, _permissions: int, _locked: bool, response: int) -> void:
	if _hosting_pending:
		# Creating a lobby also "joins" it; lobby_created handles that case.
		return
	if response != 1:  # 1 = k_EChatRoomEnterResponseSuccess
		lobby_failed.emit("Couldn't join that game (it may be full or closed).")
		return
	if _steam.getLobbyOwner(id) == steam_id:
		return
	lobby_id = id
	lobby_joined.emit(id)


func _on_lobby_match_list(lobbies: Array) -> void:
	var out: Array[Dictionary] = []
	for id: int in lobbies:
		if _steam.getLobbyData(id, "version") != LOBBY_VERSION:
			continue
		out.append({
			id = id,
			name = _steam.getLobbyData(id, "name"),
			players = _steam.getNumLobbyMembers(id),
		})
	lobby_list_received.emit(out)


func _const(name: StringName) -> int:
	return ClassDB.class_get_integer_constant(&"Steam", name)
