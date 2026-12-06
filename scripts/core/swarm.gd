class_name Swarm
extends Node
## All bears and bullets, stored as plain arrays instead of one node each so
## the game can handle thousands of them.
##
## Server (or offline), every tick:
## 0. new bears arrive at the current bears-per-second rate;
## 1. bears walk at the nearest player, pushing against each other so they
##    form a jostling crowd instead of a single stack;
## 2. a spatial grid of bears is built so collision checks only look at
##    nearby bears;
## 3. bullets fly and hit the first bear they overlap;
## 4. campfires burn bears (and wear down), bears maul players;
## 5. turrets fire every 10th tick at the nearest bear in range;
## 6. dead bears are removed and counted as kills.
##
## Turret volleys: the original fired one bullet per bear in range, all from
## the same spot at the same bear, so they always flew and hit together. A
## volley is now one bullet carrying that many bullets' damage (same result,
## a fraction of the work). Bullets also vanish just past their target
## instead of flying on for 1000 ticks.
##
## Clients: the server sends bear spawns, deaths and turret shots reliably,
## and bear positions unreliably (bears near that client's player every 4
## ticks, the rest about twice a second). Clients extrapolate bears along
## their last known velocity, fly bullets themselves, and remove a bullet
## when it touches a bear on screen; all damage happens on the server.

## Bear kinds: a normal bear, and (1 in BIG_CHANCE spawns) the big bear with
## 5x the health that runs as fast as a player.
enum Kind { NORMAL, BIG }
const SPEEDS: Array[float] = [1.0, 3.0]
const HPS: Array[float] = [10.0, 50.0]
const SPRITES: Array[String] = ["spr_bear", "spr_bear2"]
const BIG_CHANCE := 100
const MAX_SPEED := 3.0
## Crowding (see _move_bears): a smooth "how crowded is it here" field on a
## grid of PRESS_CELL px (smaller than a bear, so they only push once they
## really overlap). 1.0 is about one bear per cell, tightly packed. Bears are pushed down its slope (PRESS) and stop pressing
## forward once it's fuller than COMFORT ahead of them; fast bears press on
## harder, so they shove through slow ones.
const PRESS_CELL := 26.0
const PRESS := 1.5
const COMFORT := 1.0
const JOSTLE := 0.3
## Bears spawn this far east of a random player, spread up and down.
const SPAWN_DISTANCE := Vector2(1100, 1500)
const SPAWN_SPREAD := 800.0
const CONTACT_DAMAGE := 39.0
const BURN_DAMAGE := 0.5
const BULLET_DAMAGE := 0.5
const BULLET_SPEED := 4.0
## Bullets fly this far past the bear they were aimed at, then their life
## is multiplied by BULLET_LIFE_SCALE, before vanishing.
const BULLET_OVERSHOOT := 64.0
const BULLET_LIFE_SCALE := 2.0
const FIRE_INTERVAL := 10
## Safety valve for the exponential spawning.
const MAX_BEARS := 5000

## Spawning, in bears per second (BPS). Bears start coming from the east
## edge after SPAWN_DELAY ticks (now right away) at START_BPS, the rate creeps up by
## BPS_PER_SECOND, and once the world is ESCALATE_AFTER ticks old it doubles
## every DOUBLING_TIME ticks. Every kill adds KILL_BPS on top.
const TICKS_PER_SECOND := 60.0
const SPAWN_DELAY := 0
const START_BPS := 0.03
const BPS_PER_SECOND := 0.0005
const ESCALATE_AFTER := 18000  # 5 minutes
const DOUBLING_TIME := 7200  # 2 minutes
const KILL_BPS := 0.002
## Testing: runs the whole spawn schedule this many times faster (set to 1.0
## for normal play).
const SPAWN_TIME_SCALE := 3.0

## Current spawn rate (sent to clients for the HUD).
var bps := 0.0
var _spawn_progress := 0.0

