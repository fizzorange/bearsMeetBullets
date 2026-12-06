class_name Builder
extends GameObject
## The build cursor. Follows the mouse; keys 1-7 pick a blueprint, Tab/Esc
## cancels, and E builds it if the player can afford it.

const SPR_NONE := "spr_blank"

## In hotkey order (key 1 = first entry).
const BLUEPRINTS: Array[Dictionary] = [
	{sprite = "spr_campfire", scene = preload("res://objects/campfire.tscn"), wood = 2, rock = 0, metal = 0},
	{sprite = "spr_shelter", scene = preload("res://objects/shelter.tscn"), wood = 5, rock = 0, metal = 0},
	{sprite = "spr_furnace", scene = preload("res://objects/furnace.tscn"), wood = 0, rock = 5, metal = 0},
	{sprite = "spr_pickaxe_wood", scene = preload("res://objects/pickaxe_wood.tscn"), wood = 5, rock = 0, metal = 0},
	{sprite = "spr_pickaxe", scene = preload("res://objects/pickaxe.tscn"), wood = 5, rock = 5, metal = 0},
	{sprite = "spr_axe", scene = preload("res://objects/axe.tscn"), wood = 5, rock = 5, metal = 0},
	{sprite = "spr_turret", scene = preload("res://objects/turret.tscn"), wood = 0, rock = 0, metal = 5},
]
const HOTKEYS: Array[StringName] = [&"build_1", &"build_2", &"build_3", &"build_4", &"build_5", &"build_6", &"build_7"]

## Index into BLUEPRINTS, or -1 when nothing is selected.
var selected := -1


func _create() -> void:
	Game.builder = self


func _step() -> void:
	# Builds at last tick's cursor position: the cursor moves after this.
	if Input.is_action_just_pressed(&"build_place"):
		_try_build()
	for i in HOTKEYS.size():
		if Input.is_action_just_pressed(HOTKEYS[i]):
			_select(i)
	if Input.is_action_just_pressed(&"build_cancel"):
		_select(-1)
	position = get_global_mouse_position()


func _select(index: int) -> void:
	selected = index
	sprite_index = BLUEPRINTS[index].sprite if index >= 0 else SPR_NONE


func _try_build() -> void:
	if selected < 0:
		return
	var bp := BLUEPRINTS[selected]
	var p := Game.player
	if p.wood >= bp.wood and p.rock >= bp.rock and p.metal >= bp.metal:
		Game.spawn(bp.scene, position, Game.LAYER_BUILDING)
		p.wood -= bp.wood
		p.rock -= bp.rock
		p.metal -= bp.metal
