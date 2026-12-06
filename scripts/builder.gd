extends GMObject
## obj_builder: the build cursor. Follows the mouse; keys 1-7 pick a blueprint,
## Tab/Esc cancels, E builds it if you can afford it.

# blueprint sprite -> [object, wood, rock, metal]
const BLUEPRINTS := {
	"spr_campfire": ["obj_campfire", 2, 0, 0],
	"spr_shelter": ["obj_shelter", 5, 0, 0],
	"spr_furnace": ["obj_furnace", 0, 5, 0],
	"spr_pickaxe_wood": ["obj_pickaxe_wood", 5, 0, 0],
	"spr_pickaxe": ["obj_pickaxe", 5, 5, 0],
	"spr_axe": ["obj_axe", 5, 5, 0],
	"spr_turret": ["obj_turret", 0, 0, 5],
}
const HOTKEYS := {
	"build_1": "spr_campfire",
	"build_2": "spr_shelter",
	"build_3": "spr_furnace",
	"build_4": "spr_pickaxe_wood",
	"build_5": "spr_pickaxe",
	"build_6": "spr_axe",
	"build_7": "spr_turret",
}


func _create() -> void:
	GM.builder = self


func _step() -> void:
	if Input.is_action_just_pressed("build_place"):
		_build()
	for action in HOTKEYS:
		if Input.is_action_just_pressed(action):
			sprite_index = HOTKEYS[action]
	if Input.is_action_just_pressed("build_cancel"):
		sprite_index = "spr_blank"
	position = get_global_mouse_position()


func _build() -> void:
	if not BLUEPRINTS.has(sprite_index):
		return
	var p := GM.player
	var bp: Array = BLUEPRINTS[sprite_index]
	if p.wood >= bp[1] and p.rock >= bp[2] and p.metal >= bp[3]:
		GM.instance_create_layer(position.x, position.y, "building", bp[0])
		p.wood -= bp[1]
		p.rock -= bp[2]
		p.metal -= bp[3]
