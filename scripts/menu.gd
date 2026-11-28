extends CanvasLayer

const SAVE_PATH = "user://corniche_geo_save.cfg"
const SAVE_TEMP = "user://corniche_geo_save.tmp"
const SAVE_BACKUP = "user://corniche_geo_save.bak"
var game: Node3D
var root: ColorRect
var stack: VBoxContainer
var resume_button: Button
var load_button: Button
var save_button: Button
var message: Label
var started := false

func _ready() -> void:
	game = get_parent() as Node3D
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	root = ColorRect.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.color = Color(0.025, 0.045, 0.065, 0.94)
	var center := CenterContainer.new()
	root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stack = VBoxContainer.new()
	center.add_child(stack)
	stack.custom_minimum_size.x = 480
	stack.add_theme_constant_override("separation", 12)
	var heading := Label.new()
	heading.text = "TANGIER / CORNICHE"
	heading.add_theme_font_size_override("font_size", 45)
	heading.add_theme_color_override("font_color", Color("f8dfb4"))
	stack.add_child(heading)
	var sub := Label.new()
	sub.text = "MOROCCO  •  OPEN WORLD  /  V101 Geographic"
	sub.add_theme_font_size_override("font_size", 19)
	stack.add_child(sub)
	resume_button = add_button("Resume game", resume_game)
	add_button("New game", new_game)
	load_button = add_button("Continue saved game", load_game)
	save_button = add_button("Save progress", save_game)
	var quality := OptionButton.new()
	quality.add_item("Ultra / 1080p + TAA + MSAA 4x",0)
	quality.add_item("High / MSAA 2x",1)
	quality.add_item("Medium / no MSAA",2)
	stack.add_child(quality)
	quality.item_selected.connect(set_quality)
	quality.select(0)
	set_quality(0)
	var volume := HSlider.new()
	volume.min_value = 0.0
	volume.max_value = 1.0
	volume.step = 0.05
	volume.value = 1.0
	var volume_label := Label.new()
	volume_label.text = "Master volume"
	stack.add_child(volume_label)
	stack.add_child(volume)
	volume.value_changed.connect(set_volume)
	add_button("Toggle fullscreen", toggle_fullscreen)
	add_button("Quit", func(): get_tree().quit())
	message = Label.new()
	message.add_theme_font_size_override("font_size", 16)
	stack.add_child(message)
	open_menu()

