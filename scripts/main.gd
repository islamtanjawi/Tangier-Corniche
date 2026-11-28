extends Node3D

const Soundscape = preload("res://scripts/soundscape.gd")
const MenuScript = preload("res://scripts/menu.gd")
const WorldScript = preload("res://scripts/geo_world.gd")
const PlayerScript = preload("res://scripts/player.gd")
const CarScript = preload("res://scripts/car.gd")
const CombatScript = preload("res://scripts/combat.gd")
var combat: Node3D
const WantedScript = preload("res://scripts/wanted.gd")
var wanted: Node3D
const MissionScript = preload("res://scripts/mission.gd")
var mission: Node3D
const WeatherScript = preload("res://scripts/weather.gd")
var weather: Node3D
var weather_label: Label
const PlacesScript = preload("res://scripts/places.gd")
var places: Node3D
var place_action := 0
const MapScript = preload("res://scripts/minimap.gd")
var city: Node3D
var traffic_cars: Array[CharacterBody3D] = []
var pedestrians: Array[CharacterBody3D] = []
var player: CharacterBody3D
var car: CharacterBody3D
var starter_car: CharacterBody3D
var civilian_cars: Array[CharacterBody3D] = []
var camera: Camera3D
var minimap: Control
var status: Label
var prompt: Label
var details: Label
var help_panel: PanelContainer
var title_label: Label
var yaw := 0.0
var pitch := 0.27
var in_car := false
var camera_initialized := false
var smooth_focus := Vector3.ZERO
var camera_aim_blend := 0.0
var interact_requested := false
var camera_distance := 4.2
var camera_orbit_idle := 0.0
var camera_speed_extension := 0.0
var camera_reverse_view := false
var camera_pitch_home := 0.27
var camera_focus_height := 1.25
var camera_clearance := 0.0
var camera_probe := SphereShape3D.new()
var quality_high := true
var shadows_override := true
var spawn_player := Vector3(8,0.3,15.0)
var spawn_car := Vector3(8,0.15,8.8)

var geo: Dictionary
var spawn_yaw := 0.0
var training_origin := Vector3.ZERO
func geo_point(p: Array, height: float = 0.15) -> Vector3:
	return Vector3(float(p[0]),height,float(p[1]))
