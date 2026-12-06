extends GMObject
## obj_bear: walks straight at you. Hurts a lot on contact.

var hp := 10.0


func _create() -> void:
	add_to_group("bear")
	collision_layer = LAYER_BEAR
	collision_mask = LAYER_PLAYER | LAYER_BULLET | LAYER_CAMPFIRE
	monitoring = true
	speed = 1


func _step() -> void:
	if GM.player:
		direction = GM.point_direction(position, GM.player.position)
	if hp <= 0:
		GM.control.kills += 1
		destroy()


func _collide() -> void:
	for other in live_overlaps():
		if other == GM.player:
			other.hp -= 39
		elif other.is_in_group("campfire"):
			hp -= 0.5
			other.durability -= 0.5
			if other.durability <= 0:
				other.destroy()
		elif other.is_in_group("bullet"):
			hp -= 0.5
			other.destroy()
