class_name Boulder
extends GameObject
## Mine it by walking into it: 5 rock with a pickaxe, 2 with a wooden one
## (both, if you somehow hold both). Comes back after 10000 ticks.

const RESPAWN_TIME := 10000
const SPR_FULL := "spr_boulder"
const SPR_GONE := "spr_blank"

var has_rock := true


func _create() -> void:
	collision_layer = Collision.ITEM


func _alarm(_index: int) -> void:
	has_rock = true


func _step() -> void:
	if has_rock:
		sprite_index = SPR_FULL
	else:
		sprite_index = SPR_GONE
		if alarms[0] < 0:
			alarms[0] = RESPAWN_TIME


func touched_by_player(p: Player) -> void:
	# Checks the sprite, not has_rock: it only updates on the boulder's next step.
	if sprite_index != SPR_FULL:
		return
	if p.has_pickaxe:
		p.rock += 5
		has_rock = false
	if p.has_wood_pickaxe:
		p.rock += 2
		has_rock = false