func _ready() -> void:
	geo = JSON.parse_string(FileAccess.get_file_as_string("res://assets/geography/metadata.json"))
	spawn_player = geo_point(geo["spawn"])
	spawn_car = geo_point(geo["car"])
	spawn_yaw = float(geo["yaw"])
	yaw = spawn_yaw
	training_origin = geo_point(geo["training_point"])
	city = WorldScript.new()
	city.set("meta",geo)
	city.name = "CornicheWorld"
	add_child(city)
	player = PlayerScript.new()
	player.name = "Player"
	player.position = spawn_player
	player.collision_layer = 2
	player.collision_mask = 5
	add_child(player)
	car = CarScript.new()
	car.name = "DriveableCar"
	car.position = spawn_car
	car.rotation.y = spawn_yaw
	car.collision_layer = 4
	car.collision_mask = 1
	add_child(car)
	starter_car = car
	civilian_cars.append(car)
	for i in range(mini(6, geo["park_points"].size())):
		var parked: CharacterBody3D = CarScript.new()
		parked.name = "ParkedCar" + str(i)
		parked.set("vehicle_style", i % 4)
		parked.set("paint_color", [Color("9f393a"),Color("b9bfc6"),Color("32383e"),Color("c4ad80"),Color("316b66"),Color("e1e2d9")][i])
		parked.position = geo_point(geo["park_points"][i])
		parked.rotation.y = float(geo["park_points"][i][2])
		parked.collision_layer = 4
		parked.collision_mask = 1
		add_child(parked)
		parked.add_to_group("road_vehicles")
		parked.collision_mask = 1 | 2 | 4
		civilian_cars.append(parked)
	car.collision_mask = 1 | 4
	car.add_to_group("road_vehicles")
	spawn_population()
	camera_probe.radius = 0.22
	camera = Camera3D.new()
	camera.fov = 68.0
	camera.near = 0.12
	camera.far = 5500.0
	add_child(camera)
	camera.current = true
	camera.position = spawn_player + Vector3(0,3.0,5.8)
	camera.look_at(spawn_player + Vector3.UP*1.42)
	make_hud()
	combat = CombatScript.new()
	add_child(combat)
	wanted = WantedScript.new()
	add_child(wanted)
	mission = MissionScript.new()
	var delivery_route: Array[Vector3] = []
	for point in geo["mission_points"]:
		delivery_route.append(geo_point(point))
	mission.set("route",delivery_route)
	var walking_route: Array[Vector3] = []
	for point in geo["walk_routes"][0]:
		walking_route.append(geo_point(point))
	mission.set("walking_route", walking_route)
	add_child(mission)
	weather = WeatherScript.new()
	add_child(weather)
	places = PlacesScript.new()
	var entrances: Array[Vector3] = []
	for point in geo["place_points"]:
		entrances.append(geo_point(point))
	places.set("entrances",entrances)
	add_child(places)
	add_child(Soundscape.new())
	var menu := MenuScript.new()
	add_child(menu)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		camera_orbit_idle = 2.5
		yaw -= event.relative.x * 0.003
		pitch = clampf(pitch + event.relative.y * 0.0026,-0.45,1.05)
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			camera_distance = maxf(3.5,camera_distance-0.65)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			camera_distance = minf(12.0,camera_distance+0.65)
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
			KEY_E:
				if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
					place_action = 1
			KEY_B:
				if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
					place_action = 2
			KEY_F:
				if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
					interact_requested = true
			KEY_G:
				if not in_car and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
					player.call("play_gesture", "wave")
			KEY_H:
				if not in_car and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
					player.call("play_gesture", "look")
			KEY_2:
				if not in_car:
					combat.set("equipped", not bool(combat.get("equipped")))
			KEY_T:
				if not in_car:
					combat.call("start_reload")
			KEY_3:
				if not in_car and player.position.distance_to(training_origin) < 15.0:
					combat.set("reserve",96)
					combat.call("notify","Training ammunition replenished")
			KEY_M:
				if mission != null:
					mission.call("start_route")
			KEY_N:
				if mission != null:
					mission.call("select_next")
			KEY_X:
				if mission != null:
					mission.call("cancel_route")
			KEY_J:
				weather.call("skip_time")
			KEY_K:
				weather.call("cycle_weather")
			KEY_R:
				reset_position()
			KEY_F1:
				help_panel.visible = not help_panel.visible
			KEY_F3:
				shadows_override = not shadows_override
				var light := city.get("sun") as DirectionalLight3D
				if is_instance_valid(light):
					light.shadow_enabled = shadows_override
			KEY_F4:
				if is_instance_valid(minimap):
					minimap.call("toggle_view")
			KEY_F11:
				var mode := DisplayServer.window_get_mode()
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if mode == DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)

func nearest_vehicle() -> CharacterBody3D:
	var closest: CharacterBody3D = null
	var distance := 4.1
	for vehicle in civilian_cars:
		if not is_instance_valid(vehicle):
			continue
		var d := player.global_position.distance_to(vehicle.global_position)
		if d < distance and absf(float(vehicle.get("speed"))) < 2.0:
			closest = vehicle
			distance = d
	return closest

