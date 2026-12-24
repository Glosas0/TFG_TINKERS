
extends Camera2D

@export var camera_speed: float = 500.0
@export var zoom_step: float = 0.1
@export var min_zoom: float = 0.3
@export var max_zoom: float = 3.0

func _process(delta: float) -> void:
	var movement := Vector2.ZERO

	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		movement.x -= 1
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		movement.x += 1
	if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W):
		movement.y -= 1
	if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S):
		movement.y += 1

	if movement != Vector2.ZERO:
		global_position += movement.normalized() * camera_speed * delta

	if Input.is_key_pressed(KEY_Q):
		zoom = (zoom - Vector2.ONE * zoom_step).clamp(
			Vector2.ONE * min_zoom,
			Vector2.ONE * max_zoom
		)

	if Input.is_key_pressed(KEY_E):
		zoom = (zoom + Vector2.ONE * zoom_step).clamp(
			Vector2.ONE * min_zoom,
			Vector2.ONE * max_zoom
		)
