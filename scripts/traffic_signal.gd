extends Node3D
const G = preload("res://scripts/geometry.gd")
var road_width := 9.3
var phase_offset := 0.0
var elapsed := 0.0
var phase := -1
var lamps: Array[StandardMaterial3D] = []
const COLORS := [Color("e52929"), Color("ffbd22"), Color("24d76b")]

func _ready() -> void:
	add_to_group("traffic_signals")
	var metal := G.material(Color("596166"), 0.45, 0.65)
	var housing := G.material(Color("20252a"), 0.5)
	var paint := G.material(Color("eee9df"), 0.8)
	for c in COLORS:
		lamps.append(G.material(c.darkened(0.85), 0.3))
	for side in [-1.0, 1.0]:
		var s := float(side)
		var pole := Vector3(s * (road_width * 0.5 + 0.45), 0, s * 3.0)
		G.cylinder(self, pole + Vector3.UP * 1.8, 0.075, 3.6, metal, 16)
		G.box(self, pole + Vector3.UP * 3.6, Vector3(0.36, 0.94, 0.25), housing)
		for i in range(3):
			G.sphere(self, pole + Vector3(0, 3.9 - i * 0.30, s * 0.145), Vector3(0.22, 0.22, 0.07), lamps[i])
		G.box(self, Vector3(s * road_width * 0.25, 0.075, s * 3.0), Vector3(road_width * 0.5 - 0.15, 0.015, 0.30), paint)
	_update_phase()

func _physics_process(delta: float) -> void:
	elapsed += delta
	_update_phase()

func _update_phase() -> void:
	var t := fposmod(elapsed + phase_offset, 32.0)
	var next_phase := 2 if t < 19.0 else (1 if t < 22.0 else 0)
	if next_phase == phase:
		return
	phase = next_phase
	for i in range(3):
		lamps[i].albedo_color = COLORS[i] if i == phase else COLORS[i].darkened(0.85)
		lamps[i].emission_enabled = i == phase
		lamps[i].emission = COLORS[i]
		lamps[i].emission_energy_multiplier = 2.5

# Return a speed cap for approaching vehicles, not for vehicles already crossing.
func speed_cap(pos: Vector3, heading: Vector3, speed: float, grip: float) -> float:
	if phase == 2:
		return INF
	var local := to_local(pos)
	var direction := global_transform.basis.inverse() * heading
	if absf(direction.z) < 0.85 or absf(local.x) > road_width * 0.5 + 0.5:
		return INF
	# Match the painted stop line at +/-3 m, allowing for the vehicle nose.
	var gap := -signf(direction.z) * local.z - 5.5
	var approach_speed := maxf(speed, 0.0)
	var safe_grip := clampf(grip, 0.1, 1.0)
	# Wet roads and faster cars require earlier detection.
	var detection := maxf(45.0, approach_speed * 0.8 + approach_speed * approach_speed / (7.0 * safe_grip) + 5.0)
	if gap < -0.4 or gap > detection:
		return INF
	var remaining := maxf(gap, 0.0)
	# Do not demand emergency braking on amber when already too close.
	if phase == 1 and approach_speed * approach_speed > 8.0 * safe_grip * remaining:
		return INF
	return minf(sqrt(7.0 * safe_grip * remaining), remaining / 0.8)
