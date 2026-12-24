
extends Node2D

const TILE_SIZE = 48
const ARROW_TRAIL_DURATION := 1
const TRAIL_INTERVAL := 1
const TRAIL_SPACING := 12.0

var arrow_texture: Texture2D = preload("res://Assets/Ninja Adventure - Asset Pack/Ui/Arrow.png")
var show_indicator: bool = false

var arrow_trails: Array[Dictionary] = []
var trail_timer: float = 0.0
var arrow_offset_active: bool = false
var arrow_animation_step: int = 0
var arrow_animation_timer: float = 0.0
const ARROW_ANIMATION_INTERVAL := 0.10

@onready var fog_of_war = get_node_or_null("../../FogOfWar")


func _ready() -> void:
	position = Vector2.ZERO

	var player = get_parent()

	if player.has_signal("player_moved"):
		player.connect("player_moved", Callable(self, "queue_redraw"))

	if player.has_signal("player_action_completed"):
		player.connect("player_action_completed", Callable(self, "queue_redraw"))
		


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_G:
			show_indicator = !show_indicator

			var player = get_parent()

			if show_indicator:
				player.update_animation(player.facing_direction)
				trail_timer = 0.0
				arrow_trails.clear()

			queue_redraw()


func _process(delta: float) -> void:
	if not show_indicator:
		return

	var player = get_parent()
	if player == null:
		return

	var facing_dir = player.get("facing_direction")

	if facing_dir != null and facing_dir != Vector2.ZERO:
		var grid_x = floor(player.global_position.x / TILE_SIZE)
		var grid_y = floor(player.global_position.y / TILE_SIZE)

		var player_center = Vector2(
			grid_x * TILE_SIZE + TILE_SIZE / 2.0,
			grid_y * TILE_SIZE + TILE_SIZE / 2.0
		)

		var dir_norm = facing_dir.normalized()
		var arrow_position = player_center + dir_norm * (TILE_SIZE / 2.0 + 8)
		var arrow_angle = dir_norm.angle() - PI / 2.0
		
		# Alternar entre la posición real y la desplazada.
		arrow_animation_timer += delta

		if arrow_animation_timer >= ARROW_ANIMATION_INTERVAL:
			arrow_animation_timer = 0.0
			arrow_animation_step = (arrow_animation_step + 1) % 3

		# Generar imágenes consecutivas que avanzan.
		trail_timer += delta

		if trail_timer >= TRAIL_INTERVAL:
			trail_timer = 0.0

			for i in range(1):
				arrow_trails.append({
					"position": arrow_position - dir_norm * (i * TRAIL_SPACING),
					"angle": arrow_angle,
					"age": 0.0
				})

	# Desvanecer las imágenes residuales.
	for i in range(arrow_trails.size() - 1, -1, -1):
		arrow_trails[i]["age"] += delta

		if arrow_trails[i]["age"] >= ARROW_TRAIL_DURATION:
			arrow_trails.remove_at(i)

	queue_redraw()


func _draw() -> void:
	if not show_indicator:
		return

	var player = get_parent()
	if player == null:
		return

	var facing_dir = player.get("facing_direction")
	if facing_dir == null or facing_dir == Vector2.ZERO:
		return

	# --- CENTRO DE LA CASILLA ---
	var player_global_pos = player.global_position
	var grid_x = floor(player_global_pos.x / TILE_SIZE)
	var grid_y = floor(player_global_pos.y / TILE_SIZE)

	var player_tile_center_global = Vector2(
		grid_x * TILE_SIZE + TILE_SIZE / 2,
		grid_y * TILE_SIZE + TILE_SIZE / 2
	)

	var player_tile_center_local = to_local(player_tile_center_global)

	# --- EFECTO DE ECO ---
	var time = Time.get_ticks_msec() / 6000.0
	var pulse = 0.8 + 0.1 * sin(time * 8.0)
	var glow_color = Color(2, 0.7, 0.1, pulse)

	var half_tile = TILE_SIZE / 2.0
	var border_fix := 5

	# --- CASILLA DEL JUGADOR ---
	var player_tile_rect = Rect2(
		player_tile_center_local.x - half_tile + border_fix,
		player_tile_center_local.y - half_tile + border_fix,
		TILE_SIZE - border_fix * 2,
		TILE_SIZE - border_fix * 2
	)

	draw_pixel_rect(player_tile_rect, glow_color, 2.0)

	# --- TRAYECTORIA ---
	var grid_dir = Vector2(
		sign(facing_dir.x),
		sign(facing_dir.y)
	)

	var max_distance = 10

	for i in range(1, max_distance + 1):
		var tile_offset = grid_dir * i

		var target_cell = Vector2i(
			grid_x + int(tile_offset.x),
			grid_y + int(tile_offset.y)
		)

		if fog_of_war != null and not fog_of_war.visible_now.has(target_cell):
			continue

		var trail_offset_global = Vector2(
			tile_offset.x * TILE_SIZE,
			tile_offset.y * TILE_SIZE
		)

		var trail_tile_center_global = player_tile_center_global + trail_offset_global
		var trail_tile_center_local = to_local(trail_tile_center_global)

		var trail_pulse = pulse * (1.0 - float(i) / max_distance)
		var trail_color = Color(0.4, 0.8, 1.0, trail_pulse)

		var trail_tile_rect = Rect2(
			trail_tile_center_local.x - half_tile + border_fix,
			trail_tile_center_local.y - half_tile + border_fix,
			TILE_SIZE - border_fix * 2,
			TILE_SIZE - border_fix * 2
		)

		draw_pixel_rect(trail_tile_rect, trail_color, 2.0)

	# --- TAMAÑO DE LA FLECHA ---
	var arrow_size = Vector2(24, 24)
	
	var dir_norm = facing_dir.normalized()
	var arrow_angle = dir_norm.angle() - PI / 2.0

	# --- ESTELA EN SENTIDO INVERSO ---
	var trail_position = player_tile_center_local + dir_norm * (half_tile + 12)
	trail_position += dir_norm * ((2 - arrow_animation_step) * 6.0)

	if arrow_offset_active:
		trail_position -= dir_norm * 6.0
	else:
		trail_position += dir_norm * 6.0

	var trail_color = Color(0.5, 0.8, 1.0, 0.55)

	draw_set_transform(
		trail_position,
		arrow_angle,
		Vector2.ONE
	)

	draw_texture_rect(
		arrow_texture,
		Rect2(-arrow_size / 2.0, arrow_size),
		false,
		trail_color
	)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# --- FLECHA PRINCIPAL ---


	var arrow_position = player_tile_center_local + dir_norm * (half_tile + 12)
	arrow_position += dir_norm * (arrow_animation_step * 6.0)

	if arrow_offset_active:
		arrow_position += dir_norm * 6.0

	draw_set_transform(arrow_position, arrow_angle, Vector2.ONE)

	draw_texture_rect(
		arrow_texture,
		Rect2(-arrow_size / 2.0, arrow_size),
		false
	)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func draw_pixel_rect(rect: Rect2, color: Color, line_width: float = 2.0) -> void:
	var cut := 1.0
	var p := rect.position
	var s := rect.size

	draw_line(
		p + Vector2(cut, 0),
		p + Vector2(s.x - cut, 0),
		color, line_width
	)

	draw_line(
		p + Vector2(cut, s.y),
		p + Vector2(s.x - cut, s.y),
		color, line_width
	)

	draw_line(
		p + Vector2(0, cut),
		p + Vector2(0, s.y - cut),
		color, line_width
	)

	draw_line(
		p + Vector2(s.x, cut),
		p + Vector2(s.x, s.y - cut),
		color, line_width
	)
