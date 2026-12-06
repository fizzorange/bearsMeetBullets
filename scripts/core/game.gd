extends Node
## Autoload "Game": references to the one-of-a-kind objects (player, game
## control, build cursor) and the helpers objects use to find and create
## each other.

const ROOM_SIZE := Vector2(4800, 2700)

## Draw layers in scenes/main.tscn that objects get created on at runtime.
const LAYER_BUILDING := &"building"
const LAYER_MONSTER := &"monster"
const LAYER_BULLET := &"bullet"

var player: Player
var control: GameControl
var builder: Builder


## Instances `scene` at `at` on one of the main scene's draw layers.
func spawn(scene: PackedScene, at: Vector2, layer: StringName) -> GameObject:
	var inst := scene.instantiate() as GameObject
	inst.position = at
	get_tree().current_scene.get_node(NodePath(layer)).add_child(inst)
	return inst


## The live object in `group` closest to `from`, or null if there is none.
func nearest(group: StringName, from: Vector2) -> GameObject:
	var best: GameObject = null
	var best_dist := INF
	for node: GameObject in get_tree().get_nodes_in_group(group):
		if node.destroyed:
			continue
		var dist := from.distance_squared_to(node.position)
		if dist < best_dist:
			best_dist = dist
			best = node
	return best


## Angle from `from` to `to` in degrees, GameMaker style (0 = right, 90 = up).
static func point_direction(from: Vector2, to: Vector2) -> float:
	var d := to - from
	return rad_to_deg(atan2(-d.y, d.x))
