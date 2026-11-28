extends Node3D

const G = preload("res://scripts/geometry.gd")
var entrances: Array[Vector3] = [Vector3(-45,0.2,24),Vector3(105,0.2,24.7),Vector3(-100,0.2,24.5)]
var names: Array[String] = ["Cafe Corniche", "Tanger Market", "Apartment"]
var rooms: Array[Vector3] = [Vector3(0,0,3000),Vector3(40,0,3000),Vector3(80,0,3000)]
var inside := -1
const SERVICE_POINTS = [Vector3(0,0,-1.8), Vector3(0,0,-1.8), Vector3(-3,0,-0.3)]
var game: Node3D
var message := ""
var message_timer := 0.0
var label: Label

func _ready() -> void:
	game = get_parent() as Node3D
	for i in range(3):
		build_room(i)
		var sign := Label3D.new()
		sign.text = names[i] + " / E"
		sign.font_size = 40
		sign.pixel_size = 0.008
		sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		add_child(sign)
		sign.position = entrances[i] + Vector3.UP*2.3
	var canvas := CanvasLayer.new()
	add_child(canvas)
	label = Label.new()
	canvas.add_child(label)
	label.position = Vector2(20,200)
	label.add_theme_font_size_override("font_size",18)
	label.add_theme_color_override("font_outline_color",Color.BLACK)
	label.add_theme_constant_override("outline_size",6)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE

func build_apartment_exterior() -> void:
	var plaster := G.material(Color("e4d8c8"))
	var trim := G.material(Color("9a795e"))
	var glass := G.material(Color("41616e"),0.22,0.2)
	block(Vector3(-100,3.1,29),Vector3(9,6,7),plaster)
	G.box(self,Vector3(-100,6.2,29),Vector3(9.5,0.3,7.5),trim)
	G.box(self,Vector3(-100,1.3,25.45),Vector3(1.5,2.5,0.12),trim)
	for x in [-103.0,-97.0]:
		for y in [1.9,4.5]:
			G.box(self,Vector3(x,y,25.44),Vector3(1.5,1.6,0.12),glass)

func block(pos: Vector3, size: Vector3, mat: Material) -> void:
	var body := StaticBody3D.new()
	add_child(body)
	body.position = pos
	G.box(body,Vector3.ZERO,size,mat)
	G.shape(body,Vector3.ZERO,size)

func build_room(i: int) -> void:
	var p := rooms[i]
	var wall := G.material(Color("d9d1c1"))
	var floor_mat := G.material(Color("a99782"),0.65)
	var tile := G.material(Color("e5dfd1") if i != 0 else Color("c8b49a"),0.48)
	var grout := G.material(Color("77736c"),0.9)
	var wood := G.material(Color("75523b"))
	var fabric := G.material(Color("536b70"))
	var metal := G.material(Color("c2c6c9"),0.35,0.5)
	block(p+Vector3(0,-0.15,0),Vector3(12,0.3,10),floor_mat)
	# Thin visual tiles sit above the existing continuous collision floor.
	G.box(self,p+Vector3(0,0.006,0),Vector3(11.7,0.012,9.7),grout)
	for tx in range(12):
		for tz in range(10):
			G.box(self,p+Vector3(-5.5+tx,0.015,-4.5+tz),Vector3(0.975,0.012,0.975),tile)
	block(p+Vector3(0,3.4,0),Vector3(12,0.3,10),wall)
	for x in [-6.0,6.0]:
		block(p+Vector3(x,1.6,0),Vector3(0.25,3.2,10),wall)
	for z in [-5.0,5.0]:
		block(p+Vector3(0,1.6,z),Vector3(12,3.2,0.25),wall)
	for x in [-3.0,3.0]:
		var light := OmniLight3D.new()
		add_child(light)
		light.position = p+Vector3(x,2.95,0)
		light.omni_range = 12.0
		light.light_energy = 2.2
		light.light_color = Color("fff0d4")
		light.shadow_enabled = true
		var fixture := G.material(Color("fff2d9"),0.35)
		fixture.emission_enabled = true
		fixture.emission = Color("fff2d9")
		fixture.emission_energy_multiplier = 1.4
		G.box(self,p+Vector3(x,3.18,0),Vector3(1.5,0.09,0.38),fixture)
	if i < 2:
		block(p+Vector3(0,0.55,-3.3),Vector3(6,1.1,1.0),wood)
		G.box(self,p+Vector3(0,1.13,-3.3),Vector3(6.2,0.12,1.2),metal)
	if i == 0:
		for x in [-3.5,3.5]:
			for z in [-0.8,2.0]:
				G.cylinder(self,p+Vector3(x,0.72,z),0.65,0.12,wood,32)
				var table_body := StaticBody3D.new()
				add_child(table_body)
				table_body.position = p+Vector3(x,0.4,z)
				G.shape(table_body,Vector3.ZERO,Vector3(1.15,0.8,1.15))
				G.cylinder(self,p+Vector3(x+0.2,0.81,z),0.09,0.06,metal,24)
				G.cylinder(self,p+Vector3(x+0.2,0.88,z),0.055,0.10,wall,24)
				G.cylinder(self,p+Vector3(x,0.35,z),0.08,0.68,metal)
				for dx in [-1.0,1.0]:
					block(p+Vector3(x+dx,0.25,z),Vector3(0.48,0.5,0.48),fabric)
	elif i == 1:
		for x in [-4.8,4.8]:
			for y in [0.35,0.95,1.55]:
				G.box(self,p+Vector3(x,y,0),Vector3(0.8,0.12,5.0),wood)
				for k in range(8):
					G.box(self,p+Vector3(x,y+0.23,-2.1+k*0.6),Vector3(0.35,0.34,0.38),G.material(Color.from_hsv(float(k)/8.0,0.45,0.8)))
			block(p+Vector3(x,0.95,0),Vector3(0.7,1.9,5),wood)
	else:
		block(p+Vector3(-3,0.35,-2.7),Vector3(2.1,0.7,3),wood)
		G.box(self,p+Vector3(-3,0.77,-2.7),Vector3(2.05,0.2,2.9),fabric)
		G.box(self,p+Vector3(-3,0.92,-3.7),Vector3(1.5,0.18,0.55),wall)
		block(p+Vector3(3,0.35,-2.7),Vector3(2.8,0.7,1.1),fabric)
		G.box(self,p+Vector3(3,0.95,-3.1),Vector3(2.8,0.75,0.3),fabric)
		block(p+Vector3(3,0.3,0),Vector3(1.5,0.6,0.8),wood)
	# Decorative wall panels and skirting, outside the walkable central aisle.
	for x in [-5.78,5.78]:
		G.box(self,p+Vector3(x,0.12,0),Vector3(0.08,0.24,9.6),wood)
		for z in [-3.0,0.0,3.0]:
			G.box(self,p+Vector3(x,2.35,z),Vector3(0.09,0.65,1.2),wood)
			G.box(self,p+Vector3(x*0.997,2.35,z),Vector3(0.1,0.48,0.98),fabric)
	var sign := Label3D.new()
	sign.text = ["Coffee / 15 MAD", "First aid / 35 MAD", "Rest / Free"][i]
	sign.font_size = 48
	sign.pixel_size = 0.008
	add_child(sign)
	sign.position = p+Vector3(0,2.1,-3.0)
	var exit_sign := Label3D.new()
	exit_sign.text = "EXIT / E"
	exit_sign.font_size = 42
	exit_sign.pixel_size = 0.008
	exit_sign.rotation.y = PI
	add_child(exit_sign)
	exit_sign.position = p+Vector3(0,2.4,4.8)

