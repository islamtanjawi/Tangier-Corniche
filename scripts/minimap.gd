extends Control

var player_position := Vector3.ZERO
var car_position := Vector3.ZERO
var heading := 0.0
var in_car := false
var mission_position := Vector3.INF
var traffic_positions: Array[Vector3] = []
var police_positions: Array[Vector3] = []

func _process(_delta: float) -> void:
	queue_redraw()

var bounds: Array
var places: Array
var parking: Array
var modeled_parking_id := ""
const MAP = preload("res://assets/geography/minimap.png")
var local_view := true
const MAP_RECT := Rect2(10,10,220,175)
var view_uv := Rect2(0,0,1,1)
func toggle_view() -> void:
	local_view = not local_view
	queue_redraw()
func world_uv(p: Vector3) -> Vector2:
	return Vector2((p.x-float(bounds[0]))/(float(bounds[2])-float(bounds[0])),(p.z-float(bounds[1]))/(float(bounds[3])-float(bounds[1])))
func map_pos(p: Vector3) -> Vector2:
	return MAP_RECT.position + (world_uv(p)-view_uv.position)/view_uv.size*MAP_RECT.size
func on_map(p: Vector3) -> bool:
	return p.is_finite() and view_uv.has_point(world_uv(p))
func _draw() -> void:
	if bounds.size() != 4:
		return
	view_uv = Rect2(0,0,1,1)
	if local_view and player_position.is_finite():
		var span := Vector2(0.25,0.25)
		var center := world_uv(player_position)
		var corner := (center-span*0.5).clamp(Vector2.ZERO,Vector2.ONE-span)
		view_uv = Rect2(corner,span)
	var texture_size := MAP.get_size()
	draw_rect(MAP_RECT,Color("26333c"))
	draw_texture_rect_region(MAP,MAP_RECT,Rect2(view_uv.position*texture_size,view_uv.size*texture_size))
	for p in traffic_positions:
		if on_map(p):
			draw_circle(map_pos(p),1.8,Color("bce8f2"))
	for p in police_positions:
		if on_map(p):
			draw_circle(map_pos(p),3.5,Color("408aff"))
	for p in places:
		var pos := Vector3(float(p[0]),0,float(p[1]))
		if on_map(pos):
			draw_circle(map_pos(pos),3.0,Color("ffcc80"))
	for entry in parking:
		var pos := Vector3(float(entry["x"]),0,float(entry["z"]))
		if not on_map(pos):
			continue
		var pt := map_pos(pos)
		var modeled := str(entry.get("id","")) == modeled_parking_id
		draw_circle(pt,4.5 if modeled else 3.0,Color("2769c4") if modeled else Color("626d78"))
		draw_string(ThemeDB.fallback_font,pt+Vector2(-2,2),"P",HORIZONTAL_ALIGNMENT_LEFT,-1,7,Color.WHITE)
	if not in_car and on_map(car_position):
		draw_circle(map_pos(car_position),3.0,Color("f6be62"))
	if on_map(mission_position):
		draw_circle(map_pos(mission_position),5.0,Color("ffd35b"))
	if on_map(player_position):
		var center := map_pos(player_position)
		var forward := Vector2(-sin(heading),-cos(heading))
		var side := Vector2(-forward.y,forward.x)
		draw_circle(center,6.0,Color("26333c"))
		draw_colored_polygon(PackedVector2Array([center+forward*7.0,center-forward*4.0+side*4.0,center-forward*2.0,center-forward*4.0-side*4.0]),Color.WHITE)
	draw_string(ThemeDB.fallback_font,Vector2(14,23),"N ↑  |  F4: " + ("LOCAL" if local_view else "CITY"),HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color.WHITE)
	draw_string(ThemeDB.fallback_font,Vector2(10,214),"Blue P: modeled / Gray P: mapped",HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color.WHITE)
	draw_string(ThemeDB.fallback_font,Vector2(10,201),"© OpenStreetMap contributors / ODbL",HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color.WHITE)
