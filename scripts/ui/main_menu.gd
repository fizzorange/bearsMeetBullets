extends Control
## Main menu: Start (host a new world, optionally from a seed), Join (connect to someone's server) and
## Settings (volume). Plays the menu theme while open.

const PAPYRUS := preload("res://assets/fonts/font_die.fnt")
const TEXT_COLOR := Color(0.96, 0.9, 0.74)
const PANEL_COLOR := Color(0.16, 0.1, 0.05, 0.95)
const BUTTON_COLOR := Color(0.3, 0.19, 0.09, 0.92)
const BUTTON_HOVER := Color(0.45, 0.29, 0.13, 0.95)
const BUTTON_PRESSED := Color(0.22, 0.13, 0.05, 0.95)
const BORDER_COLOR := Color(0.08, 0.05, 0.02, 1)

@onready var _menu: VBoxContainer = $Menu
@onready var _join_panel: PanelContainer = $JoinPanel
@onready var _settings_panel: PanelContainer = $SettingsPanel
@onready var _new_world_panel: PanelContainer = $NewWorldPanel
@onready var _seed: LineEdit = $NewWorldPanel/Margin/VBox/Seed
@onready var _address: LineEdit = $JoinPanel/Margin/VBox/Grid/Address
@onready var _port: LineEdit = $JoinPanel/Margin/VBox/Grid/Port
@onready var _status: Label = $JoinPanel/Margin/VBox/Status
@onready var _connect: Button = $JoinPanel/Margin/VBox/Buttons/Connect
@onready var _lobbies: VBoxContainer = $JoinPanel/Margin/VBox/LobbyScroll/Lobbies
@onready var _refresh: Button = $JoinPanel/Margin/VBox/Refresh
@onready var _message: Label = $Message
@onready var _music: AudioStreamPlayer = $Music

var _connecting := false


func _ready() -> void:
	if Net.dedicated:
		return
	theme = _make_theme()
	# The bitmap Papyrus font has a very narrow space; widen it for the title.
	var title_font := FontVariation.new()
	title_font.base_font = PAPYRUS
	title_font.spacing_space = 26
	$Title.add_theme_font_override(&"font", title_font)
	$Menu/Start.pressed.connect(_show.bind(_new_world_panel))
	$NewWorldPanel/Margin/VBox/Buttons/Create.pressed.connect(_on_start)
	$NewWorldPanel/Margin/VBox/Buttons/Back.pressed.connect(_show.bind(_menu))
	_seed.text_submitted.connect(func(_t: String) -> void: _on_start())
	$Menu/Join.pressed.connect(_show.bind(_join_panel))
	$Menu/Settings.pressed.connect(_show.bind(_settings_panel))
	_connect.pressed.connect(_on_connect)
	_address.text_submitted.connect(func(_t: String) -> void: _on_connect())
	_port.text_submitted.connect(func(_t: String) -> void: _on_connect())
	$JoinPanel/Margin/VBox/Buttons/Back.pressed.connect(_on_join_back)
	$SettingsPanel/Margin/VBox/Back.pressed.connect(_show.bind(_menu))
	Net.join_failed.connect(_on_join_failed)
	Net.join_started.connect(_on_join_started)
	_refresh.pressed.connect(_refresh_lobbies)
	SteamNet.lobby_list_received.connect(_on_lobby_list)

	_address.text = Settings.last_address
	_port.text = str(Settings.last_port)
	for bus in Settings.BUSES:
		var slider: HSlider = get_node("SettingsPanel/Margin/VBox/Volumes/%s" % bus)
		slider.value = Settings.get_volume(bus)
		_update_volume_label(bus, slider.value)
		slider.value_changed.connect(_on_volume_changed.bind(bus))

	_message.text = Net.message
	Net.message = ""

	var stream := _music.stream as AudioStreamOggVorbis
	if stream:
		stream.loop = true
	_music.play()
	_show(_menu)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and not _menu.visible:
		if _join_panel.visible:
			_on_join_back()
		else:
			_show(_menu)
		get_viewport().set_input_as_handled()


func _show(panel: Control) -> void:
	for p: Control in [_menu, _join_panel, _settings_panel, _new_world_panel]:
		p.visible = p == panel
	if panel == _join_panel:
		_status.text = ""
		_refresh_lobbies()
		_address.grab_focus()
	elif panel == _new_world_panel:
		_seed.grab_focus()
	elif panel == _menu:
		$Menu/Start.grab_focus()


func _on_start() -> void:
	Net.start_local_game(_seed.text)


