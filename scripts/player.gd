extends CharacterBody3D

const G = preload("res://scripts/geometry.gd")
var active := true
var npc := false
var npc_variant := 0
var npc_height := 1.0
var avoidance := Vector3.ZERO
var avoidance_time := 0.0
var imported_impact: StringName = &""
var fall_direction := Vector3.ZERO
var fall_yaw := 0.0
var geo_a := Vector3.ZERO
var geo_b := Vector3.ZERO
var patrol_min := -400.0
var patrol_max := 400.0
var patrol_direction := 1.0
var patrol_speed := 1.35
var pause_time := 0.0
var next_pause := 8.0
var blocked_time := 0.0
var patrol_arrival_radius := 0.65
var patrol_braking := 2.8
var crowd_offset := Vector3.ZERO
var crowd_speed_factor := 1.0
var camera_yaw := 0.0
var visual: Node3D
var head_pivot: Node3D
var left_thigh: Node3D
var right_thigh: Node3D
var left_calf: Node3D
var right_calf: Node3D
var left_upper_arm: Node3D
var right_upper_arm: Node3D
var left_forearm: Node3D
var right_forearm: Node3D
var walk_phase := 0.0
var fallback_motion := 0.0
var fallback_bob := 0.0
var gait_running := false
var gait_moving := false
var gait_rate := 1.0
var gait_initialized := false
var gait_phase := 0.0
var gait_lean := 0.0
var gait_turn := 0.0
var gait_vertical := 0.0
var gait_acceleration := 0.0
var previous_travel_speed := 0.0
var jump_held := false
var suppress_jump_until_release := false
var imported_body: Node3D
var imported_anim: AnimationPlayer
var imported_idle: StringName = &""
var imported_walk: StringName = &""
var imported_run: StringName = &""
var imported_jump: StringName = &""
var was_grounded := false
var jump_buffer := 0.0
var ground_grace := 0.0
var landing_remaining := 0.0
var imported_wave: StringName = &""
var imported_look: StringName = &""
var gesture: StringName = &""
var gesture_remaining := 0.0
var model_status := "FALLBACK"
var reaction_time := 0.0
var reaction_duration := 0.0
var reaction_cooldown := 0.0
var reaction_velocity := Vector3.ZERO
var reaction_fall := false
var reaction_axis := 1.0
var reaction_impact_speed := 0.0
var body_collider: CollisionShape3D
var standing_height := 1.8
var standing_radius := 0.34

func _ready() -> void:
	floor_snap_length = 0.35
	var c := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.34 * (npc_height if npc else 1.0)
	capsule.height = 1.80 * (npc_height if npc else 1.0)
	c.shape = capsule
	body_collider = c
	standing_height = capsule.height
	standing_radius = capsule.radius
	add_child(c)
	c.position.y = capsule.height * 0.5
	visual = Node3D.new()
	add_child(visual)
	if not load_human():
		build_body()

