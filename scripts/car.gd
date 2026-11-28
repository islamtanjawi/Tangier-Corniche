extends CharacterBody3D

const G = preload("res://scripts/geometry.gd")
var driving := false
var is_taxi := false
var claimed := false
var vehicle_style := 0
const SEDAN_ART = preload("res://assets/production/v27_sedan_body.glb")
const HATCH_ART = preload("res://assets/production/v27_hatch_body.glb")
const SUV_ART = preload("res://assets/production/v53_suv_body.glb")
const WAGON_ART = preload("res://assets/production/v53_wagon_body.glb")
var model_path := "" # Optional full-car override; authored body is the default.
var traffic := false
var geo_a := Vector3.ZERO
var geo_b := Vector3.ZERO
var geo_forward := true
var traffic_path: Array[Vector3] = []
var traffic_index := 1
var traffic_step := 1
var traffic_speed := 12.0
var traffic_target_speed := 0.0
var traffic_direction := 1.0
var traffic_lane := 3.0
var observer: Node3D
var controlled_car: Node3D
var speed := 0.0
var paint_color := Color("345f82")
var wheels: Array[Node3D] = []
var wheel_roll := 0.0
var steer := 0.0
var steering_angle := 0.0
const WHEELBASE := 2.90
const FRONT_TRACK := 1.62
var visual: Node3D
var imported_vehicle := false
var taxi_wheels: Array[Node3D] = []
var taxi_wheel_bases: Array[Basis] = []
var taxi_roll := 0.0
var body_paint: StandardMaterial3D
var lateral_speed := 0.0
var previous_speed := 0.0
var pitch_rate := 0.0
var roll_rate := 0.0
var road_wetness := 0.0
var brake_active := false
var direction_change_hold := false
var headlights: Array[SpotLight3D] = []
var headlight_material: StandardMaterial3D
var tail_material: StandardMaterial3D
var reverse_material: StandardMaterial3D
var cabin_wheel: Node3D
var headlamps_on := false
var brake_disc_material: StandardMaterial3D