func interact_car() -> void:
	if not in_car:
		var selected := nearest_vehicle()
		if selected == null:
			return
		car = selected
		if car != starter_car and not bool(car.get("claimed")):
			wanted.call("report_offense", 1.0)
			car.set("claimed", true)
			combat.call("notify", "Vehicle theft - police alerted")
		car.set("traffic", false)
		traffic_cars.erase(car)
		in_car = true
		player.call("set_driving",true)
		car.set("driving",true)
		yaw = car.rotation.y
		camera_reverse_view = false
		camera_distance = 7.8
		camera_initialized = false
	else:
		if absf(float(car.get("speed"))) > 2.0:
			return
		var right := car.global_transform.basis.x
		var target := car.global_position - right*2.2 + Vector3.UP*0.15
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.34
		capsule.height = 1.8
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = capsule
		query.collision_mask = 13
		query.exclude = [car.get_rid(),player.get_rid()]
		var found := false
		for offset in [-2.2,2.2,-3.0,3.0]:
			target = car.global_position + right*float(offset) + Vector3.UP*0.15
			query.transform = Transform3D(Basis.IDENTITY,target+Vector3.UP*0.92)
			if get_world_3d().direct_space_state.intersect_shape(query,1).is_empty() and not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(target+Vector3.UP,target-Vector3.UP*2.0,1)).is_empty():
				found = true
				break
		if not found:
			return
		car.set("driving",false)
		player.global_position = target
		player.call("set_driving",false)
		player.collision_mask = 5
		in_car = false
		camera_distance = 4.2
	camera_initialized = false

func reset_position() -> void:
	if mission != null:
		mission.call("cancel_route", "Mission reset")
	interact_requested = false
	place_action = 0
	if places != null:
		places.set("inside",-1)
	if wanted != null:
		wanted.call("reset_state")
	if combat != null:
		combat.call("reset_state")
		if wanted != null:
			wanted.set("last_shots", int(combat.get("shots_fired")))
	in_car = false
	car.set("driving",false)
	car = starter_car
	car.set("driving",false)
	car.call("reset_motion")
	car.position = spawn_car
	car.rotation.y = spawn_yaw
	player.call("set_driving",false)
	player.collision_mask = 5
	player.position = spawn_player
	player.velocity = Vector3.ZERO
	yaw = spawn_yaw
	pitch = 0.27
	camera_distance = 4.2
	camera_orbit_idle = 0.0
	camera_speed_extension = 0.0
	camera_reverse_view = false
	camera_initialized = false

func _physics_process(delta: float) -> void:
	if place_action != 0:
		if place_action == 1:
			if bool(places.call("interact")) and mission != null:
				mission.set("previous_valid",false)
		else:
			places.call("buy")
		place_action = 0
	if interact_requested:
		interact_requested = false
		if int(places.get("inside")) < 0:
			interact_car()
	player.set("camera_yaw",yaw)
	var target := car if in_car else player
	if target.position.y < -8.0:
		reset_position()
		return
	if in_car:
		player.position = car.position
	update_camera(delta)
	update_pedestrian_contacts(delta)
	if mission != null:
		mission.call("update_route", target, in_car, delta, int(places.get("inside")) < 0)
	if combat != null and bool(combat.call("update_state",delta,player,camera,in_car)):
		reset_position()
		combat.call("notify","Returned to spawn")
		return
	if wanted != null and combat != null:
		var training_zone := not in_car and player.global_position.distance_to(training_origin) < 18.0
		if bool(wanted.call("update_state", delta, target, int(combat.get("shots_fired")), training_zone)):
			reset_position()
			combat.call("notify", "BUSTED - returned to spawn")

