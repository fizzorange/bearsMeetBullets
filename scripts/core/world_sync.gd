class_name WorldSync
extends Node
## Keeps multiplayer clients' worlds in step with the server's.
##
## The server runs all game logic. Each tick it sends clients:
## - reliable events: objects spawned, destroyed, or changing sprite;
## - an unreliable snapshot: positions of players (bears and bullets: see Swarm)
##   plus the kill count;
## - each client's own stats (health, hunger, inventory) for its HUD.
## Clients send their held keys every tick and one-off actions (build, wake,
## restart, ...) as they happen.
##
## Objects placed in scenes/main.tscn get the same ids on every machine (in
## scene order); objects created at runtime get ids from the server.
##
## Smoothing: your own player moves instantly on your machine (prediction)
## and is corrected against the server's answer (see Player.reconcile). Other
## players are drawn a few ticks in the past, blending between the
## two snapshots around that moment, so packets arriving unevenly over the
## internet don't make them stutter.
##
## Lives in the main scene as the last child of Main, so it runs after
## everything else each tick.

enum Ev { SPAWN, DESTROY, SPRITE }

const SCENE_LAYERS: Array[StringName] = [&"Player", &"Instances_1", &"building", &"Instances_2", &"monster", &"bullet"]
const FIRST_RUNTIME_ID := 1_000_000
const PLAYER_SCENE := preload("res://objects/player.tscn")
## Server: send positions/stats every this many ticks (30 per second).
const SNAPSHOT_INTERVAL := 2
## Client: how far in the past (in ticks) other objects are drawn. Must cover
## the snapshot interval plus typical jitter.
const INTERP_DELAY := 8.0
## Client: how many ticks of snapshot arrivals to judge the connection by.
const CLOCK_WINDOW := 120
## Client: snap instead of blending when an object jumps further than this.
const TELEPORT_DISTANCE := 200.0

## Every networked object by id.
var objects := {}
var _next_id := FIRST_RUNTIME_ID
var _scene_object_count := 0
## Placed-in-scene objects that are gone, so late joiners remove them too.
var _removed_scene_ids: Array[int] = []
## Clients that have loaded the world and receive updates.
var _ready_peers: Array[int] = []
var _events: Array = []
## Server: ticks since the world started.
var tick := 0
## Client interpolation: server tick we're drawing, newest tick received, and
## recent (tick, position) samples per object id.
var _render_tick := -1.0
var _samples := {}
## Client clock: ticks since we started, and (client tick, server tick minus
## client tick) for recent snapshots. The largest offset comes from the
## fastest-arriving packet, so following it ignores network jitter.
var _client_tick := 0
var _offsets: Array[Vector2i] = []
var _best_offset := 0
var _latest_snapshot_tick := -1
var _latest_stats_tick := -1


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


func ready_peers() -> Array[int]:
	return _ready_peers


## Client: our best guess of the server's current tick (the newest snapshot
## we could have received by now).
func server_now() -> int:
	return _client_tick + _best_offset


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


## Lowest skin number not in use: the host (or first player) gets 0, the
## next player 1, and so on.
func _free_skin() -> int:
	var skin := 0
	while Game.players.any(func(p: Player) -> bool: return p.skin == skin):
		skin += 1
	return skin


func _physics_process(_delta: float) -> void:
	if not Game.authority:
		_interpolate()
		return
	tick += 1
	if _ready_peers.is_empty():
		_events.clear()
		return
	if not _events.is_empty():
		for peer in _ready_peers:
			_receive_events.rpc_id(peer, _events)
		_events.clear()
	if tick % SNAPSHOT_INTERVAL != 0:
		return
	var ids := PackedInt32Array()
	var positions := PackedVector2Array()
	for obj: GameObject in objects.values():
		if obj.synced_position and not obj.destroyed:
			ids.append(obj.net_id)
			positions.append(obj.position)
	var kills := Game.control.kills if Game.control else 0
	for peer in _ready_peers:
		var bps := Game.swarm.bps if Game.swarm else 0.0
		_receive_snapshot.rpc_id(peer, tick, kills, bps, ids, positions)
		var p := Game.player_for_peer(peer)
		if p:
			_receive_stats.rpc_id(peer, tick, p.pack_stats(), p.position, p.processed_seq)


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
	if Game.swarm:
		Game.swarm.send_full_state(peer)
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


