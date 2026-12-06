class_name Spawner
extends GameObject
## Invisible. 5000 ticks after it appears it starts sending a bear from the
## east edge every 2000 ticks. The first time it fires it also creates another
## spawner, so the bear rate keeps climbing.

const BEAR_SCENE := preload("res://objects/bear.tscn")
const FIRST_DELAY := 5000
const INTERVAL := 2000

var times_fired := 0


func _create() -> void:
	alarms[0] = FIRST_DELAY


func _alarm(_index: int) -> void:
	var at := Vector2(Game.ROOM_SIZE.x, randi_range(0, int(Game.ROOM_SIZE.y)))
	Game.spawn(BEAR_SCENE, at, Game.LAYER_MONSTER)
	times_fired += 1
	if times_fired == 1:
		# This scene can't preload itself, so load it by path.
		Game.spawn(load(scene_file_path), position, Game.LAYER_MONSTER)
	alarms[0] = INTERVAL