const BEAR_SPRITE := "spr_bear"  # collision box for every kind
const BULLET_SPRITE := "spr_bullet"
const CELL := 128
const ROOM_MARGIN := 64.0

## Server: positions of bears near a client are sent every 4 ticks; the rest
## every FAR_EVERY snapshots (spread out by id).
const SNAPSHOT_INTERVAL := 4
const FAR_EVERY := 8
const NEAR_HALF_EXTENTS := Vector2(800, 550)
## Client: how quickly drawn bears close in on where they should be.
const CLIENT_SMOOTHING := 0.3
const CLIENT_SNAP_DISTANCE := 150.0
const MAX_EXTRAPOLATION := 60

# Bears (same index across arrays).
var bear_ids := PackedInt32Array()
var bear_pos := PackedVector2Array()
var bear_hp := PackedFloat32Array()
var bear_kind := PackedByteArray()
var _bear_prev := PackedVector2Array()
var _next_bear_id := 0
# Client-only bear data: last server sample, its tick, and estimated velocity.
var _bear_index := {}
var _bear_sample := PackedVector2Array()
var _bear_sample_tick := PackedInt32Array()
var _bear_vel := PackedVector2Array()

# Bullets.
var bullet_pos := PackedVector2Array()
var _bullet_prev := PackedVector2Array()
var _bullet_vel := PackedVector2Array()
var _bullet_life := PackedInt32Array()
var _bullet_power := PackedFloat32Array()

# Spatial grid: bear indices sorted by cell; _cell_start[c].._cell_start[c+1].
var _cell_start := PackedInt32Array()
var _cell_items := PackedInt32Array()
# Spatial grid size (cells of CELL px covering the world).
var GRID_W := 1
var GRID_H := 1
# Crowding field: grid points PRESS_CELL apart, (_press_w x _press_h).
var _press_w := 1
var _press_h := 1
var _density := PackedFloat32Array()

# Server: this tick's changes for clients.
var _ev_spawn_ids := PackedInt32Array()
var _ev_spawn_pos := PackedVector2Array()
var _ev_spawn_kind := PackedByteArray()
var _ev_dead := PackedInt32Array()
var _ev_shot_turret := PackedInt32Array()
var _ev_shot_pos := PackedVector2Array()
var _ev_shot_vel := PackedVector2Array()
var _ev_shot_life := PackedInt32Array()

var _bear_mask: Rect2
var _bullet_mask: Rect2
var _bear_draw: _Drawer
var _bullet_draw: _Drawer


func _ready() -> void:
	Game.swarm = self
	process_physics_priority = 10
	_bear_mask = GameSprite.info(BEAR_SPRITE).mask
	_bullet_mask = GameSprite.info(BULLET_SPRITE).mask
	GRID_W = ceili(Game.ROOM_SIZE.x / CELL)
	GRID_H = ceili(Game.ROOM_SIZE.y / CELL)
	_cell_start.resize(GRID_W * GRID_H + 1)
	_press_w = ceili(Game.ROOM_SIZE.x / PRESS_CELL) + 2
	_press_h = ceili(Game.ROOM_SIZE.y / PRESS_CELL) + 2
	_density.resize(_press_w * _press_h)
	if not Net.dedicated:
		var main := get_parent()
		_bear_draw = _Drawer.new(self, true)
		main.get_node(NodePath(Game.LAYER_MONSTER)).add_child.call_deferred(_bear_draw)
		_bullet_draw = _Drawer.new(self, false)
		main.get_node(NodePath(Game.LAYER_BULLET)).add_child.call_deferred(_bullet_draw)


func _exit_tree() -> void:
	if Game.swarm == self:
		Game.swarm = null


func bear_count() -> int:
	return bear_ids.size()


