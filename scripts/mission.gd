extends Node3D

var route: Array[Vector3] = [Vector3(85,0,8),Vector3(210,0,8),Vector3(365,0,8)]
var delivery_route: Array[Vector3] = []
var walking_route: Array[Vector3] = []
var mode := 0
var remaining := 0.0
var previous_position := Vector3.ZERO
var previous_actor: Node3D
var previous_valid := false
var reward := 250
var result := ""
const TITLES := ["Delivery", "City walk", "Timed drive"]
var step := 0
var cash := 0
var running := false
var completed := false
var marker: MeshInstance3D
var info: Label

func _ready() -> void:
	marker = MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = 3.0
	mesh.outer_radius = 3.35
	marker.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("f4c75b")
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	marker.material_override = material
	add_child(marker)
	marker.hide()
	var canvas := CanvasLayer.new()
	add_child(canvas)
	info = Label.new()
	canvas.add_child(info)
	info.position = Vector2(20, 150)
	info.add_theme_font_size_override("font_size", 17)
	info.add_theme_color_override("font_outline_color", Color.BLACK)
	info.add_theme_constant_override("outline_size", 5)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	delivery_route.assign(route)
	refresh()

func select_next() -> void:
	if running:
		return
	mode = (mode + 1) % TITLES.size()
	completed = false
	result = ""
	refresh()

func cancel_route(message: String = "Mission cancelled") -> void:
	if not running:
		return
	running = false
	completed = false
	result = message
	marker.hide()
	refresh()

func start_route() -> void:
	if running:
		return
	route.assign(walking_route if mode == 1 else delivery_route)
	if route.is_empty():
		result = "Route unavailable"
		refresh()
		return
	if mode == 2:
		route.reverse()
	reward = 150 if mode == 1 else (400 if mode == 2 else 250)
	remaining = 120.0 if mode == 2 else 0.0
	step = 0
	running = true
	previous_valid = false
	completed = false
	result = ""
	marker.position = route[0] + Vector3.UP * 0.3
	marker.show()
	refresh()

func update_route(actor: Node3D, in_car: bool, delta: float, outdoors: bool = true) -> void:
	if not running or step < 0 or step >= route.size():
		return
	if mode == 2:
		remaining = maxf(0.0, remaining - delta)
		if remaining <= 0.0:
			cancel_route("Time expired")
			return
		refresh()
	if not outdoors or in_car != (mode != 1):
		previous_valid = false
		return
	var current := actor.global_position
	var start := current
	if previous_valid and previous_actor == actor and previous_position.distance_to(current) <= 15.0:
		start = previous_position
	previous_position = current
	previous_actor = actor
	previous_valid = true
	var a := Vector2(start.x, start.z)
	var b := Vector2(current.x, current.z)
	var goal := Vector2(route[step].x, route[step].z)
	var segment := b - a
	var fraction := 0.0
	if segment.length_squared() > 0.000001:
		fraction = clampf((goal - a).dot(segment) / segment.length_squared(), 0.0, 1.0)
	if absf(lerpf(start.y, current.y, fraction) - route[step].y) > 2.5 or (a + segment * fraction).distance_to(goal) > (3.0 if mode == 1 else 5.0):
		return
	step += 1
	if step == route.size():
		cash += reward
		completed = true
		running = false
		result = "Complete +%d MAD" % reward
		marker.hide()
	else:
		marker.position = route[step] + Vector3.UP * 0.3
	refresh()

func refresh() -> void:
	if running:
		var clock := " | %ds" % int(ceil(remaining)) if mode == 2 else ""
		info.text = "%d MAD | %s %d/%d%s | %s | X cancel" % [cash, TITLES[mode], step, route.size(), clock, "On foot" if mode == 1 else "Drive"]
	else:
		info.text = "%d MAD | %s | M start / N select%s" % [cash, TITLES[mode], " | " + result if not result.is_empty() else ""]
