extends Node3D

const G = preload("res://scripts/geometry.gd")
var rng := RandomNumberGenerator.new()
var batches: Dictionary = {}
var palette: Dictionary = {}
var solids: Node3D
var sun: DirectionalLight3D
var world_environment: WorldEnvironment
var street_lights: Array[OmniLight3D] = []

func _ready() -> void:
	rng.seed = 3162026
	solids = Node3D.new()
	solids.name = "Collisions"
	add_child(solids)
	make_materials()
	make_lighting()
	make_ground()
	make_city()
	make_background()
	make_promenade()
	make_beach()
	make_details()
	make_street_upgrades()
	make_coastal_landmarks()
	flush_batches()

func make_materials() -> void:
	var colors := {"road":"626871", "pavement":"c8bba6", "sand":"eed4a1", "land":"a59f88", "white":"f8f0db", "yellow":"dfb94a", "glass":"537788", "darkglass":"2e4652", "trim":"e6e1d5", "rail":"687d83", "wood":"866343", "trunk":"81715a", "leaf":"46673f", "leaf2":"64864c", "grass":"738950", "black":"34393c", "red":"ba5750", "blue":"397b9d", "roof":"bbaea0", "lamp":"fff1c4", "facade0":"e9dcca", "facade1":"d9c2a6", "facade2":"f0e7db", "facade3":"b9c3c4", "facade4":"d8c7b9", "stone":"9fa7aa", "accent":"4f7fb9", "dark":"272e31"}
	for k in colors:
		palette[k] = G.material(Color(colors[k]))
	for key in ["road", "sand", "pavement"]:
		var m: StandardMaterial3D = palette[key]
		var tex_name: String = "concrete" if key == "pavement" else ("asphalt" if key == "road" else "sand")
		m.albedo_texture = load("res://assets/" + tex_name + ".png")
		m.normal_enabled = true
		m.normal_texture = load("res://assets/" + tex_name + "_normal.png")
		m.normal_scale = 0.85
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3(0.58, 0.58, 0.58)
		# Gray noise textures use a lighter tint to keep surfaces legible.
		if key == "road":
			m.albedo_color = Color("9ca2aa")
	var paving: StandardMaterial3D = palette["pavement"]
	paving.albedo_texture = preload("res://assets/production/pavers.png")
	paving.normal_texture = preload("res://assets/production/pavers_normal.png")
	paving.albedo_color = Color.WHITE
	paving.uv1_scale = Vector3(0.5,0.5,0.5)
	var glass: StandardMaterial3D = palette["glass"]
	glass.roughness = 0.27
	glass.metallic = 0.28
	for key in ["facade0","facade1","facade2","facade3","facade4","stone"]:
		var facade: StandardMaterial3D = palette[key]
		facade.normal_enabled = true
		facade.normal_texture = load("res://assets/concrete_normal.png")
		facade.normal_scale = 0.24
		facade.uv1_triplanar = true
		facade.uv1_world_triplanar = true
		facade.uv1_scale = Vector3(0.8,0.8,0.8)
	var lamp: StandardMaterial3D = palette["lamp"]
	lamp.emission_enabled = true
	lamp.emission = Color("ffe0a2")
	lamp.emission_energy_multiplier = 0.3

func make_lighting() -> void:
	world_environment = WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("3b6891")
	sky_mat.sky_horizon_color = Color("d9ecf7")
	sky_mat.ground_bottom_color = Color("7b8b95")
	sky_mat.ground_horizon_color = Color("c9dfec")
	sky_mat.sun_angle_max = 8.0
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("deebf4")
	env.ambient_light_energy = 0.82
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var advanced := RenderingServer.get_current_rendering_method() == "forward_plus"
	env.ssao_enabled = advanced
	env.ssao_radius = 1.8
	env.ssao_intensity = 1.5
	env.ssil_enabled = advanced
	env.ssil_radius = 4.0
	env.ssil_intensity = 0.7
	env.ssr_enabled = advanced
	env.glow_enabled = true
	env.fog_enabled = true
	env.fog_light_color = Color("b4c7d6")
	env.fog_density = 0.0011
	world_environment.environment = env
	add_child(world_environment)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -35, 0)
	sun.light_color = Color("fff1d9")
	sun.light_energy = 1.28
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 220.0
	add_child(sun)