func _ready() -> void:
	floor_snap_length = 0.45
	var body_height := 1.80 if vehicle_style == 2 else (1.60 if vehicle_style == 3 else 1.46)
	G.shape(self, Vector3(0, body_height * 0.5, 0), Vector3(2.22, body_height, 4.60))
	visual = Node3D.new()
	add_child(visual)
	var paint = G.material(paint_color, 0.19, 0.52)
	body_paint = paint
	paint.clearcoat_enabled = true
	paint.clearcoat = 0.8
	paint.clearcoat_roughness = 0.12
	var glass = G.material(Color("243a47"), 0.14, 0.42)
	var trim = G.material(Color("1f2327"))
	var silver = G.material(Color("b8c1c7"), 0.22, 0.78)
	var tire = G.material(Color("17191b"), 0.91)
	brake_disc_material = G.material(Color("777d82"), 0.38, 0.82)
	var lights = G.material(Color("fff1d0"), 0.25)
	var rear = G.material(Color("b11b24"), 0.22)
	# V27 authored offline geometry, with wheel openings and separate surfaces.
	var art_scene: PackedScene = HATCH_ART if vehicle_style == 1 else SEDAN_ART
	if vehicle_style == 2:
		art_scene = SUV_ART
	elif vehicle_style == 3:
		art_scene = WAGON_ART
	var art := art_scene.instantiate() as Node3D
	visual.add_child(art)
	for item in art.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := item as MeshInstance3D
		var surface_name := str(mesh_node.name).to_lower()
		if surface_name.begins_with("bodypaint"):
			mesh_node.material_override = paint
		elif surface_name.begins_with("glass"):
			mesh_node.material_override = glass
		elif surface_name.begins_with("headlamp"):
			mesh_node.material_override = lights
		elif surface_name.begins_with("taillamp"):
			mesh_node.material_override = rear
	for end in [-1.0, 1.0]:
		var number := Label3D.new()
		number.text = "TANGER  018"
		number.font_size = 32
		number.pixel_size = 0.0021
		number.modulate = Color("16191b")
		number.outline_size = 0
		visual.add_child(number)
		number.position = Vector3(0,0.45,end*2.28)
		number.rotation.y = 0.0 if end > 0.0 else PI
	make_cabin_details(trim, silver, body_height)
	reverse_material = G.material(Color("dce5e8"), 0.25)
	reverse_material.emission = Color("e8f4ff")
	for x in [-0.58, 0.58]:
		G.box(visual, Vector3(x, 0.65, 2.27), Vector3(0.16, 0.07, 0.025), reverse_material)
	headlight_material = lights
	tail_material = rear
	headlight_material.emission = Color("fff1d0")
	tail_material.emission = Color("ff2020")
	for x in [-0.73,0.73]:
		var beam := SpotLight3D.new()
		beam.light_color = Color("fff3dd")
		beam.light_energy = 2.8
		beam.spot_range = 35.0
		beam.spot_angle = 30.0
		beam.rotation_degrees.x = -5.0
		beam.visible = false
		visual.add_child(beam)
		beam.position = Vector3(x,0.72,-2.28)
		headlights.append(beam)
	add_to_group("weather_vehicles")
	# Wheels.
	for z in [-1.45, 1.45]:
		for x in [-FRONT_TRACK * 0.5, FRONT_TRACK * 0.5]:
			var pivot := Node3D.new()
			visual.add_child(pivot)
			pivot.position = Vector3(x, 0.372, z)
			var roll := Node3D.new()
			pivot.add_child(roll)
			make_tire(roll, tire)
			# V89: rotating brake rotor and stationary caliper behind the spokes.
			var rotor := G.cylinder(roll, Vector3(signf(x) * 0.075, 0, 0), 0.205, 0.024, brake_disc_material, 48)
			rotor.rotation.z = PI / 2.0
			var caliper := G.material(Color("45494d"), 0.48, 0.35)
			G.box(pivot, Vector3(signf(x) * 0.09, 0.13, 0.12), Vector3(0.065, 0.11, 0.085), caliper)
			var rim = G.cylinder(roll, Vector3(signf(x) * 0.10, 0, 0), 0.255, 0.025, trim, 48)
			rim.rotation.z = PI / 2.0
			var hub := G.cylinder(roll, Vector3(signf(x) * 0.156, 0, 0), 0.065, 0.03, silver, 24)
			hub.rotation.z = PI / 2.0
			for i in range(10):
				var angle := float(i) * TAU / 10.0
				var spoke = G.box(roll, Vector3(signf(x) * 0.135, cos(angle)*0.151, sin(angle)*0.151), Vector3(0.028, 0.19, 0.045), silver)
				spoke.rotation.x = angle
			wheels.append(pivot)
	if is_taxi:
		make_taxi_sign()
	else:
		load_production_vehicle()

func make_taxi_sign() -> void:
	var sign_mat := G.material(Color("eee8d4"), 0.45)
	G.box(visual, Vector3(0,1.65,0), Vector3(0.48,0.16,0.24), sign_mat)
	for side in [-1.0, 1.0]:
		var label := Label3D.new()
		label.text = "TAXI"
		label.font_size = 36
		label.pixel_size = 0.0025
		label.modulate = Color("172d40")
		label.outline_size = 0
		visual.add_child(label)
		label.position = Vector3(0,1.65,side*0.125)
		label.rotation.y = 0.0 if side > 0.0 else PI

# Approximate friction ellipse: cornering consumes part of the braking/traction budget.
func longitudinal_grip(current_speed: float, grip: float) -> float:
	var lateral_limit := 8.0 * grip
	var lateral_demand := absf(current_speed * current_speed * tan(steering_angle) / WHEELBASE)
	var usage := clampf(lateral_demand / maxf(lateral_limit, 0.01), 0.0, 0.95)
	return 9.0 * grip * sqrt(1.0 - usage * usage)

