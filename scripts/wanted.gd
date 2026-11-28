extends Node3D

const Police = preload("res://scripts/police_car.gd")
var units: Array[CharacterBody3D] = []
var heat := 0.0
var stars := 0
var quiet_time := 0.0
var label: Label
var badge_panel: VBoxContainer
var badges: Array[TextureRect] = []
const BADGE = preload("res://assets/police_badge.png")
var last_shots := 0
var capture_time := 0.0
var target: Node3D

func _ready() -> void:
	var canvas := CanvasLayer.new()
	canvas.layer = 4
	add_child(canvas)
	var root := Control.new()
	canvas.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel := VBoxContainer.new()
	badge_panel = panel
	panel.hide()
	root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	panel.offset_left = -140
	panel.offset_right = 140
	panel.offset_top = 20
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(row)
	for i in range(5):
		var badge := TextureRect.new()
		badge.texture = BADGE
		badge.custom_minimum_size = Vector2(38, 58)
		badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.hide()
		row.add_child(badge)
		badges.append(badge)
	label = Label.new()
	panel.add_child(label)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 5)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in range(mini(3, get_parent().get("geo")["police_points"].size())):
		var unit: CharacterBody3D = Police.new()
		unit.position = get_parent().call("geo_point",get_parent().get("geo")["police_points"][i])
		unit.rotation.y = float(get_parent().get("geo")["police_points"][i][2])
		unit.collision_layer = 4
		unit.collision_mask = 1 | 2 | 4
		unit.add_to_group("road_vehicles")
		add_child(unit)
		units.append(unit)

func report_offense(amount: float) -> void:
	if amount <= 0.0:
		return
	heat = clampf(heat + amount, 0.0, 5.0)
	quiet_time = 0.0

func reset_state() -> void:
	heat = 0.0
	stars = 0
	quiet_time = 0.0
	capture_time = 0.0
	badge_panel.hide()
	for badge in badges:
		badge.hide()
	for unit in units:
		unit.set("pursuing", false)
		unit.set("has_last_seen", false)
		unit.set("target_visible", false)

func update_state(delta: float, actor: Node3D, shots: int, in_range: bool) -> bool:
	target = actor
	if shots < last_shots:
		last_shots = shots
	if shots > last_shots and not in_range:
		heat = minf(5.0, heat + float(shots - last_shots) * 0.55)
		quiet_time = 0.0
	last_shots = shots
	quiet_time += delta
	stars = ceili(heat)
	var nearest := INF
	for i in range(units.size()):
		var unit := units[i]
		var active := stars > 0 and i < mini(stars, units.size())
		unit.set("pursuit_target", actor)
		unit.set("pursuing", active)
		var seen := active and _unit_has_sight(unit, actor, 65.0)
		unit.set("target_visible", seen)
		if seen:
			unit.set("last_seen_position", actor.global_position)
			unit.set("has_last_seen", true)
		elif not active:
			unit.set("has_last_seen", false)
		if active:
			nearest = minf(nearest, unit.global_position.distance_to(actor.global_position))
	var visible_to_police := stars > 0 and nearest < 65.0 and _has_sight(actor, 65.0)
	if visible_to_police:
		quiet_time = 0.0
	elif quiet_time > 18.0:
		heat = maxf(0.0, heat - delta * 0.10)
	stars = ceili(heat)
	for i in range(units.size()):
		units[i].set("pursuing", stars > 0 and i < mini(stars, units.size()))
	if stars > 0 and nearest < 6.0 and _has_sight(actor, 6.0):
		capture_time += delta
	else:
		capture_time = 0.0
	badge_panel.visible = stars > 0
	for i in range(badges.size()):
		badges[i].visible = i < stars
	if capture_time > 0.0:
		label.text = "BUSTED IN %.1f" % maxf(0.0, 5.0-capture_time)
	elif stars == 0:
		label.text = "FREE ROAM"
	elif visible_to_police:
		label.text = "POLICE PURSUIT"
	else:
		label.text = "SEARCHING - KEEP OUT OF SIGHT"
	label.modulate = Color("ffcf72") if stars > 0 else Color("e0e7ef")
	return capture_time >= 5.0

func positions() -> Array[Vector3]:
	var result: Array[Vector3] = []
	for unit in units:
		if bool(unit.get("pursuing")):
			result.append(unit.global_position)
	return result

func _has_sight(actor: Node3D, max_distance: float) -> bool:
	for unit in units:
		if bool(unit.get("pursuing")) and _unit_has_sight(unit, actor, max_distance):
			return true
	return false

func _unit_has_sight(unit: CharacterBody3D, actor: Node3D, max_distance: float) -> bool:
	if unit.global_position.distance_to(actor.global_position) >= max_distance:
		return false
	var origin := unit.global_position + Vector3.UP * 1.2
	var endpoint := actor.global_position + Vector3.UP * 0.8
	var query := PhysicsRayQueryParameters3D.create(origin, endpoint, 1 | 2 | 4 | 8, [unit.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.get("collider") == actor
