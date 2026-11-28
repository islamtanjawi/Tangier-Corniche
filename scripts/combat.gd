extends Node3D

const Target = preload("res://scripts/training_target.gd")
const G = preload("res://scripts/geometry.gd")
var equipped := false
var aiming := false
var ammo := 12
var reserve := 96
var health := 100
var score := 0
var hits := 0
var shots_fired := 0
var reload_time := 0.0
var cooldown := 0.0
var immunity := 0.0
var flash_time := 0.0
var message_time := 0.0
var message := "Training range: follow the orange sign near the promenade."
var crosshair: Label
var info: Label
var feedback: Label
var health_bar: ProgressBar
var effect: MeshInstance3D
var effect_material: StandardMaterial3D
var targets: Array[StaticBody3D] = []

func _ready() -> void:
	# Fictional target practice equipment; no external assets.
	var origin: Vector3 = get_parent().get("training_origin")
	for row in range(2):
		for i in range(4):
			var t := Target.new()
			t.position = origin + Vector3(-3.0 + i * 2.0,0.17,row*2.5)
			add_child(t)
			targets.append(t)
	var sign_node := Label3D.new()
	sign_node.text = "TRAINING RANGE"
	sign_node.font_size = 48
	sign_node.pixel_size = 0.012
	sign_node.position = origin + Vector3(0,2.7,3.5)
	sign_node.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign_node.modulate = Color("ffb66e")
	add_child(sign_node)
	effect_material = G.material(Color("ffdc9c"))
	effect_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	effect = G.cylinder(self, Vector3.ZERO, 0.015, 1.0, effect_material, 8)
	effect.visible = false
	make_hud()

func make_hud() -> void:
	var canvas := CanvasLayer.new()
	canvas.layer = 3
	add_child(canvas)
	var root := Control.new()
	canvas.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	root.add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	box.offset_left = -245
	box.offset_right = -20
	box.offset_top = -150
	box.offset_bottom = -20
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info = Label.new()
	info.add_theme_font_size_override("font_size", 16)
	info.add_theme_color_override("font_shadow_color", Color.BLACK)
	info.add_theme_constant_override("shadow_offset_x", 2)
	info.add_theme_constant_override("shadow_offset_y", 2)
	box.add_child(info)
	health_bar = ProgressBar.new()
	health_bar.custom_minimum_size = Vector2(220,16)
	health_bar.max_value = 100
	health_bar.value = 100
	health_bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("60bb88")
	health_bar.add_theme_stylebox_override("fill", fill)
	box.add_child(health_bar)
	crosshair = Label.new()
	root.add_child(crosshair)
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	crosshair.offset_left = -18
	crosshair.offset_right = 18
	crosshair.offset_top = -18
	crosshair.offset_bottom = 18
	crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crosshair.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	crosshair.add_theme_font_size_override("font_size", 26)
	crosshair.add_theme_color_override("font_outline_color", Color.BLACK)
	crosshair.add_theme_constant_override("outline_size", 5)
	crosshair.text = "+"
	feedback = Label.new()
	root.add_child(feedback)
	feedback.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	feedback.offset_left = -300
	feedback.offset_right = 300
	feedback.offset_top = 112
	feedback.offset_bottom = 152
	feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	feedback.add_theme_color_override("font_outline_color", Color.BLACK)
	feedback.add_theme_constant_override("outline_size", 5)
	feedback.add_theme_font_size_override("font_size", 16)

func notify(value: String) -> void:
	message = value
	message_time = 3.0

func reset_state() -> void:
	cooldown = 0.0
	flash_time = 0.0
	message_time = 0.0
	effect.hide()
	crosshair.hide()
	health = 100
	ammo = 12
	reserve = 96
	reload_time = 0.0
	immunity = 2.0
	equipped = false
	aiming = false

func reset_training() -> void:
	score = 0
	hits = 0
	for target in targets:
		target.call("reset_target")

func update_state(delta: float, player: CharacterBody3D, camera: Camera3D, in_car: bool) -> bool:
	cooldown = maxf(0.0, cooldown - delta)
	immunity = maxf(0.0, immunity - delta)
	message_time = maxf(0.0, message_time - delta)
	flash_time = maxf(0.0, flash_time - delta)
	effect.visible = flash_time > 0.0
	var enabled := not in_car and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and int(get_parent().get("places").get("inside")) < 0
	aiming = enabled and equipped and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	if reload_time > 0.0:
		reload_time -= delta
		if reload_time <= 0.0:
			var count := mini(12 - ammo, reserve)
			ammo += count
			reserve -= count
	if aiming and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and cooldown <= 0.0 and reload_time <= 0.0:
		fire(camera, player)
	if not in_car and immunity <= 0.0:
		for i in range(player.get_slide_collision_count()):
			var collider := player.get_slide_collision(i).get_collider()
			if collider is CharacterBody3D and collider.is_in_group("road_vehicles"):
				var vehicle_speed := absf(float(collider.get("speed")))
				if vehicle_speed > 4.0:
					health = maxi(0, health - int(clampf(vehicle_speed * 2.0, 10.0, 40.0)))
					immunity = 1.5
					notify("Vehicle impact")
					break
	crosshair.visible = aiming
	crosshair.modulate = Color("ffd170") if flash_time > 0.0 else Color.WHITE
	health_bar.value = health
	info.text = "HEALTH  %d / 100\n%s\nTRAINING SCORE  %d" % [health, ("RELOADING..." if reload_time > 0.0 else ("AMMO  %02d / %02d" % [ammo,reserve] if equipped and not in_car else "2  Equip training weapon")), score]
	feedback.text = message if message_time > 0.0 else ""
	return health <= 0

func start_reload() -> void:
	if equipped and ammo < 12 and reserve > 0 and reload_time <= 0.0:
		reload_time = 1.2

func fire(camera: Camera3D, player: CharacterBody3D) -> void:
	cooldown = 0.27
	if ammo <= 0:
		start_reload()
		if reserve <= 0:
			notify("Out of ammunition - press 3 to refill at the range")
		return
	ammo -= 1
	shots_fired += 1
	var center := camera.get_viewport().get_visible_rect().size * 0.5
	var origin := camera.project_ray_origin(center)
	var end := origin + camera.project_ray_normal(center) * 65.0
	var query := PhysicsRayQueryParameters3D.create(origin, end, 1 | 4 | 8 | 16, [player.get_rid()])
	var result := get_world_3d().direct_space_state.intersect_ray(query)
	if not result.is_empty():
		end = result["position"]
		var collider: Object = result["collider"]
		if collider != null and collider.has_method("receive_hit"):
			hits += 1
			if bool(collider.call("receive_hit", 50)):
				score += 100
				notify("Target complete +100")
			else:
				notify("Target hit")
	var start := player.global_position + Vector3.UP * 1.35
	var direction := end - start
	if direction.length() > 0.01:
		effect.position = start + direction * 0.5
		effect.basis = Basis(Quaternion(Vector3.UP, direction.normalized()))
		effect.scale = Vector3(1.0, direction.length(), 1.0)
		flash_time = 0.06
