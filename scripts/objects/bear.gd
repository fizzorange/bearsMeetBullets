class_name Bear
extends GameObject
## Walks straight at the nearest player. Hurts a lot on contact; burned by campfires
## (wearing them down) and shot by turrets.

const SPEED := 1.0
const CONTACT_DAMAGE := 39.0
const BURN_DAMAGE := 0.5
const BULLET_DAMAGE := 0.5

var hp := 10.0


func _create() -> void:
	add_to_group(&"bear")
	collision_layer = Collision.BEAR
	collision_mask = Collision.PLAYER | Collision.BULLET | Collision.CAMPFIRE
	monitoring = true
	speed = SPEED
	synced_position = true


func _step() -> void:
	var target := Game.nearest_player(position)
	if target:
		direction = Game.point_direction(position, target.position)
	if hp <= 0:
		Game.control.kills += 1
		destroy()


func _collide() -> void:
	for other in live_overlaps():
		if other is Player:
			other.hp -= CONTACT_DAMAGE
		elif other is Campfire:
			hp -= BURN_DAMAGE
			other.wear(BURN_DAMAGE)
		elif other is Bullet:
			hp -= BULLET_DAMAGE
			other.destroy()
