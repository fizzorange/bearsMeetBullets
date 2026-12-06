extends Node
## Autoload "Game": references to the important objects of the running world
## and the helpers objects use to find and create each other.

## The generated world (see WorldGen): 4x as wide and tall as the original map.
const ROOM_SIZE := Vector2(19200, 10800)
const PLAYER_SPAWN := Vector2(9600, 5400)

## Draw layers in scenes/main.tscn that objects get created on at runtime.
const LAYER_PLAYER := &"Player"
const LAYER_BUILDING := &"building"
const LAYER_MONSTER := &"monster"
const LAYER_BULLET := &"bullet"

## Every player in the world (on clients too).
var players: Array[Player] = []
## The player this machine controls (null on a dedicated server).
var local_player: Player
var control: GameControl
var builder: Builder
var sync: WorldSync
var swarm: Swarm
## The world's seed, and its generated layout (made by the host, sent to
## everyone who joins; see WorldGen).
var world_seed := 0
var world_data := PackedByteArray()


## True when this machine runs the game logic (host, dedicated server, or
## offline). Clients only display what the server sends them.
var authority: bool:
	get:
		return multiplayer.is_server()


## Creates an object on one of the main scene's draw layers. Server only:
## clients are told about it automatically. `setup` runs before the object
## enters the scene (to set exported properties etc.).
func spawn(scene: PackedScene, at: Vector2, layer: StringName, setup := Callable()) -> GameObject:
	var inst := scene.instantiate() as GameObject
	inst.position = at
	if setup.is_valid():
		setup.call(inst)
	var id := sync.allocate_id()
	inst.name = "n%d" % id
	get_tree().current_scene.get_node(NodePath(layer)).add_child(inst)
	sync.register_spawned(inst, id, layer)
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


func nearest_player(from: Vector2) -> Player:
	return nearest(&"player", from) as Player


func player_for_peer(peer_id: int) -> Player:
	for p in players:
		if p.peer_id == peer_id and not p.destroyed:
			return p
	return null


## Angle from `from` to `to` in degrees, GameMaker style (0 = right, 90 = up).
static func point_direction(from: Vector2, to: Vector2) -> float:
	var d := to - from
	return rad_to_deg(atan2(-d.y, d.x))
