extends Node3D
const G = preload("res://scripts/geometry.gd")
const WORLD = preload("res://assets/geography/tangier.glb")
var meta: Dictionary
var sun: DirectionalLight3D
var world_environment: WorldEnvironment
var wall_materials: Array[ShaderMaterial] = []
var road_material: ShaderMaterial
var pavement_material: StandardMaterial3D
var glass_materials: Array[StandardMaterial3D] = []
var street_lights: Array[SpotLight3D] = []
var lamp_material: StandardMaterial3D
var sea_material: ShaderMaterial
var moon: DirectionalLight3D
var facade_dressing: Node3D
func _ready() -> void:
	var city := WORLD.instantiate() as Node3D
	add_child(city)
	for node in city.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		var key := str(mesh_node.name).to_lower()
		var mat := surface_material(key)
		if mat != null:
			mesh_node.material_override = mat
			if key.begins_with("facade"):
				wall_materials.append(mat as ShaderMaterial)
			if key == "road":
				road_material = mat as ShaderMaterial
			if key == "walk":
				pavement_material = mat as StandardMaterial3D
			if key.begins_with("windows"):
				glass_materials.append(mat as StandardMaterial3D)
		if key == "land" or key == "roof" or key.begins_with("facade"):
			mesh_node.create_trimesh_collision()
	facade_dressing = preload("res://scripts/facade_dressing.gd").new()
	add_child(facade_dressing)
	add_trees(meta["trees"])
	setup_light()
	make_street_lights()
	make_road_markings()
	make_traffic_signals()
	add_child(preload("res://scripts/street_details.gd").new())
	var parking := preload("res://scripts/parking.gd").new()
	parking.set("config",meta["parking_ramp"])
	add_child(parking)
func set_night_weather(night: bool, wetness: float, observer: Vector3, street_level: float = 1.0) -> void:
	if is_instance_valid(facade_dressing):
		facade_dressing.call("set_night", night)
	if sea_material != null:
		sea_material.set_shader_parameter("storm",wetness)
	if moon != null:
		moon.visible = night
	if road_material != null:
		road_material.set_shader_parameter("wetness", clampf(wetness, 0.0, 1.0))
	for wall in wall_materials:
		wall.set_shader_parameter("wetness", clampf(wetness, 0.0, 1.0))
	if pavement_material != null:
		pavement_material.roughness = lerpf(0.85, 0.42, wetness)
		pavement_material.albedo_color = Color("d0c4b1").lerp(Color("a59b8e"), wetness)
	for glass_material in glass_materials:
		glass_material.emission_enabled = night
		glass_material.emission = Color("e2b77a")
		glass_material.emission_energy_multiplier = 0.38 if glass_material.albedo_color.r > 0.025 else 0.12
	if lamp_material != null:
		lamp_material.emission_enabled = street_level > 0.001
		lamp_material.emission_energy_multiplier = 2.2 * street_level
	for light in street_lights:
		var distance := light.global_position.distance_to(observer)
		var fade: float = 1.0 - smoothstep(135.0,200.0,distance)
		light.visible = street_level * fade > 0.001
		light.light_energy = 5.5 * fade * street_level
		# Hysteresis avoids repeated shadow allocation near the distance boundary.
		var shadow_limit: float = 54.0 if light.shadow_enabled else 44.0
		light.shadow_enabled = light.visible and distance < shadow_limit

func coast_distance(pos: Vector3) -> float:
	var nearest := 9999.0
	for pt in meta["coast_points"]:
		nearest = minf(nearest,Vector2(pos.x-float(pt[0]),pos.z-float(pt[1])).length())
	return nearest

func make_street_lights() -> void:
	var metal := G.material(Color("596166"),0.42,0.55)
	lamp_material = G.material(Color("ded9cb"),0.3)
	lamp_material.emission = Color("ffe8c3")
	lamp_material.emission_energy_multiplier = 2.2
	for item in meta["boulevard_lights"]:
		var pos := Vector3(float(item[0]),0,float(item[1]))
		var side := Vector3(cos(float(item[2])),0,-sin(float(item[2])))
		G.cylinder(self,pos+Vector3.UP*3.3,0.095,6.6,metal,16)
		# Tapered base and service collar, aligned with the existing pole.
		G.cylinder(self,pos+Vector3.UP*0.12,0.19,0.24,metal,32)
		G.cylinder(self,pos+Vector3.UP*0.37,0.125,0.30,metal,32)
		var fixture := pos+Vector3.UP*6.55-side*1.1
		var arm := G.box(self,pos+Vector3.UP*6.55-side*0.55,Vector3(1.3,0.08,0.08),metal)
		arm.rotation.y = float(item[2])
		var housing := G.box(self,fixture+Vector3.UP*0.045,Vector3(0.58,0.12,0.33),metal)
		housing.rotation.y = float(item[2])
		var lens := G.box(self,fixture-Vector3.UP*0.025,Vector3(0.48,0.035,0.25),lamp_material)
		lens.rotation.y = float(item[2])
		var light := SpotLight3D.new()
		add_child(light)
		light.position = fixture-Vector3.UP*0.13
		light.rotation.x = -PI/2
		light.light_color = Color("fff2df")
		light.light_energy = 5.0
		light.spot_range = 24.0
		light.spot_angle = 52.0
		light.spot_attenuation = 1.25
		light.visible = false
		street_lights.append(light)

