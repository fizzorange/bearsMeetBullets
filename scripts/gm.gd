extends Node
## Global helpers standing in for GameMaker built-ins (instance_create_layer,
## instance_nearest, point_direction) and the obj_player / obj_control /
## obj_builder references the original code used.

const ROOM_SIZE := Vector2(4800, 2700)
const OBJECT_SCENES := {
	"obj_bear": "res://objects/bear.tscn",
	"obj_bullet": "res://objects/bullet.tscn",
	"obj_spawner": "res://objects/spawner.tscn",
	"obj_campfire": "res://objects/campfire.tscn",
	"obj_shelter": "res://objects/shelter.tscn",
	"obj_furnace": "res://objects/furnace.tscn",
	"obj_turret": "res://objects/turret.tscn",
	"obj_pickaxe_wood": "res://objects/pickaxe_wood.tscn",
	"obj_pickaxe": "res://objects/pickaxe.tscn",
	"obj_axe": "res://objects/axe.tscn",
}

var player: GMObject
var control: Node
var builder: GMObject

var _scenes := {}


func instance_create_layer(x: float, y: float, layer_name: String, obj: String) -> Node2D:
	if not _scenes.has(obj):
		_scenes[obj] = load(OBJECT_SCENES[obj])
	var inst: Node2D = _scenes[obj].instantiate()
	inst.position = Vector2(x, y)
	get_tree().current_scene.get_node(layer_name).add_child(inst)
	return inst


func instance_nearest(from: Vector2, group: String) -> Node2D:
	var best: Node2D = null
	var best_d := INF
	for node in get_tree().get_nodes_in_group(group):
		if node.destroyed:
			continue
		var d := from.distance_squared_to(node.position)
		if d < best_d:
			best_d = d
			best = node
	return best


func instance_exists(group: String) -> bool:
	return instance_nearest(Vector2.ZERO, group) != null


func point_direction(from: Vector2, to: Vector2) -> float:
	var d := to - from
	return rad_to_deg(atan2(-d.y, d.x))
