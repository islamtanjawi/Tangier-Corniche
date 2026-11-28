extends Node3D

const G = preload("res://scripts/geometry.gd")
var config: Dictionary

func _ready() -> void:
	var start: Array = config["start"]
	var direction: Array = config["direction"]
	position = Vector3(float(start[0]),0,float(start[1]))
	rotation.y = atan2(float(direction[0]),float(direction[1]))
	var length: float = config["length"]
	var depth: float = config["depth"]
	var width: float = config["width"]
	var garage_length: float = config["garage_length"]
	var garage_width: float = config["garage_width"]
	var concrete := G.material(Color("8c8d87"),0.85)
	concrete.albedo_texture = preload("res://assets/concrete.png")
	concrete.normal_enabled = true
	concrete.normal_texture = preload("res://assets/concrete_normal.png")
	concrete.uv1_triplanar = true
	concrete.uv1_world_triplanar = true
	var asphalt := G.material(Color("51555a"),0.88)
	asphalt.albedo_texture = preload("res://assets/asphalt.png")
	asphalt.uv1_triplanar = true
	asphalt.uv1_world_triplanar = true
	var white := G.material(Color("e9e6d6"))
	var yellow := G.material(Color("cba433"))
	var dark := G.material(Color("2c3238"))
	var blue := G.material(Color("235a87"),0.65)
	var red := G.material(Color("a33b32"),0.65)
	var angle := atan2(depth,length)
	var ramp := Node3D.new()
	add_child(ramp)
	ramp.position = Vector3(0,-depth/2,length/2)
	ramp.rotation.x = angle
	var slope_length := sqrt(length*length+depth*depth)
	solid(ramp,Vector3(0,-0.13,0),Vector3(width,0.26,slope_length),asphalt)
	# Markings follow the inclined surface, not the horizontal world plane.
	for side in [-1.0,1.0]:
		G.box(ramp,Vector3(side*(width/2-0.18),0.012,0),Vector3(0.10,0.024,slope_length-0.2),yellow)
	for i in range(7):
		var mark_z := -slope_length/2+(float(i)+0.5)*slope_length/7.0
		G.box(ramp,Vector3(0,0.012,mark_z),Vector3(0.09,0.024,1.1),white)
	# Stepped retaining walls preserve the open ramp and prevent falling off the edge.
	for i in range(14):
		var z := (float(i)+0.5)*length/14.0
		var low := -depth*(float(i)+1.0)/14.0-0.15
		for side in [-1.0,1.0]:
			solid(self,Vector3(side*(width/2+0.13),(low+0.42)/2,z),Vector3(0.26,0.42-low,length/14.0+0.02),concrete)
			G.box(self,Vector3(side*(width/2+0.13),0.46,z),Vector3(0.30,0.08,length/14.0),yellow if i%2 == 0 else dark)
	# One modeled test garage; the exact real interior is not in OSM.
	var center := length+garage_length/2
	solid(self,Vector3(0,-depth-0.13,center),Vector3(garage_width,0.26,garage_length),concrete)
	solid(self,Vector3(0,-0.34,center+0.12),Vector3(garage_width,0.40,garage_length-0.24),concrete)
	for side in [-1.0,1.0]:
		solid(self,Vector3(side*(garage_width/2-0.15),-depth/2,center),Vector3(0.30,depth,garage_length),concrete)
		# wall at the entrance, with a clear central opening
		var wing := (garage_width-width)/2
		solid(self,Vector3(side*(width/2+wing/2),-depth/2,length+0.16),Vector3(wing,depth,0.32),concrete)
		var bay_count := maxi(0, floori((garage_length-3.0)/2.6))
		var bay_depth: float = (garage_width-width)/2.0-0.45
		var bay_x: float = float(side)*(width/2.0+bay_depth/2.0+0.15)
		for i in range(bay_count+1):
			var z := length+1.5+float(i)*2.6
			G.box(self,Vector3(bay_x,-depth+0.014,z),Vector3(bay_depth,0.022,0.10),white)
		for i in range(bay_count):
			var z := length+2.8+float(i)*2.6
			G.box(self,Vector3(side*(garage_width/2-0.48),-depth+0.025,z),Vector3(0.24,0.04,1.65),yellow)
			var number := Label3D.new()
			number.text = ("A" if side < 0 else "B") + str(i+1)
			number.font_size = 48
			number.pixel_size = 0.008
			number.position = Vector3(bay_x,-depth+0.035,z)
			number.rotation.x = -PI/2
			add_child(number)
		G.box(self,Vector3(side*(garage_width/2-0.31),-depth+0.85,center),Vector3(0.025,0.32,garage_length-0.6),blue)
		solid(self,Vector3(side*4.0,-depth+1.6,length+9.0),Vector3(0.45,3.2,0.45),concrete)
		for band in range(3):
			G.box(self,Vector3(side*4.0,-depth+0.35+float(band)*0.24,length+9.0),Vector3(0.46,0.12,0.46),yellow if band%2 == 0 else dark)
	solid(self,Vector3(0,-depth/2,length+garage_length-0.15),Vector3(garage_width,depth,0.30),concrete)
	for z in [length+2.0,length+7.0,length+12.0,length+17.0]:
		for x in [-4.0,4.0]:
			var lamp := G.material(Color("fff4dc"),0.35)
			lamp.emission_enabled = true
			lamp.emission = Color("fff0d7")
			lamp.emission_energy_multiplier = 2.0
			G.box(self,Vector3(x,-0.60,z),Vector3(1.2,0.07,0.22),lamp)
			var light := OmniLight3D.new()
			add_child(light)
			light.position = Vector3(x,-0.76,z)
			light.omni_range = 6.0
			light.light_color = Color("fff1db")
			light.light_energy = 1.8
			light.shadow_enabled = true
	# Keep the central driving aisle free of new collision geometry.
	for i in range(5):
		G.box(self,Vector3(0,-depth+0.014,length+2.0+float(i)*3.0),Vector3(0.10,0.022,1.25),white)
	var exit_sign := Label3D.new()
	exit_sign.text = "SORTIE / EXIT"
	exit_sign.font_size = 48
	exit_sign.pixel_size = 0.012
	exit_sign.position = Vector3(0,-0.82,length+0.45)
	exit_sign.modulate = Color("b7ffd1")
	add_child(exit_sign)
	G.box(self,Vector3(0,-depth+0.65,length+garage_length-0.31),Vector3(garage_width-0.7,0.18,0.025),red)
	var label := Label3D.new()
	label.text = "P  PARKING\nمدخل موقف السيارات"
	label.font_size = 44
	label.pixel_size = 0.011
	label.outline_size = 8
	label.position = Vector3(width/2+0.8,1.65,0.8)
	label.rotation.y = PI
	add_child(label)

func solid(parent: Node3D, pos: Vector3, size: Vector3, material: Material) -> void:
	G.box(parent,pos,size,material)
	var body := StaticBody3D.new()
	parent.add_child(body)
	body.position = pos
	G.shape(body,Vector3.ZERO,size)