func build_body() -> void:
	var jacket := G.material(Color("2f4357"), 0.88)
	var shirt := G.material(Color("d4d9df"), 0.75)
	var jeans := G.material(Color("243140"), 0.92)
	var skin := G.material(Color("c7906f"), 0.82)
	var hair := G.material(Color("241e1b"), 0.95)
	var shoe := G.material(Color("171b20"), 0.92)
	var detail := G.material(Color("101215"), 0.85)
	# Torso and hips.
	G.profile(visual, Vector3.ZERO, [Vector4(0.98,0.01,0.01,0),Vector4(1.02,0.19,0.125,0),Vector4(1.12,0.185,0.12,0),Vector4(1.28,0.21,0.14,0),Vector4(1.42,0.245,0.125,0),Vector4(1.48,0.21,0.11,0),Vector4(1.53,0.09,0.075,0),Vector4(1.54,0.001,0.001,0)], jacket)
	G.box(visual, Vector3(0,1.30,-0.139), Vector3(0.023,0.44,0.008), shirt)
	G.sphere(visual, Vector3(0, 0.96, 0), Vector3(0.45, 0.23, 0.26), jeans)
	G.cylinder(visual, Vector3(0, 1.54, 0), 0.08, 0.14, skin)
	# Neck and head.
	head_pivot = Node3D.new()
	visual.add_child(head_pivot)
	head_pivot.position = Vector3(0, 1.66, 0)
	G.profile(head_pivot, Vector3.ZERO, [Vector4(-0.13,0.01,0.01,-0.035),Vector4(-0.11,0.067,0.067,-0.023),Vector4(-0.065,0.088,0.095,-0.01),Vector4(0.01,0.098,0.105,0),Vector4(0.065,0.096,0.104,0.006),Vector4(0.12,0.077,0.083,0.01),Vector4(0.145,0.002,0.002,0.01)], skin)
	G.sphere(head_pivot, Vector3(0, 0.105, 0.013), Vector3(0.205, 0.11, 0.215), hair)
	G.sphere(head_pivot, Vector3(0, -0.01, -0.108), Vector3(0.05, 0.07, 0.03), skin)
	G.sphere(head_pivot, Vector3(-0.043, 0.03, -0.095), Vector3(0.022, 0.012, 0.012), detail)
	G.sphere(head_pivot, Vector3(0.043, 0.03, -0.095), Vector3(0.022, 0.012, 0.012), detail)
	G.box(head_pivot, Vector3(0, -0.07, -0.102), Vector3(0.055, 0.006, 0.008), detail)
	# Shoulders.
	G.sphere(visual, Vector3(-0.235, 1.42, 0), Vector3(0.16, 0.18, 0.18), jacket)
	G.sphere(visual, Vector3(0.235, 1.42, 0), Vector3(0.16, 0.18, 0.18), jacket)
	# Limbs.
	create_leg(-0.115, jeans, shoe, true)
	create_leg(0.115, jeans, shoe, false)
	create_arm(-0.27, jacket, skin, true)
	create_arm(0.27, jacket, skin, false)

func create_leg(x: float, cloth: Material, shoe: Material, is_left: bool) -> void:
	var thigh := Node3D.new()
	visual.add_child(thigh)
	thigh.position = Vector3(x, 0.95, 0)
	G.profile(thigh, Vector3.ZERO, [Vector4(-0.46,0.06,0.065,0),Vector4(-0.36,0.075,0.075,0),Vector4(-0.20,0.095,0.10,0),Vector4(-0.06,0.10,0.105,0),Vector4(0.04,0.065,0.08,0)], cloth)
	var calf := Node3D.new()
	thigh.add_child(calf)
	calf.position = Vector3(0, -0.43, 0)
	G.profile(calf, Vector3.ZERO, [Vector4(-0.43,0.055,0.06,0),Vector4(-0.30,0.06,0.065,0.012),Vector4(-0.13,0.079,0.083,0.016),Vector4(0.04,0.065,0.07,0)], cloth)
	G.sphere(calf, Vector3(0, -0.45, -0.06), Vector3(0.15, 0.12, 0.29), shoe)
	if is_left:
		left_thigh = thigh
		left_calf = calf
	else:
		right_thigh = thigh
		right_calf = calf

func create_arm(x: float, cloth: Material, skin: Material, is_left: bool) -> void:
	var upper := Node3D.new()
	visual.add_child(upper)
	upper.position = Vector3(x, 1.43, 0)
	G.profile(upper, Vector3.ZERO, [Vector4(-0.37,0.052,0.055,0),Vector4(-0.22,0.062,0.068,0),Vector4(-0.08,0.079,0.078,0),Vector4(0.04,0.065,0.065,0)], cloth)
	var forearm := Node3D.new()
	upper.add_child(forearm)
	forearm.position = Vector3(0, -0.36, 0)
	G.sphere(forearm, Vector3(0, -0.14, 0), Vector3(0.10, 0.29, 0.11), skin)
	G.sphere(forearm, Vector3(0, -0.33, 0), Vector3(0.08, 0.11, 0.10), skin)
	if is_left:
		left_upper_arm = upper
		left_forearm = forearm
	else:
		right_upper_arm = upper
		right_forearm = forearm

