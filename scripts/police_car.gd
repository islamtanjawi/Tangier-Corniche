extends "res://scripts/car.gd"

var pursuit_target: Node3D
var pursuing := false
var last_seen_position := Vector3.ZERO
var has_last_seen := false
var target_visible := false
var beacon: MeshInstance3D
var beacon_material: StandardMaterial3D
var phase := 0.0
var red_beacon: StandardMaterial3D
var blue_flash: OmniLight3D
var red_flash: OmniLight3D

func _ready() -> void:
	paint_color = Color("f5f5f2")
	model_path = "" # Keep the authored body and animated wheels visible.
	super._ready()
	var red := G.material(Color("ba182c"), 0.38)
	var green := G.material(Color("087d59"), 0.38)
	for side in [-1.0, 1.0]:
		for z in [-0.95, 0.95]:
			var stripe := G.box(visual, Vector3(side * 0.955, 0.67, z), Vector3(0.025, 0.48, 0.15), red)
			stripe.rotation.x = -0.30
			var stripe2 := G.box(visual, Vector3(side * 0.958, 0.67, z + 0.18), Vector3(0.025, 0.48, 0.11), green)
			stripe2.rotation.x = -0.30
		var label := Label3D.new()
		label.text = "الأمن الوطني\nSÛRETÉ NATIONALE"
		label.modulate = Color("172421")
		label.outline_size = 0
		label.font_size = 32
		label.pixel_size = 0.0026
		visual.add_child(label)
		label.position = Vector3(side * 0.985, 0.70, 0)
		label.rotation.y = side * PI / 2.0
		var emblem := Sprite3D.new()
		emblem.texture = preload("res://assets/police_badge.png")
		emblem.pixel_size = 0.0011
		emblem.position = Vector3(side * 0.98, 0.67, -0.76)
		emblem.rotation.y = side * PI / 2.0
		visual.add_child(emblem)
	for end in [-1.0, 1.0]:
		var marking := Label3D.new()
		marking.text = "POLICE"
		marking.font_size = 48
		marking.pixel_size = 0.003
		marking.modulate = Color("172421")
		marking.outline_size = 0
		visual.add_child(marking)
		marking.position = Vector3(0, 0.82, end * 2.24)
		marking.rotation.y = 0.0 if end > 0.0 else PI
	beacon_material = G.material(Color("237cff"), 0.22)
	beacon_material.emission_enabled = true
	beacon_material.emission = Color("237cff")
	G.box(visual, Vector3(0, 1.46, 0), Vector3(1.05, 0.055, 0.27), G.material(Color("242932"),0.35))
	beacon = G.box(visual, Vector3(-0.28, 1.54, 0), Vector3(0.49, 0.12, 0.24), beacon_material)
	red_beacon = G.material(Color("e52a35"),0.22)
	red_beacon.emission_enabled = true
	red_beacon.emission = Color("ff2134")
	G.box(visual, Vector3(0.28, 1.54, 0), Vector3(0.49, 0.12, 0.24), red_beacon)
	blue_flash = make_flash(Vector3(-0.28,1.64,0),Color("237cff"))
	red_flash = make_flash(Vector3(0.28,1.64,0),Color("ff2435"))

func make_flash(pos: Vector3, tint: Color) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.light_color = tint
	lamp.omni_range = 8.0
	lamp.light_energy = 2.2
	lamp.visible = false
	visual.add_child(lamp)
	lamp.position = pos
	return lamp

func _physics_process(delta: float) -> void:
	phase += delta
	var blue_on := pursuing and fmod(phase,0.5) < 0.25
	var red_on := pursuing and not blue_on
	beacon_material.emission_energy_multiplier = 5.0 if blue_on else 0.05
	red_beacon.emission_energy_multiplier = 5.0 if red_on else 0.05
	blue_flash.visible = blue_on
	red_flash.visible = red_on
	var desired := 0.0
	var turn_error := 0.0
	var actual_yaw_rate := 0.0
	if pursuing and is_instance_valid(pursuit_target) and (target_visible or has_last_seen):
		var destination := pursuit_target.global_position if target_visible else last_seen_position
		var offset := destination - global_position
		offset.y = 0.0
		if offset.length() > 5.0:
			var angle := atan2(-offset.x, -offset.z)
			turn_error = wrapf(angle - rotation.y, -PI, PI)
			var yaw_limit := minf(1.4, maxf(speed, 2.0) / 3.0)
			var yaw_step := clampf(turn_error, -yaw_limit * delta, yaw_limit * delta)
			rotation.y += yaw_step
			actual_yaw_rate = yaw_step / maxf(delta, 0.0001)
			desired = minf(18.0, offset.length() * 0.8) * clampf(1.0 - absf(turn_error) / PI, 0.15, 1.0)
	var forward := -global_transform.basis.z
	var grip := lerpf(1.0, 0.65, clampf(road_wetness, 0.0, 1.0))
	# Scan the full front width and allow for braking distance on wet roads.
	var lookahead := maxf(8.0, speed * 0.5 + speed * speed / (2.0 * 6.0 * grip) + 3.0)
	for side in [-0.8, 0.0, 0.8]:
		var origin := global_position + forward * 2.4 + global_transform.basis.x * float(side) + Vector3.UP * 0.65
		var ray := PhysicsRayQueryParameters3D.create(origin, origin + forward * lookahead, 15, [get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty():
			var hit_position: Vector3 = hit["position"]
			var gap := maxf(0.0, origin.distance_to(hit_position) - 2.0)
			desired = minf(desired, minf(sqrt(2.0 * 6.0 * grip * gap), gap / 0.8))
	brake_active = desired < speed - 0.5
	speed = move_toward(speed, desired, delta * (16.0 if brake_active else 8.0) * grip)
	velocity.x = forward.x * speed
	velocity.z = forward.z * speed
	velocity.y = -0.5 if is_on_floor() else velocity.y - delta * 19.0
	move_and_slide()
	for i in range(get_slide_collision_count()):
		var hit := get_slide_collision(i)
		if absf(hit.get_normal().y) < 0.5:
			var impact_speed := speed
			speed = clampf(velocity.dot(forward), 0.0, impact_speed)
			brake_active = brake_active or impact_speed - speed > 1.5
			break
	update_tail_lamps()
	var actual_speed := Vector2(get_real_velocity().x, get_real_velocity().z).length()
	wheel_roll = fposmod(wheel_roll - actual_speed * delta / 0.37, TAU)
	var visual_turn := clampf(atan(WHEELBASE * actual_yaw_rate / maxf(actual_speed, 1.0)), -0.55, 0.55)
	steering_angle = lerpf(steering_angle, visual_turn, 1.0 - exp(-delta * 6.0))
	for wheel in wheels:
		var roll := wheel.get_child(0) as Node3D
		roll.rotation.x = wheel_roll
		wheel.rotation.y = front_wheel_angle(steering_angle, wheel.position.x) if wheel.position.z < 0.0 else 0.0