## Server: adds a bear unless there are already MAX_BEARS.
func spawn_bear(at: Vector2, kind: int = -1) -> void:
	if bear_ids.size() >= MAX_BEARS:
		return
	if kind < 0:
		kind = Kind.BIG if randi() % BIG_CHANCE == 0 else Kind.NORMAL
	_next_bear_id += 1
	_add_bear(_next_bear_id, at, kind)
	bear_hp.append(HPS[kind])
	_ev_spawn_ids.append(_next_bear_id)
	_ev_spawn_pos.append(at)
	_ev_spawn_kind.append(kind)


func _add_bear(id: int, at: Vector2, kind: int) -> void:
	bear_ids.append(id)
	bear_pos.append(at)
	_bear_prev.append(at)
	bear_kind.append(kind)


func _physics_process(_delta: float) -> void:
	_bear_prev = bear_pos.duplicate()
	_bullet_prev = bullet_pos.duplicate()
	if Game.authority:
		_server_tick()
	else:
		_client_tick()
	if _bear_draw:
		_bear_draw.queue_redraw()
		_bullet_draw.queue_redraw()


# --- Server --------------------------------------------------------------------

func _server_tick() -> void:
	_spawn_bears()
	_move_bears()
	_build_grid()
	_update_bullets(true)
	_burn_and_maul()
	_fire_turrets()
	_remove_dead_bears()
	_send_updates()


func _spawn_bears() -> void:
	var tick := int((Game.sync.tick if Game.sync else 0) * SPAWN_TIME_SCALE)
	if tick < SPAWN_DELAY:
		bps = 0.0
		return
	var seconds := (tick - SPAWN_DELAY) / TICKS_PER_SECOND
	var base := START_BPS + BPS_PER_SECOND * seconds
	if tick > ESCALATE_AFTER:
		# Capped so it can't overflow to infinity in very long games.
		base *= pow(2.0, minf(float(tick - ESCALATE_AFTER) / DOUBLING_TIME, 900.0))
	var kills := Game.control.kills if Game.control else 0
	bps = base + KILL_BPS * kills
	if not is_finite(bps):
		bps = 1e30
	_spawn_progress += bps / TICKS_PER_SECOND
	var due := floorf(_spawn_progress)
	_spawn_progress -= due
	# Only try as many as fit under the cap; the rest are simply skipped
	# (at huge rates this would otherwise loop millions of times a tick).
	var room := MAX_BEARS - bear_ids.size()
	for i in mini(int(minf(due, room)), room):
		spawn_bear(_spawn_point())


## Somewhere off screen to the east of a random player.
func _spawn_point() -> Vector2:
	var p: Player = Game.players.pick_random() if not Game.players.is_empty() else null
	var from := p.position if p else Game.PLAYER_SPAWN
	var at := from + Vector2(randf_range(SPAWN_DISTANCE.x, SPAWN_DISTANCE.y), randf_range(-SPAWN_SPREAD, SPAWN_SPREAD))
	return at.clamp(Vector2.ZERO, Game.ROOM_SIZE)