func _physics_process(delta: float) -> void:
	if not active:
		return
	if npc:
		avoidance_time = maxf(0.0, avoidance_time - delta)
		reaction_cooldown = maxf(0.0,reaction_cooldown-delta)
		if reaction_time > 0.0:
			update_reaction(delta)
			return
	var input := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		input.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		input.y += 1.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		input.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		input.x += 1.0
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		input = Vector2.ZERO
	var direction := Basis(Vector3.UP, camera_yaw) * Vector3(input.x, 0, input.y).normalized()
	if npc:
		var endpoint := geo_b if patrol_direction > 0.0 else geo_a
		if Vector2(position.x - endpoint.x, position.z - endpoint.z).length() < patrol_arrival_radius:
			patrol_direction *= -1.0
		next_pause -= delta
		if next_pause <= 0.0:
			pause_time = randf_range(2.0, 4.0)
			next_pause = randf_range(12.0, 24.0)
		pause_time = maxf(0.0, pause_time - delta)
		if pause_time > 1.0 and gesture_remaining <= 0.0 and imported_look != &"" and randf() < delta * 0.35:
			play_gesture("look")
		var offset := (geo_b if patrol_direction > 0.0 else geo_a) - position
		offset.y = 0.0
		direction = (offset.normalized() + crowd_offset).normalized() if pause_time <= 0.0 else Vector3.ZERO
		if avoidance_time > 0.0:
			direction = avoidance.normalized()
	var speed := 1.65
	if Input.is_physical_key_pressed(KEY_SHIFT):
		speed = 3.8
	if npc:
		speed = maxf(patrol_speed, 2.0) if avoidance_time > 0.0 else patrol_speed * crowd_speed_factor
		if avoidance_time <= 0.0:
			var destination := geo_b if patrol_direction > 0.0 else geo_a
			var remaining := Vector2(destination.x - position.x, destination.z - position.z).length()
			# Slow down before turning at the end of a sidewalk route.
			speed = minf(speed, sqrt(2.0 * patrol_braking * maxf(remaining - patrol_arrival_radius * 0.5, 0.0)))
	var accel := 7.0 if direction.length_squared() > 0.01 else 10.0
	# Brake before reversing, instead of sliding sideways at full speed.
	var current_planar := Vector2(velocity.x, velocity.z)
	var desired_planar := Vector2(direction.x, direction.z)
	if current_planar.length() > 0.4 and desired_planar.length_squared() > 0.01:
		if current_planar.normalized().dot(desired_planar.normalized()) < -0.25:
			accel = 12.0
	if not is_on_floor():
		accel *= 0.35
	var planar := Vector2(velocity.x, velocity.z).move_toward(Vector2(direction.x, direction.z) * speed, delta * accel)
	velocity.x = planar.x
	velocity.z = planar.y
	var jump_pressed := Input.is_physical_key_pressed(KEY_SPACE) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if npc:
		jump_pressed = false
	var grounded_before := is_on_floor()
	ground_grace = 0.10 if grounded_before else maxf(0.0, ground_grace - delta)
	jump_buffer = maxf(0.0, jump_buffer - delta)
	if not jump_pressed:
		suppress_jump_until_release = false
	if jump_pressed and not jump_held and not suppress_jump_until_release:
		jump_buffer = 0.12
	if jump_buffer > 0.0 and ground_grace > 0.0 and not npc:
		velocity.y = 6.5
		jump_buffer = 0.0
		ground_grace = 0.0
		landing_remaining = 0.0
	elif not grounded_before:
		velocity.y -= 21.0 * delta
	else:
		velocity.y = -0.5
	jump_held = jump_pressed
	move_and_slide()
	if not grounded_before and is_on_floor():
		landing_remaining = 0.18
	else:
		landing_remaining = maxf(0.0, landing_remaining - delta)
	if npc:
		if direction.length_squared() > 0.1 and speed > 0.35 and Vector2(get_real_velocity().x,get_real_velocity().z).length() < 0.15:
			blocked_time += delta
			if blocked_time > 0.9:
				patrol_direction *= -1.0
				blocked_time = 0.0
		else:
			blocked_time = 0.0
	var actual_velocity := get_real_velocity()
	var travel := Vector3(actual_velocity.x, 0.0, actual_velocity.z)
	var turn_error := 0.0
	if travel.length_squared() > 0.04:
		var target_yaw := atan2(-travel.x, -travel.z)
		turn_error = wrapf(target_yaw - visual.rotation.y, -PI, PI)
		visual.rotation.y = lerp_angle(visual.rotation.y, target_yaw, 1.0 - exp(-delta * 9.0))
	if imported_body != null:
		var grounded_weight := 1.0 if is_on_floor() else 0.0
		var speed_now := travel.length()
		var acceleration_now := clampf((speed_now - previous_travel_speed) / maxf(delta, 0.001), -12.0, 12.0)
		gait_acceleration = lerpf(gait_acceleration, acceleration_now, 1.0 - exp(-delta * 8.0))
		previous_travel_speed = speed_now
		var landing_weight := sin(clampf(landing_remaining / 0.18, 0.0, 1.0) * PI)
		gait_vertical = lerpf(gait_vertical, -0.045 * landing_weight * grounded_weight, 1.0 - exp(-delta * 18.0))
		imported_body.position.y = gait_vertical
		gait_turn = lerpf(gait_turn, clampf(turn_error * 0.09, -0.12, 0.12) * grounded_weight, 1.0 - exp(-delta * 8.0))
		gait_lean = lerpf(gait_lean, clampf(travel.length() / 3.8, 0.0, 1.0) * 0.055 * grounded_weight, 1.0 - exp(-delta * 8.0))
		imported_body.rotation.x = -gait_lean - clampf(gait_acceleration * 0.004, -0.045, 0.045) * grounded_weight
		imported_body.rotation.z = gait_turn
	var horizontal_speed := Vector2(actual_velocity.x, actual_velocity.z).length()
	walk_phase += delta * horizontal_speed * TAU / 1.35
	if imported_body != null:
		update_human(horizontal_speed, delta)
		return
	var target_motion := clampf(horizontal_speed / 3.8, 0.0, 1.0)
	fallback_motion = lerpf(fallback_motion, target_motion, 1.0 - exp(-delta * 12.0))
	var motion := fallback_motion
	var swing := sin(walk_phase) * motion * 0.72
	var knee := maxf(0.0, -sin(walk_phase)) * motion * 0.62
	var right_knee := maxf(0.0, sin(walk_phase)) * motion * 0.62
	if not is_on_floor():
		swing *= 0.20
		knee = 0.12
		right_knee = 0.12
	left_thigh.rotation.x = lerpf(left_thigh.rotation.x, swing, 1.0 - exp(-delta * 15.0))
	right_thigh.rotation.x = lerpf(right_thigh.rotation.x, -swing, 1.0 - exp(-delta * 15.0))
	left_calf.rotation.x = lerpf(left_calf.rotation.x, knee, 1.0 - exp(-delta * 15.0))
	right_calf.rotation.x = lerpf(right_calf.rotation.x, right_knee, 1.0 - exp(-delta * 15.0))
	left_upper_arm.rotation.x = lerpf(left_upper_arm.rotation.x, -swing * 0.90, 1.0 - exp(-delta * 15.0))
	right_upper_arm.rotation.x = lerpf(right_upper_arm.rotation.x, swing * 0.90, 1.0 - exp(-delta * 15.0))
	left_forearm.rotation.x = lerpf(left_forearm.rotation.x, 0.18 + absf(swing) * 0.12, 1.0 - exp(-delta * 15.0))
	right_forearm.rotation.x = lerpf(right_forearm.rotation.x, 0.18 + absf(swing) * 0.12, 1.0 - exp(-delta * 15.0))
	var target_bob := sin(walk_phase * 2.0) * 0.02 * motion if is_on_floor() else 0.0
	fallback_bob = lerpf(fallback_bob, target_bob, 1.0 - exp(-delta * 18.0))
	visual.position.y = fallback_bob
	head_pivot.rotation.x = lerpf(head_pivot.rotation.x, -velocity.y * 0.012, minf(delta * 8.0, 1.0))