# Ackermann geometry for the authored front axle; positive yaw turns left.
func front_wheel_angle(center_angle: float, lateral_offset: float) -> float:
	if absf(center_angle) < 0.00001:
		return 0.0
	var radius := WHEELBASE / tan(absf(center_angle))
	var wheel_radius := maxf(0.01, radius + signf(center_angle) * lateral_offset)
	return signf(center_angle) * atan(WHEELBASE / wheel_radius)

func drive_acceleration(current_speed: float, throttle: float, grip: float) -> float:
	var power := 9.0
	match vehicle_style:
		1: power = 8.0
		2: power = 7.0
		3: power = 7.8
	var rate := power * (1.0 - 0.65 * clampf(absf(current_speed) / 38.0, 0.0, 1.0))
	if throttle < 0.0:
		rate = 5.0
	var budget := longitudinal_grip(current_speed, grip) if driving and not traffic else 9.0 * grip
	return minf(rate, budget)

func route_destination() -> Vector3:
	if traffic_path.size() < 2:
		return geo_b if geo_forward else geo_a
	var point := traffic_path[traffic_index]
	var previous := traffic_path[traffic_index - traffic_step]
	var direction := point - previous
	direction.y = 0.0
	if direction.length_squared() < 0.0001:
		return point
	direction = direction.normalized()
	var normal := Vector3(-direction.z, 0.0, direction.x)
	# Join adjacent lane offsets at bends rather than jumping between them.
	var next_index := traffic_index + traffic_step
	if next_index >= 0 and next_index < traffic_path.size():
		var outgoing := traffic_path[next_index] - point
		outgoing.y = 0.0
		if outgoing.length_squared() >= 0.0001:
			outgoing = outgoing.normalized()
			var next_normal := Vector3(-outgoing.z, 0.0, outgoing.x)
			var bisector := normal + next_normal
			if bisector.length_squared() > 0.25:
				bisector = bisector.normalized()
				return point + bisector * minf(4.05, 2.7 / maxf(0.1, bisector.dot(normal)))
	return point + normal * 2.7

