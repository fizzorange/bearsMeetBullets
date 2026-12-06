class_name Spawner
extends GameObject
## Invisible. 5000 ticks after it appears it starts sending a bear from the
## east edge every 2000 ticks. The first time it fires it creates another
## spawner, so the bear rate keeps climbing. Once the world is ESCALATE_AFTER
## ticks old, every spawner copies itself each time it fires, so the bears
## grow exponentially (like the game originally did).

const FIRST_DELAY := 5000
const INTERVAL := 2000
## 5 minutes at 60 ticks per second.
const ESCALATE_AFTER := 18000
const MAX_SPAWNERS := 512

static var count := 0

var times_fired := 0


func _create() -> void:
	count += 1
	alarms[0] = FIRST_DELAY


func _exit_tree() -> void:
	count -= 1


func _alarm(_index: int) -> void:
	Game.swarm.spawn_bear(Vector2(Game.ROOM_SIZE.x, randi_range(0, int(Game.ROOM_SIZE.y))))
	times_fired += 1
	var escalating := Game.sync and Game.sync.tick >= ESCALATE_AFTER
	if (times_fired == 1 or escalating) and count < MAX_SPAWNERS:
		# This scene can't preload itself, so load it by path.
		Game.spawn(load(scene_file_path), position, Game.LAYER_MONSTER)
	alarms[0] = INTERVAL