func set_driving(driving: bool) -> void:
	active = not driving
	# Do not jump when leaving a vehicle while Space is already held.
	suppress_jump_until_release = true
	jump_held = false
	fallback_motion = 0.0
	fallback_bob = 0.0
	visual.position.y = 0.0
	gait_initialized = false
	gait_moving = false
	gait_running = false
	gait_rate = 1.0
	gait_lean = 0.0
	gait_turn = 0.0
	previous_travel_speed = 0.0
	gait_acceleration = 0.0
	gait_vertical = 0.0
	if imported_body != null:
		imported_body.position.y = 0.0
		imported_body.rotation.x = 0.0
		imported_body.rotation.z = 0.0
	jump_buffer = 0.0
	ground_grace = 0.0
	landing_remaining = 0.0
	gesture_remaining = 0.0
	gesture = &""
	visible = not driving
	collision_layer = 0 if driving else 2
	collision_mask = 0 if driving else 5
	velocity = Vector3.ZERO


# Optional CC0 humanoid. Use an imported PackedScene if available.
func load_human() -> bool:
	var path := "res://assets/human.glb"
	if npc and npc_variant > 0:
		var variants := ["olive", "burgundy", "navy", "charcoal", "sand", "forest"]
		var candidate := "res://assets/production/npc_%s.glb" % variants[(npc_variant-1)%variants.size()]
		if ResourceLoader.exists(candidate):
			path = candidate
	# A failed clothing variant must not force a geometric placeholder.
	var model := instantiate_human_scene(path)
	if model == null and path != "res://assets/human.glb":
		path = "res://assets/human.glb"
		model = instantiate_human_scene(path)
	if model == null:
		return false
	visual.add_child(model)
	imported_body = model
	apply_human_render_quality(model, npc and npc_variant > 0 and path != "res://assets/human.glb")
	# Most glTF characters face +Z; the controller faces -Z.
	model.rotation.y = PI
	if npc:
		model.scale = Vector3(npc_height, npc_height, npc_height)
	model_status = "CASUAL WALKER"
	if npc and npc_variant > 0 and path == "res://assets/human.glb":
		model_status = "CASUAL WALKER / BASE"
	imported_anim = find_animation_player(model)
	if imported_anim != null:
		for clip in imported_anim.get_animation_list():
			var lower := String(clip).to_lower()
			if "idle" in lower and imported_idle == &"":
				imported_idle = clip
			elif "walk" in lower and imported_walk == &"":
				imported_walk = clip
			elif ("run" in lower or "sprint" in lower or "jog" in lower) and imported_run == &"":
				imported_run = clip
			elif "impact_brace" in lower:
				imported_impact = clip
			elif "jump" in lower:
				imported_jump = clip
			elif "wave" in lower:
				imported_wave = clip
			elif "look_around" in lower:
				imported_look = clip
		for clip in [imported_idle, imported_walk, imported_run]:
			if clip != &"":
				imported_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		if imported_idle != &"":
			imported_anim.play(imported_idle)
			if npc:
				imported_anim.seek(fposmod(float(get_instance_id()) * 0.618034, 1.0) * imported_anim.get_animation(imported_idle).length, true)
		else:
			model_status = "MODEL / NO IDLE"
	else:
		model_status = "MODEL / NO ANIMATION"
	return true