func make_road_markings() -> void:
	var material := G.material(Color("e1dfd5"),0.78)
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.12,0.009,3.6)
	mesh.material = material
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = meta["boulevard_markings"].size()
	for i in range(batch.instance_count):
		var item: Array = meta["boulevard_markings"][i]
		batch.set_instance_transform(i,Transform3D(Basis(Vector3.UP,float(item[2])),Vector3(float(item[0]),0.057,float(item[1]))))
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = batch
	add_child(instance)

func surface_material(key: String) -> Material:
	var colors := {"land":"aca998", "grass":"758b57", "sand":"e6cc95", "road":"75777a", "walk":"d0c4b1", "roof":"a99a87", "facade0":"d4c2ac", "facade1":"e5d9ca", "facade2":"b9b7ae", "facade3":"e3d4c2", "windows":"344c5a", "windows_dark":"263943"}
	if not colors.has(key):
		return null
	if key.begins_with("facade"):
		var wall := ShaderMaterial.new()
		wall.shader = preload("res://assets/geography/facade.gdshader")
		wall.set_shader_parameter("wall_tint", Color(colors[key]))
		wall.set_shader_parameter("stucco", preload("res://assets/production/stucco_hq.png"))
		wall.set_shader_parameter("stucco_rough", preload("res://assets/production/stucco_hq_roughness.png"))
		return wall
	if key == "road":
		var asphalt := ShaderMaterial.new()
		asphalt.shader = preload("res://assets/geography/road.gdshader")
		asphalt.set_shader_parameter("asphalt", preload("res://assets/production/asphalt_hq.png"))
		asphalt.set_shader_parameter("asphalt_rough", preload("res://assets/production/asphalt_hq_roughness.png"))
		asphalt.set_shader_parameter("asphalt_normal", preload("res://assets/production/asphalt_hq_normal.png"))
		return asphalt
	var m := G.material(Color(colors[key]), 0.85)
	var tex := ""
	if key == "sand":
		tex = "production/sand_hq"
	elif key == "grass":
		tex = "production/grass_hq"
	elif key == "walk":
		tex = "production/pavers"
	elif key == "roof" or key.begins_with("facade"):
		tex = "production/stucco_hq"
	if not tex.is_empty():
		m.albedo_texture = load("res://assets/" + tex + ".png")
		m.normal_enabled = true
		m.normal_texture = load("res://assets/" + tex + "_normal.png")
		m.normal_scale = 0.55 if key.begins_with("facade") else 0.85
		if ResourceLoader.exists("res://assets/" + tex + "_roughness.png"):
			m.roughness_texture = load("res://assets/" + tex + "_roughness.png")
			m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		if key == "road" or key == "sand" or key == "grass":
			m.albedo_color = Color.WHITE
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3(0.85,0.85,0.85) if key == "road" else Vector3(0.55,0.55,0.55)
	if key.begins_with("windows"):
		m.roughness = 0.24
		m.metallic = 0.0
		m.metallic_specular = 0.65
	return m

func add_trees(points: Array) -> void:
	# Preserve mapped tree positions; species and heights are illustrative.
	var rng := RandomNumberGenerator.new()
	rng.seed = 2301
	var broadleaf: Array[Transform3D] = []
	var conifers: Array[Transform3D] = []
	for item in points:
		var h := rng.randf_range(0.80,1.40)
		var w := rng.randf_range(0.85,1.20) * h
		var pose := Basis(Vector3.UP,rng.randf_range(0.0,TAU)) * Basis.from_scale(Vector3(w,h,w))
		var placement := Transform3D(pose,Vector3(float(item[0]),0,float(item[1])))
		if rng.randf() < 0.28:
			conifers.append(placement)
		else:
			broadleaf.append(placement)
	var fallback := preload("res://assets/production/v27_tree.glb")
	batch_tree_model(fallback, broadleaf)
	add_conifer_batches(conifers)

