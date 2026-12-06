extends AudioStreamPlayer
## Plays the death theme (looping) while the local player is dead.


func _ready() -> void:
	var ogg := stream as AudioStreamOggVorbis
	if ogg:
		ogg.loop = true


func _process(_delta: float) -> void:
	var p := Game.local_player
	var dead := is_instance_valid(p) and p.is_dead
	if dead and not playing:
		play()
	elif not dead and playing:
		stop()
