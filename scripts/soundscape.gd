extends Node3D

var game: Node3D
var engine: AudioStreamPlayer
var road: AudioStreamPlayer
var surf: AudioStreamPlayer
var rain: AudioStreamPlayer
var sirens: Dictionary = {}
var wind: AudioStreamPlayer
var footsteps: AudioStreamPlayer
var step_samples: Array[AudioStreamWAV] = []
var step_distance := 0.0
var last_position := Vector3.ZERO
var position_valid := false
var step_index := 0

func loop_stream(path: String) -> AudioStreamWAV:
	var source := load(path) as AudioStreamWAV
	if source == null:
		push_warning("Missing audio: " + path)
		return null
	var stream := source.duplicate() as AudioStreamWAV
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = int(stream.get_length() * stream.mix_rate)
	return stream

func layer(name: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = loop_stream("res://assets/audio/" + name + ".wav")
	p.volume_db = -80.0
	add_child(p)
	if p.stream != null:
		p.play()
	return p

func _ready() -> void:
	game = get_parent() as Node3D
	engine = layer("engine")
	road = layer("road")
	surf = layer("surf")
	rain = layer("rain")
	wind = layer("coastal_wind")
	footsteps = AudioStreamPlayer.new()
	footsteps.volume_db = -9.0
	add_child(footsteps)
	for i in range(4):
		var sample := load("res://assets/audio/step_%d.wav" % i) as AudioStreamWAV
		if sample != null:
			step_samples.append(sample)
	var wanted := game.get("wanted") as Node3D
	for unit in wanted.get("units"):
		var p := AudioStreamPlayer3D.new()
		p.stream = loop_stream("res://assets/audio/siren.wav")
		p.unit_size = 12.0
		p.max_distance = 180.0
		p.volume_db = -7.0
		unit.add_child(p)
		sirens[unit] = p

func _process(delta: float) -> void:
	var driving := bool(game.get("in_car"))
	var car := game.get("car") as CharacterBody3D
	var player := game.get("player") as CharacterBody3D
	var speed := absf(float(car.get("speed")))
	var actor_position := car.global_position if driving else player.global_position
	var coast_distance: float = game.get("city").call("coast_distance",actor_position)
	var weather := game.get("weather") as Node3D
	var rainfall := clampf(float(weather.get("rain_intensity")), 0.0, 1.0)
	var sheltered := bool(weather.get("sheltered"))
	var indoors := int(game.get("places").get("inside")) >= 0
	var blend := 1.0 - exp(-delta * 5.0)
	engine.pitch_scale = lerpf(engine.pitch_scale, 0.78 + clampf(speed / 38.0, 0.0, 1.0) * 1.8, blend)
	engine.volume_db = lerpf(engine.volume_db, -13.0 if driving else -80.0, blend)
	road.volume_db = lerpf(road.volume_db, linear_to_db(maxf(0.0001, clampf(speed / 38.0, 0.0, 1.0) * 0.35)) if driving else -80.0, blend)
	surf.volume_db = lerpf(surf.volume_db, linear_to_db(maxf(0.0001, 0.45 * exp(-maxf(coast_distance, 0.0) / 36.0) * (0.01 if indoors else 1.0))), blend)
	# Rainfall is independent of residual road wetness. Shelter and cabin attenuate it.
	var rain_gain := rainfall * 0.4 * (0.12 if indoors or sheltered else 1.0) * (0.45 if driving else 1.0)
	rain.volume_db = lerpf(rain.volume_db, linear_to_db(maxf(0.0001, rain_gain)), blend)
	var wind_gain := 0.22 * exp(-maxf(coast_distance, 0.0) / 180.0)
	wind.volume_db = lerpf(wind.volume_db, linear_to_db(maxf(0.0001, wind_gain * (0.2 if driving else 1.0))) if not indoors else -80.0, blend)
	var horizontal_delta := Vector2(actor_position.x - last_position.x, actor_position.z - last_position.z).length()
	if not step_samples.is_empty() and position_valid and not driving and player.is_on_floor() and horizontal_delta < 2.0:
		step_distance += horizontal_delta if horizontal_delta > 0.001 else 0.0
		var stride := 0.95 if Vector2(player.velocity.x, player.velocity.z).length() > 4.0 else 0.70
		if step_distance >= stride:
			step_distance = fmod(step_distance, stride)
			footsteps.stream = step_samples[step_index]
			step_index = (step_index + 1) % step_samples.size()
			footsteps.pitch_scale = randf_range(0.92, 1.08)
			footsteps.play()
	else:
		step_distance = 0.0
	last_position = actor_position
	position_valid = not driving
	for unit in sirens:
		var p := sirens[unit] as AudioStreamPlayer3D
		if bool(unit.get("pursuing")):
			if not p.playing and p.stream != null:
				p.play()
		elif p.playing:
			p.stop()