func add_button(label: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = label
	button.custom_minimum_size.y = 48
	button.add_theme_font_size_override("font_size", 20)
	stack.add_child(button)
	button.pressed.connect(callback)
	return button

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if root.visible and started:
			resume_game()
		elif not root.visible:
			open_menu()

func open_menu() -> void:
	root.show()
	resume_button.disabled = not started
	save_button.disabled = not started
	load_button.disabled = not (FileAccess.file_exists(SAVE_PATH) or FileAccess.file_exists(SAVE_BACKUP))
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func resume_game() -> void:
	started = true
	root.hide()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func new_game() -> void:
	game.call("reset_position")
	var mission: Node3D = game.get("mission")
	mission.set("cash", 0)
	mission.set("mode", 0)
	mission.set("remaining", 0.0)
	mission.set("result", "")
	mission.set("previous_valid", false)
	mission.set("running", false)
	mission.set("completed", false)
	mission.set("step", 0)
	var marker: Node3D = mission.get("marker")
	marker.hide()
	mission.call("refresh")
	var combat: Node3D = game.get("combat")
	combat.call("reset_training")
	combat.set("ammo", 12)
	combat.set("reserve", 96)
	var weather: Node3D = game.get("weather")
	weather.set("hour", 15.0)
	weather.set("weather_mode", 0)
	weather.set("wetness", 0.0)
	weather.set("cloud_cover", 0.0)
	weather.call("apply_weather")
	resume_game()

func save_game() -> void:
	var config := ConfigFile.new()
	config.set_value("meta", "version", 85)
	var mission: Node3D = game.get("mission")
	var combat: Node3D = game.get("combat")
	var weather: Node3D = game.get("weather")
	for key in ["cash", "running", "completed", "step", "mode", "remaining"]:
		config.set_value("mission", key, mission.get(key))
	for key in ["health", "score", "ammo", "reserve"]:
		config.set_value("player", key, combat.get(key))
	config.set_value("world", "hour", weather.get("hour"))
	config.set_value("world", "weather", weather.get("weather_mode"))
	config.set_value("world", "wetness", weather.get("wetness"))
	config.set_value("world", "cloud_cover", weather.get("cloud_cover"))
	message.text = "Progress saved. Resume starts at the safe spawn." if write_save(config) == OK else "Save failed; previous save retained where possible."
	load_button.disabled = not (FileAccess.file_exists(SAVE_PATH) or FileAccess.file_exists(SAVE_BACKUP))

# Write and verify a temporary file before touching the previous save.
func write_save(config: ConfigFile) -> Error:
	var err := config.save(SAVE_TEMP)
	if err != OK:
		return err
	var verification := ConfigFile.new()
	err = verification.load(SAVE_TEMP)
	if err != OK:
		return err
	var target := ProjectSettings.globalize_path(SAVE_PATH)
	var backup := ProjectSettings.globalize_path(SAVE_BACKUP)
	var temporary := ProjectSettings.globalize_path(SAVE_TEMP)
	if FileAccess.file_exists(SAVE_PATH):
		# Preserve a known readable backup if the current save is corrupt.
		var old := ConfigFile.new()
		if old.load(SAVE_PATH) == OK:
			err = DirAccess.copy_absolute(target, backup)
			if err != OK:
				return err
	return DirAccess.rename_absolute(temporary, target)

func load_game() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) != OK:
		config = ConfigFile.new()
		if config.load(SAVE_BACKUP) != OK:
			message.text = "Could not load save."
			return
	game.call("reset_position")
	var mission: Node3D = game.get("mission")
	var combat: Node3D = game.get("combat")
	var weather: Node3D = game.get("weather")
	mission.set("cash", maxi(0, int(config.get_value("mission", "cash", 0))))
	var mode := clampi(int(config.get_value("mission", "mode", 0)), 0, 2)
	mission.set("mode", mode)
	mission.set("running", false)
	mission.call("start_route")
	var route: Array = mission.get("route")
	var remaining := clampf(float(config.get_value("mission", "remaining", 120.0)), 0.0, 120.0)
	mission.set("remaining", remaining if mode == 2 else 0.0)
	mission.set("previous_valid", false)
	mission.set("result", "")
	var step := clampi(int(config.get_value("mission", "step", 0)), 0, route.size())
	var running := bool(config.get_value("mission", "running", false)) and step < route.size() and (mode != 2 or remaining > 0.0)
	mission.set("step", step)
	mission.set("running", running)
	mission.set("completed", bool(config.get_value("mission", "completed", false)) and not running)
	var marker: Node3D = mission.get("marker")
	marker.visible = running
	if running:
		marker.position = route[step] + Vector3.UP * 0.3
	mission.call("refresh")
	combat.set("health", clampi(int(config.get_value("player", "health", 100)), 1, 100))
	combat.set("score", maxi(0, int(config.get_value("player", "score", 0))))
	combat.set("ammo", clampi(int(config.get_value("player", "ammo", 12)), 0, 12))
	combat.set("reserve", maxi(0, int(config.get_value("player", "reserve", 96))))
	weather.set("hour", fposmod(float(config.get_value("world", "hour", 15.0)), 24.0))
	weather.set("weather_mode", clampi(int(config.get_value("world", "weather", 0)), 0, 2))
	weather.set("wetness", clampf(float(config.get_value("world", "wetness", 0.0)), 0.0, 1.0))
	weather.set("cloud_cover", clampf(float(config.get_value("world", "cloud_cover", 0.0)), 0.0, 1.0))
	weather.call("apply_weather")
	resume_game()

func set_quality(index: int) -> void:
	if index < 0 or index > 2:
		return
	var advanced := RenderingServer.get_current_rendering_method() == "forward_plus"
	get_viewport().scaling_3d_scale = 1.0 if index != 2 or not advanced else 0.8
	get_viewport().use_taa = advanced and index == 0
	get_viewport().msaa_3d = [Viewport.MSAA_4X, Viewport.MSAA_2X, Viewport.MSAA_DISABLED][index]
	var city: Node3D = game.get("city")
	var sun: DirectionalLight3D = city.get("sun")
	sun.shadow_enabled = index != 2
	var env := (city.get("world_environment") as WorldEnvironment).environment
	env.ssil_enabled = advanced and index == 0
	env.ssr_enabled = advanced and index != 2
	env.ssao_enabled = advanced and index != 2
	game.set("quality_high", index != 2)
	game.set("shadows_override", index != 2)

func set_volume(value: float) -> void:
	AudioServer.set_bus_mute(0, value <= 0.001)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(value, 0.001)))

func toggle_fullscreen() -> void:
	var mode := DisplayServer.window_get_mode()
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if mode == DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)

