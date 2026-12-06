class_name WorldGen
extends Node
## Builds the world from a seed when the game scene loads.
##
## The map is split into biomes (big organic patches from cellular noise),
## modelled on the original hand-made map:
## - meadow: a light mix of everything (like the west and middle);
## - forest: thick with trees and mushrooms, poison ones too, no rocks
##   (like the east);
## - rocky: lots of boulders and only a few trees;
## - berry patch: lots of berry bushes, a few poisonous.
## The crash site sits in a cleared meadow in the middle of the world.
##
## The host generates the layout and sends it to players who join (so every
## machine gets exactly the same objects in the same order, which the
## network ids rely on). Layout: 5 bytes per object (type, x, y).

enum Type { TREE, SAPLING, BOULDER, BERRY, BERRY_POISON, MUSHROOM, MUSHROOM_POISON, PLANE }
enum Biome { MEADOW, FOREST, ROCKY, BERRIES }

const SCENES: Array[PackedScene] = [
	preload("res://objects/tree.tscn"),
	preload("res://objects/tree_mini.tscn"),
	preload("res://objects/boulder.tscn"),
	preload("res://objects/berry_bush.tscn"),
	preload("res://objects/berry_bush_poison.tscn"),
	preload("res://objects/mushroom.tscn"),
	preload("res://objects/mushroom_poison.tscn"),
	preload("res://objects/plane.tscn"),
]

## The world is scattered on a grid of STEP-sized cells, at most one object
## per cell, placed randomly inside it.
const STEP := 80
## Per biome: chance per cell of each object type.
const TABLES := {
	Biome.MEADOW: [[Type.TREE, 0.05], [Type.SAPLING, 0.03], [Type.BERRY, 0.025], [Type.BOULDER, 0.025],
		[Type.MUSHROOM, 0.01], [Type.BERRY_POISON, 0.005], [Type.MUSHROOM_POISON, 0.002]],
	Biome.FOREST: [[Type.TREE, 0.42], [Type.SAPLING, 0.05], [Type.MUSHROOM, 0.03],
		[Type.MUSHROOM_POISON, 0.025], [Type.BERRY_POISON, 0.015], [Type.BERRY, 0.005]],
	Biome.ROCKY: [[Type.BOULDER, 0.2], [Type.TREE, 0.015], [Type.SAPLING, 0.02], [Type.MUSHROOM, 0.004]],
	Biome.BERRIES: [[Type.BERRY, 0.3], [Type.BERRY_POISON, 0.04], [Type.TREE, 0.025], [Type.SAPLING, 0.02]],
}
## Biome by noise value (0..1): each applies below its cutoff. The noise
## isn't spread evenly, so these were measured to give roughly 40% meadow,
## 30% forest, 17% rocky and 13% berry patches.
const BIOME_CUTOFFS: Array = [[Biome.MEADOW, 0.456], [Biome.FOREST, 0.615], [Biome.ROCKY, 0.715], [Biome.BERRIES, 2.0]]
const BIOME_SIZE := 3200.0
## Around the crash site: always meadow, and nothing within CLEAR_RADIUS.
const HOME_RADIUS := 1200.0
const CLEAR_RADIUS := 320.0
const PLANE_OFFSET := Vector2(0, -256)


## Seed typed by the player: a number is used as is, other text is hashed,
## and an empty box gives a random seed.
static func parse_seed(text: String) -> int:
	text = text.strip_edges()
	if text == "":
		return randi() % 1_000_000_000
	if text.is_valid_int():
		return int(text)
	return hash(text) % 1_000_000_000


static func generate(world_seed: int) -> PackedByteArray:
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed
	var biomes := FastNoiseLite.new()
	biomes.seed = world_seed
	biomes.noise_type = FastNoiseLite.TYPE_CELLULAR
	biomes.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
	biomes.frequency = 1.0 / BIOME_SIZE
	biomes.domain_warp_enabled = true
	biomes.domain_warp_amplitude = 700.0
	biomes.domain_warp_frequency = 1.0 / 2000.0

	var spawn := Game.PLAYER_SPAWN
	var plane := spawn + PLANE_OFFSET
	var entries: Array[Vector3i] = [Vector3i(Type.PLANE, int(plane.x), int(plane.y))]
	var cols := int(Game.ROOM_SIZE.x) / STEP
	var rows := int(Game.ROOM_SIZE.y) / STEP
	for cy in rows:
		for cx in cols:
			var pos := Vector2(cx * STEP + rng.randf_range(8, STEP - 8), cy * STEP + rng.randf_range(8, STEP - 8))
			var roll := rng.randf()
			var home := pos.distance_to(spawn)
			if home < CLEAR_RADIUS or pos.distance_to(plane) < CLEAR_RADIUS:
				continue
			var biome := Biome.MEADOW if home < HOME_RADIUS else _biome_at(biomes, pos)
			for entry: Array in TABLES[biome]:
				roll -= entry[1]
				if roll < 0.0:
					entries.append(Vector3i(entry[0], int(pos.x), int(pos.y)))
					break
	# Lower objects are added later, so they're drawn in front.
	entries.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return a.z < b.z or (a.z == b.z and a.y < b.y))
	var data := PackedByteArray()
	data.resize(entries.size() * 5)
	for i in entries.size():
		var e := entries[i]
		data[i * 5] = e.x
		data.encode_u16(i * 5 + 1, e.y)
		data.encode_u16(i * 5 + 3, e.z)
	return data


static func _biome_at(noise: FastNoiseLite, pos: Vector2) -> Biome:
	var u := (noise.get_noise_2dv(pos) + 1.0) * 0.5
	for cutoff: Array in BIOME_CUTOFFS:
		if u < cutoff[1]:
			return cutoff[0]
	return Biome.MEADOW


func _ready() -> void:
	if Game.authority:
		Game.world_data = generate(Game.world_seed)
	var main := get_parent()
	var layer := main.get_node(NodePath("Instances_1"))
	var data := Game.world_data
	for i in data.size() / 5:
		var inst := SCENES[data[i * 5]].instantiate() as Node2D
		inst.position = Vector2(data.decode_u16(i * 5 + 1), data.decode_u16(i * 5 + 3))
		layer.add_child(inst)
	var grass := main.get_node(^"Background/Grass") as Sprite2D
	grass.position = Vector2.ZERO
	grass.region_rect = Rect2(Vector2.ZERO, Game.ROOM_SIZE)
	if Game.authority:
		Net.world_ready()
