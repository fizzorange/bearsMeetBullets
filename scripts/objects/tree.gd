class_name ChoppableTree
extends GameObject
## Chop it with an axe for 2 wood; it grows back after 20000 ticks.

const REGROW_TIME := 20000
const WOOD := 2
const SPR_FULL := "spr_tree"
const SPR_STUMP := "spr_tree_cutdown"


func _create() -> void:
	collision_layer = Collision.ITEM


func _alarm(_index: int) -> void:
	sprite_index = SPR_FULL


func _step() -> void:
	if sprite_index == SPR_STUMP and alarms[0] < 0:
		alarms[0] = REGROW_TIME


func touched_by_player(p: Player) -> void:
	if not p.has_axe:
		return
	if sprite_index == SPR_FULL:
		p.wood += WOOD
	sprite_index = SPR_STUMP
