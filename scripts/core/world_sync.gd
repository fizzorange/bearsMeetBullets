class_name WorldSync
extends Node
## Keeps multiplayer clients' worlds in step with the server's.
##
## The server runs all game logic. Each tick it sends clients:
## - reliable events: objects spawned, destroyed, or changing sprite;
## - an unreliable snapshot: positions of things that steer (players, bears)
##   plus the kill count;
## - each client's own stats (health, hunger, inventory) for its HUD.
## Clients send their held keys every tick and one-off actions (build, wake,
## restart, ...) as they happen.
##
## Objects placed in scenes/main.tscn get the same ids on every machine (in
## scene order); objects created at runtime get ids from the server.
##
## Lives in the main scene as the last child of Main, so it runs after
## everything else each tick.

enum Ev { SPAWN, DESTROY, SPRITE }

const SCENE_LAYERS: Array[StringName] = [&"Player", &"Instances_1", &"building", &"Instances_2", &"monster", &"bullet"]
const FIRST_RUNTIME_ID := 1_000_000
const PLAYER_SCENE := preload("res://objects/player.tscn")
const SKIN_COUNT := 3

## Every networked object by id.
var objects := {}
var _next_id := FIRST_RUNTIME_ID
var _scene_object_count := 0
## Placed-in-scene objects that are gone, so late joiners remove them too.
var _removed_scene_ids: Array[int] = []
## Clients that have loaded the world and receive updates.
var _ready_peers: Array[int] = []
var _events: Array = []


func _ready() -> void:
	process_physics_priority = 1000
	Game.sync = self
	_register_scene_objects()
	if Game.authority:
		multiplayer.peer_disconnected.connect(_on_peer_disconnected)
		if not Net.dedicated:
			_spawn_player(multiplayer.get_unique_id())
	else:
		_client_ready.rpc_id(1)


func _exit_tree() -> void:
	if Game.sync == self:
		Game.sync = null


func allocate_id() -> int:
	_next_id += 1
	return _next_id


func _register_scene_objects() -> void:
	var scene := get_parent()
	var id := 0
	for layer in SCENE_LAYERS:
		for child in scene.get_node(NodePath(layer)).get_children():
			if child is GameObject:
				id += 1
				child.net_id = id
				objects[id] = child
	_scene_object_count = id


# --- Server side ------------------------------------------------------------------

func register_spawned(obj: GameObject, id: int, layer: StringName) -> void:
	obj.net_id = id
	objects[id] = obj
	_events.append(_spawn_event(obj, layer))


func on_sprite_changed(obj: GameObject) -> void:
	if Game.authority and objects.has(obj.net_id):
		_events.append([Ev.SPRITE, obj.net_id, obj.sprite_index])


func on_destroyed(obj: GameObject) -> void:
	objects.erase(obj.net_id)
	if not Game.authority:
		return
	if obj.net_id <= _scene_object_count:
		_removed_scene_ids.append(obj.net_id)
	_events.append([Ev.DESTROY, obj.net_id])


func _spawn_event(obj: GameObject, layer: StringName) -> Array:
	return [Ev.SPAWN, obj.net_id, obj.scene_file_path, layer, obj.position,
		obj.direction, obj.speed, obj.sprite_index, obj.get_net_extra()]


func _spawn_player(peer_id: int) -> Player:
	var skin := _free_skin()
	return Game.spawn(PLAYER_SCENE, Game.PLAYER_SPAWN, Game.LAYER_PLAYER, func(p: Player) -> void:
		p.peer_id = peer_id
		p.skin = skin) as Player


func _free_skin() -> int:
	for skin in SKIN_COUNT:
		if not Game.players.any(func(p: Player) -> bool: return p.skin == skin):
			return skin
	return Game.players.size() % SKIN_COUNT


