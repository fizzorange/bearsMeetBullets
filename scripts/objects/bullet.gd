extends GMObject
## obj_bullet: flies at the nearest bear; disappears after 1000 steps.


func _create() -> void:
	add_to_group("bullet")
	collision_layer = LAYER_BULLET
	alarm[0] = 1000
	var bear := GM.instance_nearest(position, "bear")
	if bear:
		direction = GM.point_direction(position, bear.position)
	speed = 4


func _alarm(index: int) -> void:
	if index == 0:
		destroy()
