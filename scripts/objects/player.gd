class_name Player
extends GameObject
## The player: WASD movement, hunger and health, sleeping in shelters, tools,
## and the resource inventory.

enum Tool { AXE, PICKAXE, WOOD_PICKAXE }

const ALARM_TRIP := 0
const ALARM_TIRED := 1
const TRIP_TIME := 500
const TIRED_TIME := 100

const HUNGER_DRAIN := 0.3
const STARVE_DAMAGE := 1.0
const SLEEP_HEAL := 0.5
const SLEEP_HUNGER_DRAIN := 1.0
const CAMPFIRE_DAMAGE := 2.0

const SPR_DEAD := "spr_player_dead"
const CORPSE_SCENE := preload("res://objects/corpse.tscn")
## Sprite prefix per skin: idle is "<prefix>", running "<prefix>_run_left/right".
## Skin 0 is the host (or first player), 1 the next to join, 2 the third.
## Everyone after that uses the third skin in a shade of grey.
const SKINS: Array[String] = ["spr_player", "spr_player2", "spr_player3"]
const GREY_SHADES: Array[float] = [0.9, 0.55, 1.15, 0.4, 0.75]
const GREY_SHADER := preload("res://assets/shaders/grey_skin.gdshader")

const CAMERA_ZOOM := Vector2(1.51778, 1.28)
## Server: remote players' inputs are held back this many ticks so network
## jitter doesn't make them stop and start.
const INPUT_BUFFER := 3
## Server: if more inputs than this are waiting, apply two per tick to catch up.
const INPUT_CATCH_UP := 8
## Server: drop the oldest inputs beyond this many (a client running fast).
const INPUT_QUEUE_MAX := 12
## Snap the camera instead of sliding when corrected further than this.
const TELEPORT_DISTANCE := 200.0

## Which machine controls this player (1 = the host).
var peer_id := 1
var skin := 0
## Latest input applied (keys held, E held, wake request).
var input := PlayerInput.new()
## Sequence number of the last input the server applied (sent back to the
## owner so it can replay newer inputs on top of the server's position).
var processed_seq := 0
## The shelter we fell asleep in.
var shelter: Shelter

## Pixels per tick, applied separately for each movement key held.
var walk_speed := 3.0
var hunger := 3000.0
var max_hunger := 3000.0
var hp := 1000.0
var max_hp := 1000.0
var is_dead := false
## Ate a poison mushroom: controls are scrambled and the screen goes psychedelic.
var tripping := false
var sleeping := false
## Can't move or change sprite (asleep or dead).
var frozen := false
## Can fall asleep in a shelter. Comes back 100 ticks after waking up.
var tired := true

var has_axe := false
var has_pickaxe := false
var has_wood_pickaxe := false
var wood := 0
var rock := 0
var metal := 0

var _spr_idle: String
var _spr_run_left: String
var _spr_run_right: String
## Server: inputs received but not applied yet, as (seq, bits), oldest first.
var _input_queue: Array[Vector2i] = []
var _last_received_seq := 0
var _input_buffering := true
## Owning client: inputs sent but not yet confirmed by the server.
var _unconfirmed: Array[Vector2i] = []


func _create() -> void:
	add_to_group(&"player")
	Game.players.append(self)
	synced_position = true
	collision_layer = Collision.PLAYER
	collision_mask = Collision.CAMPFIRE | Collision.ITEM
	monitoring = true
	var prefix := SKINS[mini(skin, SKINS.size() - 1)]
	_spr_idle = prefix
	_spr_run_left = prefix + "_run_left"
	_spr_run_right = prefix + "_run_right"
	if skin >= SKINS.size():
		var mat := ShaderMaterial.new()
		mat.shader = GREY_SHADER
		mat.set_shader_parameter(&"shade", GREY_SHADES[(skin - SKINS.size()) % GREY_SHADES.size()])
		sprite.material = mat
	sprite_index = _spr_idle
	if peer_id == multiplayer.get_unique_id():
		Game.local_player = self
		var cam := Camera2D.new()
		cam.zoom = CAMERA_ZOOM
		cam.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
		cam.limit_left = 0
		cam.limit_top = 0
		cam.limit_right = int(Game.ROOM_SIZE.x)
		cam.limit_bottom = int(Game.ROOM_SIZE.y)
		add_child(cam)
		cam.make_current()