func _physics_process(_delta: float) -> void:
	if not Game.authority or _ready_peers.is_empty():
		_events.clear()
		return
	if not _events.is_empty():
		for peer in _ready_peers:
			_receive_events.rpc_id(peer, _events)
		_events.clear()
	var ids := PackedInt32Array()
	var positions := PackedVector2Array()
	for obj: GameObject in objects.values():
		if obj.synced_position and not obj.destroyed:
			ids.append(obj.net_id)
			positions.append(obj.position)
	var kills := Game.control.kills if Game.control else 0
	for peer in _ready_peers:
		_receive_snapshot.rpc_id(peer, kills, ids, positions)
		var p := Game.player_for_peer(peer)
		if p:
			_receive_stats.rpc_id(peer, p.pack_stats())


## Everything a newly joined client needs to match the current world.
func _full_state() -> Array:
	var out: Array = []
	for id in _removed_scene_ids:
		out.append([Ev.DESTROY, id])
	var ids := objects.keys()
	ids.sort()
	for id: int in ids:
		var obj: GameObject = objects[id]
		if obj.destroyed:
			continue
		if id <= _scene_object_count:
			if obj.sprite_index != obj.start_sprite:
				out.append([Ev.SPRITE, id, obj.sprite_index])
		else:
			out.append(_spawn_event(obj, obj.get_parent().name))
	return out


@rpc("any_peer", "call_remote", "reliable")
func _client_ready() -> void:
	var peer := multiplayer.get_remote_sender_id()
	if not Game.authority or peer in _ready_peers:
		return
	# Send the world first (so it includes the new player's spawn event below
	# only once), then start sending this client live updates.
	_flush_events_to_ready_peers()
	_receive_events.rpc_id(peer, _full_state())
	_ready_peers.append(peer)
	_spawn_player(peer)


func _flush_events_to_ready_peers() -> void:
	for p in _ready_peers:
		_receive_events.rpc_id(p, _events)
	_events.clear()


func _on_peer_disconnected(peer: int) -> void:
	_ready_peers.erase(peer)
	var p := Game.player_for_peer(peer)
	if p:
		p.destroy()


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _receive_input(bits: int) -> void:
	var p := Game.player_for_peer(multiplayer.get_remote_sender_id())
	if p:
		p.input.set_bits(bits)


@rpc("any_peer", "call_remote", "reliable")
func _receive_action(action: StringName, args: Array) -> void:
	var p := Game.player_for_peer(multiplayer.get_remote_sender_id())
	if p and Game.control:
		Game.control.handle_action(p, action, args)


# --- Client side ------------------------------------------------------------------

func send_input(bits: int) -> void:
	_receive_input.rpc_id(1, bits)


func send_action(action: StringName, args: Array) -> void:
	_receive_action.rpc_id(1, action, args)


@rpc("authority", "call_remote", "reliable")
func _receive_events(events: Array) -> void:
	var scene := get_parent()
	for ev: Array in events:
		match ev[0]:
			Ev.SPAWN:
				_client_spawn(scene, ev)
			Ev.DESTROY:
				var obj: GameObject = objects.get(ev[1])
				if obj:
					obj.destroy()
			Ev.SPRITE:
				var obj: GameObject = objects.get(ev[1])
				if obj:
					obj.sprite_index = ev[2]


func _client_spawn(scene: Node, ev: Array) -> void:
	var id: int = ev[1]
	if objects.has(id):
		return
	var inst := (load(ev[2]) as PackedScene).instantiate() as GameObject
	inst.name = "n%d" % id
	inst.position = ev[4]
	inst.apply_net_extra(ev[8])
	scene.get_node(NodePath(ev[3])).add_child(inst)
	inst.net_id = id
	inst.direction = ev[5]
	inst.speed = ev[6]
	inst.sprite_index = ev[7]
	objects[id] = inst


@rpc("authority", "call_remote", "unreliable_ordered")
func _receive_snapshot(kills: int, ids: PackedInt32Array, positions: PackedVector2Array) -> void:
	if Game.control:
		Game.control.kills = kills
	for i in ids.size():
		var obj: GameObject = objects.get(ids[i])
		if obj:
			obj.position = positions[i]


@rpc("authority", "call_remote", "unreliable_ordered")
func _receive_stats(stats: PackedFloat32Array) -> void:
	if Game.local_player:
		Game.local_player.unpack_stats(stats)
