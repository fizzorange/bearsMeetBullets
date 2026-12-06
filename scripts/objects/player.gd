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

const SPR_IDLE := "spr_player"
const SPR_RUN_LEFT := "spr_player_run_left"
const SPR_RUN_RIGHT := "spr_player_run_right"
const SPR_DEAD := "spr_player_dead"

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


func _create() -> void:
	Game.player = self
	collision_layer = Collision.PLAYER
	collision_mask = Collision.CAMPFIRE | Collision.ITEM
	monitoring = true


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
	var left := Input.is_action_pressed(&"move_left")
	var right := Input.is_action_pressed(&"move_right")
	var down := Input.is_action_pressed(&"move_down")
	var up := Input.is_action_pressed(&"move_up")
	var any_key := left or right or down or up
	var next_sprite := sprite_index

	if not frozen:
		# Every held key moves the player by the full walk speed on its own, so
		# going diagonally is faster than going straight (original behaviour,
		# kept on purpose). While tripping, each key moves along a different
		# axis instead. Keys are handled in the original's order: A, D, S, W.
		if left:
			_walk(Vector2(-walk_speed, 0), Vector2(0, walk_speed))
			next_sprite = SPR_RUN_LEFT
		if right:
			_walk(Vector2(walk_speed, 0), Vector2(0, -walk_speed))
			next_sprite = SPR_RUN_RIGHT
		if down:
			_walk(Vector2(0, walk_speed), Vector2(-walk_speed, 0))
			if not left:
				next_sprite = SPR_RUN_RIGHT
		if up:
			_walk(Vector2(0, -walk_speed), Vector2(walk_speed, 0))
			if not right:
				next_sprite = SPR_RUN_LEFT

	if Input.is_action_just_pressed(&"wake"):
		sleeping = false
		frozen = false

	hunger = clampf(hunger, 0, max_hunger)
	hp = clampf(hp, 0, max_hp)
	if hunger == 0:
		hp -= STARVE_DAMAGE
	if hp > 0:
		hunger -= HUNGER_DRAIN
	if not any_key:
		next_sprite = SPR_IDLE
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
		other.touched_by_player(self)
