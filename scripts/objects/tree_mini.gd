class_name Sapling
extends GameObject
## A sapling you can pull up by hand for 1 wood.


func _create() -> void:
	collision_layer = Collision.ITEM


func _is_static() -> bool:
	return true


func touched_by_player(p: Player) -> void:
	p.wood += 1
	destroy()