## Bears walk at the nearest player and push against each other. Each bear
## adds itself to the crowding field (spread over the 4 nearest grid points),
## then gets pushed toward emptier ground by the field's slope (minus its
## own share), presses forward only while it's not too packed ahead, and
## jostles a little.
func _move_bears() -> void:
	var targets := PackedVector2Array()
	for p in Game.players:
		if not p.destroyed:
			targets.append(p.position)
	var n := bear_pos.size()
	if targets.is_empty() or n == 0:
		return
	var speeds := PackedFloat32Array(SPEEDS)
	var pw := _press_w
	var inv := 1.0 / PRESS_CELL
	var max_x := float(pw - 1) - 0.001
	var max_y := float(_press_h - 1) - 0.001
	var density := _density
	density.fill(0.0)
	# Shift the grid randomly each tick: a fixed grid has resting spots at
	# its points, which lines the crowd up in rows.
	var shift := Vector2(randf(), randf())
	for i in n:
		var fx := clampf(bear_pos[i].x * inv + shift.x, 0.0, max_x)
		var fy := clampf(bear_pos[i].y * inv + shift.y, 0.0, max_y)
		var ix := int(fx)
		var iy := int(fy)
		var tx := fx - ix
		var ty := fy - iy
		var k := iy * pw + ix
		density[k] += (1.0 - tx) * (1.0 - ty)
		density[k + 1] += tx * (1.0 - ty)
		density[k + pw] += (1.0 - tx) * ty
		density[k + pw + 1] += tx * ty
	var single := targets.size() == 1
	for i in n:
		var pos := bear_pos[i]
		var best := targets[0]
		if not single:
			var best_d := pos.distance_squared_to(best)
			for t in range(1, targets.size()):
				var d := pos.distance_squared_to(targets[t])
				if d < best_d:
					best_d = d
					best = targets[t]
		var speed := speeds[bear_kind[i]]
		var to_target := best - pos
		var dir := to_target.normalized()
		var fx := clampf(pos.x * inv + shift.x, 0.0, max_x)
		var fy := clampf(pos.y * inv + shift.y, 0.0, max_y)
		var ix := int(fx)
		var iy := int(fy)
		var tx := fx - ix
		var ty := fy - iy
		var k := iy * pw + ix
		# The field's slope here, without this bear's own share.
		var a := density[k] - (1.0 - tx) * (1.0 - ty)
		var b := density[k + 1] - tx * (1.0 - ty)
		var c := density[k + pw] - (1.0 - tx) * ty
		var e := density[k + pw + 1] - tx * ty
		var slope := Vector2((b - a) * (1.0 - ty) + (e - c) * ty, (c - a) * (1.0 - tx) + (e - b) * tx)
		# How packed it is half a cell ahead (others only, roughly).
		var ax := clampi(int(fx + dir.x * 0.5 + 0.5), 0, pw - 1)
		var ay := clampi(int(fy + dir.y * 0.5 + 0.5), 0, _press_h - 1)
		var ahead := density[ay * pw + ax] - 0.25
		var drive := clampf(1.0 - (ahead - COMFORT) / speed, 0.0, 1.0)
		var v := dir * speed * drive - slope * PRESS
		v += Vector2(randf() - 0.5, randf() - 0.5) * JOSTLE
		# Don't overshoot the player, and never move faster than 1.5x speed.
		if to_target.length_squared() < 16.0:
			v = v.limit_length(to_target.length())
		bear_pos[i] = (pos + v.limit_length(speed * 1.5 + 0.5)).clamp(Vector2.ZERO, Game.ROOM_SIZE)


func _burn_and_maul() -> void:
	for node in get_tree().get_nodes_in_group(&"campfire"):
		var fire := node as Campfire
		if fire.destroyed:
			continue
		for i in _bears_in(_world_rect(fire)):
			if bear_hp[i] <= 0:
				continue
			bear_hp[i] -= BURN_DAMAGE
			fire.wear(BURN_DAMAGE)
			if fire.destroyed:
				break
	for p in Game.players:
		if p.destroyed:
			continue
		for i in _bears_in(_world_rect(p)):
			if bear_hp[i] > 0:
				p.hp -= CONTACT_DAMAGE


func _fire_turrets() -> void:
	if bear_pos.is_empty():
		return
	for node in get_tree().get_nodes_in_group(&"turret"):
		var turret := node as Turret
		if turret.destroyed or turret.tick % FIRE_INTERVAL != 0:
			continue
		var scan := _turret_scan(_world_rect(turret), turret.position)
		var count := int(scan.x)
		if count == 0:
			continue
		var target := bear_pos[int(scan.y)]
		var dir := (target - turret.position).normalized()
		var life := ceili((turret.position.distance_to(target) + BULLET_OVERSHOOT) * BULLET_LIFE_SCALE / BULLET_SPEED)
		_add_bullet(turret.position, dir * BULLET_SPEED, life, count)
		turret.face(dir.x)
		_ev_shot_turret.append(turret.net_id)
		_ev_shot_pos.append(turret.position)
		_ev_shot_vel.append(dir * BULLET_SPEED)
		_ev_shot_life.append(life)


