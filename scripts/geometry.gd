extends RefCounted
## Shared procedural geometry helpers. All dimensions are in meters.

static func material(color: Color, roughness: float = 0.85, metallic: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	return m

static func box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.material_override = mat
	parent.add_child(node)
	node.position = pos
	return node

static func cylinder(parent: Node3D, pos: Vector3, radius: float, height: float, mat: Material, sides: int = 12) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = sides
	node.mesh = mesh
	node.material_override = mat
	parent.add_child(node)
	node.position = pos
	return node

static func sphere(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 32
	mesh.rings = 16
	node.mesh = mesh
	node.material_override = mat
	parent.add_child(node)
	node.position = pos
	node.scale = size
	return node

static func shape(parent: Node3D, pos: Vector3, size: Vector3) -> CollisionShape3D:
	var node := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	node.shape = s
	parent.add_child(node)
	node.position = pos
	return node

# Cross sections: Vector4(height, half-width, half-depth, forward offset).
static func profile(parent: Node3D, pos: Vector3, sections: Array[Vector4], mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 32
	for j in range(sections.size()-1):
		for i in range(count):
			var a := float(i)*TAU/count
			var b := float(i+1)*TAU/count
			var lo := sections[j]
			var hi := sections[j+1]
			var v0 := Vector3(cos(a)*lo.y,lo.x,sin(a)*lo.z+lo.w)
			var v1 := Vector3(cos(b)*lo.y,lo.x,sin(b)*lo.z+lo.w)
			var v2 := Vector3(cos(a)*hi.y,hi.x,sin(a)*hi.z+hi.w)
			var v3 := Vector3(cos(b)*hi.y,hi.x,sin(b)*hi.z+hi.w)
			for v in [v0,v1,v2,v1,v3,v2]:
				st.add_vertex(v)
	st.index()
	st.generate_normals()
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	node.material_override = mat
	parent.add_child(node)
	node.position = pos
	return node
