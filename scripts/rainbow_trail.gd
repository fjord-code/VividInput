extends Node2D

enum TrailState { TRAILING, FADING }

@export var max_points: int = 64
@export var stop_delay: float = 0.3
@export var fading_lifetime: float = 0.5
@export var movement_threshold: float = 1.0
@export var min_point_distance: float = 3.0
@export var line_width: float = 8.0
@export var glow_width: float = 18.0
@export var hue_speed: float = 0.5

const BACKGROUND_COLOR := Color(0.08, 0.08, 0.12)

var _positions: PackedVector2Array = PackedVector2Array()
var _birth_times: PackedFloat32Array = PackedFloat32Array()
var _last_mouse: Vector2 = Vector2.ZERO
var _last_move_time: float = 0.0
var _fade_start_time: float = 0.0
var _fade_point_count: int = 0
var _state: TrailState = TrailState.TRAILING


func _ready() -> void:
	_last_mouse = get_viewport().get_mouse_position()
	_last_move_time = Time.get_ticks_msec() * 0.001


func _process(_delta: float) -> void:
	var now: float = Time.get_ticks_msec() * 0.001
	var mouse := get_viewport().get_mouse_position()

	var movement_sq: float = _last_mouse.distance_squared_to(mouse)
	var threshold_sq: float = movement_threshold * movement_threshold

	if movement_sq >= threshold_sq:
		_last_move_time = now

	var next_state := TrailState.FADING if now - _last_move_time >= stop_delay else TrailState.TRAILING
	if next_state == TrailState.FADING and _state == TrailState.TRAILING:
		_fade_start_time = now
		_fade_point_count = _positions.size()
	_state = next_state

	_last_mouse = mouse

	if _positions.is_empty() or _positions[-1].distance_to(mouse) >= min_point_distance:
		_positions.append(mouse)
		_birth_times.append(now)

	if _state == TrailState.TRAILING:
		while _positions.size() > max_points:
			_birth_times.remove_at(0)
			_positions.remove_at(0)
	else:
		if now - _fade_start_time >= fading_lifetime:
			_birth_times.clear()
			_positions.clear()

	queue_redraw()


func _draw() -> void:
	var viewport_size := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, viewport_size), BACKGROUND_COLOR)

	if _positions.size() < 2:
		return

	var now: float = Time.get_ticks_msec() * 0.001
	var colors := _build_colors(now)
	var glow_colors := _build_glow_colors(colors)

	draw_polyline_colors(_positions, glow_colors, glow_width, true)
	draw_polyline_colors(_positions, colors, line_width, true)


func _build_colors(now: float) -> PackedColorArray:
	var count: int = _positions.size()
	var colors := PackedColorArray()
	colors.resize(count)

	var time_hue: float = fmod(now * hue_speed, 1.0)
	var last_index: int = maxi(count - 1, 1)
	var fade_age: float = 0.0
	var step: float = 1.0
	if _state == TrailState.FADING:
		fade_age = now - _fade_start_time
		step = fading_lifetime / float(maxi(_fade_point_count, 1))

	for i in count:
		var t: float = float(i) / float(last_index)
		var hue: float = fmod(time_hue + t * 0.8, 1.0)
		var alpha: float = 1.0
		if _state == TrailState.FADING:
			var point_fade_age: float = fade_age - float(i) * step
			alpha = clampf(1.0 - point_fade_age / step, 0.0, 1.0)
		colors[i] = Color.from_hsv(hue, 1.0, 1.0, alpha)

	return colors


func _build_glow_colors(colors: PackedColorArray) -> PackedColorArray:
	var glow_colors := PackedColorArray()
	glow_colors.resize(colors.size())

	for i in colors.size():
		var color := colors[i]
		glow_colors[i] = Color(color.r, color.g, color.b, color.a * 0.4)

	return glow_colors
