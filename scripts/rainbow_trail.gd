extends Node2D

@export var point_lifetime: float = 2.0
@export var min_point_distance: float = 3.0
@export var line_width: float = 8.0
@export var glow_width: float = 18.0
@export var hue_speed: float = 0.5

const BACKGROUND_COLOR := Color(0.08, 0.08, 0.12)

var _positions: PackedVector2Array = PackedVector2Array()
var _birth_times: PackedFloat32Array = PackedFloat32Array()


func _process(_delta: float) -> void:
	var now: float = Time.get_ticks_msec() * 0.001
	var mouse := get_viewport().get_mouse_position()

	if _positions.is_empty() or _positions[-1].distance_to(mouse) >= min_point_distance:
		_positions.append(mouse)
		_birth_times.append(now)

	while not _birth_times.is_empty() and now - _birth_times[0] >= point_lifetime:
		_birth_times.remove_at(0)
		_positions.remove_at(0)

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

	for i in count:
		var t: float = float(i) / float(last_index)
		var hue: float = fmod(time_hue + t * 0.8, 1.0)
		var age: float = now - _birth_times[i]
		var alpha: float = clampf(1.0 - age / point_lifetime, 0.0, 1.0)
		colors[i] = Color.from_hsv(hue, 1.0, 1.0, alpha)

	return colors


func _build_glow_colors(colors: PackedColorArray) -> PackedColorArray:
	var glow_colors := PackedColorArray()
	glow_colors.resize(colors.size())

	for i in colors.size():
		var color := colors[i]
		glow_colors[i] = Color(color.r, color.g, color.b, color.a * 0.4)

	return glow_colors
