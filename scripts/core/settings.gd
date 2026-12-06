extends Node
## Autoload "Settings": player preferences, saved to user://settings.cfg.
## For now just the volume of each audio bus (Master, Music, SFX).

const PATH := "user://settings.cfg"
const BUSES: Array[StringName] = [&"Master", &"Music", &"SFX"]

## Linear volume 0..1 per bus.
var volumes := {&"Master": 1.0, &"Music": 0.2, &"SFX": 1.0}
## Last server joined, pre-filled on the Join screen.
var last_address := ""
var last_port := 7777


func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		for bus in BUSES:
			volumes[bus] = clampf(cfg.get_value("audio", bus, volumes[bus]), 0.0, 1.0)
		last_address = cfg.get_value("net", "last_address", last_address)
		last_port = cfg.get_value("net", "last_port", last_port)
	for bus in BUSES:
		_apply(bus)


func get_volume(bus: StringName) -> float:
	return volumes[bus]


func set_volume(bus: StringName, value: float) -> void:
	volumes[bus] = clampf(value, 0.0, 1.0)
	_apply(bus)
	save()


func save() -> void:
	var cfg := ConfigFile.new()
	for bus in BUSES:
		cfg.set_value("audio", bus, volumes[bus])
	cfg.set_value("net", "last_address", last_address)
	cfg.set_value("net", "last_port", last_port)
	cfg.save(PATH)


func _apply(bus: StringName) -> void:
	var idx := AudioServer.get_bus_index(bus)
	if idx < 0:
		return
	var v: float = volumes[bus]
	AudioServer.set_bus_mute(idx, v <= 0.0)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(v, 0.0001)))
