extends GMObject
## obj_tree: chop with an axe for 2 wood; regrows after 20000 steps.


func _create() -> void:
	collision_layer = LAYER_ITEM


func _alarm(index: int) -> void:
	if index == 0:
		sprite_index = "spr_tree"


func _step() -> void:
	if sprite_index == "spr_tree_cutdown" and alarm[0] < 0:
		alarm[0] = 20000


func on_player(p: GMObject) -> void:
	if sprite_index == "spr_tree" and p.axe == 1:
		p.wood += 2
	if p.axe == 1:
		sprite_index = "spr_tree_cutdown"
