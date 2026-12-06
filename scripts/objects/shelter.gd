class_name Shelter
extends GameObject
## Walk in while tired to fall asleep: you heal but can't move until you press
## Space. (The player handles the sleeping; this only swaps the sprite.)


func _create() -> void:
	collision_layer = Collision.ITEM


func _step() -> void:
	var occupied := Game.players.any(func(p: Player) -> bool: return p.sleeping and p.shelter == self)
	sprite_index = "spr_sleep" if occupied else "spr_shelter"
