extends Node3D
const G = preload("res://scripts/geometry.gd")
var batches: Dictionary = {}
var materials: Dictionary = {}
var cylindrical_keys := ["pole", "bolt"]
func _ready() -> void:
	var raw = JSON.parse_string(FileAccess.get_file_as_string("res://assets/geography/street_details.json"))
	if not raw is Dictionary:
		return
	materials = {"paint":G.material(Color("e4e1d6"),0.84), "metal":G.material(Color("505b60"),0.45,0.5), "blue":G.material(Color("24658f"),0.52), "wood":G.material(Color("876344"),0.85), "white":G.material(Color("ece8df"),0.7), "dark":G.material(Color("343e42"),0.66), "silver":G.material(Color("a4afb4"),0.35,0.65), "rubber":G.material(Color("25292a"),0.92), "paper":G.material(Color("f4f0db"),0.85), "concrete":G.material(Color("b9b4a8"),0.91), "cap":G.material(Color("c5cdd0"),0.38,0.45)}
	materials["pole"] = G.material(Color("505b60"),0.45,0.5)
	materials["bolt"] = G.material(Color("a4afb4"),0.35,0.65)
	for item in raw.get("crossings",[]):
		var p := Vector3(float(item[0]),0.062,float(item[1]))
		var yaw := float(item[2])
		var basis := Basis(Vector3.UP,yaw)
		var width := float(item[3])
		var count := maxi(4,int(width/0.75))
		for i in range(count):
			var lateral := (float(i)+0.5)*width/float(count)-width/2.0
			part("paint",p+basis*Vector3(lateral,0,0),Vector3(minf(0.43,width/float(count)*0.72),0.012,2.7),yaw)
		# Reflective crossing boundary strips, aligned to the mapped road.
		for edge in [-1.0,1.0]:
			part("paint",p+basis*Vector3(0,0,edge*1.55),Vector3(width,0.012,0.10),yaw)
	for item in raw.get("bus_stops",[]):
		var p := Vector3(float(item[0]),0,float(item[1]))
		var yaw := float(item[2])
		part("pole",p+Vector3.UP*1.35,Vector3(0.085,2.7,0.085),yaw)
		part("blue",p+Vector3.UP*2.47,Vector3(0.43,0.50,0.09),yaw)
		part("white",p+Vector3.UP*2.47+Basis(Vector3.UP,yaw)*Vector3(0,0,0.051),Vector3(0.31,0.35,0.015),yaw)
		part("blue",p+Vector3.UP*2.49+Basis(Vector3.UP,yaw)*Vector3(0,0,0.062),Vector3(0.20,0.15,0.012),yaw)
		part("white",p+Vector3.UP*1.55,Vector3(0.24,0.38,0.07),yaw)
		var face := Basis(Vector3.UP,yaw)
		part("silver",p+Vector3.UP*0.06,Vector3(0.22,0.12,0.22),yaw)
		part("paper",p+Vector3.UP*1.55+face*Vector3(0,0,0.042),Vector3(0.19,0.31,0.014),yaw)
		for line in range(5):
			part("dark",p+Vector3.UP*(1.64-float(line)*0.045)+face*Vector3(0,0,0.052),Vector3(0.14,0.009,0.005),yaw)
		# Raised sign rim and a small route-information header.
		for edge in [-0.205,0.205]:
			part("silver",p+Vector3.UP*2.47+face*Vector3(edge,0,0.052),Vector3(0.025,0.50,0.025),yaw)
		for edge in [-0.24,0.24]:
			part("silver",p+Vector3.UP*(2.47+edge)+face*Vector3(0,0,0.052),Vector3(0.43,0.025,0.025),yaw)
		part("blue",p+Vector3.UP*1.68+face*Vector3(0,0,0.053),Vector3(0.18,0.045,0.008),yaw)
		part("concrete",p+Vector3.UP*0.025,Vector3(0.32,0.05,0.32),yaw)
	for item in raw.get("benches",[]):
		var p := Vector3(float(item[0]),0,float(item[1]))
		var yaw := float(item[2])+PI/2.0
		var basis := Basis(Vector3.UP,yaw)
		for j in range(4):
			part("wood",p+basis*Vector3(0,0.48,-0.22+float(j)*0.14),Vector3(1.8,0.07,0.115),yaw)
		for j in range(3):
			part("wood",p+basis*Vector3(0,0.67+float(j)*0.13,0.29),Vector3(1.8,0.105,0.07),yaw)
		for x in [-0.67,0.67]:
			part("metal",p+basis*Vector3(x,0.64,0.02),Vector3(0.075,0.065,0.52),yaw)
			part("metal",p+basis*Vector3(x,0.55,-0.20),Vector3(0.065,0.19,0.065),yaw)
			part("rubber",p+basis*Vector3(x,0.025,0),Vector3(0.20,0.05,0.58),yaw)
			part("metal",p+basis*Vector3(x,0.24,0),Vector3(0.10,0.48,0.52),yaw)
			part("metal",p+basis*Vector3(x,0.72,0.29),Vector3(0.075,0.54,0.08),yaw)
		# End caps and fasteners on the existing bench frame.
		for x in [-0.67,0.67]:
			part("cap",p+basis*Vector3(x,0.68,-0.23),Vector3(0.085,0.025,0.085),yaw)
			for z in [-0.18,0.18]:
				part("bolt",p+basis*Vector3(x,0.057,z),Vector3(0.035,0.014,0.035),yaw)
	# Bench slat end fasteners, on the visible seat and back surfaces.
		for x in [-0.76,0.76]:
			for j in range(4):
				part("bolt",p+basis*Vector3(x,0.519,-0.22+float(j)*0.14),Vector3(0.022,0.008,0.022),yaw)
	for item in raw.get("bins",[]):
		var p := Vector3(float(item[0]),0,float(item[1]))
		part("dark",p+Vector3.UP*0.45,Vector3(0.43,0.9,0.43),float(item[2]))
		var yaw := float(item[2])
		var face := Basis(Vector3.UP,yaw)
		part("metal",p+Vector3.UP*0.92,Vector3(0.48,0.07,0.48),yaw)
		part("rubber",p+Vector3.UP*0.76+face*Vector3(0,0,0.218),Vector3(0.28,0.12,0.012),yaw)
		part("silver",p+Vector3.UP*0.05,Vector3(0.48,0.10,0.48),yaw)
		part("dark",p+Vector3.UP*0.965,Vector3(0.30,0.02,0.25),yaw)
		part("metal",p+Vector3.UP*0.98+face*Vector3(0,0,-0.09),Vector3(0.34,0.025,0.035),yaw)
	flush()
func part(key: String, pos: Vector3, size: Vector3, yaw: float) -> void:
	if not batches.has(key):
		batches[key] = []
	batches[key].append(Transform3D(Basis(Vector3.UP,yaw)*Basis.from_scale(size),pos))
func flush() -> void:
	for key in batches:
		var poses: Array = batches[key]
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		var mesh: PrimitiveMesh
		if key in cylindrical_keys:
			var cylinder := CylinderMesh.new()
			cylinder.top_radius = 0.5
			cylinder.bottom_radius = 0.5
			cylinder.height = 1.0
			cylinder.radial_segments = 24
			mesh = cylinder
		else:
			var cube := BoxMesh.new()
			cube.size = Vector3.ONE
			mesh = cube
		mesh.material = materials[key]
		batch.mesh = mesh
		batch.instance_count = poses.size()
		for i in range(poses.size()):
			batch.set_instance_transform(i,poses[i])
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = batch
		add_child(instance)
	batches.clear()
