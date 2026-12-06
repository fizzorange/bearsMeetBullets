class_name Corpse
extends GameObject
## A dead player's body, left where they died when they respawn.

var skin := 0


func _create() -> void:
	if skin >= Player.SKINS.size():
		var mat := ShaderMaterial.new()
		mat.shader = Player.GREY_SHADER
		mat.set_shader_parameter(&"shade", Player.GREY_SHADES[(skin - Player.SKINS.size()) % Player.GREY_SHADES.size()])
		sprite.material = mat


func _is_static() -> bool:
	return true


func get_net_extra() -> Dictionary:
	return {skin = skin}


func apply_net_extra(extra: Dictionary) -> void:
	skin = extra.get("skin", 0)