# Reject invalid roots without leaking unattached scene instances.
func instantiate_human_scene(path: String) -> Node3D:
	if not ResourceLoader.exists(path, "PackedScene"):
		return null
	var scene := load(path) as PackedScene
	if scene == null:
		return null
	var root := scene.instantiate()
	if not root is Node3D:
		if root != null:
			root.free()
		return null
	if not has_human_mesh(root):
		root.free()
		return null
	return root as Node3D

func has_human_mesh(node: Node) -> bool:
	if node is MeshInstance3D:
		var instance := node as MeshInstance3D
		if instance.mesh != null and instance.mesh.get_surface_count() > 0:
			return true
	for child in node.get_children():
		if has_human_mesh(child):
			return true
	return false

func find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := find_animation_player(child)
		if found != null:
			return found
	return null

func play_gesture(kind: String) -> void:
	if not active or imported_anim == null or not is_on_floor():
		return
	if Vector2(velocity.x, velocity.z).length() > 0.2:
		return
	var clip := imported_wave if kind == "wave" else imported_look
	if clip == &"":
		return
	gait_initialized = false
	gesture = clip
	gesture_remaining = imported_anim.get_animation(clip).length
	imported_anim.speed_scale = 1.0
	imported_anim.play(clip, 0.2)

func update_human(horizontal_speed: float, delta: float) -> void:
	if imported_anim == null:
		return
	if gesture_remaining > 0.0:
		# Movement or leaving the ground cancels a gesture permanently.
		if horizontal_speed < 0.2 and is_on_floor():
			gesture_remaining -= delta
			if gesture_remaining > 0.0:
				return
		gesture_remaining = 0.0
		gesture = &""
	var clip := imported_idle
	if clip == &"":
		clip = imported_walk if imported_walk != &"" else imported_run
	var rate := 1.0
	# Hysteresis prevents animation flicker near gait thresholds.
	gait_moving = horizontal_speed > (0.10 if gait_moving else 0.22)
	gait_running = horizontal_speed > (2.15 if gait_running else 2.65)
	if gait_moving and imported_walk != &"":
		clip = imported_walk
		rate = clampf(horizontal_speed / (1.55 * (npc_height if npc else 1.0)), 0.45, 2.1)
	if (gait_running or (gait_moving and imported_walk == &"")) and imported_run != &"":
		clip = imported_run
		rate = clampf(horizontal_speed / (3.8 * (npc_height if npc else 1.0)), 0.45, 1.5)
	# Procedural air pose, sampled by vertical speed rather than looping a walk.
	if not is_on_floor() and imported_jump != &"":
		if imported_anim.current_animation != String(imported_jump):
			imported_anim.play(imported_jump, 0.10)
		imported_anim.speed_scale = 0.0
		gait_initialized = false
		var phase := clampf((6.5 - velocity.y) / 13.0, 0.0, 1.0)
		imported_anim.seek(phase * imported_anim.get_animation(imported_jump).length, true)
		return
	# A model with no idle clip must not walk in place while stationary.
	if not gait_moving and imported_idle == &"":
		if clip != &"" and imported_anim.current_animation != String(clip):
			imported_anim.play(clip, 0.18)
		imported_anim.speed_scale = 0.0
		gait_initialized = false
		return
	# Restore normal playback immediately after a sampled airborne pose.
	if imported_jump != &"" and imported_anim.current_animation == String(imported_jump):
		gait_initialized = false
	if landing_remaining > 0.0 and clip != imported_idle:
		rate *= 0.65
	elif not is_on_floor():
		rate = 0.55
	if clip != &"":
		if imported_anim.current_animation != String(clip) or not imported_anim.is_playing():
			var previous := StringName(imported_anim.current_animation)
			var preserve_phase := (previous == imported_walk or previous == imported_run) and (clip == imported_walk or clip == imported_run) and previous != &""
			if preserve_phase:
				var old_length := imported_anim.get_animation(previous).length
				gait_phase = fposmod(imported_anim.current_animation_position / maxf(old_length, 0.001), 1.0)
			var blend := 0.18
			if previous == imported_jump and previous != &"":
				blend = 0.12
			elif preserve_phase:
				blend = 0.24
			elif clip == imported_idle:
				blend = 0.22
			imported_anim.play(clip, blend)
			if preserve_phase:
				imported_anim.seek(gait_phase * imported_anim.get_animation(clip).length, false)
			elif npc and (clip == imported_walk or clip == imported_run):
				imported_anim.seek(fposmod(float(get_instance_id()) * 0.618034, 1.0) * imported_anim.get_animation(clip).length, false)
		if not gait_initialized or clip == imported_idle:
			# Idle must not inherit the slow playback rate of a stopping gait.
			gait_rate = rate
			gait_initialized = true
		else:
			gait_rate = lerpf(gait_rate, rate, 1.0 - exp(-delta * 12.0))
		imported_anim.speed_scale = gait_rate


