class_name GameObject
extends Area2D
## Base for every in-world object.
##
## On the server (or offline), each physics tick runs the original GameMaker
## event order: alarms -> step -> motion -> collisions -> sprite animation.
## Subclasses only fill in the hooks below and never override
## _physics_process themselves.
##
## On multiplayer clients objects run no game logic: the server sends spawns,
## removals, sprite changes and positions (see WorldSync). Clients still move
## objects that fly in a straight line (bullets) and play animations locally.
##
## The collision shape always matches the current sprite's collision mask.

enum Collision { PLAYER = 1, BEAR = 2, BULLET = 4, CAMPFIRE = 8, ITEM = 16 }

const NO_ALARM := -1

@export var start_sprite := ""

## Countdown timers in ticks. When one reaches 0, _alarm(index) runs.
var alarms: Array[int] = [NO_ALARM, NO_ALARM]
## Pixels moved per tick in `direction`.
var speed := 0.0
## Degrees, GameMaker style: 0 = right, 90 = up.
var direction := 0.0
## Set as soon as the object is removed, so nothing interacts with it again
## during the rest of the tick (queue_free only takes effect afterwards).
var destroyed := false
var sprite: GameSprite
## Network id shared by server and clients (0 = not networked).
var net_id := 0
## The server streams this object's position every tick (things that steer).
var synced_position := false

var sprite_index: String:
	get:
		return sprite.sprite_index
	set(value):
		if value != sprite.sprite_index:
			sprite.sprite_index = value
			_update_collision_shape()
			if net_id != 0 and Game.sync:
				Game.sync.on_sprite_changed(self)

var _shape: CollisionShape2D


func _ready() -> void:
	monitoring = false
	collision_layer = 0
	collision_mask = 0
	sprite = GameSprite.new()
	add_child(sprite)
	_shape = CollisionShape2D.new()
	_shape.shape = RectangleShape2D.new()
	add_child(_shape)
	sprite.sprite_index = start_sprite
	_update_collision_shape()
	_create()
	if not Game.authority:
		# Clients don't detect collisions; the server does all of that.
		monitoring = false
	# Objects that never change can skip the per-tick update entirely.
	set_physics_process(not _is_static())


func _physics_process(_delta: float) -> void:
	if destroyed:
		return
	if not Game.authority:
		if speed != 0.0 and not synced_position:
			_move()
		sprite.advance()
		return
	for i in alarms.size():
		if alarms[i] > 0:
			alarms[i] -= 1
			if alarms[i] == 0:
				alarms[i] = NO_ALARM
				_alarm(i)
	_step()
	if destroyed:
		return
	if speed != 0.0:
		_move()
	_collide()
	sprite.advance()


func _move() -> void:
	var rad := deg_to_rad(direction)
	position += Vector2(cos(rad), -sin(rad)) * speed


func destroy() -> void:
	if destroyed:
		return
	destroyed = true
	if net_id != 0 and Game.sync:
		Game.sync.on_destroyed(self)
	queue_free()


## Objects overlapping this one (as of the last physics step) that are still alive.
func live_overlaps() -> Array[GameObject]:
	var out: Array[GameObject] = []
	for area in get_overlapping_areas():
		if area is GameObject and not area.destroyed:
			out.append(area)
	return out


func _update_collision_shape() -> void:
	if sprite.sprite_index == "":
		_shape.set_deferred(&"disabled", true)
		return
	var mask: Rect2 = GameSprite.info(sprite.sprite_index).mask
	(_shape.shape as RectangleShape2D).size = mask.size
	_shape.position = mask.position + mask.size / 2.0
	_shape.set_deferred(&"disabled", false)


# --- Networking hooks ---------------------------------------------------------

## Extra data a client needs to recreate this object (see apply_net_extra).
func get_net_extra() -> Dictionary:
	return {}


## Called on clients before the object enters the scene.
func apply_net_extra(_extra: Dictionary) -> void:
	pass


# --- Hooks for subclasses ---------------------------------------------------

## Runs once when the object enters the scene.
func _create() -> void:
	pass


## Return true for objects with no step logic, alarms, motion or animation.
func _is_static() -> bool:
	return false


func _alarm(_index: int) -> void:
	pass


func _step() -> void:
	pass


func _collide() -> void:
	pass


## Called by a player for each object it is touching, every tick.
func touched_by_player(_player: Player) -> void:
	pass
