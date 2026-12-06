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
## Sprite prefix per skin: idle is "<prefix>", running "<prefix>_run_left/right".
const SKINS: Array[String] = ["spr_player", "spr_player2", "spr_player3"]

const CAMERA_ZOOM := Vector2(1.51778, 1.28)

## Which machine controls this player (1 = the host).
var peer_id := 1
var skin := 0
var input := PlayerInput.new()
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


func _create() -> void:
	add_to_group(&"player")
	Game.players.append(self)
	synced_position = true
	collision_layer = Collision.PLAYER
	collision_mask = Collision.CAMPFIRE | Collision.ITEM
	monitoring = true
	var prefix := SKINS[skin % SKINS.size()]
	_spr_idle = prefix
	_spr_run_left = prefix + "_run_left"
	_spr_run_right = prefix + "_run_right"
	sprite_index = _spr_idle
	if peer_id == multiplayer.get_unique_id():
		Game.local_player = self
		var cam := Camera2D.new()
		cam.zoom = CAMERA_ZOOM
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
func respawn() -> void:
	position = Game.PLAYER_SPAWN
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


## Stats the owning client needs for its HUD.
func pack_stats() -> PackedFloat32Array:
	var flags := int(has_axe) | int(has_pickaxe) << 1 | int(has_wood_pickaxe) << 2 \
		| int(tripping) << 3 | int(is_dead) << 4 | int(sleeping) << 5
	return PackedFloat32Array([hp, max_hp, hunger, max_hunger, wood, rock, metal, flags])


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
	var left := input.left
	var right := input.right
	var down := input.down
	var up := input.up
	var any_key := left or right or down or up
	var next_sprite := sprite_index

	if not frozen:
		# Every held key moves the player by the full walk speed on its own, so
		# going diagonally is faster than going straight (original behaviour,
		# kept on purpose). While tripping, each key moves along a different
		# axis instead. Keys are handled in the original's order: A, D, S, W.
		if left:
			_walk(Vector2(-walk_speed, 0), Vector2(0, walk_speed))
			next_sprite = _spr_run_left
		if right:
			_walk(Vector2(walk_speed, 0), Vector2(0, -walk_speed))
			next_sprite = _spr_run_right
		if down:
			_walk(Vector2(0, walk_speed), Vector2(-walk_speed, 0))
			if not left:
				next_sprite = _spr_run_right
		if up:
			_walk(Vector2(0, -walk_speed), Vector2(walk_speed, 0))
			if not right:
				next_sprite = _spr_run_left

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
	if not any_key:
		next_sprite = _spr_idle
	if hp <= 0:
		is_dead = true
		next_sprite = SPR_DEAD
	sprite_index = next_sprite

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


func _walk(normal: Vector2, tripped: Vector2) -> void:
	position += tripped if tripping else normal


func _collide() -> void:
	for other in live_overlaps():
		if other is Campfire:
			hp -= CAMPFIRE_DAMAGE
		if other is Shelter and tired:
			sleeping = true
			tired = false
			shelter = other
		other.touched_by_player(self)