## For a turret: (number of bears in range, index of the nearest one).
## Grid cells entirely in range are counted without looking at each bear, and
## the nearest bear is found by searching rings of cells outward.
func _turret_scan(rect: Rect2, from: Vector2) -> Vector2i:
	# A bear's box overlaps `rect` when its position is inside `hit`.
	var hit := Rect2(rect.position - _bear_mask.end, rect.size + _bear_mask.size)
	var x0 := clampi(floori(hit.position.x / CELL), 0, GRID_W - 1)
	var x1 := clampi(floori(hit.end.x / CELL), 0, GRID_W - 1)
	var y0 := clampi(floori(hit.position.y / CELL), 0, GRID_H - 1)
	var y1 := clampi(floori(hit.end.y / CELL), 0, GRID_H - 1)
	var count := 0
	for cy in range(y0, y1 + 1):
		var inner_y := cy > 0 and cy < GRID_H - 1 and cy * CELL > hit.position.y and (cy + 1) * CELL < hit.end.y
		var row := cy * GRID_W
		for cx in range(x0, x1 + 1):
			var c := row + cx
			if inner_y and cx > 0 and cx < GRID_W - 1 and cx * CELL > hit.position.x and (cx + 1) * CELL < hit.end.x:
				count += _cell_start[c + 1] - _cell_start[c]
				continue
			for k in range(_cell_start[c], _cell_start[c + 1]):
				if hit.has_point(bear_pos[_cell_items[k]]):
					count += 1
	if count == 0:
		return Vector2i.ZERO
	var home_x := clampi(floori(from.x / CELL), 0, GRID_W - 1)
	var home_y := clampi(floori(from.y / CELL), 0, GRID_H - 1)
	var best := -1
	var best_d := INF
	var max_r := maxi(maxi(home_x - x0, x1 - home_x), maxi(home_y - y0, y1 - home_y))
	for r in max_r + 1:
		for cy in range(maxi(home_y - r, y0), mini(home_y + r, y1) + 1):
			var edge_row := absi(cy - home_y) == r
			var step := 1 if edge_row else 2 * r
			var cx := home_x - r
			while cx <= home_x + r:
				if cx >= x0 and cx <= x1:
					var c := cy * GRID_W + cx
					for k in range(_cell_start[c], _cell_start[c + 1]):
						var i := _cell_items[k]
						var pos := bear_pos[i]
						if hit.has_point(pos):
							var d := from.distance_squared_to(pos)
							if d < best_d:
								best_d = d
								best = i
				if step == 0:
					break
				cx += step
		# Every cell in the next ring is at least r cells away.
		if best >= 0 and best_d <= float(r * CELL) * float(r * CELL):
			break
	return Vector2i(count, best)


func _remove_dead_bears() -> void:
	var i := 0
	while i < bear_ids.size():
		if bear_hp[i] <= 0:
			if Game.control:
				Game.control.kills += 1
			_ev_dead.append(bear_ids[i])
			_remove_bear(i)
		else:
			i += 1