func _exit_tree() -> void:
	Game.players.erase(self)
	if Game.local_player == self:
		Game.local_player = null


func get_net_extra() -> Dictionary:
	return {peer = peer_id, skin = skin}


func apply_net_extra(extra: Dictionary) -> void:
	peer_id = extra.get("peer", 1)
	skin = extra.get("skin", 0)


## Back to a fresh start at the crash site (multiplayer respawn).
## The body stays where we died.
func respawn() -> void:
	if is_dead:
		var body_skin := skin
		Game.spawn(CORPSE_SCENE, position, Game.LAYER_PLAYER, func(c: Corpse) -> void: c.skin = body_skin)
	position = Game.PLAYER_SPAWN
	reset_physics_interpolation()
	walk_speed = 3.0
	hunger = 3000.0
	max_hunger = 3000.0
	hp = 1000.0
	max_hp = 1000.0
	is_dead = false
	tripping = false
	sleeping = false
	frozen = false
	tired = true
	shelter = null
	has_axe = false
	has_pickaxe = false
	has_wood_pickaxe = false
	wood = 0
	rock = 0
	metal = 0
	alarms = [NO_ALARM, NO_ALARM]
	sprite_index = _spr_idle


# --- Input and movement -------------------------------------------------------

## Server: queue inputs from the controlling machine. `packed` holds
## (seq, bits) pairs, oldest first; ones already received are skipped.
func queue_inputs(packed: PackedInt32Array) -> void:
	for i in range(0, packed.size() - 1, 2):
		var seq := packed[i]
		if seq > _last_received_seq:
			_last_received_seq = seq
			_input_queue.append(Vector2i(seq, packed[i + 1]))
	while _input_queue.size() > INPUT_QUEUE_MAX:
		processed_seq = _input_queue.pop_front().x


## Moves for one tick of held keys. Shared by the server and the owning
## client's prediction, so both land on the same spot.
func move(bits: int) -> void:
	if frozen:
		return
	# Every held key moves the player by the full walk speed on its own, so
	# going diagonally is faster than going straight (original behaviour,
	# kept on purpose). While tripping, each key moves along a different
	# axis instead. Keys are handled in the original's order: A, D, S, W.
	if bits & PlayerInput.LEFT:
		_walk(Vector2(-walk_speed, 0), Vector2(0, walk_speed))
	if bits & PlayerInput.RIGHT:
		_walk(Vector2(walk_speed, 0), Vector2(0, -walk_speed))
	if bits & PlayerInput.DOWN:
		_walk(Vector2(0, walk_speed), Vector2(-walk_speed, 0))
	if bits & PlayerInput.UP:
		_walk(Vector2(0, -walk_speed), Vector2(walk_speed, 0))


func _walk(normal: Vector2, tripped: Vector2) -> void:
	position += tripped if tripping else normal


## The sprite to show for these held keys.
func _sprite_for(bits: int) -> String:
	if is_dead:
		return SPR_DEAD
	if bits & PlayerInput.MOVE_KEYS == 0:
		return _spr_idle
	var s := sprite_index
	if not frozen:
		var left := bits & PlayerInput.LEFT != 0
		var right := bits & PlayerInput.RIGHT != 0
		if left:
			s = _spr_run_left
		if right:
			s = _spr_run_right
		if bits & PlayerInput.DOWN and not left:
			s = _spr_run_right
		if bits & PlayerInput.UP and not right:
			s = _spr_run_left
	return s


## Owning client: move right away instead of waiting for the server.
func predict(seq: int, bits: int) -> void:
	_unconfirmed.append(Vector2i(seq, bits))
	move(bits)
	sprite_index = _sprite_for(bits)


