extends Node3D

var hour := 15.0
var weather_mode := 0
var wetness := 0.0
var cloud_cover := 0.0
var rain_intensity := 0.0
var rain: GPUParticles3D
var city: Node3D
var camera: Camera3D
var night := false
var timer := 0.0
var shelter_probe := PhysicsRayQueryParameters3D.new()
var shelter_checked := false
var shelter_timer := 0.0
var sheltered := false
var rain_visibility := 0.0
# Tangier latitude; equinox baseline, in local solar time.
const LATITUDE := 35.7785
const SOLAR_DECLINATION := 0.0
# Atmospheric transition uses solar elevation rather than absolute elevation.
const TWILIGHT_START := -0.16
const TWILIGHT_END := 0.20

func _ready() -> void:
	city = get_parent().get("city") as Node3D
	camera = get_parent().get("camera") as Camera3D
	rain = GPUParticles3D.new()
	rain.amount = 4500
	rain.lifetime = 1.1
	rain.local_coords = false
	rain.visibility_aabb = AABB(Vector3(-100,-40,-100),Vector3(200,44,200))
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(19,0.2,19)
	process.direction = Vector3(0.12,-1,0.08)
	process.spread = 4.0
	process.particle_flag_align_y = true
	process.initial_velocity_min = 17.0
	process.initial_velocity_max = 22.0
	process.gravity = Vector3(0,-9.8,0)
	rain.process_material = process
	var drop := BoxMesh.new()
	drop.size = Vector3(0.018,0.48,0.018)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.67,0.81,0.94,0.30)
	drop.material = mat
	rain.draw_pass_1 = drop
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rain.amount_ratio = 0.0
	rain.emitting = false
	add_child(rain)
	apply_weather()

func cycle_weather() -> void:
	weather_mode = (weather_mode + 1) % 3
	apply_weather()

func skip_time() -> void:
	hour = fposmod(hour + 3.0,24.0)
	apply_weather()

func description() -> String:
	return "%02d:%02d | %s" % [int(hour),int(fmod(hour,1.0)*60.0),["CLEAR","CLOUDY","RAIN"][weather_mode]]

func _physics_process(delta: float) -> void:
	hour = fposmod(hour + delta / 45.0,24.0)
	wetness = move_toward(wetness,1.0 if weather_mode == 2 else 0.0,delta*0.15)
	cloud_cover = move_toward(cloud_cover, [0.0, 0.55, 0.82][weather_mode], delta * 0.12)
	rain_intensity = move_toward(rain_intensity, 1.0 if weather_mode == 2 else 0.0, delta * 0.45)
	# Test the roof above the camera against static world geometry only.
	shelter_timer += delta
	if not shelter_checked or shelter_timer >= 0.10:
		shelter_timer = 0.0
		shelter_checked = true
		shelter_probe.from = camera.global_position + Vector3.UP * 0.15
		shelter_probe.to = camera.global_position + Vector3.UP * 35.0
		shelter_probe.collision_mask = 1
		shelter_probe.collide_with_areas = false
		shelter_probe.hit_back_faces = true
		sheltered = not get_world_3d().direct_space_state.intersect_ray(shelter_probe).is_empty()
	rain_visibility = move_toward(rain_visibility, 0.0 if sheltered else rain_intensity, delta * 3.0)
	rain.amount_ratio = rain_visibility
	rain.emitting = rain_visibility > 0.001
	rain.global_position = camera.global_position + Vector3(0,13,0)
	timer += delta
	if timer >= 0.15:
		timer = 0.0
		apply_weather()

func apply_weather() -> void:
	var env := (city.get("world_environment") as WorldEnvironment).environment
	var sun := city.get("sun") as DirectionalLight3D
	var sky := env.sky.sky_material as ProceduralSkyMaterial
	var latitude := deg_to_rad(LATITUDE)
	var declination := deg_to_rad(SOLAR_DECLINATION)
	var hour_angle := (hour - 12.0) * TAU / 24.0
	# World axes: +X grid east, -Z grid north, +Y up (approximate true north).
	var solar_direction := Vector3(-cos(declination) * sin(hour_angle), sin(latitude) * sin(declination) + cos(latitude) * cos(declination) * cos(hour_angle), -(cos(latitude) * sin(declination) - sin(latitude) * cos(declination) * cos(hour_angle))).normalized()
	var altitude := solar_direction.y
	var daylight: float = smoothstep(-0.15,0.28,altitude)
	var dusk: float = smoothstep(TWILIGHT_START, -0.025, altitude) * (1.0 - smoothstep(0.025, TWILIGHT_END, altitude))
	var overcast := cloud_cover
	# Fade street lighting through twilight; heavy cloud brings it on earlier.
	var street_level: float = 1.0 - smoothstep(-0.08, 0.16, altitude - overcast * 0.08)
	if night:
		night = altitude < 0.10
	else:
		night = altitude < 0.04
	sun.look_at(sun.global_position - solar_direction, Vector3.UP)
	sun.visible = altitude > -0.014
	sun.light_energy = pow(maxf(altitude + 0.014, 0.0), 0.65) * 1.65 * smoothstep(-0.014, 0.035, altitude) * (1.0 - overcast * 0.8)
	sun.light_angular_distance = lerpf(0.5, 2.0, overcast)
	sun.light_color = Color("fff5de").lerp(Color("ff9861"),dusk)
	env.ambient_light_color = Color("6f8dbb").lerp(Color("deebf4"),daylight)
	env.ambient_light_energy = lerpf(0.065,0.58,daylight)*(1.0-overcast*0.35)
	sky.sky_top_color = Color("081329").lerp(Color("3b6891").lerp(Color("69737e"),overcast),daylight)
	sky.sky_horizon_color = Color("25364d").lerp(Color("d9ecf7"),daylight).lerp(Color("e99a73"),dusk * (1.0 - overcast * 0.75)).lerp(Color("8f98a0"),overcast * daylight)
	sky.ground_horizon_color = sky.sky_horizon_color
	sky.ground_bottom_color = Color("142030").lerp(Color("7b8b95"),daylight)
	env.fog_light_color = sky.sky_horizon_color
	env.fog_density = lerpf(0.00028, 0.00014, daylight) + overcast * 0.00065 + wetness * 0.00045
	env.glow_intensity = lerpf(0.38, 0.20, daylight)
	env.glow_bloom = lerpf(0.025, 0.005, daylight)
	var moon := city.get("moon") as DirectionalLight3D
	moon.light_energy = 0.12 * (1.0 - smoothstep(-0.16, 0.04, altitude)) * (1.0 - overcast * 0.75)
	env.ambient_light_sky_contribution = lerpf(0.12, 0.35, daylight)
	city.call("set_night_weather",night,wetness,camera.global_position,street_level)
	# Keep lunar illumination continuous through the street-light hysteresis.
	moon.visible = moon.light_energy > 0.0001
	for vehicle in get_tree().get_nodes_in_group("weather_vehicles"):
		vehicle.set("road_wetness",wetness)
		vehicle.call("set_headlights",night or weather_mode == 2, camera.global_position)
