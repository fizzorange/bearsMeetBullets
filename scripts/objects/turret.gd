extends GMObject
## obj_turret: its huge collision mask is its range. Every 10th step it fires
## one bullet per bear in range.

var tick := 0


func _create() -> void:
	collision_mask = LAYER_BEAR
	monitoring = true


func _step() -> void:
	if GM.player:
		direction = GM.point_direction(position, GM.player.position)
	tick += 1


func _collide() -> void:
	for other in live_overlaps():
		if other.is_in_group("bear") and tick % 10 == 0 and GM.instance_exists("bear"):
			GM.instance_create_layer(position.x, position.y, "bullet", "obj_bullet")

