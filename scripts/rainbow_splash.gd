## Spawns expanding rainbow shockwave rings at the cursor on keyboard or mouse input.
extends Node2D

const SEGMENTS: int = 64

## Final ring expansion radius at the end of the splash lifetime.
@export var max_radius: float = 120.0
## Duration before a splash is removed from the pool.
@export var lifetime: float = 0.6
## Maximum number of concurrent splashes; oldest is evicted on overflow.
@export var pool_size: int = 16
## Speed of the animated rainbow hue shift over each splash's lifetime.
@export var hue_speed: float = 1.0
## Angular frequency of the wavy ring edge.
@export var wave_count: float = 8.0
## Maximum wave displacement; scaled down as the splash expands.
@export var wave_amplitude: float = 12.0
## Number of concentric rings drawn per splash.
@export var ring_count: int = 3
## Core stroke width; the glow layer uses 2.2× this value.
@export var ring_thickness: float = 8.0

## Active splash pool entries: { position, age, hue_offset }.
var _active: Array[Dictionary] = []


func _input(event: InputEvent) -> void:
	var should_spawn := false

	# Keys spawn on press (ignore echo); any mouse button press also spawns.
	if event is InputEventKey:
		var key_event := event as InputEventKey
		should_spawn = key_event.pressed and not key_event.echo
	elif event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		should_spawn = mouse_event.pressed

	if should_spawn:
		_spawn_splash(get_viewport().get_mouse_position())


func _process(delta: float) -> void:
	if _active.is_empty():
		return

	var i: int = 0
	while i < _active.size():
		_active[i]["age"] += delta
		if _active[i]["age"] >= lifetime:
			_active.remove_at(i)
		else:
			i += 1

	queue_redraw()


func _spawn_splash(at_position: Vector2) -> void:
	# Drop the oldest splash when the pool is full.
	if _active.size() >= pool_size:
		_active.remove_at(0)

	_active.append({
		"position": at_position,
		"age": 0.0,
		"hue_offset": randf(),
	})


func _draw() -> void:
	for splash in _active:
		_draw_splash(splash)


func _draw_splash(splash: Dictionary) -> void:
	var center: Vector2 = splash["position"]
	var progress: float = splash["age"] / lifetime
	var hue_offset: float = splash["hue_offset"]
	# Alpha stays opaque until 60% of lifetime, then fades over the final 40%.
	var fade: float = clampf(1.0 - (progress - 0.6) / 0.4, 0.0, 1.0)

	for ring_i in ring_count:
		var ring_t: float = float(ring_i) / float(maxi(ring_count - 1, 1))
		var points := _build_ring_points(center, progress, ring_i)
		var colors := _build_ring_colors(progress, hue_offset, ring_t, fade)
		var glow_colors := _build_glow_colors(colors)

		draw_polyline_colors(points, glow_colors, ring_thickness * 2.2, true)
		draw_polyline_colors(points, colors, ring_thickness, true)

	# Brief bright flash at the center during the first quarter of the lifetime.
	if progress < 0.25:
		var core_radius: float = max_radius * 0.15 * (1.0 - progress / 0.25)
		var core_hue: float = fmod(hue_offset + progress * hue_speed * 0.2, 1.0)
		draw_circle(center, core_radius, Color.from_hsv(core_hue, 1.0, 1.0, fade * 0.9))


func _build_ring_points(center: Vector2, progress: float, ring_i: int) -> PackedVector2Array:
	var ring_t: float = float(ring_i) / float(maxi(ring_count - 1, 1))
	var points := PackedVector2Array()
	points.resize(SEGMENTS + 1)

	for s in SEGMENTS + 1:
		var angle: float = TAU * float(s % SEGMENTS) / float(SEGMENTS)
		var wave: float = sin(angle * wave_count + progress * TAU) * wave_amplitude * (1.0 - progress)
		var radius: float = progress * max_radius + ring_t * ring_thickness * 2.0 + wave
		points[s] = center + Vector2(cos(angle), sin(angle)) * radius

	return points


func _build_ring_colors(
	progress: float,
	hue_offset: float,
	ring_t: float,
	fade: float
) -> PackedColorArray:
	var colors := PackedColorArray()
	colors.resize(SEGMENTS + 1)

	var ring_fade: float = fade * (1.0 - ring_t * 0.3)

	for s in SEGMENTS + 1:
		var angle: float = TAU * float(s % SEGMENTS) / float(SEGMENTS)
		var hue: float = fmod(hue_offset + angle / TAU + ring_t * 0.3 + progress * hue_speed, 1.0)
		colors[s] = Color.from_hsv(hue, 1.0, 1.0, ring_fade * 0.85)

	return colors


func _build_glow_colors(colors: PackedColorArray) -> PackedColorArray:
	var glow_colors := PackedColorArray()
	glow_colors.resize(colors.size())

	for i in colors.size():
		var color := colors[i]
		glow_colors[i] = Color(color.r, color.g, color.b, color.a * 0.4)

	return glow_colors