func react_to_contact(direction: Vector3, impact_speed: float, vehicle_hit: bool) -> bool:
	if not npc or reaction_time > 0.0 or reaction_cooldown > 0.0:
		return false
	if imported_body != null:
		imported_body.rotation.x = 0.0
		imported_body.rotation.z = 0.0
		imported_body.position.y = 0.0
	gait_vertical = 0.0
	gait_acceleration = 0.0
	previous_travel_speed = 0.0
	gait_lean = 0.0
	gait_turn = 0.0
	gait_initialized = false
	gesture_remaining = 0.0
	gesture = &""
	reaction_impact_speed = maxf(0.0, impact_speed)
	reaction_fall = (vehicle_hit and impact_speed > 3.5) or (not vehicle_hit and impact_speed > 3.3)
	reaction_duration = clampf(2.2 + impact_speed * 0.065, 2.4, 3.8) if reaction_fall else 0.55
	reaction_time = reaction_duration
	reaction_cooldown = reaction_duration + 0.8
	reaction_axis = -1.0 if direction.dot(visual.global_transform.basis.x) >= 0.0 else 1.0
	fall_direction = Vector3(direction.x,0.0,direction.z).normalized()
	fall_yaw = visual.rotation.y
	avoidance_time = 0.0
	var push_speed := clampf(impact_speed*0.55,1.0,6.2) if vehicle_hit else clampf(impact_speed*0.7,0.9,2.7)
	reaction_velocity = fall_direction * push_speed
	if reaction_fall and vehicle_hit:
		velocity.y = clampf(impact_speed*0.09,0.7,2.3)
	if imported_anim != null:
		if reaction_fall and imported_impact != &"":
			imported_anim.play(imported_impact,0.0)
		elif imported_walk != &"" and not reaction_fall:
			imported_anim.play(imported_walk,0.1)
		elif imported_idle != &"":
			imported_anim.play(imported_idle,0.1)
		imported_anim.speed_scale = 0.0 if reaction_fall else 1.0
	return true