func _physics_process(delta: float) -> void:
	var throttle := 0.0
	var steering := 0.0
	var brake := false
	var traffic_yaw_rate := 0.0
	if driving and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
			throttle += 1.0
		if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
			throttle -= 1.0
		if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
			steering += 1.0
		if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
			steering -= 1.0
		brake = Input.is_physical_key_pressed(KEY_SPACE)
	if traffic:
		var destination := route_destination()
		var offset := destination - global_position
		offset.y = 0.0
		if offset.length() < 4.0:
			if traffic_path.size() >= 2:
				if traffic_index + traffic_step >= traffic_path.size() or traffic_index + traffic_step < 0:
					traffic_step = -traffic_step
					speed = 0.0
				traffic_index += traffic_step
			else:
				geo_forward = not geo_forward
				speed = 0.0
			destination = route_destination()
			offset = destination - global_position
			offset.y = 0.0
		var angle := atan2(-offset.x,-offset.z)
		var old_yaw := rotation.y
		rotation.y = lerp_angle(old_yaw, angle, 1.0 - exp(-delta * 2.0))
		traffic_yaw_rate = wrapf(rotation.y - old_yaw, -PI, PI) / maxf(delta, 0.001)
		var forward_check := -global_transform.basis.z
		var wet_grip := lerpf(1.0, 0.65, clampf(road_wetness, 0.0, 1.0))
		var lookahead := maxf(12.0, speed * 1.2 + speed * speed / (2.0 * 5.0 * wet_grip) + 5.0)
		traffic_target_speed = traffic_speed
		# Anticipate bends rather than braking only after turning.
		if traffic_path.size() >= 2:
			var next_index := traffic_index + traffic_step
			# Brake before the end of a route, where traffic must reverse direction.
			if next_index < 0 or next_index >= traffic_path.size():
				var terminal_speed := sqrt(2.0 * 3.0 * wet_grip * maxf(0.0, offset.length() - 3.5))
				traffic_target_speed = minf(traffic_target_speed, terminal_speed)
			else:
				var incoming := traffic_path[traffic_index] - traffic_path[traffic_index - traffic_step]
				var outgoing := traffic_path[next_index] - traffic_path[traffic_index]
				incoming.y = 0.0
				outgoing.y = 0.0
				if incoming.length_squared() > 0.01 and outgoing.length_squared() > 0.01:
					var bend := incoming.angle_to(outgoing)
					var corner_speed := lerpf(traffic_speed, 2.5, clampf(bend / (PI * 0.5), 0.0, 1.0))
					var approach := sqrt(corner_speed * corner_speed + 2.0 * 3.0 * wet_grip * maxf(0.0, offset.length() - 4.0))
					traffic_target_speed = minf(traffic_target_speed, approach)
		else:
			# Legacy two-point routes also reverse at their endpoints.
			var terminal_speed := sqrt(2.0 * 3.0 * wet_grip * maxf(0.0, offset.length() - 3.5))
			traffic_target_speed = minf(traffic_target_speed, terminal_speed)
		# Three rays cover the vehicle width and allow gradual following.
		for side in [-0.75, 0.0, 0.75]:
			var origin := global_position + forward_check * 2.35 + global_transform.basis.x * float(side) + Vector3.UP * 0.7
			var query := PhysicsRayQueryParameters3D.create(origin, origin + forward_check * lookahead, 15, [get_rid()])
			var hit := get_world_3d().direct_space_state.intersect_ray(query)
			if not hit.is_empty():
				var hit_position: Vector3 = hit["position"]
				var gap := maxf(0.0, origin.distance_to(hit_position) - 3.0)
				traffic_target_speed = minf(traffic_target_speed, minf(sqrt(2.0 * 5.0 * wet_grip * gap), gap / 1.4))
		for signal_node in get_tree().get_nodes_in_group("traffic_signals"):
			traffic_target_speed = minf(traffic_target_speed, float(signal_node.call("speed_cap", global_position, forward_check, speed, wet_grip)))
		var heading_error := absf(wrapf(angle - rotation.y, -PI, PI))
		traffic_target_speed *= clampf(1.0 - heading_error / 0.55, 0.0, 1.0)
		brake = traffic_target_speed < speed - 0.3
		throttle = 1.0
	# Opposite pedal brakes first; release or change pedal to clear the latch.
	if is_zero_approx(throttle) or speed * throttle > 0.35:
		direction_change_hold = false
	elif driving and not traffic and speed * throttle < -0.35:
		direction_change_hold = true
	if not driving or traffic:
		direction_change_hold = false
	brake = brake or direction_change_hold
	brake_active = brake
	var grip := lerpf(1.0, 0.65, clampf(road_wetness, 0.0, 1.0))
	steer = lerpf(steer, steering, 1.0-exp(-delta*6.0))
	# Use current steering input for the shared tire budget before changing speed.
	if driving and not traffic:
		steering_angle = steer * minf(0.55, atan(WHEELBASE * 8.0 * grip / maxf(speed * speed, 1.0)))
	if brake:
		var brake_target := minf(speed, traffic_target_speed) if traffic else 0.0
		var brake_rate := (9.0 if traffic_target_speed < 0.5 else 5.0) if traffic else 9.0
		var brake_budget := longitudinal_grip(speed, grip) if driving and not traffic else 9.0 * grip
		speed = move_toward(speed, brake_target, minf(brake_rate * grip, brake_budget) * delta)
	elif throttle != 0.0:
		var target := 38.0 if throttle > 0.0 else -10.5
		if traffic:
			target = traffic_target_speed
		# V82: vehicle-specific power delivery and a shared tire grip budget.
		var rate := drive_acceleration(speed, throttle, grip)
		if signf(speed) != signf(throttle) and absf(speed) > 0.5:
			rate = 9.0 * grip
		if traffic and target < speed:
			rate = 5.0 * grip
		speed = move_toward(speed, target, rate * delta)
	else:
		speed = move_toward(speed, 0.0, (0.55 + 0.0025 * speed * speed if driving else 11.0) * delta)
	# Limit steering by available lateral acceleration, including wet roads.
	var steering_limit := minf(0.55, atan(WHEELBASE * 8.0 * grip / maxf(speed * speed, 1.0)))
	steering_angle = steer * steering_limit
	if traffic:
		# Match visible front wheels to the actual AI yaw, without steering twice.
		var visual_turn := clampf(atan(WHEELBASE * traffic_yaw_rate / maxf(absf(speed), 1.0)), -0.55, 0.55)
		steering_angle = visual_turn
	if driving and not traffic and absf(speed) > 0.15:
		var yaw_rate := speed * tan(steering_angle) / WHEELBASE
		var grip_limit := 8.0 * grip / maxf(absf(speed), 1.0)
		rotation.y += clampf(yaw_rate,-grip_limit,grip_limit)*delta
	var forward := -global_transform.basis.z
	var right := global_transform.basis.x
	var start_position := global_position
	var slip_target := -steer * speed * (1.0 - grip) * 0.22 if driving else 0.0
	lateral_speed = lerpf(lateral_speed, slip_target, 1.0-exp(-delta*5.0))
	velocity.x = forward.x * speed + right.x * lateral_speed
	velocity.z = forward.z * speed + right.z * lateral_speed
	var acceleration := (speed - previous_speed) / maxf(delta,0.001)
	previous_speed = speed
	# V43: damped visual chassis response; collision body remains upright.
	var pitch_target := clampf(acceleration * 0.003, -0.055, 0.055)
	var lateral_accel := speed * speed * tan(steering_angle) / WHEELBASE
	var roll_target := clampf(-lateral_accel * 0.012, -0.09, 0.09)
	var steps := maxi(1, ceili(delta / 0.008))
	var dt := delta / float(steps)
	for step in range(steps):
		pitch_rate += ((pitch_target - visual.rotation.x) * 85.0 - pitch_rate * 15.0) * dt
		roll_rate += ((roll_target - visual.rotation.z) * 70.0 - roll_rate * 13.0) * dt
		visual.rotation.x += pitch_rate * dt
		visual.rotation.z += roll_rate * dt
	if is_on_floor():
		velocity.y = -0.5
	else:
		velocity.y -= delta * 19.0
	move_and_slide()
	for i in range(get_slide_collision_count()):
		var hit := get_slide_collision(i)
		if absf(hit.get_normal().y) < 0.5:
			# Retain tangential motion, lose the blocked component.
			var impact_speed: float = absf(speed)
			speed = signf(speed) * clampf(velocity.dot(forward) * signf(speed), 0.0, impact_speed)
			# A substantial impact should illuminate the brake lamps this tick.
			brake_active = brake_active or impact_speed - absf(speed) > 1.5
			lateral_speed = velocity.dot(right)
			# Feed the lost forward speed into the next suspension update.
			# Avoid an artificial acceleration spike when recovering from impact.
			previous_speed = speed
			var impact_delta := impact_speed - absf(speed)
			pitch_rate -= clampf(impact_delta * 0.025, 0.0, 0.30) * signf(forward.dot(-hit.get_normal()))
			break
	if is_instance_valid(cabin_wheel):
		cabin_wheel.rotation.z = -steering_angle * 2.8
	if is_instance_valid(reverse_material):
		reverse_material.emission_enabled = speed < -0.15
		reverse_material.emission_energy_multiplier = 1.8
	# Illuminate lamps for automatic traffic deceleration as well as pedal braking.
	if traffic and acceleration < -1.0:
		brake_active = true
	update_tail_lamps()
	var travelled := (global_position - start_position).dot(forward)
	wheel_roll = fposmod(wheel_roll - travelled / 0.37, TAU)
	for i in range(wheels.size()):
		wheels[i].rotation.y = front_wheel_angle(steering_angle, wheels[i].position.x) if i < 2 else 0.0
		var roll := wheels[i].get_child(0) as Node3D
		roll.rotation.x = wheel_roll

	if not taxi_wheels.is_empty():
		taxi_roll = fposmod(taxi_roll - travelled / 0.30, TAU)
		for i in range(taxi_wheels.size()):
			var turn := steering_angle if i < 2 else 0.0
			taxi_wheels[i].basis = Basis(Vector3.UP, turn) * taxi_wheel_bases[i] * Basis(Vector3.RIGHT, taxi_roll if i % 2 == 0 else -taxi_roll)