func update_camera(delta: float) -> void:
	camera_orbit_idle = maxf(0.0,camera_orbit_idle-delta)
	# Hysteresis prevents the chase camera flipping around at low speed.
	if in_car:
		var signed_speed := float(car.get("speed"))
		if signed_speed < -3.0:
			camera_reverse_view = true
		elif signed_speed > 1.5:
			camera_reverse_view = false
		if camera_orbit_idle <= 0.0 and absf(signed_speed) > 2.0:
			var travel_yaw := car.rotation.y + (PI if camera_reverse_view else 0.0)
			yaw = lerp_angle(yaw,travel_yaw,1.0-exp(-delta*1.8))
			pitch = lerpf(pitch,camera_pitch_home,1.0-exp(-delta*0.85))
	else:
		camera_reverse_view = false
	# Follow vertical movement more gently on foot, without lagging behind horizontal motion.
	var target_height := 1.2 if in_car else 1.25
	if not camera_initialized:
		camera_focus_height = target_height
	else:
		camera_focus_height = lerpf(camera_focus_height,target_height,1.0-exp(-delta*8.0))
	var focus := (car.global_position if in_car else player.global_position) + Vector3.UP*camera_focus_height
	var extension_target := clampf(absf(float(car.get("speed")))/38.0,0.0,1.0)*1.6 if in_car else 0.0
	if not camera_initialized or not in_car:
		camera_speed_extension = extension_target
	else:
		camera_speed_extension = lerpf(camera_speed_extension, extension_target, 1.0-exp(-delta*2.5))
	var distance := camera_distance + camera_speed_extension
	if not in_car and places != null and int(places.get("inside")) >= 0:
		distance = minf(distance, 3.0)
	var offset := Basis(Vector3.UP,yaw) * Vector3(0,sin(pitch)*distance,cos(pitch)*distance)
	var aim := combat != null and bool(combat.get("aiming")) and not in_car
	var target_fov := 68.0 + (minf(absf(float(car.get("speed")))/38.0,1.0)*12.0 if in_car else 0.0)
	camera.fov = lerpf(camera.fov, 48.0 if aim else target_fov, 1.0-exp(-delta*8.0))
	var aim_target := 1.0 if aim else 0.0
	if not camera_initialized:
		camera_aim_blend = aim_target
	else:
		camera_aim_blend = lerpf(camera_aim_blend, aim_target, 1.0-exp(-delta*10.0))
	var side := Basis(Vector3.UP,yaw) * Vector3(0.65,0,0)
	focus += side * camera_aim_blend
	offset = offset.normalized() * lerpf(distance, 2.7, camera_aim_blend)
	if not camera_initialized or smooth_focus.distance_squared_to(focus) > 36.0:
		smooth_focus = focus
		camera_initialized = false
	else:
		var vertical_rate := 12.0 if in_car else 7.0
		smooth_focus.x = lerpf(smooth_focus.x,focus.x,1.0-exp(-delta*12.0))
		smooth_focus.z = lerpf(smooth_focus.z,focus.z,1.0-exp(-delta*12.0))
		smooth_focus.y = lerpf(smooth_focus.y,focus.y,1.0-exp(-delta*vertical_rate))
	# Include parked and moving vehicles, but never the controlled vehicle.
	var exclusions: Array[RID] = [player.get_rid()]
	if in_car:
		exclusions.append(car.get_rid())
	# Do not let the lagged focus remain on the opposite side of a wall.
	# This matters when rounding corners or entering narrow parking ramps.
	if focus.distance_squared_to(smooth_focus) > 0.0001:
		var focus_query := PhysicsRayQueryParameters3D.create(focus,smooth_focus,5,exclusions)
		focus_query.hit_from_inside = true
		if not get_world_3d().direct_space_state.intersect_ray(focus_query).is_empty():
			smooth_focus = focus
			camera_initialized = false
	focus = smooth_focus
	var desired := focus + offset
	var query := PhysicsRayQueryParameters3D.create(focus,desired,5,exclusions)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		var ray_distance := maxf(0.0, focus.distance_to(hit["position"]) - 0.30)
		desired = focus + offset.normalized() * ray_distance
	# Sweep a small camera volume to avoid clipping at wall edges.
	# Enclose the near-plane corners at the current FOV and viewport aspect.
	var viewport_size := get_viewport().get_visible_rect().size
	var aspect := viewport_size.x / maxf(viewport_size.y,1.0)
	var half_height := camera.near * tan(deg_to_rad(camera.fov * 0.5))
	var half_width := half_height * aspect
	camera_probe.radius = maxf(0.22,sqrt(camera.near * camera.near + half_height * half_height + half_width * half_width) + 0.04)
	var sweep := PhysicsShapeQueryParameters3D.new()
	sweep.shape = camera_probe
	sweep.transform = Transform3D(Basis.IDENTITY,focus)
	sweep.motion = desired-focus
	sweep.collision_mask = 5
	sweep.exclude = exclusions
	# cast_motion ignores shapes already overlapping at the sweep origin.
	# A separate endpoint overlap check prevents the camera resting inside a wall.
	var space := get_world_3d().direct_space_state
	var fractions := space.cast_motion(sweep)
	var obstructed := fractions.size() > 0 and fractions[0] < 0.999
	if obstructed:
		desired = focus + sweep.motion * maxf(0.0,fractions[0]-0.02)
	# Contract immediately at obstacles; recover distance gradually along the tested ray.
	var safe_distance := focus.distance_to(desired)
	# Check the actual candidate volume, including initial-overlap cases.
	# Search inward in bounded steps; do not assume overlap is monotonic.
	var probe_direction := offset.normalized()
	sweep.motion = Vector3.ZERO
	for step in range(17):
		var candidate_distance := safe_distance * (1.0 - float(step) / 16.0)
		sweep.transform = Transform3D(Basis.IDENTITY, focus + probe_direction * candidate_distance)
		if space.intersect_shape(sweep, 1).is_empty():
			safe_distance = candidate_distance
			break
		if step == 16:
			safe_distance = 0.0
	if not camera_initialized or safe_distance < camera_clearance:
		camera_clearance = safe_distance
	else:
		camera_clearance = lerpf(camera_clearance, safe_distance, 1.0-exp(-delta*4.0))
	# Keep a stable viewing direction even if an obstacle collapses the sweep.
	var view_direction := offset.normalized()
	sweep.transform = Transform3D(Basis.IDENTITY, focus + view_direction * camera_clearance)
	if not space.intersect_shape(sweep, 1).is_empty():
		# Recover inward rather than jumping outward to the far endpoint.
		var previous_clearance := camera_clearance
		for step in range(1, 17):
			camera_clearance = previous_clearance * (1.0 - float(step) / 16.0)
			sweep.transform = Transform3D(Basis.IDENTITY, focus + view_direction * camera_clearance)
			if space.intersect_shape(sweep, 1).is_empty():
				break
	camera.global_position = focus + view_direction * camera_clearance
	camera_initialized = true
	camera.look_at(camera.global_position - view_direction,Vector3.UP)

