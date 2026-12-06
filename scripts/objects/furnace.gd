extends GMObject
## obj_furnace: stand in it and hold E to smelt 3 rock into 1 metal.

var furnacetime := 0


func _create() -> void:
	collision_layer = LAYER_ITEM


func _alarm(index: int) -> void:
	if index == 0:
		sprite_index = "spr_furnace"
		GM.player.metal += 1
		furnacetime = 0


func on_player(p: GMObject) -> void:
	if Input.is_action_pressed("build_place") and furnacetime == 0 and p.rock >= 3:
		furnacetime = 1
		p.rock -= 3
		sprite_index = "spr_furnace_fire"
		if alarm[0] < 0:
			alarm[0] = 300