func _send_updates() -> void:
	var sync := Game.sync
	var peers: Array[int] = sync.ready_peers() if sync else []
	if peers.is_empty():
		_clear_events()
		return
	var tick := sync.tick
	if not (_ev_spawn_ids.is_empty() and _ev_dead.is_empty() and _ev_shot_turret.is_empty()):
		for peer in peers:
			_rx_events.rpc_id(peer, tick, _ev_spawn_ids, _ev_spawn_pos, _ev_spawn_kind, _ev_dead,
				_ev_shot_turret, _ev_shot_pos, _ev_shot_vel, _ev_shot_life)
		_clear_events()
	if tick % SNAPSHOT_INTERVAL != 0 or bear_ids.is_empty():
		return
	var phase := (tick / SNAPSHOT_INTERVAL) % FAR_EVERY
	for peer in peers:
		var p := Game.player_for_peer(peer)
		var center := p.position if p else Game.PLAYER_SPAWN
		var ids := PackedInt32Array()
		var packed := PackedByteArray()
		packed.resize(bear_ids.size() * 4)
		var at := 0
		for i in bear_ids.size():
			var pos := bear_pos[i]
			var d := (pos - center).abs()
			if (d.x > NEAR_HALF_EXTENTS.x or d.y > NEAR_HALF_EXTENTS.y) and bear_ids[i] % FAR_EVERY != phase:
				continue
			ids.append(bear_ids[i])
			# Half-pixel fixed point (the world is up to 32767 px).
			packed.encode_u16(at, clampi(roundi(pos.x * 2.0), 0, 65535))
			packed.encode_u16(at + 2, clampi(roundi(pos.y * 2.0), 0, 65535))
			at += 4
		if ids.is_empty():
			continue
		packed.resize(at)
		_rx_positions.rpc_id(peer, tick, ids, packed)


func _clear_events() -> void:
	_ev_spawn_ids.clear()
	_ev_spawn_pos.clear()
	_ev_spawn_kind.clear()
	_ev_dead.clear()
	_ev_shot_turret.clear()
	_ev_shot_pos.clear()
	_ev_shot_vel.clear()
	_ev_shot_life.clear()


## Server: everything a newly joined client needs.
func send_full_state(peer: int) -> void:
	_rx_events.rpc_id(peer, Game.sync.tick, bear_ids, bear_pos, bear_kind, PackedInt32Array(),
		PackedInt32Array(), PackedVector2Array(), PackedVector2Array(), PackedInt32Array())


# --- Client --------------------------------------------------------------------

@rpc("authority", "call_remote", "reliable")
func _rx_events(tick: int, spawn_ids: PackedInt32Array, spawn_pos: PackedVector2Array,
		spawn_kind: PackedByteArray, dead: PackedInt32Array, shot_turret: PackedInt32Array, shot_pos: PackedVector2Array,
		shot_vel: PackedVector2Array, shot_life: PackedInt32Array) -> void:
	for k in spawn_ids.size():
		var id := spawn_ids[k]
		if _bear_index.has(id):
			continue
		_bear_index[id] = bear_ids.size()
		_add_bear(id, spawn_pos[k], spawn_kind[k])
		_bear_sample.append(spawn_pos[k])
		_bear_sample_tick.append(tick)
		_bear_vel.append(Vector2.ZERO)
	for id in dead:
		var i: int = _bear_index.get(id, -1)
		if i >= 0:
			_remove_bear(i)
	for k in shot_turret.size():
		_add_bullet(shot_pos[k], shot_vel[k], shot_life[k], 1)
		var turret := Game.sync.objects.get(shot_turret[k]) as Turret if Game.sync else null
		if turret:
			turret.face(shot_vel[k].x)


@rpc("authority", "call_remote", "unreliable")
func _rx_positions(tick: int, ids: PackedInt32Array, packed: PackedByteArray) -> void:
	for k in ids.size():
		var i: int = _bear_index.get(ids[k], -1)
		if i < 0 or tick <= _bear_sample_tick[i]:
			continue
		var pos := Vector2(packed.decode_u16(k * 4), packed.decode_u16(k * 4 + 2)) / 2.0
		var dt := tick - _bear_sample_tick[i]
		if dt <= MAX_EXTRAPOLATION:
			_bear_vel[i] = ((pos - _bear_sample[i]) / dt).limit_length(MAX_SPEED)
		_bear_sample[i] = pos
		_bear_sample_tick[i] = tick