func b(pos: Vector3, size: Vector3, key: String, collision: bool = false, yaw: float = 0.0) -> void:
	var mat: Material = palette[key]
	if not batches.has(mat):
		batches[mat] = []
	var basis := Basis(Vector3.UP, yaw) * Basis.from_scale(size)
	batches[mat].append(Transform3D(basis, pos))
	if collision:
		var body := StaticBody3D.new()
		solids.add_child(body)
		body.position = pos
		body.rotation.y = yaw
		G.shape(body, Vector3.ZERO, size)

func flush_batches() -> void:
	for mat in batches:
		var transforms: Array = batches[mat]
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		var mesh := BoxMesh.new()
		mesh.size = Vector3.ONE
		mesh.material = mat
		multi.mesh = mesh
		multi.instance_count = transforms.size()
		for i in range(transforms.size()):
			multi.set_instance_transform(i, transforms[i])
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = multi
		add_child(instance)
	batches.clear()

func invisible_wall(pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	add_child(body)
	body.position = pos
	G.shape(body, Vector3.ZERO, size)

func make_ground() -> void:
	b(Vector3(0,-0.53,-100), Vector3(900,1,276), "land", true)
	# Main boulevard, east-west. The beach and promenade lie to the south (+Z).
	b(Vector3(0,-0.015,0), Vector3(900,0.06,25), "road")
	for z in [-6.0, 6.0]:
		for x in range(-446,447,12):
			b(Vector3(x,0.025,z), Vector3(5.2,0.016,0.13), "white")
	for z in [-12.0,12.0]:
		b(Vector3(0,0.026,z), Vector3(900,0.018,0.14), "white")
	for segment in range(7):
		var start: float = -450.0 if segment == 0 else -375.0 + (segment-1)*150.0 + 10.0
		var end: float = 450.0 if segment == 6 else -375.0 + segment*150.0 - 10.0
		b(Vector3((start+end)/2.0,0.038,0),Vector3(end-start,0.12,0.85),"pavement")
	for x in range(-442,443,8):
		if absf(fposmod(float(x)+450.0,150.0)-75.0) > 10.0:
			b(Vector3(x,0.11,0), Vector3(0.32,0.09,0.9), "white" if x % 16 == 4 else "red")
	b(Vector3(0,0.01,-16), Vector3(900,0.10,6.0), "pavement")
	for x in [-375,-225,-75,75,225,375]:
		b(Vector3(x,-0.009,-125), Vector3(16,0.075,222), "road")
		for z in range(-230,-22,10):
			b(Vector3(x,0.035,z), Vector3(0.12,0.014,4.4), "white")
		for i in range(9):
			b(Vector3(x-6.0+i*1.5,0.05,-11),Vector3(0.65,0.025,3.1),"white")
	for z in [-90,-165]:
		b(Vector3(0,0.01,z),Vector3(900,0.075,15),"road")
		for x in range(-444,445,12):
			b(Vector3(x,0.06,z),Vector3(5,0.015,0.13),"white")
	# Asphalt repairs, drainage grates and curb markings, all flush with the road.
	for x in range(-420,421,21):
		var rx := float(x) + rng.randf_range(-2.0,2.0)
		b(Vector3(rx,0.019,-8.5),Vector3(1.8,0.006,0.8),"dark")
		for z in [-12.25,12.25]:
			b(Vector3(rx,0.035,z),Vector3(0.60,0.025,0.36),"black")
			for k in range(5):
				b(Vector3(rx-0.24+float(k)*0.12,0.053,z),Vector3(0.035,0.009,0.30),"rail")
	for x in range(-444,445,2):
		b(Vector3(x,0.11,-13.0),Vector3(1.98,0.12,0.25),"red" if x%4==0 else "white")
	invisible_wall(Vector3(-450,3,-85),Vector3(1,10,300))
	invisible_wall(Vector3(450,3,-85),Vector3(1,10,300))
	invisible_wall(Vector3(0,3,-238),Vector3(900,10,1))
	invisible_wall(Vector3(0,3,67),Vector3(900,10,1))

func make_city() -> void:
	for row in range(3):
		var z: float = [-42.0,-125.0,-200.0][row]
		for block in range(5):
			var cx: float = -300.0 + block * 150.0
			for i in range(4):
				var x: float = cx - 50.0 + i * 31.0
				var w := rng.randf_range(19,26)
				var d := rng.randf_range(23,33)
				var floors := rng.randi_range(4,9) if row == 0 else rng.randi_range(3,7)
				building(x,z,w,d,floors,rng.randi_range(0,4))
	# Smaller end blocks beyond the cross streets.
	for x in [-420.0,420.0]:
		for z in [-45.0,-126.0,-199.0]:
			building(x,z,31,32,5,rng.randi_range(0,4))
	# A low waterfront cafe and a kiosk are deliberately fictional landmarks.
	b(Vector3(-45,1.65,29),Vector3(13,3.3,7),"facade2",true)
	b(Vector3(-45,3.43,29),Vector3(14,0.28,8),"roof")
	b(Vector3(-45,1.65,25.46),Vector3(10.5,2.3,0.08),"darkglass")
	b(Vector3(-45,2.85,24.5),Vector3(13,0.16,2.0),"blue")
	sign_text("CAFE CORNICHE",Vector3(-45,3.08,25.38),PI,35,0.012)
	b(Vector3(105,1.4,29),Vector3(5,2.8,4),"facade0",true)
	b(Vector3(105,2.9,29),Vector3(5.6,0.25,4.6),"blue")
	sign_text("TANGER",Vector3(105,2.3,26.94),PI,32,0.009)

func building(x: float,z: float,w: float,d: float,floors: int,style: int) -> void:
	var h := floors * 3.05 + 1.0
	var color := "facade" + str(style)
	b(Vector3(x,h/2,z),Vector3(w,h,d),color,true)
	b(Vector3(x,h+0.17,z),Vector3(w+0.65,0.34,d+0.65),"trim")
	b(Vector3(x,h+0.85,z),Vector3(w*0.24,1.7,d*0.25),"roof")
	b(Vector3(x,0.55,z),Vector3(w+0.22,1.1,d+0.22),"trim")
	var cols := int(w/3.6)
	for f in range(floors):
		var y: float = 2.15 + f*3.05
		for side in [-1,1]:
			for c in range(cols):
				var wx: float = x-w/2+(c+0.5)*w/cols
				var wz: float = z+side*(d/2+0.045)
				b(Vector3(wx,y,wz),Vector3(1.55,1.95,0.09),"trim")
				b(Vector3(wx,y,wz+side*0.065),Vector3(1.3,1.71,0.09),"glass" if (f+c)%3 else "darkglass")
				b(Vector3(wx,y,wz+side*0.13),Vector3(0.055,1.71,0.05),"trim")
				b(Vector3(wx,y-0.93,wz+side*0.14),Vector3(1.75,0.12,0.28),"trim")
				if side == 1 and f > 0 and (c+style)%2 == 0:
					b(Vector3(wx,y-1.04,wz+0.52),Vector3(2.55,0.18,1.2),"trim")
					b(Vector3(wx,y-0.58,wz+1.03),Vector3(2.52,0.64,0.09),"rail")
			b(Vector3(x,y+1.2,z+side*(d/2+0.025)),Vector3(w,0.12,0.15),"trim")
		for side in [-1,1]:
			for c in range(4):
				var wz: float = z-d/2+(c+0.5)*d/4
				b(Vector3(x+side*(w/2+0.08),y,wz),Vector3(0.12,1.7,1.35),"glass")
	b(Vector3(x,1.3,z+d/2+0.12),Vector3(2.4,2.6,0.13),"darkglass")

func sign_text(message: String, pos: Vector3, yaw: float, font_size: int = 32, pixel_size: float = 0.013) -> void:
	var label := Label3D.new()
	label.text = message
	label.font_size = font_size
	label.pixel_size = pixel_size
	label.modulate = Color("fff6e3")
	label.outline_size = 5
	label.position = pos
	label.rotation.y = yaw
	add_child(label)

func make_promenade() -> void:
	b(Vector3(0,0.035,24.5),Vector3(900,0.17,24),"pavement",true)
	b(Vector3(0,0.14,13),Vector3(900,0.16,0.4),"trim")
	b(Vector3(0,0.14,36.2),Vector3(900,0.16,0.6),"trim")
	# Seaside bike lane.
	b(Vector3(0,0.13,18.0),Vector3(900,0.035,3.2),"red")
	for x in range(-442,443,12):
		b(Vector3(x,0.16,18),Vector3(5,0.014,0.09),"white")
	for x in range(-432,433,24):
		palm(Vector3(x,0.15,22.5),rng.randf_range(4.8,6.7))
		lamp_post(Vector3(x+8,0.15,15.2))
		if x % 48 == 0:
			bench(Vector3(x+9,0.15,31.5))
	for x in range(-446,447,4):
		# Gaps at regular intervals lead to the beach.
		if abs(x)%60 < 8:
			continue
		b(Vector3(x,0.65,36),Vector3(0.12,1.12,0.12),"rail",true)
		b(Vector3(x+2,0.99,36),Vector3(4,0.09,0.10),"rail")
		b(Vector3(x+2,0.48,36),Vector3(4,0.06,0.07),"rail")
	b(Vector3(0,2.6,31),Vector3(10,1.65,0.35),"blue",true)
	for x in [-4.6,4.6]:
		b(Vector3(x,1.05,31),Vector3(0.25,2.1,0.25),"rail",true)
	sign_text("TANGER  |  CORNICHE",Vector3(0,2.65,31.20),0,48,0.017)
	sign_text("BOULEVARD MOHAMMED VI",Vector3(0,2.65,30.80),PI,42,0.013)

func palm(pos: Vector3, h: float) -> void:
	b(pos+Vector3(0,0.05,0),Vector3(2.3,0.17,2.3),"grass")
	G.cylinder(self,pos+Vector3(0,h/2,0),0.17,h,palette["trunk"],20)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(12):
		var ang := float(i) * TAU / 12.0 + rng.randf_range(-0.12,0.12)
		var forward := Vector3(cos(ang),0,sin(ang))
		var side := Vector3(-sin(ang),0,cos(ang))
		var length := rng.randf_range(2.2,3.1)
		for j in range(1,16):
			var t := float(j)/16.0
			var center := forward*length*t + Vector3.UP*(sin(t*PI)*0.75-t*t*0.65)
			var width := sin(t*PI)*0.46 + 0.04
			for sign_value in [-1.0,1.0]:
				var tip := center + side*float(sign_value)*width + forward*0.22 - Vector3.UP*0.10
				var root2 := center + forward*0.12
				var mid := center.lerp(tip,0.5) + Vector3.UP*0.055
				for v in [center,mid,tip,mid,root2,tip,center,root2,mid]:
					st.add_vertex(v)
	st.generate_normals()
	var fronds := MeshInstance3D.new()
	fronds.mesh = st.commit()
	var leaf_mat := G.material(Color("416a30"),0.82)
	leaf_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	fronds.material_override = leaf_mat
	add_child(fronds)
	fronds.position = pos + Vector3.UP*h

func lamp_post(pos: Vector3) -> void:
	G.cylinder(self,pos+Vector3(0,2.7,0),0.075,5.4,palette["rail"],8)
	b(pos+Vector3(0,5.32,-0.65),Vector3(0.10,0.10,1.4),"rail")
	b(pos+Vector3(0,5.29,-1.25),Vector3(0.4,0.15,0.65),"lamp")
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("ffd9a0")
	lamp.light_energy = 1.8
	lamp.omni_range = 13.0
	lamp.shadow_enabled = false
	lamp.visible = false
	add_child(lamp)
	lamp.position = pos + Vector3(0,5.1,-1.25)
	street_lights.append(lamp)


func bench(pos: Vector3) -> void:
	b(pos+Vector3(0,0.48,0),Vector3(2,0.14,0.56),"wood")
	b(pos+Vector3(0,0.88,-0.24),Vector3(2,0.52,0.10),"wood")
	for x in [-0.7,0.7]:
		b(pos+Vector3(x,0.22,0),Vector3(0.12,0.43,0.55),"rail")

func make_beach() -> void:
	b(Vector3(0,-0.60,51),Vector3(900,0.7,32),"sand",true)
	# Upper beach layer is above the base terrain and slopes visually toward the sea.
	b(Vector3(0,-0.08,41.5),Vector3(900,0.12,9),"sand",true)
	var sea := MeshInstance3D.new()
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(2400,1800)
	mesh.subdivide_width = 240
	mesh.subdivide_depth = 180
	sea.mesh = mesh
	var water := ShaderMaterial.new()
	water.shader = preload("res://assets/water.gdshader")
	sea.material_override = water
	sea.position = Vector3(0,-0.32,965)
	add_child(sea)
	for x in range(-400,401,50):
		var p := Vector3(x,-0.23,53)
		G.cylinder(self,p+Vector3(0,1.1,0),0.045,2.3,palette["wood"],8)
		var canopy := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.05
		cone.bottom_radius = 1.4
		cone.height = 0.48
		cone.radial_segments = 12
		canopy.mesh = cone
		canopy.material_override = palette["blue" if x%100 == 0 else "red"]
		add_child(canopy)
		canopy.position = p+Vector3(0,2.25,0)

func make_details() -> void:
	# Bus shelters, shop signs, planters and a small waterfront plaza.
	for x in [-165.0, 165.0]:
		b(Vector3(x,2.65,15.6),Vector3(5.8,0.18,2.2),"blue")
		for dx in [-2.6,2.6]:
			b(Vector3(x+dx,1.35,16.45),Vector3(0.12,2.6,0.12),"rail",true)
		b(Vector3(x,1.35,16.45),Vector3(5.0,1.8,0.08),"glass")
		bench(Vector3(x,0.15,15.7))
		sign_text("BUS / TANGER",Vector3(x,2.47,14.42),PI,32,0.009)
	for x in range(-420,421,30):
		b(Vector3(x,0.38,33.0),Vector3(2.2,0.50,1.1),"trim",true)
		b(Vector3(x,0.65,33.0),Vector3(2.0,0.20,0.9),"grass")
		for dx in [-0.65,0.0,0.65]:
			G.sphere(self,Vector3(x+dx,0.9,33.0),Vector3(0.55,0.55,0.55),palette["leaf2"])
	for x in [-120.0,30.0,180.0]:
		sign_text("TANGER / CENTRE",Vector3(x,3.4,-18.8),0,32,0.013)
		b(Vector3(x,1.7,-19.0),Vector3(0.13,3.4,0.13),"rail")
		b(Vector3(x,3.4,-19.0),Vector3(3.5,0.65,0.12),"blue")
	for x in range(-54,-35,4):
		G.cylinder(self,Vector3(x,0.56,23),0.65,0.10,palette["wood"],16)
		G.cylinder(self,Vector3(x,0.34,23),0.075,0.48,palette["rail"],10)
		for dz in [-0.9,0.9]:
			b(Vector3(x,0.38,23+dz),Vector3(0.48,0.12,0.48),"wood")
			b(Vector3(x,0.22,23+dz),Vector3(0.12,0.34,0.12),"rail")
	# Palm islands and decorative lighting near the central arch.
	for x in [-18.0, 18.0]:
		b(Vector3(x,0.38,28.2),Vector3(5.0,0.55,4.2),"trim",true)
		b(Vector3(x,0.72,28.2),Vector3(4.4,0.20,3.6),"grass")
		palm(Vector3(x,0.15,28.2),6.2)
		lamp_post(Vector3(x+2.4,0.15,25.3))
	for x in [-250.0,-190.0,-130.0,-70.0,-10.0,50.0,110.0,170.0,230.0]:
		b(Vector3(x,1.15,34.8),Vector3(0.24,2.15,0.24),"rail",true)
		b(Vector3(x,2.35,34.8),Vector3(2.6,0.18,0.28),"accent")
		sign_text("CORNICHE",Vector3(x,2.45,34.66),0,18,0.008)


func make_background() -> void:
	# Distant skyline and hills to give the corniche more depth.
	for i in range(24):
		var x: float = -440.0 + i * 38.0
		var h := rng.randf_range(20.0, 46.0)
		var w := rng.randf_range(16.0, 26.0)
		b(Vector3(x, h/2.0, -274.0), Vector3(w, h, 22.0), "facade3")
		b(Vector3(x, h + 0.22, -274.0), Vector3(w + 0.7, 0.44, 22.7), "roof")
	for i in range(10):
		var hx: float = -310.0 + i * 70.0
		b(Vector3(hx, 13.0, -330.0), Vector3(40.0, 26.0 + float(i % 3) * 8.0, 28.0), "land")
	# A stepped hotel block overlooking the promenade.
	for step in range(4):
		b(Vector3(394.0 + step * 11.0, 4.0 + step * 2.6, -65.0 - step * 0.8), Vector3(16.0, 8.0 + step * 5.2, 11.0), "facade2", true)
		b(Vector3(394.0 + step * 11.0, 8.2 + step * 5.2, -65.0 - step * 0.8), Vector3(16.6, 0.36, 11.6), "roof")
	# Seawall and lookouts.
	for x in [-210.0, -80.0, 70.0, 210.0]:
		b(Vector3(x, 1.15, 36.8), Vector3(8.0, 1.8, 1.0), "stone", true)
		b(Vector3(x, 2.15, 36.9), Vector3(8.2, 0.18, 1.1), "trim")


func make_street_upgrades() -> void:
	for junction in [-375.0,-225.0,-75.0,75.0,225.0,375.0]:
		for side in [-1.0,1.0]:
			var cx: float = junction + side*11.5
			for lane in range(12):
				b(Vector3(cx,0.055,-10.5+lane*1.9),Vector3(3.0,0.018,0.8),"white")
			var pole := Vector3(cx,0.0,side*13.6)
			G.cylinder(self,pole+Vector3(0,1.9,0),0.075,3.8,palette["rail"],16)
			b(pole+Vector3(0,3.45,0),Vector3(0.34,0.92,0.32),"black")
			for k in range(3):
				var lens_mat := G.material([Color("a82726"),Color("e6ad37"),Color("37b65b")][k],0.3)
				G.sphere(self,pole+Vector3(0,3.76-k*0.29,side*0.17),Vector3(0.22,0.22,0.11),lens_mat)
	for x in [-395.0,-315.0,315.0,395.0]:
		b(Vector3(x,0.14,28),Vector3(12,0.03,10),"stone")
		for dx in [-4.0,4.0]:
			bench(Vector3(x+dx,0.15,30))
			G.cylinder(self,Vector3(x+dx,0.53,26),0.27,0.8,palette["dark"],16)
		b(Vector3(x,0.38,34),Vector3(8,0.52,1.1),"trim",true)
		b(Vector3(x,0.65,34),Vector3(7.6,0.1,0.85),"grass")
	for x in [-340.0,-190.0,-40.0,110.0,260.0,410.0]:
		b(Vector3(x,2.75,-24.3),Vector3(7,0.18,1.9),"blue")
		for dx in [-3.1,3.1]:
			b(Vector3(x+dx,1.35,-23.6),Vector3(0.09,2.7,0.09),"rail")
		sign_text("CAFE / BOUTIQUE",Vector3(x,2.58,-23.28),0,25,0.009)

func set_night_weather(night: bool, wetness: float, observer_position: Vector3) -> void:
	var road: StandardMaterial3D = palette["road"]
	road.roughness = lerpf(0.88,0.22,wetness)
	road.albedo_color = Color("9ca2aa").lerp(Color("626d79"),wetness)
	var pavement: StandardMaterial3D = palette["pavement"]
	pavement.roughness = lerpf(0.85,0.38,wetness)
	var lamp: StandardMaterial3D = palette["lamp"]
	lamp.emission_energy_multiplier = 3.0 if night else 0.3
	var glass: StandardMaterial3D = palette["glass"]
	glass.emission_enabled = night
	glass.emission = Color("ffe0ad")
	glass.emission_energy_multiplier = 0.35 if night else 0.0
	for light in street_lights:
		light.visible = night and light.global_position.distance_squared_to(observer_position) < 14400.0


func make_coastal_landmarks() -> void:
	# Compressed interpretation of the west-to-east waterfront, not surveyed GIS.
	# Marina: accessible waterfront plaza and decorative floating pontoons.
	b(Vector3(-365,0.16,44),Vector3(120,0.45,16),"stone",true)
	b(Vector3(-365,0.42,45),Vector3(118,0.08,14),"pavement")
	for x in range(-410,-319,18):
		b(Vector3(x,0.12,71),Vector3(2.8,0.42,34),"wood")
		for z in [67.0,77.0,87.0]:
			var boat := G.sphere(self,Vector3(x+4.8,-0.03,z),Vector3(2.4,0.85,7.5),palette["white"])
			boat.rotation.y = 0.08
			G.box(self,Vector3(x+4.8,0.51,z+0.3),Vector3(1.5,0.55,2.5),palette["darkglass"])
			G.cylinder(self,Vector3(x+4.8,2.6,z),0.025,4.6,palette["rail"],8)
	b(Vector3(-365,0.2,96),Vector3(125,1.3,4.0),"stone")
	b(Vector3(-427,0.2,76),Vector3(4.0,1.3,44),"stone")
	sign_text("TANJA MARINA BAY",Vector3(-365,2.2,48),PI,48,0.016)
	# Central municipal beach: boardwalk, access points and shaded seating.
	for x in [-180.0,-60.0,60.0,180.0]:
		b(Vector3(x,0.12,42),Vector3(4.0,0.22,10.0),"wood",true)
		for dx in [-3.3,3.3]:
			G.cylinder(self,Vector3(x+dx,0.95,47),0.08,2.0,palette["rail"],12)
		b(Vector3(x,2.1,47),Vector3(7.0,0.18,3.0),"blue")
	sign_text("PLAGE MUNICIPALE",Vector3(145,2.5,34.4),PI,42,0.014)
	# Eastern Malabata-inspired lookout, accessible from the promenade.
	b(Vector3(365,0.26,45),Vector3(54,0.62,17),"stone",true)
	b(Vector3(365,0.61,45),Vector3(52,0.10,15),"pavement")
	b(Vector3(365,0.25,35.5),Vector3(12,0.5,4),"pavement",true)
	for x in range(341,390,6):
		b(Vector3(x,1.15,52.8),Vector3(0.14,1.1,0.14),"rail",true)
	b(Vector3(365,1.68,52.8),Vector3(48,0.10,0.13),"rail")
	for x in [350.0,365.0,380.0]:
		bench(Vector3(x,0.66,47.8))
	sign_text("MALABATA",Vector3(365,2.55,42),PI,48,0.018)