# Unordered on purpose: inputs carry sequence numbers and old ones are skipped.
@rpc("any_peer", "call_remote", "unreliable")
func _receive_input(inputs: PackedInt32Array) -> void:
	var p := Game.player_for_peer(multiplayer.get_remote_sender_id())
	if p:
		p.queue_inputs(inputs)


@rpc("any_peer", "call_remote", "reliable")
func _receive_action(action: StringName, args: Array) -> void:
	var p := Game.player_for_peer(multiplayer.get_remote_sender_id())
	if p and Game.control:
		Game.control.handle_action(p, action, args)


# --- Client side ------------------------------------------------------------------

## `inputs` holds the latest (seq, bits) pairs, oldest first.
func send_input(inputs: PackedInt32Array) -> void:
	_receive_input.rpc_id(1, inputs)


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
				# Our own player's sprite is predicted locally.
				if obj and obj != Game.local_player:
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


# Snapshots and stats are sent unordered (an ordered channel throws away
# every packet that arrives after a newer one, which jitter causes a lot);
# they carry the server tick and are sorted here instead.
@rpc("authority", "call_remote", "unreliable")
func _receive_snapshot(server_tick: int, kills: int, bps: float, ids: PackedInt32Array, positions: PackedVector2Array) -> void:
	if server_tick > _latest_snapshot_tick:
		_latest_snapshot_tick = server_tick
		if Game.control:
			Game.control.kills = kills
		if Game.swarm:
			Game.swarm.bps = bps
	_offsets.append(Vector2i(_client_tick, server_tick - _client_tick))
	while _offsets[0].x < _client_tick - CLOCK_WINDOW:
		_offsets.pop_front()
	_best_offset = _offsets[0].y
	for o in _offsets:
		_best_offset = maxi(_best_offset, o.y)
	if _render_tick < 0:
		_render_tick = server_tick - INTERP_DELAY
	for i in ids.size():
		var id := ids[i]
		var obj: GameObject = objects.get(id)
		if obj == null or obj == Game.local_player:
			continue
		var list: Array = _samples.get(id, [])
		if list.is_empty():
			obj.position = positions[i]
			obj.reset_physics_interpolation()
		var sample := Vector3(positions[i].x, positions[i].y, server_tick)
		var at := list.size()
		while at > 0 and list[at - 1].z > server_tick:
			at -= 1
		if at > 0 and list[at - 1].z == server_tick:
			continue
		# Too old to matter (we've already drawn past it).
		if at == 0 and not list.is_empty() and server_tick < _render_tick:
			continue
		list.insert(at, sample)
		_samples[id] = list


@rpc("authority", "call_remote", "unreliable")
func _receive_stats(server_tick: int, stats: PackedFloat32Array, server_pos: Vector2, ack: int) -> void:
	if server_tick <= _latest_stats_tick:
		return
	_latest_stats_tick = server_tick
	var me := Game.local_player
	if me:
		me.unpack_stats(stats)
		me.reconcile(server_pos, ack)


## Client: draw each synced object where it was INTERP_DELAY ticks ago,
## blending between the snapshots around that moment.
func _interpolate() -> void:
	_client_tick += 1
	if _render_tick < 0:
		return
	# Advance one tick per tick, drifting very gently toward the target delay
	# (so motion stays even); jump if we're far off (after a lag spike).
	var target := float(_client_tick + _best_offset) - INTERP_DELAY
	var drift := target - (_render_tick + 1.0)
	if absf(drift) > 30.0:
		_render_tick = target
	else:
		_render_tick += 1.0 + clampf(drift * 0.02, -0.03, 0.03)
	for id: int in _samples.keys():
		var obj: GameObject = objects.get(id)
		var list: Array = _samples[id]
		if obj == null:
			_samples.erase(id)
			continue
		# Drop samples we're done with, keeping one at or before render time.
		while list.size() >= 2 and list[1].z <= _render_tick:
			list.pop_front()
		var a: Vector3 = list[0]
		var pos := Vector2(a.x, a.y)
		if list.size() >= 2 and a.z < _render_tick:
			var b: Vector3 = list[1]
			var t := clampf((_render_tick - a.z) / (b.z - a.z), 0.0, 1.0)
			var to := Vector2(b.x, b.y)
			if pos.distance_to(to) > TELEPORT_DISTANCE:
				pos = to if t >= 1.0 else pos
			else:
				pos = pos.lerp(to, t)
		if obj.position.distance_to(pos) > TELEPORT_DISTANCE:
			obj.position = pos
			obj.reset_physics_interpolation()
		else:
			obj.position = pos
