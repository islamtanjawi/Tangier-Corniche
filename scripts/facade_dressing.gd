extends Node3D

const G = preload("res://scripts/geometry.gd")
var batches: Array = [[], [], [], [], [], [], [], [], [], [], [], [], [], [], [], []]
var shop_light: StandardMaterial3D
var window_lights: Array[StandardMaterial3D] = []
var night_active := false

func set_night(night: bool) -> void:
	night_active = night
	if shop_light != null:
		shop_light.emission_enabled = night
	for material in window_lights:
		material.emission_enabled = night

func _ready() -> void:
	var file := FileAccess.open("res://assets/geography/facade_details.json", FileAccess.READ)
	if file == null:
		return
	var rows = JSON.parse_string(file.get_as_text())
	if not rows is Array:
		return
	for row in rows:
		var p := Vector3(float(row[0]),float(row[1]),float(row[2]))
		var b := Basis(Vector3.UP,float(row[3]))
		var w := float(row[4])
		var h := float(row[5])
		var style := int(row[7])
		# Narrow metal window frames, mullions and projecting masonry sills.
		for side in [-1.0,1.0]:
			part(0,p,b,Vector3(side*w/2.0,0,0.035),Vector3(0.075,h+0.10,0.09))
			part(0,p,b,Vector3(0,side*h/2.0,0.035),Vector3(w+0.10,0.075,0.09))
		# A shallow lintel and drip edge give the opening a masonry reveal.
		part(4,p,b,Vector3(0,h/2.0+0.10,0.055),Vector3(w+0.26,0.12,0.16))
		# Deterministic architectural variation without moving mapped openings.
		var variation := posmod(int(round(p.x * 17.0 + p.z * 31.0 + p.y * 13.0)), 11)
		# Selected upper-floor panes: deterministic warm/cool interior variation.
		# Keep panes inside existing frames and avoid shutters and balcony doors.
		if p.y > 3.0 and style != 0 and not bool(row[6]) and w > 0.45 and h > 0.55:
			var occupancy := posmod(int(round(p.x * 43.0 + p.z * 71.0 + p.y * 97.0)), 19)
			if occupancy < 7:
				var pane_index := 13 + occupancy % 3
				for side in [-1.0, 1.0]:
					part(pane_index,p,b,Vector3(side*w*0.25,0,0.018),Vector3(w*0.5-0.10,h-0.16,0.012))
		if variation < 3 and h > 1.0:
			part(5,p,b,Vector3(0,h/2.0+0.20,0.09),Vector3(w+0.34,0.08,0.24))
		if style == 2 and h > 1.0:
			part(0,p,b,Vector3(0,h*0.19,0.045),Vector3(w,0.045,0.06))
		if style != 0:
			part(0,p,b,Vector3(0,0,0.038),Vector3(0.045,h,0.055))
		part(1,p,b,Vector3(0,-h/2.0-0.065,0.075),Vector3(w+0.24,0.09,0.22))
		# Decorative storefronts only on selected ground-floor openings.
		if p.y >= 1.7 and p.y <= 2.1 and not bool(row[6]) and variation < 4:
			part(7,p,b,Vector3(0,-0.45,0.10),Vector3(w+0.16,h+0.85,0.08))
			for side in [-1.0,1.0]:
				part(0,p,b,Vector3(side*w*0.5,-0.45,0.16),Vector3(0.08,h+0.85,0.10))
			part(0,p,b,Vector3(0,-0.45,0.16),Vector3(0.06,h+0.85,0.10))
			part(8,p,b,Vector3(0,h*0.5+0.35,0.15),Vector3(w+0.32,0.28,0.15))
			part(9,p,b,Vector3(0,h*0.5+0.35,0.24),Vector3(w*0.72,0.065,0.025))
			part(10,p,b,Vector3(0,-0.68,0.17),Vector3(w-0.15,0.07,0.07))
		# Shutter slats and hinges on existing selected openings.
		if not bool(row[6]) and style == 0 and h > 1.0:
			for slat in range(9):
				part(11,p,b,Vector3(-w*0.39,-h*0.38+float(slat)*h*0.095,0.092),Vector3(w*0.19,0.025,0.025))
			for hinge in [-0.32,0.32]:
				part(12,p,b,Vector3(-w*0.49,h*hinge,0.095),Vector3(0.045,0.085,0.035))
		if bool(row[6]):
			var bw := w+0.55
			# Balcony side returns and vertical posts.
			for side in [-1.0,1.0]:
				for depth in [0.22,0.50,0.78]:
					part(2,p,b,Vector3(side*bw/2.0,-h/2.0+0.45,depth),Vector3(0.045,0.66,0.045))
				part(2,p,b,Vector3(side*bw/2.0,-h/2.0+0.22,0.57),Vector3(0.055,0.065,1.08))
				part(6,p,b,Vector3(side*bw*0.32,-h/2.0-0.40,0.33),Vector3(0.18,0.18,0.62))
			part(1,p,b,Vector3(0,-h/2.0-0.24,0.55),Vector3(bw,0.18,1.18))
			part(2,p,b,Vector3(0,-h/2.0+0.22,1.10),Vector3(bw,0.065,0.055))
			part(2,p,b,Vector3(0,-h/2.0+0.75,1.10),Vector3(bw,0.07,0.07))
			for j in range(9):
				part(2,p,b,Vector3(-bw/2.0+float(j)*bw/8.0,-h/2.0+0.45,1.10),Vector3(0.045,0.66,0.045))
			for side in [-1.0,1.0]:
				part(2,p,b,Vector3(side*bw/2.0,-h/2.0+0.75,0.57),Vector3(0.05,0.07,1.08))
		elif style == 0 and h > 1.0:
			# Occasional exterior shutters instead of identical windows.
			part(3,p,b,Vector3(-w*0.39,0,0.065),Vector3(w*0.22,h-0.10,0.04))
	var materials := [G.material(Color("696763"),0.54,0.35),G.material(Color("d5cfc0"),0.83),G.material(Color("454b50"),0.43,0.55),G.material(Color("9b9e96"),0.82),G.material(Color("c5bba9"),0.88),G.material(Color("e0d8c8"),0.84),G.material(Color("b7afa0"),0.9)]
	shop_light = G.material(Color("e6c99b"),0.5)
	shop_light.emission = Color("ffc784")
	shop_light.emission_energy_multiplier = 1.4
	materials.append(G.material(Color("29434b"),0.19,0.22))
	materials.append(G.material(Color("345b50"),0.7))
	materials.append(shop_light)
	materials.append(G.material(Color("b3a28c"),0.65))
	materials.append(G.material(Color("777d74"),0.78))
	materials.append(G.material(Color("42484a"),0.48,0.55))
	# Separate emissive materials retain the daytime glass appearance.
	for tint in [Color("ffd29a"), Color("ffe9c8"), Color("c4d9ed")]:
		var pane := G.material(Color("35464e"),0.27,0.12)
		pane.emission = tint
		pane.emission_energy_multiplier = 0.65
		window_lights.append(pane)
		materials.append(pane)
	set_night(night_active)
	for i in range(batches.size()):
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		var mesh := BoxMesh.new()
		mesh.size = Vector3.ONE
		mesh.material = materials[i]
		batch.mesh = mesh
		batch.instance_count = batches[i].size()
		for j in range(batch.instance_count):
			batch.set_instance_transform(j,batches[i][j])
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = batch
		add_child(instance)
	batches.clear()

func part(index: int, origin: Vector3, basis: Basis, offset: Vector3, size: Vector3) -> void:
	batches[index].append(Transform3D(basis*Basis.from_scale(size),origin+basis*offset))