func _client_tick() -> void:
	# Where each bear should be "now" (the newest server tick we could have
	# heard about), from its last sample and velocity.
	var now := Game.sync.server_now() if Game.sync else 0
	for i in bear_ids.size():
		var ahead := clampi(now - _bear_sample_tick[i], 0, MAX_EXTRAPOLATION)
		var target := _bear_sample[i] + _bear_vel[i] * ahead
		var pos := bear_pos[i]
		if pos.distance_squared_to(target) > CLIENT_SNAP_DISTANCE * CLIENT_SNAP_DISTANCE:
			bear_pos[i] = target
			_bear_prev[i] = target
		else:
			bear_pos[i] = pos.lerp(target, CLIENT_SMOOTHING)
	_build_grid()
	_update_bullets(false)


# --- Shared --------------------------------------------------------------------

func _add_bullet(at: Vector2, vel: Vector2, life: int, power: float) -> void:
	bullet_pos.append(at)
	_bullet_prev.append(at)
	_bullet_vel.append(vel)
	_bullet_life.append(life)
	_bullet_power.append(power)


func _update_bullets(deal_damage: bool) -> void:
	var room := Rect2(-ROOM_MARGIN, -ROOM_MARGIN, Game.ROOM_SIZE.x + ROOM_MARGIN * 2, Game.ROOM_SIZE.y + ROOM_MARGIN * 2)
	var i := 0
	while i < bullet_pos.size():
		var pos := bullet_pos[i] + _bullet_vel[i]
		bullet_pos[i] = pos
		_bullet_life[i] -= 1
		var hit := _first_bear_in(Rect2(pos + _bullet_mask.position, _bullet_mask.size))
		if hit >= 0:
			if deal_damage:
				bear_hp[hit] -= BULLET_DAMAGE * _bullet_power[i]
		if hit >= 0 or _bullet_life[i] <= 0 or not room.has_point(pos):
			_remove_bullet(i)
		else:
			i += 1


func _remove_bullet(i: int) -> void:
	var last := bullet_pos.size() - 1
	bullet_pos[i] = bullet_pos[last]
	_bullet_prev[i] = _bullet_prev[last]
	_bullet_vel[i] = _bullet_vel[last]
	_bullet_life[i] = _bullet_life[last]
	_bullet_power[i] = _bullet_power[last]
	bullet_pos.resize(last)
	_bullet_prev.resize(last)
	_bullet_vel.resize(last)
	_bullet_life.resize(last)
	_bullet_power.resize(last)


## Swap-removes bear i (the grid is stale afterwards until rebuilt).
func _remove_bear(i: int) -> void:
	var last := bear_ids.size() - 1
	if not Game.authority:
		_bear_index.erase(bear_ids[i])
		if i != last:
			_bear_index[bear_ids[last]] = i
		_bear_sample[i] = _bear_sample[last]
		_bear_sample_tick[i] = _bear_sample_tick[last]
		_bear_vel[i] = _bear_vel[last]
		_bear_sample.resize(last)
		_bear_sample_tick.resize(last)
		_bear_vel.resize(last)
	else:
		bear_hp[i] = bear_hp[last]
		bear_hp.resize(last)
	bear_ids[i] = bear_ids[last]
	bear_pos[i] = bear_pos[last]
	_bear_prev[i] = _bear_prev[last]
	bear_kind[i] = bear_kind[last]
	bear_kind.resize(last)
	bear_ids.resize(last)
	bear_pos.resize(last)
	_bear_prev.resize(last)


func _build_grid() -> void:
	var n := bear_pos.size()
	_cell_start.fill(0)
	_cell_items.resize(n)
	var cells := PackedInt32Array()
	cells.resize(n)
	for i in n:
		var c := _cell_of(bear_pos[i])
		cells[i] = c
		_cell_start[c + 1] += 1
	for c in range(1, _cell_start.size()):
		_cell_start[c] += _cell_start[c - 1]
	var cursor := _cell_start.duplicate()
	for i in n:
		var c := cells[i]
		_cell_items[cursor[c]] = i
		cursor[c] += 1


func _cell_of(pos: Vector2) -> int:
	var cx := clampi(int(pos.x) / CELL, 0, GRID_W - 1)
	var cy := clampi(int(pos.y) / CELL, 0, GRID_H - 1)
	return cy * GRID_W + cx


