class_name Bullet
extends GameObject
## Fired by turrets. Flies toward the bear nearest to where it was fired and
## disappears after 1000 ticks.

const SPEED := 4.0
const LIFETIME := 1000


func _create() -> void:
	collision_layer = Collision.BULLET
	alarms[0] = LIFETIME
	var target := Game.nearest(&"bear", position)
	if target:
		direction = Game.point_direction(position, target.position)
	speed = SPEED


func _alarm(_index: int) -> void:
	destroy()
