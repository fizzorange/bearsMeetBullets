class_name GMObject
extends Area2D
## Base for every Bears Meet Bullets object. Mirrors a GameMaker object:
## alarms, speed/direction motion, a sprite, and a collision mask that follows
## the current sprite. Each physics tick runs: alarms -> step -> motion -> collisions.

const LAYER_PLAYER := 1
const LAYER_BEAR := 2
const LAYER_BULLET := 4
const LAYER_CAMPFIRE := 8
const LAYER_ITEM := 16

@export var start_sprite := ""

var alarm: Array[int] = [-1, -1]
var speed := 0.0
## Degrees, GameMaker style: 0 = right, 90 = up.
var direction := 0.0
var destroyed := false
var sprite: GMSprite

var sprite_index: String:
	get:
		return sprite.sprite_index
	set(value):
		sprite.sprite_index = value
		_update_mask()

var _shape: CollisionShape2D


func _ready() -> void:
	monitoring = false
	collision_layer = 0
	collision_mask = 0
	sprite = GMSprite.new()
	add_child(sprite)
	_shape = CollisionShape2D.new()
	_shape.shape = RectangleShape2D.new()
	add_child(_shape)
	sprite_index = start_sprite
	_create()


func _physics_process(_delta: float) -> void:
	if destroyed:
		return
	for i in alarm.size():
		if alarm[i] > 0:
			alarm[i] -= 1
			if alarm[i] == 0:
				alarm[i] = -1
				_alarm(i)
	_step()
	if destroyed:
		return
	if speed != 0.0:
		var rad := deg_to_rad(direction)
		position += Vector2(cos(rad), -sin(rad)) * speed
	_collide()
	sprite.advance()


## instance_destroy()
func destroy() -> void:
	if destroyed:
		return
	destroyed = true
	queue_free()


func live_overlaps() -> Array[Area2D]:
	var out: Array[Area2D] = []
	for area in get_overlapping_areas():
		if area is GMObject and not area.destroyed:
			out.append(area)
	return out


func _update_mask() -> void:
	if _shape == null:
		return
	if sprite.sprite_index == "":
		_shape.set_deferred("disabled", true)
		return
	var mask: Rect2 = GMSprite.info(sprite.sprite_index).mask
	var rect := _shape.shape as RectangleShape2D
	rect.size = mask.size
	_shape.position = mask.position + mask.size / 2.0
	_shape.set_deferred("disabled", false)


# Event hooks for subclasses.
func _create() -> void:
	pass


func _alarm(_index: int) -> void:
	pass


func _step() -> void:
	pass


func _collide() -> void:
	pass