func nearest(pos: Vector3) -> int:
	var best := -1
	var best_distance := 2.8
	for i in range(entrances.size()):
		if pos.distance_to(entrances[i]) < best_distance:
			best_distance = pos.distance_to(entrances[i])
			best = i
	return best

func interact() -> bool:
	if bool(game.get("in_car")):
		return false
	var player := game.get("player") as CharacterBody3D
	if inside >= 0:
		if player.position.distance_to(rooms[inside]+Vector3(0,0,3.5)) > 2.5:
			return false
		player.position = entrances[inside]+Vector3.UP*0.1
		inside = -1
	else:
		var index := nearest(player.position)
		if index < 0:
			return false
		var wanted := game.get("wanted") as Node3D
		if wanted != null and int(wanted.get("stars")) > 0:
			show_message("Lose police pursuit before entering")
			return false
		inside = index
		player.position = rooms[index]+Vector3(0,0.2,3.5)
	player.velocity = Vector3.ZERO
	game.set("camera_initialized",false)
	return true

func buy() -> void:
	if inside < 0:
		return
	var player := game.get("player") as CharacterBody3D
	if player.position.distance_to(rooms[inside]+SERVICE_POINTS[inside]) > 2.2:
		show_message("Approach the counter or bed")
		return
	var mission := game.get("mission") as Node3D
	var combat := game.get("combat") as Node3D
	var price: int = [15,35,0][inside]
	var hp := int(combat.get("health"))
	if hp >= 100:
		show_message("Health is already full")
		return
	if int(mission.get("cash")) < price:
		show_message("Not enough MAD - complete a delivery")
		return
	mission.set("cash",int(mission.get("cash"))-price)
	mission.call("refresh")
	combat.set("health",mini(100,hp+int([20,65,100][inside])))
	show_message("Purchased / restored health" if price > 0 else "Rested / restored health")

func show_message(value: String) -> void:
	message = value
	message_timer = 3.0

func _process(delta: float) -> void:
	message_timer = maxf(0.0,message_timer-delta)
	var player := game.get("player") as CharacterBody3D
	var index := nearest(player.position)
	if message_timer > 0:
		label.text = message
	elif inside >= 0:
		var exit_near := player.position.distance_to(rooms[inside]+Vector3(0,0,3.5)) <= 2.5
		var service_near := player.position.distance_to(rooms[inside]+SERVICE_POINTS[inside]) <= 2.2
		if exit_near:
			label.text = names[inside]+" | E - Exit"
		elif service_near:
			label.text = names[inside]+" | B - "+["15 MAD coffee","35 MAD first aid","Free rest"][inside]
		else:
			label.text = names[inside]+" | Approach exit or service point"
	elif index >= 0 and not bool(game.get("in_car")):
		label.text = "E - Enter "+names[index]
	else:
		label.text = ""