func _on_connect() -> void:
	if _connecting:
		return
	var address := _address.text.strip_edges()
	var port := int(_port.text.strip_edges()) if _port.text.strip_edges().is_valid_int() else -1
	if address == "":
		_status.text = "Enter the server's address."
		return
	if port < 1 or port > 65535:
		_status.text = "The port must be a number from 1 to 65535."
		return
	Settings.last_address = address
	Settings.last_port = port
	Settings.save()
	if Net.join(address, port) != OK:
		_status.text = "Couldn't start connecting to that address."
		return
	_connecting = true
	_connect.disabled = true
	_status.text = "Connecting to %s:%d..." % [address, port]


func _refresh_lobbies() -> void:
	for child in _lobbies.get_children():
		child.queue_free()
	if not SteamNet.available:
		_lobby_note("Steam isn't available: %s" % SteamNet.init_error)
		_refresh.disabled = true
		return
	_refresh.disabled = false
	_lobby_note("Looking for games...")
	SteamNet.request_lobbies()


func _on_lobby_list(lobbies: Array[Dictionary]) -> void:
	for child in _lobbies.get_children():
		child.queue_free()
	if lobbies.is_empty():
		_lobby_note("No games found. Ask the host to press Start, then Refresh.")
		return
	for lobby in lobbies:
		var b := Button.new()
		b.text = "%s   (%d/%d)" % [lobby.name, lobby.players, SteamNet.MAX_MEMBERS]
		b.add_theme_font_size_override(&"font_size", 28)
		b.pressed.connect(_join_steam.bind(lobby.id))
		_lobbies.add_child(b)


func _lobby_note(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override(&"font_size", 26)
	_lobbies.add_child(l)


func _join_steam(lobby_id: int) -> void:
	if _connecting:
		return
	_connecting = true
	_connect.disabled = true
	_status.text = "Joining Steam game..."
	Net.join_steam(lobby_id)


func _on_join_started(description: String) -> void:
	if not _join_panel.visible:
		_show(_join_panel)
	_connecting = true
	_connect.disabled = true
	_status.text = description


func _on_join_failed(reason: String) -> void:
	_connecting = false
	_connect.disabled = false
	_status.text = reason


func _on_join_back() -> void:
	if _connecting:
		Net.cancel_join()
		_connecting = false
		_connect.disabled = false
	_show(_menu)


func _on_volume_changed(value: float, bus: StringName) -> void:
	Settings.set_volume(bus, value)
	_update_volume_label(bus, value)


func _update_volume_label(bus: StringName, value: float) -> void:
	var label: Label = get_node("SettingsPanel/Margin/VBox/Volumes/%sValue" % bus)
	label.text = "%d%%" % roundi(value * 100.0)


## Papyrus everywhere, and wood-brown buttons and panels.
func _make_theme() -> Theme:
	var t := Theme.new()
	# The Papyrus font is a bitmap font made at 84px; let it scale down cleanly.
	var font := PAPYRUS.duplicate() as FontFile
	font.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_ENABLED
	t.default_font = font
	t.default_font_size = 40
	for type in ["Label", "Button", "LineEdit"]:
		t.set_color(&"font_color", type, TEXT_COLOR)
	t.set_color(&"font_hover_color", &"Button", Color.WHITE)
	t.set_color(&"font_focus_color", &"Button", Color.WHITE)
	t.set_color(&"font_pressed_color", &"Button", TEXT_COLOR)
	t.set_color(&"font_shadow_color", &"Label", Color(0, 0, 0, 0.8))
	t.set_constant(&"shadow_offset_x", &"Label", 2)
	t.set_constant(&"shadow_offset_y", &"Label", 2)
	t.set_font_size(&"font_size", &"LineEdit", 28)
	t.set_stylebox(&"normal", &"Button", _box(BUTTON_COLOR))
	t.set_stylebox(&"hover", &"Button", _box(BUTTON_HOVER))
	t.set_stylebox(&"focus", &"Button", _box(Color(0, 0, 0, 0), Color(0.96, 0.9, 0.74, 0.8)))
	t.set_stylebox(&"pressed", &"Button", _box(BUTTON_PRESSED))
	t.set_stylebox(&"disabled", &"Button", _box(Color(0.25, 0.2, 0.15, 0.7)))
	t.set_stylebox(&"panel", &"PanelContainer", _box(PANEL_COLOR))
	t.set_stylebox(&"normal", &"LineEdit", _box(Color(0.08, 0.05, 0.02, 0.9)))
	t.set_stylebox(&"focus", &"LineEdit", _box(Color(0, 0, 0, 0), Color(0.96, 0.9, 0.74, 0.8)))
	return t


func _box(fill: Color, border := BORDER_COLOR) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = border
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	return sb
