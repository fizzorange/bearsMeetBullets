class_name Shelter
extends GameObject
## Walk in while tired to fall asleep: you heal but can't move until you press
## Space. (The player handles the sleeping; this only swaps the sprite.)


func _create() -> void:
	collision_layer = Collision.ITEM


func _step() -> void:
	if is_instance_valid(Game.player):
		sprite_index = "spr_sleep" if Game.player.sleeping else "spr_shelter"
