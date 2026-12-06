extends GMObject
## obj_spawner: invisible. After 5000 steps it starts sending a bear from the
## east edge every 2000 steps, and the first time it fires it also creates
## another spawner, so the bear rate keeps climbing.

var easy := 3000
var toomuch := 0


func _create() -> void:
	alarm[0] = 5000


func _alarm(index: int) -> void:
	if index != 0:
		return
	GM.instance_create_layer(randi_range(4800, 4800), randi_range(0, 2700), "monster", "obj_bear")
	toomuch += 1
	if toomuch < 2:
		GM.instance_create_layer(position.x, position.y, "monster", "obj_spawner")
	alarm[0] = 2000
