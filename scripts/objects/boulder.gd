extends GMObject
## obj_boulder: mine with a pickaxe (5 rock) or wooden pickaxe (2 rock);
## it comes back after 10000 steps.

var rock := 1


func _create() -> void:
	collision_layer = LAYER_ITEM


func _alarm(_index: int) -> void:
	rock = 1


func _step() -> void:
	if rock == 0:
		sprite_index = "spr_blank"
		if alarm[0] < 0:
			alarm[0] = 10000
	if rock == 1:
		sprite_index = "spr_boulder"


func on_player(p: GMObject) -> void:
	if sprite_index == "spr_boulder":
		if p.pickaxe == 1:
			p.rock += 5
		if p.pickaxe == 1:
			rock = 0
	if sprite_index == "spr_boulder":
		if p.pickaxe_wood == 1:
			p.rock += 2
		if p.pickaxe_wood == 1:
			rock = 0
