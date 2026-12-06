class_name MetalBar
extends GameObject
## A freshly smelted metal bar lying by a furnace. Anyone can pick it up.


func _create() -> void:
	collision_layer = Collision.ITEM


func _is_static() -> bool:
	return true


func touched_by_player(p: Player) -> void:
	p.metal += 1
	destroy()
