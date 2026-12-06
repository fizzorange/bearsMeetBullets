class_name Boulder
extends GameObject
## Mine it by walking into it: 5 rock with a pickaxe, 2 with a wooden one
## (both, if you somehow hold both). Comes back after 10000 ticks.

const RESPAWN_TIME := 10000
const SPR_FULL := "spr_boulder"
const SPR_GONE := "spr_blank"


func _create() -> void:
	collision_layer = Collision.ITEM


func _sleeps() -> bool:
	return true


func _alarm(_index: int) -> void:
	sprite_index = SPR_FULL


func touched_by_player(p: Player) -> void:
	if sprite_index != SPR_FULL:
		return
	var mined := false
	if p.has_pickaxe:
		p.rock += 5
		mined = true
	if p.has_wood_pickaxe:
		p.rock += 2
		mined = true
	if mined:
		sprite_index = SPR_GONE
		start_alarm(0, RESPAWN_TIME)
