## Draws a mouse-following rainbow polyline with glow and fade-out on idle.
extends Node2D

enum TrailState {
	TRAILING, ## Mouse is moving; trail grows and old points are trimmed.
	FADING,   ## Idle; frozen snapshots fade in _fade_layers until lifetime elapses.
}

## Maximum number of trail points kept while the mouse is moving.
@export var max_points: int = 64
## Seconds of mouse idle time before the fade sequence begins.
@export var stop_delay: float = 0.3
## Duration of the fade-out; trail is cleared when this elapses.
@export var fading_lifetime: float = 0.5
## Minimum pixel movement per frame to count as "moving".
@export var movement_threshold: float = 1.0
## Minimum distance from the last stored point before a new vertex is added.
@export var min_point_distance: float = 3.0
## Width of the core trail stroke.
@export var line_width: float = 8.0
## Width of the outer glow stroke (drawn beneath the core).
@export var glow_width: float = 18.0
## Speed of the animated rainbow hue shift (cycles per second).
@export var hue_speed: float = 0.5

var _positions: PackedVector2Array = PackedVector2Array()
var _birth_times: PackedFloat32Array = PackedFloat32Array()
var _fade_layers: Array[Dictionary] = []
var _last_mouse: Vector2 = Vector2.ZERO
var _last_move_time: float = 0.0
var _state: TrailState = TrailState.TRAILING


func _ready() -> void:
	_last_mouse = get_viewport().get_mouse_position()
	_last_move_time = Time.get_ticks_msec() * 0.001


func _process(_delta: float) -> void:
	var now: float = Time.get_ticks_msec() * 0.001
	var mouse := get_viewport().get_mouse_position()

	var movement_sq: float = _last_mouse.distance_squared_to(mouse)
	var threshold_sq: float = movement_threshold * movement_threshold
	var is_moving: bool = movement_sq >= threshold_sq

	if is_moving:
		_last_move_time = now

	if _state == TrailState.FADING and is_moving:
		_state = TrailState.TRAILING
	elif _state == TrailState.TRAILING \
			and now - _last_move_time >= stop_delay \
			and _positions.size() >= 2:
		_enter_fade(now)

	_last_mouse = mouse

	if _state == TrailState.TRAILING:
		# Skip vertices that are too close together to avoid redundant density.
		if _positions.is_empty() or _positions[-1].distance_to(mouse) >= min_point_distance:
			_positions.append(mouse)
			_birth_times.append(now)

		while _positions.size() > max_points:
			_birth_times.remove_at(0)
			_positions.remove_at(0)

	_prune_fade_layers(now)

	queue_redraw()


func _enter_fade(now: float) -> void:
	_fade_layers.append({
		"positions": _positions.duplicate(),
		"start_time": now,
		"point_count": _positions.size(),
	})
	_positions.clear()
	_birth_times.clear()
	_state = TrailState.FADING


func _prune_fade_layers(now: float) -> void:
	var i: int = 0
	while i < _fade_layers.size():
		if now - _fade_layers[i]["start_time"] >= fading_lifetime:
			_fade_layers.remove_at(i)
		else:
			i += 1

	if _fade_layers.is_empty() and _state == TrailState.FADING:
		_last_move_time = now
		_state = TrailState.TRAILING


func _draw() -> void:
	var now: float = Time.get_ticks_msec() * 0.001

	for layer in _fade_layers:
		var positions: PackedVector2Array = layer["positions"]
		if positions.size() < 2:
			continue
		var colors := _build_fade_colors(positions, layer, now)
		var glow_colors := _build_glow_colors(colors)
		draw_polyline_colors(positions, glow_colors, glow_width, true)
		draw_polyline_colors(positions, colors, line_width, true)

	if _positions.size() >= 2:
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

	for i in count:
		var t: float = float(i) / float(last_index)
		var hue: float = fmod(time_hue + t * 0.8, 1.0)
		colors[i] = Color.from_hsv(hue, 1.0, 1.0, 1.0)

	return colors


func _build_fade_colors(positions: PackedVector2Array, layer: Dictionary, now: float) -> PackedColorArray:
	var count: int = positions.size()
	var colors := PackedColorArray()
	colors.resize(count)

	var time_hue: float = fmod(now * hue_speed, 1.0)
	var last_index: int = maxi(count - 1, 1)
	var fade_age: float = now - layer["start_time"]
	var point_count: int = layer["point_count"]
	var step: float = fading_lifetime / float(maxi(point_count, 1))

	for i in count:
		var t: float = float(i) / float(last_index)
		var hue: float = fmod(time_hue + t * 0.8, 1.0)
		# Head fades first; each successive index lingers longer.
		var point_fade_age: float = fade_age - float(i) * step
		var alpha: float = clampf(1.0 - point_fade_age / step, 0.0, 1.0)
		colors[i] = Color.from_hsv(hue, 1.0, 1.0, alpha)

	return colors


func _build_glow_colors(colors: PackedColorArray) -> PackedColorArray:
	var glow_colors := PackedColorArray()
	glow_colors.resize(colors.size())

	for i in colors.size():
		var color := colors[i]
		glow_colors[i] = Color(color.r, color.g, color.b, color.a * 0.4)

	return glow_colors
