extends GMObject
## obj_shelter: walk in while tired to sleep (heals, but you can't move;
## press Space to wake up).


func _create() -> void:
	add_to_group("shelter")
	collision_layer = LAYER_ITEM


func _step() -> void:
	if GM.player == null:
		return
	if GM.player.sleep == 0:
		sprite_index = "spr_shelter"
	if GM.player.sleep == 1:
		sprite_index = "spr_sleep"
