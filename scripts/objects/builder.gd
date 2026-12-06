class_name Builder
extends Node2D
## The local player's build cursor. Follows the mouse; keys 1-7 pick a
## blueprint, Tab/Esc cancels, and E asks the server to build it (the server
## checks the player can afford it). Only exists on machines with a local player.

const SPR_NONE := "spr_blank"

## In hotkey order (key 1 = first entry).
const BLUEPRINTS: Array[Dictionary] = [
	{sprite = "spr_campfire", scene = preload("res://objects/campfire.tscn"), wood = 2, rock = 0, metal = 0},
	{sprite = "spr_shelter", scene = preload("res://objects/shelter.tscn"), wood = 5, rock = 0, metal = 0},
	{sprite = "spr_furnace", scene = preload("res://objects/furnace.tscn"), wood = 0, rock = 5, metal = 0},
	{sprite = "spr_pickaxe_wood", scene = preload("res://objects/pickaxe_wood.tscn"), wood = 5, rock = 0, metal = 0},
	{sprite = "spr_pickaxe", scene = preload("res://objects/pickaxe.tscn"), wood = 5, rock = 0, metal = 5},
	{sprite = "spr_axe", scene = preload("res://objects/axe.tscn"), wood = 5, rock = 0, metal = 5},
	{sprite = "spr_turret", scene = preload("res://objects/turret.tscn"), wood = 0, rock = 0, metal = 5},
]
const HOTKEYS: Array[StringName] = [&"build_1", &"build_2", &"build_3", &"build_4", &"build_5", &"build_6", &"build_7"]

## Index into BLUEPRINTS, or -1 when nothing is selected.
var selected := -1
var _sprite: GameSprite


func _ready() -> void:
	Game.builder = self
	_sprite = GameSprite.new()
	add_child(_sprite)
	_sprite.sprite_index = SPR_NONE


func _exit_tree() -> void:
	if Game.builder == self:
		Game.builder = null


func _physics_process(_delta: float) -> void:
	# Builds at last tick's cursor position: the cursor moves after this.
	if Input.is_action_just_pressed(&"build_place") and selected >= 0:
		Game.control.request_action(&"build", [selected, position])
	for i in HOTKEYS.size():
		if Input.is_action_just_pressed(HOTKEYS[i]):
			_select(i)
	if Input.is_action_just_pressed(&"build_cancel"):
		_select(-1)
	position = get_global_mouse_position()
	_sprite.advance()


func _select(index: int) -> void:
	selected = index
	_sprite.sprite_index = BLUEPRINTS[index].sprite if index >= 0 else SPR_NONE


## Server side: build blueprint `index` at `at` if `p` can afford it.
static func try_build(p: Player, index: int, at: Vector2) -> void:
	if index < 0 or index >= BLUEPRINTS.size():
		return
	var bp := BLUEPRINTS[index]
	if p.wood >= bp.wood and p.rock >= bp.rock and p.metal >= bp.metal:
		Game.spawn(bp.scene, at, Game.LAYER_BUILDING)
		p.wood -= bp.wood
		p.rock -= bp.rock
		p.metal -= bp.metal
