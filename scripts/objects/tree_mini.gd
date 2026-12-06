extends GMObject
## obj_tree_mini: a sapling you can pull up by hand for 1 wood.


func _create() -> void:
	collision_layer = LAYER_ITEM


func on_player(p: GMObject) -> void:
	p.wood += 1
	destroy()