# Original procedural evergreen geometry; no compressed external assets.
func add_conifer_batches(placements: Array[Transform3D]) -> void:
	if placements.is_empty():
		return
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.11
	trunk.bottom_radius = 0.23
	trunk.height = 4.0
	trunk.radial_segments = 12
	trunk.material = G.material(Color("655044"),0.95)
	batch_plant_mesh(trunk,placements,Vector3(0,2.0,0),false)
	for layer in range(5):
		var crown := CylinderMesh.new()
		crown.top_radius = 0.04
		crown.bottom_radius = 1.55 - float(layer)*0.25
		crown.height = 2.1 - float(layer)*0.16
		crown.radial_segments = 16
		crown.rings = 2
		var foliage := G.material(Color("355b3b").lightened(float(layer)*0.035),0.92)
		foliage.vertex_color_use_as_albedo = true
		crown.material = foliage
		batch_plant_mesh(crown,placements,Vector3(0,2.1+float(layer)*0.78,0),true)

func batch_plant_mesh(mesh: Mesh, placements: Array[Transform3D], offset: Vector3, tint: bool) -> void:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = tint
	batch.mesh = mesh
	batch.instance_count = placements.size()
	for i in range(placements.size()):
		batch.set_instance_transform(i,placements[i] * Transform3D(Basis.IDENTITY,offset))
		if tint:
			var shade := 0.78 + float(i % 13)*0.017
			batch.set_instance_color(i,Color(shade,shade,shade))
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = batch
	add_child(instance)

func batch_tree_model(model: PackedScene, placements: Array[Transform3D]) -> void:
	if placements.is_empty():
		return
	var tree := model.instantiate() as Node3D
	add_child(tree)
	for item in tree.find_children("*","MeshInstance3D",true,false):
		var part := item as MeshInstance3D
		if part.mesh == null:
			continue
		var local_pose := tree.global_transform.affine_inverse() * part.global_transform
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = part.mesh
		batch.instance_count = placements.size()
		for i in range(placements.size()):
			batch.set_instance_transform(i,placements[i] * local_pose)
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = batch
		instance.material_override = part.material_override
		add_child(instance)
	tree.free()

func setup_light() -> void:
	world_environment = WorldEnvironment.new()
	var e := world_environment
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("4e82b0")
	sm.sky_horizon_color = Color("c7dbe7")
	sky.sky_material = sm
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_energy = 0.55
	env.glow_enabled = true
	env.glow_intensity = 0.28
	env.glow_bloom = 0.04
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var advanced := RenderingServer.get_current_rendering_method() == "forward_plus"
	env.ssao_enabled = advanced
	env.ssil_enabled = advanced
	env.ssr_enabled = advanced
	env.ssr_max_steps = 192
	env.ssr_fade_in = 0.15
	env.ssr_fade_out = 2.0
	env.ssil_radius = 3.0
	env.ssil_intensity = 0.65
	env.ambient_light_sky_contribution = 0.35
	env.ssao_radius = 1.5
	env.ssao_intensity = 1.25
	env.fog_enabled = true
	env.fog_density = 0.00055
	env.fog_light_color = Color("bdd0de")
	e.environment = env
	add_child(e)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -35, 0)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 360.0
	sun.directional_shadow_split_1 = 0.06
	sun.directional_shadow_split_2 = 0.18
	sun.directional_shadow_split_3 = 0.50
	sun.light_angular_distance = 0.5
	sun.directional_shadow_blend_splits = true
	add_child(sun)
	moon = DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-38,135,0)
	moon.light_color = Color("a9c4ef")
	moon.light_energy = 0.12
	moon.shadow_enabled = false
	moon.visible = false
	add_child(moon)
	var sea := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(10000,10000)
	plane.subdivide_width = 399
	plane.subdivide_depth = 399
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sea.extra_cull_margin = 2.0
	sea.mesh = plane
	var water := ShaderMaterial.new()
	water.shader = preload("res://assets/geography/sea.gdshader")
	water.set_shader_parameter("coast_distance",preload("res://assets/geography/coast_distance.png"))
	sea_material = water
	sea.material_override = water
	sea.position.y = -0.25
	add_child(sea)


func make_traffic_signals() -> void:
	var data: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/geography/traffic_signals.json"))
	for i in range(data.size()):
		var item: Array = data[i]
		var signal_node := preload("res://scripts/traffic_signal.gd").new()
		signal_node.position = Vector3(float(item[0]), 0, float(item[1]))
		signal_node.rotation.y = float(item[2])
		signal_node.road_width = float(item[3])
		signal_node.phase_offset = float(i * 7)
		add_child(signal_node)