func _process(_delta: float) -> void:
	var target := car if in_car else player
	var nearby := nearest_vehicle() if not in_car else null
	var kmh := absf(float(car.get("speed")))*3.6
	status.text = ("DRIVING   |   %03d km/h" % int(kmh)) if in_car else "ON FOOT   |   FREE ROAM"
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		prompt.text = "Click to return to the game"
	elif in_car:
		prompt.text = "F  Exit vehicle" if kmh <= 7.2 else "SPACE  Brake before exiting"
	elif nearby != null:
		prompt.text = "F  Enter vehicle" if nearby == starter_car or bool(nearby.get("claimed")) else "F  Take vehicle (police alert)"
	else:
		prompt.text = "Explore Tangier | M: Mission | E: Enter places"
	var map_position := target.global_position
	if places != null and int(places.get("inside")) >= 0:
		map_position = places.get("entrances")[int(places.get("inside"))]
	minimap.set("player_position",map_position)
	minimap.set("car_position",car.global_position)
	minimap.set("heading",car.rotation.y if in_car else yaw)
	minimap.set("in_car",in_car)
	minimap.set("mission_position", mission.get("route")[int(mission.get("step"))] if bool(mission.get("running")) else Vector3.INF)
	var traffic_positions: Array[Vector3] = []
	for vehicle in traffic_cars:
		traffic_positions.append(vehicle.global_position)
	minimap.set("traffic_positions",traffic_positions)
	if wanted != null:
		minimap.set("police_positions",wanted.call("positions"))
	if weather != null:
		weather_label.text = str(weather.call("description"))
	details.text = "V136 Camera Comfort  |  %d FPS  |  %s\n%s shadows | %d cars / %d walkers" % [Engine.get_frames_per_second(),str(player.get("model_status")),"ON" if shadows_override else "OFF",traffic_cars.size(),pedestrians.size()]

func panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035,0.075,0.11,0.85)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_left = 8
	style.corner_radius_bottom_right = 8
	return style

func text_label(value: String, size: int, color: Color = Color.WHITE) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func make_hud() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)
	var root := Control.new()
	canvas.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top := PanelContainer.new()
	root.add_child(top)
	top.position = Vector2(20,20)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_stylebox_override("panel",panel_style())
	var stack := VBoxContainer.new()
	top.add_child(stack)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_label = text_label("TANGIER CORNICHE / HQ BUILD",23,Color("f8dfb4"))
	stack.add_child(title_label)
	status = text_label("ON FOOT",16)
	stack.add_child(status)
	details = text_label("V107 Rain",13,Color("a8bfc9"))
	stack.add_child(details)
	weather_label = text_label("15:00 | CLEAR",14,Color("f8dfb4"))
	stack.add_child(weather_label)
	minimap = MapScript.new()
	minimap.set("bounds",geo["bounds"])
	minimap.set("places",geo["place_points"])
	minimap.set("parking",geo["parking_entrances"])
	minimap.set("modeled_parking_id",str(geo["parking_ramp"]["osm_node"]))
	root.add_child(minimap)
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	minimap.offset_left = 20
	minimap.offset_right = 260
	minimap.offset_top = -230
	minimap.offset_bottom = -20
	var center := PanelContainer.new()
	root.add_child(center)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_theme_stylebox_override("panel",panel_style())
	center.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	center.offset_left = -325
	center.offset_right = 325
	center.offset_top = -68
	center.offset_bottom = -20
	prompt = text_label("Explore",16)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(prompt)
	help_panel = PanelContainer.new()
	root.add_child(help_panel)
	help_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	help_panel.add_theme_stylebox_override("panel",panel_style())
	help_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	help_panel.offset_left = -273
	help_panel.offset_right = -20
	help_panel.offset_top = 20
	help_panel.offset_bottom = 300
	var controls := text_label("CONTROLS  /  F1 hide\nW A S D   Move / Drive\nMouse     Orbit camera\nShift     Fast walk\nSpace     Jump / Brake\nF         Enter / Exit car\nG / H     Wave / Look around\n2 Equip | RMB Aim | LMB Fire\nT Reload | 3 Refill at range\nM Start | N Select | X Cancel\nJ Time +3h | K Weather\nE Enter / exit | B Buy / rest\nR         Reset position\nF3 Shadows | F4 Map zoom\nF11 Fullscreen\nEsc opens pause menu",15,Color("e4edf0"))
	help_panel.add_child(controls)


func spawn_population() -> void:
	var paths: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/geography/traffic_paths.json"))
	for i in range(geo["traffic_routes"].size()):
		var segment: Array = geo["traffic_routes"][i]
		var vehicle: CharacterBody3D = CarScript.new()
		var a := geo_point(segment[0])
		var b := geo_point(segment[1])
		vehicle.set("traffic",true)
		vehicle.set("geo_a",a)
		vehicle.set("geo_b",b)
		vehicle.set("traffic_speed",7.0+float(i%7))
		vehicle.set("paint_color",[Color("d5d7d9"), Color("25292e"), Color("a5a8ab"), Color("374d66"), Color("f0eee5"), Color("783538"), Color("52635c")][i % 7])
		vehicle.set("vehicle_style", i % 4)
		if i % 4 == 0:
			vehicle.set("vehicle_style", 0)
			vehicle.set("is_taxi", true)
			vehicle.set("paint_color", Color("287ca9"))
			vehicle.set("model_path", "")
		var path: Array[Vector3] = []
		if i < paths.size():
			for point in paths[i]:
				path.append(geo_point(point))
		if path.size() >= 2:
			vehicle.set("traffic_path", path)
			var direction := (path[1] - path[0]).normalized()
			var lane := Vector3(-direction.z, 0.0, direction.x) * 2.7
			a = path[0] + lane
			b = path[1] + lane
		vehicle.position = a
		vehicle.rotation.y = atan2(a.x-b.x,a.z-b.z)
		vehicle.collision_layer = 4
		vehicle.collision_mask = 7
		vehicle.add_to_group("road_vehicles")
		add_child(vehicle)
		traffic_cars.append(vehicle)
		civilian_cars.append(vehicle)
	for i in range(geo["walk_routes"].size()):
		var segment: Array = geo["walk_routes"][i]
		var walker: CharacterBody3D = PlayerScript.new()
		var a := geo_point(segment[0])
		var b := geo_point(segment[1])
		walker.set("npc",true)
		walker.set("npc_variant",i%7)
		walker.set("npc_height",0.94+float(i%7)*0.02)
		walker.set("patrol_speed",1.12+float(i%5)*0.12)
		walker.set("next_pause",5.0+float(i%9)*1.7)
		walker.set("geo_a",a)
		walker.set("geo_b",b)
		walker.position = a.lerp(b,0.15 + float(i % 7) * 0.11)
		walker.set("patrol_direction", -1.0 if i % 2 == 0 else 1.0)
		walker.collision_layer = 8
		walker.collision_mask = 1
		add_child(walker)
		pedestrians.append(walker)