# Cross-sections: z, half-width, center Y, half-height. Smooth superellipse.
func loft(parent: Node3D, rings: Array[Vector4], mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 64
	st.set_smooth_group(0)
	for j in range(rings.size()-1):
		for i in range(sides):
			var a := float(i)*TAU/sides
			var b := float(i+1)*TAU/sides
			var v0 := ring_point(rings[j],a)
			var v1 := ring_point(rings[j],b)
			var v2 := ring_point(rings[j+1],a)
			var v3 := ring_point(rings[j+1],b)
			for v in [v0,v2,v1,v1,v2,v3]:
				st.add_vertex(v)
	# Close both ends; use separate smoothing groups for the end faces.
	st.set_smooth_group(1)
	for i in range(sides):
		var a := float(i)*TAU/sides
		var b := float(i+1)*TAU/sides
		var front := rings[0]
		var back := rings[rings.size()-1]
		for v in [Vector3(0,front.z,front.x),ring_point(front,a),ring_point(front,b)]:
			st.add_vertex(v)
		for v in [Vector3(0,back.z,back.x),ring_point(back,b),ring_point(back,a)]:
			st.add_vertex(v)
	st.index()
	st.generate_normals()
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = st.commit()
	mesh_instance.material_override = mat
	parent.add_child(mesh_instance)

func ring_point(ring: Vector4, angle: float) -> Vector3:
	var x := cos(angle)
	var y := sin(angle)
	return Vector3(signf(x)*pow(absf(x),0.55)*ring.y,ring.z+signf(y)*pow(absf(y),0.55)*ring.w,ring.x)

func update_tail_lamps() -> void:
	if is_instance_valid(tail_material):
		tail_material.emission_enabled = headlamps_on or brake_active
		tail_material.emission_energy_multiplier = 3.0 if brake_active else 1.1

func set_headlights(enabled: bool, observer_position: Vector3) -> void:
	headlamps_on = enabled
	var near := global_position.distance_squared_to(observer_position) < 6400.0
	headlight_material.emission_enabled = enabled
	headlight_material.emission_energy_multiplier = 2.5
	update_tail_lamps()
	for beam in headlights:
		beam.visible = enabled and near and (driving or traffic or absf(speed) > 0.5) and is_visible_in_tree()


# Imported art is independent from the physics controller. A full car GLB
# must include its wheels and face local -Z. Its size is normalized to 4.45 m.
func load_production_vehicle() -> void:
	var path := model_path
	if path.is_empty() or not ResourceLoader.exists(path):
		return
	var packed := load(path) as PackedScene
	if packed == null:
		return
	var model := packed.instantiate() as Node3D
	if model == null:
		return
	visual.add_child(model)
	var bounds := AABB()
	var found := false
	for item in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := item as MeshInstance3D
		if mesh_node.mesh == null:
			continue
		var local_transform := visual.global_transform.affine_inverse() * mesh_node.global_transform
		var box: AABB = local_transform * mesh_node.get_aabb()
		bounds = bounds.merge(box) if found else box
		found = true
	if not found or bounds.size.z < 0.01:
		model.queue_free()
		return
	var factor := 4.45 / bounds.size.z
	model.scale *= factor
	model.position -= Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z) * factor
	for child in visual.get_children():
		if child != model and not child is Light3D and child is Node3D:
			(child as Node3D).hide()
	if path.ends_with("/taxi.glb"):
		model.rotation.y = PI
		model.position = Vector3(bounds.get_center().x, -bounds.position.y, bounds.get_center().z) * factor
		for wheel_name in ["wheel_FL", "wheel_FR", "wheel_RL", "wheel_RR"]:
			var wheel := model.find_child(wheel_name, true, false) as Node3D
			if wheel != null:
				taxi_wheels.append(wheel)
				taxi_wheel_bases.append(wheel.basis)
		if taxi_wheels.size() != 4:
			taxi_wheels.clear()
			taxi_wheel_bases.clear()
	imported_vehicle = true