## Indices of bears whose collision box overlaps `rect`.
func _bears_in(rect: Rect2) -> PackedInt32Array:
	var out := PackedInt32Array()
	if bear_pos.is_empty():
		return out
	# Widen by a bear's size so bears whose box pokes into a cell are found.
	var x0 := clampi(int(rect.position.x - _bear_mask.end.x) / CELL, 0, GRID_W - 1)
	var x1 := clampi(int(rect.end.x - _bear_mask.position.x) / CELL, 0, GRID_W - 1)
	var y0 := clampi(int(rect.position.y - _bear_mask.end.y) / CELL, 0, GRID_H - 1)
	var y1 := clampi(int(rect.end.y - _bear_mask.position.y) / CELL, 0, GRID_H - 1)
	var size := _bear_mask.size
	var offset := _bear_mask.position
	for cy in range(y0, y1 + 1):
		var row := cy * GRID_W
		for c in range(row + x0, row + x1 + 1):
			for k in range(_cell_start[c], _cell_start[c + 1]):
				var i := _cell_items[k]
				if rect.intersects(Rect2(bear_pos[i] + offset, size)):
					out.append(i)
	return out


## The first live bear overlapping `rect`, or -1.
func _first_bear_in(rect: Rect2) -> int:
	if bear_pos.is_empty():
		return -1
	var x0 := clampi(int(rect.position.x - _bear_mask.end.x) / CELL, 0, GRID_W - 1)
	var x1 := clampi(int(rect.end.x - _bear_mask.position.x) / CELL, 0, GRID_W - 1)
	var y0 := clampi(int(rect.position.y - _bear_mask.end.y) / CELL, 0, GRID_H - 1)
	var y1 := clampi(int(rect.end.y - _bear_mask.position.y) / CELL, 0, GRID_H - 1)
	var size := _bear_mask.size
	var offset := _bear_mask.position
	var check_hp := Game.authority
	for cy in range(y0, y1 + 1):
		var row := cy * GRID_W
		for c in range(row + x0, row + x1 + 1):
			for k in range(_cell_start[c], _cell_start[c + 1]):
				var i := _cell_items[k]
				if (not check_hp or bear_hp[i] > 0) and rect.intersects(Rect2(bear_pos[i] + offset, size)):
					return i
	return -1


static func _world_rect(obj: GameObject) -> Rect2:
	var mask: Rect2 = GameSprite.info(obj.sprite_index).mask
	return Rect2(obj.position + mask.position, mask.size)


# --- Drawing -------------------------------------------------------------------

## Draws all bears (or all bullets) on screen in one node, blended between
## physics ticks like the rest of the game.
class _Drawer extends Node2D:
	var _swarm: Swarm
	var _bears: bool
	var _texs: Array[Texture2D] = []
	var _origins: Array[Vector2] = []

	func _init(swarm: Swarm, bears: bool) -> void:
		_swarm = swarm
		_bears = bears
		for sprite in (SPRITES if bears else [BULLET_SPRITE]):
			_texs.append(GameSprite.texture_for(sprite))
			_origins.append(GameSprite.info(sprite).origin)
		name = "Bears" if bears else "Bullets"
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var cur := _swarm.bear_pos if _bears else _swarm.bullet_pos
		var prev := _swarm._bear_prev if _bears else _swarm._bullet_prev
		var n := mini(cur.size(), prev.size())
		if n == 0:
			return
		var f := Engine.get_physics_interpolation_fraction()
		var view := get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()
		view = view.grow(128)
		var kinds := _swarm.bear_kind if _bears else PackedByteArray()
		var tex := _texs[0]
		var origin := _origins[0]
		for i in n:
			var pos := prev[i].lerp(cur[i], f)
			if view.has_point(pos):
				if _bears:
					var k := kinds[i]
					draw_texture(_texs[k], (pos - _origins[k]).round())
				else:
					draw_texture(tex, (pos - origin).round())