## Owning client: take the server's position for input `ack` and replay the
## inputs it hasn't applied yet on top of it.
func reconcile(server_pos: Vector2, ack: int) -> void:
	while not _unconfirmed.is_empty() and _unconfirmed[0].x <= ack:
		_unconfirmed.pop_front()
	var before := position
	position = server_pos
	for entry in _unconfirmed:
		move(entry.y)
	if before.distance_to(position) > TELEPORT_DISTANCE:
		reset_physics_interpolation()


## Stats the owning client needs for its HUD.
func pack_stats() -> PackedFloat32Array:
	var flags := int(has_axe) | int(has_pickaxe) << 1 | int(has_wood_pickaxe) << 2 \
		| int(tripping) << 3 | int(is_dead) << 4 | int(sleeping) << 5 | int(frozen) << 6
	return PackedFloat32Array([hp, max_hp, hunger, max_hunger, wood, rock, metal, flags, walk_speed])


func unpack_stats(s: PackedFloat32Array) -> void:
	hp = s[0]
	max_hp = s[1]
	hunger = s[2]
	max_hunger = s[3]
	wood = int(s[4])
	rock = int(s[5])
	metal = int(s[6])
	var flags := int(s[7])
	has_axe = flags & 1 != 0
	has_pickaxe = flags & 2 != 0
	has_wood_pickaxe = flags & 4 != 0
	tripping = flags & 8 != 0
	is_dead = flags & 16 != 0
	sleeping = flags & 32 != 0
	frozen = flags & 64 != 0
	walk_speed = s[8]


func give_tool(tool: Tool) -> void:
	match tool:
		Tool.AXE:
			has_axe = true
		Tool.PICKAXE:
			has_pickaxe = true
		Tool.WOOD_PICKAXE:
			has_wood_pickaxe = true


func _alarm(index: int) -> void:
	match index:
		ALARM_TRIP:
			tripping = false
		ALARM_TIRED:
			tired = true


func _step() -> void:
	# Apply this tick's input (two if the client got ahead, none if its
	# input hasn't arrived yet).
	var remote := peer_id != multiplayer.get_unique_id()
	if remote and _input_buffering and _input_queue.size() >= INPUT_BUFFER:
		_input_buffering = false
	var steps := mini(_input_queue.size(), 2 if _input_queue.size() > INPUT_CATCH_UP else 1)
	if remote and _input_buffering:
		steps = 0
	elif remote and _input_queue.is_empty():
		_input_buffering = true
	for i in steps:
		var entry: Vector2i = _input_queue.pop_front()
		processed_seq = entry.x
		input.set_bits(entry.y)
		move(entry.y)

	if input.wake:
		input.wake = false
		sleeping = false
		frozen = false

	hunger = clampf(hunger, 0, max_hunger)
	hp = clampf(hp, 0, max_hp)
	if hunger == 0:
		hp -= STARVE_DAMAGE
	if hp > 0:
		hunger -= HUNGER_DRAIN
	if hp <= 0:
		is_dead = true
	sprite_index = _sprite_for(input.bits)

	if tripping and alarms[ALARM_TRIP] < 0:
		alarms[ALARM_TRIP] = TRIP_TIME
	if sleeping:
		frozen = true
		hp += SLEEP_HEAL
		hunger -= SLEEP_HUNGER_DRAIN
	if is_dead:
		frozen = true
		sleeping = false
	if not sleeping:
		shelter = null
	if not tired and alarms[ALARM_TIRED] < 0:
		alarms[ALARM_TIRED] = TIRED_TIME
	# The metal pickaxe replaces the wooden one.
	if has_pickaxe:
		has_wood_pickaxe = false


func _collide() -> void:
	for other in live_overlaps():
		if other is Campfire:
			hp -= CAMPFIRE_DAMAGE
		if other is Shelter and tired:
			sleeping = true
			tired = false
			shelter = other
		other.touched_by_player(self)