# NPCs are not solid obstacles for the player or vehicles. The world stays solid.
func update_pedestrian_contacts(delta: float) -> void:
	update_crowd_spacing(delta)
	if not in_car and int(places.get("inside")) >= 0:
		return
	for walker in pedestrians:
		if not is_instance_valid(walker):
			continue
		var wp := walker.global_position
		# Anticipate approaching vehicles; choose a sideways escape only for close trajectories.
		for vehicle in civilian_cars:
			if not is_instance_valid(vehicle) or absf(wp.y-vehicle.global_position.y) > 1.0:
				continue
			var vehicle_motion := vehicle.get_real_velocity()
			vehicle_motion.y = 0.0
			if vehicle_motion.length_squared() < 4.0:
				continue
			var approach := vehicle_motion - walker.get_real_velocity()
			approach.y = 0.0
			var gap := wp-vehicle.global_position
			gap.y = 0.0
			if approach.length_squared() < 4.0 or gap.length_squared() > 100.0:
				continue
			var eta := gap.dot(approach)/approach.length_squared()
			if eta < 0.25 or eta > 1.2 or (gap-approach*eta).length() > 1.8:
				continue
			var side := Vector3.UP.cross(approach).normalized()
			if gap.dot(side) < 0.0:
				side = -side
			walker.call("avoid_vehicle",side)
			break
		if not in_car:
			var v := player.get_real_velocity()
			v.y = 0.0
			var offset := wp - player.global_position
			var h := absf(offset.y)
			offset.y = 0.0
			if h < 1.0 and offset.length() < 0.78 and v.length() > 0.4:
				var away := offset.normalized() if offset.length() > 0.05 else v.normalized()
				if away.dot(v.normalized()) > -0.25:
					walker.call("react_to_contact",away,v.length(),false)
		for vehicle in civilian_cars:
			if not is_instance_valid(vehicle) or absf(wp.y-vehicle.global_position.y) > 1.4:
				continue
			# A pedestrian walking into a parked car is not a moving-vehicle impact.
			var vehicle_motion := vehicle.get_real_velocity()
			vehicle_motion.y = 0.0
			if vehicle_motion.length_squared() < 0.64:
				continue
			var v := vehicle_motion - walker.get_real_velocity()
			v.y = 0.0
			# Expand broad phase by relative travel during this physics tick.
			var reach := 4.5 + v.length() * delta
			if wp.distance_squared_to(vehicle.global_position) > reach * reach:
				continue
			if v.length() < 0.8:
				continue
			var local := vehicle.to_local(wp)
			var previous := vehicle.to_local(wp + v * delta)
			if not swept_vehicle_contact(Vector2(local.x,local.z),Vector2(previous.x,previous.z)):
				continue
			# Use the entry face of the expanded footprint, not the distance to its center.
			var entry := vehicle_contact_normal(Vector2(previous.x,previous.z), Vector2(local.x,local.z))
			var normal := vehicle.global_transform.basis * Vector3(entry.x,0.0,entry.y)
			normal.y = 0.0
			normal = normal.normalized()
			var closing := v.dot(normal)
			if closing < 0.8:
				continue
			var push := (normal * 0.65 + v.normalized() * 0.35).normalized()
			if bool(walker.call("react_to_contact",push,closing,true)) and in_car and vehicle == car:
				wanted.call("report_offense",0.65 if closing < 4.0 else 1.0)
				combat.call("notify","Pedestrian collision - police alerted")

