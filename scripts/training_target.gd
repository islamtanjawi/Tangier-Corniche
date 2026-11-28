extends StaticBody3D

const G = preload("res://scripts/geometry.gd")
var health := 100
var recovery := 0.0
var disk: MeshInstance3D
var face: StandardMaterial3D
var normal_color := Color("ed7953")

func _ready() -> void:
	collision_layer = 16
	collision_mask = 0
	var steel := G.material(Color("45515c"), 0.45, 0.65)
	G.cylinder(self, Vector3(0,0.65,0), 0.055, 1.3, steel, 16)
	G.box(self, Vector3(0,0.07,0), Vector3(0.65,0.14,0.6), steel)
	face = G.material(normal_color, 0.65)
	disk = G.cylinder(self, Vector3(0,1.48,0), 0.44, 0.10, face, 48)
	disk.rotation.x = PI/2.0
	var ring := G.cylinder(self, Vector3(0,1.48,0.058), 0.29, 0.012, G.material(Color("f4e7d1")), 48)
	ring.rotation.x = PI/2.0
	var bull := G.cylinder(self, Vector3(0,1.48,0.069), 0.13, 0.012, G.material(Color("b84a3a")), 32)
	bull.rotation.x = PI/2.0
	G.shape(self, Vector3(0,1.48,0), Vector3(0.88,0.88,0.20))

func receive_hit(amount: int) -> bool:
	if health <= 0:
		return false
	health = maxi(0, health - amount)
	if health == 0:
		recovery = 3.0
		face.albedo_color = Color("454d55")
		return true
	face.albedo_color = Color("ffbd65")
	return false

func _process(delta: float) -> void:
	if recovery > 0.0:
		recovery -= delta
		if recovery <= 0.0:
			health = 100
			face.albedo_color = normal_color

func reset_target() -> void:
	health = 100
	recovery = 0.0
	face.albedo_color = normal_color