# V63: lower the physical collision envelope during a fall, not just the mesh.
func set_reaction_collider(tilt_amount: float) -> void:
	if body_collider == null:
		return
	var capsule := body_collider.shape as CapsuleShape3D
	if capsule == null:
		return
	var target_height := lerpf(standing_height, standing_radius * 2.0, sin(clampf(tilt_amount, 0.0, PI * 0.5)))
	capsule.height = target_height
	body_collider.position.y = target_height * 0.5

func can_restore_standing_collider() -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = standing_radius
	shape.height = standing_height
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, global_position + Vector3.UP * (standing_height * 0.5 + 0.04))
	query.collision_mask = collision_mask
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()

func update_reaction(delta: float) -> void:
	var next_time := maxf(0.0, reaction_time - delta)
	# Hold the current recovery pose if clearance is lost. Never rewind the
	# animation or suddenly lower the body when an obstacle moves overhead.
	if reaction_fall and next_time < 1.15 and (not is_on_floor() or not can_restore_standing_collider()):
		next_time = minf(reaction_time, maxf(next_time, 1.15))
		reaction_cooldown = maxf(reaction_cooldown, 2.0)
	reaction_time = next_time
	var elapsed := reaction_duration-reaction_time
	velocity.x = reaction_velocity.x
	velocity.z = reaction_velocity.z
	if is_on_floor() and velocity.y <= 0.0:
		velocity.y = -0.5
	else:
		velocity.y -= 21.0*delta
	move_and_slide()
	# Ground friction acts on the actual post-collision motion; walls stop the slide.
	var actual := get_real_velocity()
	actual.y = 0.0
	if get_slide_collision_count() > 0:
		for i in range(get_slide_collision_count()):
			var normal := get_slide_collision(i).get_normal()
			if absf(normal.y) < 0.55 and reaction_velocity.dot(normal) < 0.0:
				reaction_velocity = reaction_velocity.slide(normal)
				reaction_velocity.y = 0.0
	var drag := 4.8 if reaction_fall else 7.0
	if not is_on_floor():
		drag *= 0.18
	else:
		reaction_velocity = reaction_velocity.limit_length(actual.length() + 0.15)
	reaction_velocity = reaction_velocity.move_toward(Vector3.ZERO, delta * drag)
	var amount := sin(clampf(elapsed/reaction_duration,0.0,1.0)*PI)*0.28
	if reaction_fall:
		var fall_seconds := lerpf(0.52, 0.28, clampf(reaction_impact_speed / 18.0, 0.0, 1.0))
		amount = smoothstep(0.0,fall_seconds,elapsed)*(1.0-smoothstep(reaction_duration-1.15,reaction_duration,elapsed))*1.48
		if imported_anim != null and imported_impact != &"":
			var clip_length := imported_anim.get_animation(imported_impact).length
			# Synchronize the limb recovery with the variable reaction duration.
			var phase := clampf(elapsed / maxf(reaction_duration, 0.001), 0.0, 1.0)
			imported_anim.seek(phase * clip_length, true)
		# Rotate around the body's center toward the direction of impact.
		var tilt_axis := Vector3.UP.cross(fall_direction).normalized()
		if tilt_axis.length_squared() < 0.1:
			tilt_axis = Vector3.RIGHT
		var tilt := Basis(tilt_axis,amount)
		visual.basis = tilt * Basis(Vector3.UP,fall_yaw)
		set_reaction_collider(amount)
		var center := Vector3.UP * 0.88 * npc_height
		var desired_center := Vector3.UP * lerpf(center.y,0.35,sin(amount))
		visual.position = desired_center - tilt * center
	else:
		visual.rotation.z = reaction_axis*amount
		if imported_anim != null and imported_walk != &"" and imported_anim.current_animation == imported_walk:
			imported_anim.speed_scale = clampf(reaction_velocity.length() / 1.35, 0.35, 1.5)
		visual.position.y = 0.0
	if reaction_time <= 0.0:
		# Recovery can be extended by obstacles; retain a full grace period.
		reaction_cooldown = maxf(reaction_cooldown, 0.8)
		previous_travel_speed = 0.0
		fallback_motion = 0.0
		fallback_bob = 0.0
		gait_initialized = false
		gait_moving = false
		gait_running = false
		set_reaction_collider(0.0)
		visual.rotation = Vector3(0,fall_yaw,0)
		visual.position = Vector3.ZERO
		if imported_anim != null:
			imported_anim.speed_scale = 1.0
			if imported_idle != &"":
				imported_anim.play(imported_idle,0.15)
		pause_time = 0.35
		patrol_direction *= -1.0

func avoid_vehicle(direction: Vector3) -> void:
	if not npc or reaction_time > 0.0 or direction.length_squared() < 0.1:
		return
	avoidance = direction.normalized()
	avoidance_time = 0.65

# V47: improve texture sampling on imported characters without changing shared materials.
func apply_human_render_quality(node: Node, use_variant_colors: bool) -> void:
	if node is MeshInstance3D:
		var instance := node as MeshInstance3D
		if instance.mesh != null:
			for surface in range(instance.mesh.get_surface_count()):
				var original := instance.get_active_material(surface) as StandardMaterial3D
				if original != null:
					var quality := original.duplicate() as StandardMaterial3D
					quality.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
					if use_variant_colors and instance.mesh is ArrayMesh:
						var array_mesh := instance.mesh as ArrayMesh
						if (array_mesh.surface_get_format(surface) & Mesh.ARRAY_FORMAT_COLOR) != 0:
							quality.vertex_color_use_as_albedo = true
					instance.set_surface_override_material(surface, quality)
	for child in node.get_children():
		apply_human_render_quality(child, use_variant_colors)