# Soft separation preserves non-solid pedestrian contacts with vehicles and player.
func update_crowd_spacing(delta: float) -> void:
	for walker in pedestrians:
		if not is_instance_valid(walker):
			continue
		var steering := Vector3.ZERO
		var speed_factor := 1.0
		var endpoint: Vector3 = walker.get("geo_b") if float(walker.get("patrol_direction")) > 0.0 else walker.get("geo_a")
		var forward := endpoint - walker.global_position
		forward.y = 0.0
		forward = forward.normalized()
		var side := Vector3.UP.cross(forward)
		for other in pedestrians:
			if other == walker or not is_instance_valid(other):
				continue
			var gap := other.global_position - walker.global_position
			if absf(gap.y) > 0.8:
				continue
			gap.y = 0.0
			var distance := gap.length()
			if distance >= 1.8 or gap.dot(forward) < -0.2:
				continue
			var lateral := gap.dot(side)
			if absf(lateral) > 0.9:
				continue
			var strength := clampf(1.0 - distance / 1.8, 0.0, 1.0)
			steering += side * (-1.0 if lateral > 0.05 else 1.0) * strength
			speed_factor = minf(speed_factor, clampf(distance / 1.4, 0.35, 1.0))
		var previous: Vector3 = walker.get("crowd_offset")
		var weight := 1.0 - exp(-delta * 5.0)
		walker.set("crowd_offset", previous.lerp(steering.limit_length(0.65), weight))
		walker.set("crowd_speed_factor", lerpf(float(walker.get("crowd_speed_factor")), speed_factor, weight))

# Clip the pedestrian's relative motion against the vehicle footprint.
# Avoid false contacts when the two axes cross at different times.
func swept_vehicle_contact(a: Vector2, b: Vector2) -> bool:
	var movement := b-a
	var limits := Vector2(1.31,2.58)
	var enter := 0.0
	var leave := 1.0
	for axis in range(2):
		if absf(movement[axis]) < 0.00001:
			if absf(a[axis]) > limits[axis]:
				return false
			continue
		var t0 := (-limits[axis]-a[axis])/movement[axis]
		var t1 := (limits[axis]-a[axis])/movement[axis]
		enter = maxf(enter,minf(t0,t1))
		leave = minf(leave,maxf(t0,t1))
		if enter > leave:
			return false
	return true

# Outward normal of the entry face. For an existing overlap use the nearest
# face, so separating contacts do not repeatedly trigger a reaction.
func vehicle_contact_normal(a: Vector2, b: Vector2) -> Vector2:
	var limits := Vector2(1.31,2.58)
	var movement := b-a
	var latest := -INF
	var normal := Vector2.ZERO
	if absf(a.x) <= limits.x and absf(a.y) <= limits.y:
		if limits.x-absf(a.x) < limits.y-absf(a.y):
			return Vector2(1.0 if a.x >= 0.0 else -1.0,0.0)
		return Vector2(0.0,1.0 if a.y >= 0.0 else -1.0)
	for axis in range(2):
		if absf(movement[axis]) < 0.00001:
			continue
		var t0 := (-limits[axis]-a[axis])/movement[axis]
		var t1 := (limits[axis]-a[axis])/movement[axis]
		var entry := minf(t0,t1)
		if entry > latest:
			latest = entry
			normal = Vector2.ZERO
			normal[axis] = -signf(movement[axis])
	return normal
