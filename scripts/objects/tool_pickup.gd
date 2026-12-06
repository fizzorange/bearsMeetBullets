class_name ToolPickup
extends GameObject
## A built tool lying on the ground; walk over it to pick it up.

@export var tool: Player.Tool = Player.Tool.AXE


func _create() -> void:
	collision_layer = Collision.ITEM


func _is_static() -> bool:
	return true


func touched_by_player(p: Player) -> void:
	p.give_tool(tool)
	destroy()
