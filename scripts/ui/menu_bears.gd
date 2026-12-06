extends Control
## Main menu background: every 15 seconds another bear wanders in from the
## edge of the screen, then strolls around on screen, stopping now and then.
## Leave the menu open long enough and the field fills up with bears.
##
## Easter egg: pressing B (not while typing in a text box) switches to a new
## bear every half second; pressing it again switches back.

const SPAWN_INTERVAL := 15.0
const FAST_SPAWN_INTERVAL := 0.5
const SPEED := 60.0  # px per second, like in-game bears (1 px per tick)
const PAUSE_MIN := 0.8
const PAUSE_MAX := 3.5
## Bears keep their feet within this margin of the screen edges.
const MARGIN := 40.0

var _tex: Texture2D = GameSprite.texture_for("spr_bear")
var _origin: Vector2 = GameSprite.info("spr_bear").origin
var _bears: Array[_Bear] = []
var _interval := SPAWN_INTERVAL
var _spawn_timer := SPAWN_INTERVAL


class _Bear:
	var pos: Vector2
	var target: Vector2
	var pause := 0.0
	var facing_right := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


# Text boxes take key presses first, so typing a "b" doesn't trigger this.
func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.physical_keycode == KEY_B:
		_interval = FAST_SPAWN_INTERVAL if _interval == SPAWN_INTERVAL else SPAWN_INTERVAL
		_spawn_timer = minf(_spawn_timer, _interval)


func _process(delta: float) -> void:
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer += _interval
		_spawn()
	for b in _bears:
		if b.pause > 0.0:
			b.pause -= delta
			if b.pause <= 0.0:
				b.target = _random_point()
			continue
		var to := b.target - b.pos
		var step := SPEED * delta
		if to.length() <= step:
			b.pos = b.target
			b.pause = randf_range(PAUSE_MIN, PAUSE_MAX)
		else:
			b.pos += to.normalized() * step
			if absf(to.x) > 1.0:
				b.facing_right = to.x > 0.0
	# Bears lower on screen are drawn in front.
	_bears.sort_custom(func(a: _Bear, b: _Bear) -> bool: return a.pos.y < b.pos.y)
	queue_redraw()


func _spawn() -> void:
	var b := _Bear.new()
	var area := size
	match randi() % 4:
		0: b.pos = Vector2(-MARGIN, randf_range(MARGIN, area.y - MARGIN))
		1: b.pos = Vector2(area.x + MARGIN, randf_range(MARGIN, area.y - MARGIN))
		2: b.pos = Vector2(randf_range(MARGIN, area.x - MARGIN), -MARGIN)
		_: b.pos = Vector2(randf_range(MARGIN, area.x - MARGIN), area.y + MARGIN)
	b.target = _random_point()
	_bears.append(b)


func _random_point() -> Vector2:
	return Vector2(randf_range(MARGIN, size.x - MARGIN), randf_range(MARGIN * 2.0, size.y - MARGIN))


func _draw() -> void:
	var w := float(_tex.get_width())
	for b in _bears:
		var p := (b.pos - _origin).round()
		if b.facing_right:
			# The sprite faces left; mirror it around its origin.
			draw_texture_rect(_tex, Rect2(Vector2(b.pos.x + _origin.x - w, p.y).round(), Vector2(-w, _tex.get_height())), false)
		else:
			draw_texture(_tex, p)