# Rounded tire profile, with real annular sidewalls rather than a flat cylinder.
func make_tire(parent: Node3D, material: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var profile := [Vector2(-0.122,0.254),Vector2(-0.134,0.295),Vector2(-0.123,0.337),Vector2(-0.091,0.366),Vector2(-0.055,0.372),Vector2(0.055,0.372),Vector2(0.091,0.366),Vector2(0.123,0.337),Vector2(0.134,0.295),Vector2(0.122,0.254)]
	for j in range(profile.size()):
		var a: Vector2 = profile[j]
		var b: Vector2 = profile[(j+1)%profile.size()]
		for i in range(64):
			var t0 := float(i)*TAU/64.0
			var t1 := float(i+1)*TAU/64.0
			var p0 := Vector3(a.x,a.y*cos(t0),a.y*sin(t0))
			var p1 := Vector3(a.x,a.y*cos(t1),a.y*sin(t1))
			var p2 := Vector3(b.x,b.y*cos(t0),b.y*sin(t0))
			var p3 := Vector3(b.x,b.y*cos(t1),b.y*sin(t1))
			for v in [p0,p2,p1,p1,p2,p3]:
				st.add_vertex(v)
	st.index()
	st.generate_normals()
	var instance := MeshInstance3D.new()
	instance.mesh = st.commit()
	instance.material_override = material
	parent.add_child(instance)

# Clear all transient driving state when returning to spawn.
func reset_motion() -> void:
	speed = 0.0
	lateral_speed = 0.0
	previous_speed = 0.0
	velocity = Vector3.ZERO
	steer = 0.0
	steering_angle = 0.0
	pitch_rate = 0.0
	roll_rate = 0.0
	brake_active = false
	direction_change_hold = false
	update_tail_lamps()
	if is_instance_valid(reverse_material):
		reverse_material.emission_enabled = false
	if is_instance_valid(visual):
		visual.rotation.x = 0.0
		visual.rotation.z = 0.0


# V74: cabin and exterior details for the authored vehicle bodies only.
func make_cabin_details(trim: Material, silver: Material, body_height: float) -> void:
	var cabin := Node3D.new()
	visual.add_child(cabin)
	var fabric := G.material(Color("35383c"), 0.94)
	var seat_y := body_height * 0.43
	for x in [-0.39, 0.39]:
		for z in [-0.18, 0.75]:
			G.box(cabin, Vector3(x, seat_y, z), Vector3(0.43, 0.13, 0.40), fabric)
			var back := G.box(cabin, Vector3(x, seat_y + 0.23, z + 0.18), Vector3(0.42, 0.43, 0.12), fabric)
			back.rotation.x = -0.12
			G.box(cabin, Vector3(x, seat_y + 0.48, z + 0.21), Vector3(0.23, 0.14, 0.12), fabric)
	G.box(cabin, Vector3(0, seat_y + 0.22, -0.66), Vector3(1.36, 0.17, 0.24), trim)
	cabin_wheel = Node3D.new()
	cabin.add_child(cabin_wheel)
	cabin_wheel.position = Vector3(-0.39, seat_y + 0.30, -0.48)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.12
	torus.outer_radius = 0.16
	ring.mesh = torus
	ring.material_override = trim
	cabin_wheel.add_child(ring)
	ring.rotation.x = PI / 2.0
	G.box(cabin_wheel, Vector3.ZERO, Vector3(0.24, 0.035, 0.035), trim)
	for side in [-1.0, 1.0]:
		G.box(cabin, Vector3(side * 0.99, body_height * 0.72, -0.56), Vector3(0.23, 0.12, 0.16), trim)
		G.box(cabin, Vector3(side * 1.04, body_height * 0.72, -0.47), Vector3(0.14, 0.08, 0.012), silver)
