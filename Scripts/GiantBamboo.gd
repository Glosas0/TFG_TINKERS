
extends "res://Scripts/enemy.gd"

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D

@onready var peak_music: AudioStreamPlayer = get_tree().current_scene.get_node_or_null("PeakMusic")
@onready var boss_music: AudioStreamPlayer = get_tree().current_scene.get_node_or_null("BossMusic")

const MUSIC_START_DISTANCE: float = 4.0 * TILE_SIZE
const MUSIC_FADE_DURATION: float = 1.5

var boss_music_started: bool = false
var music_fade_tween: Tween

const BOSS_MAX_HEALTH: int = 64
const BOSS_DAMAGE: int = 4
const CHARGE_DAMAGE: int = 8
const EXPERIENCE_REWARD: int = 0
const HIT_CHANCE: float = 0.87
const BOSS_FOOTPRINT_RADIUS: int = 1
const EXPLOSION_SCENE: PackedScene = preload(
	"res://Scenes/BambooExplosion.tscn"
)

const EXPLOSION_DELAY: float = 0.07

var is_receiving_damage: bool = false
var charge_prepared: bool = false
var attacks_before_charge: int = 2

var original_material: Material
var movement_tween: Tween



func _ready() -> void:
	super._ready()
	
	add_to_group("Enemy")

	enemy_display_name = "Giant Bamboo"

	max_health = BOSS_MAX_HEALTH
	health = BOSS_MAX_HEALTH
	damage = BOSS_DAMAGE

	animated_sprite.play("idle")

	animated_sprite.z_as_relative = false
	animated_sprite.z_index = 1

	original_material = animated_sprite.material

	print("================================")
	print("GIANT BAMBOO - JEFE DE LA CIMA")
	print("Vida: ", health, "/", max_health)
	print("Daño normal: ", damage)
	print("Daño cargado: ", CHARGE_DAMAGE)
	print("Experiencia: ", EXPERIENCE_REWARD)
	print("================================")


# ==================================================
# SISTEMA DE TURNOS
# ==================================================

func process_turn_movement() -> bool:
	if is_dead or is_receiving_damage:
		return false
	
	check_boss_music()

	if movement_tween != null and movement_tween.is_running():
		return false

	if player == null or not is_instance_valid(player):
		return false

	if is_hooked:
		return false

	var distance_tiles: int = int(round(
		global_position.distance_to(player.global_position) / TILE_SIZE
	))

	if distance_tiles <= DETECTION_RANGE_TILES:
		has_detected_player = true

	# Comprobar si había preparado una carga.
	if charge_prepared:
		if can_attack_player():
			return true

		# Mila ha escapado: cancelar la carga.
		charge_prepared = false
		animated_sprite.play("idle")

	# Si Mila está al alcance, decidir el ataque.
	if can_attack_player():
		if attacks_before_charge <= 0:
			prepare_charge()
			return false

		return true

	# Perseguir a Mila.
	if has_detected_player:
		chase_player()
		return false

	# Movimiento aleatorio mientras no detecta a Mila.
	if randf() < 0.5:
		return false

	try_move(get_random_direction())
	return false


# ==================================================
# DETECCIÓN DE ATAQUE SEGÚN EL FOOTPRINT 3x3
# ==================================================

func can_attack_player() -> bool:
	if player == null or not is_instance_valid(player):
		return false

	var ground: TileMapLayer = get_tree().current_scene.get_node_or_null("Ground") as TileMapLayer

	if ground == null:
		return false

	var boss_cell: Vector2i = ground.local_to_map(
		ground.to_local(global_position)
	)

	var player_cell: Vector2i = ground.local_to_map(
		ground.to_local(player.global_position)
	)

	var dx: int = abs(player_cell.x - boss_cell.x)
	var dy: int = abs(player_cell.y - boss_cell.y)

	# Mila debe estar justo fuera de uno de los bordes
	# del cuerpo de 3x3 casillas del jefe.
	return maxi(dx, dy) == BOSS_FOOTPRINT_RADIUS + 1


func execute_turn_attack() -> void:
	if is_dead:
		return

	# Esperar a que termine el desplazamiento del jefe.
	# Así no ataca mientras todavía está caminando.
	if movement_tween != null and movement_tween.is_running():
		await movement_tween.finished

	if is_dead:
		return

	if player == null or not is_instance_valid(player):
		charge_prepared = false
		return

	if not can_attack_player():
		charge_prepared = false
		animated_sprite.play("idle")
		return

	if charge_prepared:
		await execute_charge_attack()
	else:
		await execute_normal_attack()


# ==================================================
# PREPARACIÓN DE LA CARGA
# ==================================================

func prepare_charge() -> void:
	charge_prepared = true

	animated_sprite.play("charge")

	print("¡Giant Bamboo está preparando una carga!")

	DialogueManager.show_notification(
		"[color=#ff6464][b]¡Giant Bamboo prepara un ataque devastador![/b][/color]",
		2.0,
		false
	)


# ==================================================
# ATAQUE NORMAL
# ==================================================


func execute_normal_attack() -> void:
	if not can_attack_player():
		return

	animated_sprite.play("attack")

	# Impulso visual hacia Mila.
	var original_position: Vector2 = animated_sprite.position
	var direction: Vector2 = (
		player.global_position - global_position
	).normalized()

	var attack_tween := create_tween()
	attack_tween.tween_property(
		animated_sprite,
		"position",
		original_position + direction * 7.0,
		0.50
	)
	attack_tween.tween_property(
		animated_sprite,
		"position",
		original_position,
		0.25
	)

	await animated_sprite.animation_finished

	if is_dead or not is_instance_valid(player):
		if attack_tween.is_running():
			await attack_tween.finished
		return

	if not can_attack_player():
		animated_sprite.play("idle")
		if attack_tween.is_running():
			await attack_tween.finished
		animated_sprite.position = original_position
		return

	if randf() < HIT_CHANCE:
		attack_sound.play()

		print("Giant Bamboo inflige ", damage, " de daño.")

		await player.take_damage(
			damage,
			enemy_display_name
		)
	else:
		miss_sound.play()

		DialogueManager.show_notification(
			"[color=#e69b45][b]Giant Bamboo[/b][/color] ha fallado su ataque contra [color=#f2d75c][b]Mila[/b][/color].",
			1.0,
			false
		)

	if attack_tween.is_running():
		await attack_tween.finished

	animated_sprite.position = original_position

	attacks_before_charge -= 1

	if is_instance_valid(animated_sprite) and not is_dead:
		animated_sprite.play("idle")

# ==================================================
# ATAQUE CARGADO
# ==================================================

func execute_charge_attack() -> void:
	charge_prepared = false

	animated_sprite.play("attack")

	await animated_sprite.animation_finished

	if is_dead or not is_instance_valid(player):
		return



	# Crear la onda expansiva.
	await create_charge_explosions()

	if is_dead or not is_instance_valid(player):
		return

	if randf() < HIT_CHANCE:
		attack_sound.play()

		print("¡Giant Bamboo ejecuta su carga! Daño: ", CHARGE_DAMAGE)

		await player.take_damage(
			CHARGE_DAMAGE,
			enemy_display_name
		)
	else:
		miss_sound.play()

		DialogueManager.show_notification(
			"[color=#e69b45][b]Giant Bamboo[/b][/color] ha fallado su ataque cargado.",
			1.5,
			false
		)

	attacks_before_charge = 2

	if is_instance_valid(animated_sprite) and not is_dead:
		animated_sprite.play("idle")


# ==================================================
# ONDA EXPANSIVA DEL ATAQUE CARGADO
# ==================================================

func create_charge_explosions() -> void:
	var ground: TileMapLayer = get_tree().current_scene.get_node_or_null("Ground") as TileMapLayer

	if ground == null:
		return

	var center_cell: Vector2i = ground.local_to_map(
		ground.to_local(global_position)
	)

	# Tres fases: interior, laterales y esquinas exteriores.
	var explosion_phases: Array = [
		[
			Vector2i(-2, -2),
			Vector2i(2, -2),
			Vector2i(-2, 2),
			Vector2i(2, 2)
		],
		[
			Vector2i(0, -2),
			Vector2i(-2, 0),
			Vector2i(2, 0),
			Vector2i(0, 2),
			Vector2i(-2, -1),
			Vector2i(2, -1),
			Vector2i(-2, 1),
			Vector2i(2, 1)
		],
		[
			Vector2i(-1, -2),
			Vector2i(1, -2),
			Vector2i(-1, 2),
			Vector2i(1, 2)
		]
	]

	for phase in explosion_phases:
		for offset in phase:
			var cell: Vector2i = center_cell + offset

			var world_position: Vector2 = ground.to_global(
				ground.map_to_local(cell)
			)

			var explosion = EXPLOSION_SCENE.instantiate()
			get_tree().current_scene.add_child(explosion)

			explosion.global_position = world_position

		await get_tree().create_timer(EXPLOSION_DELAY).timeout

# ==================================================
# MOVIMIENTO
# ==================================================

func chase_player() -> void:
	if player == null or not is_instance_valid(player):
		return

	var difference: Vector2 = player.global_position - global_position
	var direction: Vector2 = Vector2.ZERO

	# Elegir primero el eje con mayor distancia.
	if abs(difference.x) > abs(difference.y):
		direction.x = sign(difference.x)
	else:
		direction.y = sign(difference.y)

	# Intentar avanzar por el eje principal.
	if try_move(direction):
		return

	# Si está bloqueado, probar el eje alternativo.
	var alternative_direction: Vector2 = Vector2.ZERO

	if direction.x != 0:
		alternative_direction.y = sign(difference.y)
	else:
		alternative_direction.x = sign(difference.x)

	if alternative_direction != Vector2.ZERO:
		try_move(alternative_direction)


func try_move(direction: Vector2) -> bool:
	if direction == Vector2.ZERO:
		return false

	if is_dead or is_receiving_damage:
		return false

	if movement_tween != null and movement_tween.is_running():
		return false

	var target_position: Vector2 = (
		global_position + direction.normalized() * TILE_SIZE
	)

	print("GIANT BAMBOO intenta moverse hacia: ", direction)
	print("Posición actual: ", global_position)
	print("Posición objetivo: ", target_position)

	if not can_occupy_position(target_position):
		print("MOVIMIENTO BLOQUEADO por can_occupy_position()")
		return false

	print("MOVIMIENTO PERMITIDO")

	# Reproducir la animación mientras se desplaza.
	animated_sprite.play("walk")

	movement_tween = create_tween()

	movement_tween.tween_property(
		self,
		"global_position",
		target_position,
		1
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	movement_tween.finished.connect(_finish_movement_animation)

	return true


func _finish_movement_animation() -> void:
	movement_tween = null

	if is_instance_valid(animated_sprite) and not is_dead:
		animated_sprite.play("idle")


# El jefe no consume monedas, hierbas ni llaves.
func consume_items_on_tile() -> void:
	pass


# ==================================================
# RECIBIR DAÑO
# ==================================================

func take_damage(amount: int) -> void:
	if is_dead or is_receiving_damage:
		return

	var actual_damage: int = min(amount, health)

	health -= actual_damage

	Global.register_damage_dealt(actual_damage)

	print(
		"Giant Bamboo recibe ",
		actual_damage,
		" de daño. Vida: ",
		health,
		"/",
		max_health
	)

	DialogueManager.show_notification(
		(
			"[color=#f2d75c][b]Mila[/b][/color] ha infligido "
			+ "[color=#ff6464][b]%d puntos de daño[/b][/color] a "
			+ "[color=#e69b45][b]Giant Bamboo[/b][/color]."
		) % actual_damage,
		1.0,
		false
	)

	show_damage_number(actual_damage)

	if health <= 0:
		is_dead = true
		remove_from_group("Enemy")
		
		# Recuperar la música ambiental de Peak mediante un fundido.
		var peak = get_tree().current_scene

		if peak != null and peak.has_method("return_to_peak_music"):
			peak.return_to_peak_music()

		Global.register_enemy_defeated()

		# Notificar la derrota del jefe.
		DialogueManager.show_notification(
			"[color=#f2d75c][b]¡Has derrotado al Bambúno Goliat![/b][/color]",
			1.5
		)

		# Hacer aparecer la Gema Esmeralda.
		var relic = get_tree().get_first_node_in_group("VictoryRelic")

		if relic != null:
			relic.unlock_relic()
		else:
			push_warning("No se ha encontrado la Victory Relic en Peak.")

		death_sound.play()
		die()
		return

	is_receiving_damage = true

	animated_sprite.play("hit")
	await animated_sprite.animation_finished

	if is_instance_valid(animated_sprite) and not is_dead:
		animated_sprite.play("idle")

	is_receiving_damage = false


func show_damage_number(amount: int) -> void:
	var damage_label := Label.new()

	damage_label.add_theme_font_override(
		"font",
		preload("res://Assets/Kenney Pixel.ttf")
	)

	damage_label.text = "-" + str(amount)

	damage_label.add_theme_font_size_override("font_size", 12)

	damage_label.add_theme_color_override(
		"font_color",
		Color(1.0, 0.9, 0.25)
	)

	damage_label.add_theme_color_override(
		"font_outline_color",
		Color(0.15, 0.12, 0.08)
	)

	damage_label.add_theme_constant_override("outline_size", 2)

	add_child(damage_label)

	damage_label.position = animated_sprite.position + Vector2(-5, -25)
	damage_label.z_index = 10

	var tween := create_tween()
	tween.set_parallel(true)

	tween.tween_property(
		damage_label,
		"position",
		damage_label.position + Vector2(0, -22),
		0.6
	)

	tween.tween_property(
		damage_label,
		"modulate:a",
		0.0,
		0.6
	)

	tween.chain().tween_callback(damage_label.queue_free)


# ==================================================
# MUERTE
# ==================================================

func die() -> void:
	remove_from_group("Enemy")

	print("Giant Bamboo ha sido derrotado.")

	

	var death_shader := Shader.new()

	death_shader.code = """
shader_type canvas_item;

uniform float dissolve_amount : hint_range(0.0, 1.0) = 0.0;

float random_value(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec4 tex_color = texture(TEXTURE, UV) * COLOR;

	vec2 pixel = floor(UV * 16.0);
	float noise = random_value(pixel);

	if (noise < dissolve_amount) {
		discard;
	}

	COLOR = tex_color;
}
"""

	var death_material := ShaderMaterial.new()
	death_material.shader = death_shader

	animated_sprite.material = death_material

	var tween := create_tween()

	tween.tween_method(
		func(value: float):
			death_material.set_shader_parameter(
				"dissolve_amount",
				value
			),
		0.0,
		1.0,
		1.0
	)

	await tween.finished

	queue_free()
	
	var relic = get_tree().get_first_node_in_group("VictoryRelic")

	if relic != null:
		relic.unlock_relic()


# ==================================================
# HUELLA 3x3 Y COLISIONES
# ==================================================

func blocks_player_position(target_position: Vector2) -> bool:
	var ground: TileMapLayer = get_tree().current_scene.get_node_or_null("Ground") as TileMapLayer

	if ground == null:
		return false

	var boss_cell: Vector2i = ground.local_to_map(
		ground.to_local(global_position)
	)

	var target_cell: Vector2i = ground.local_to_map(
		ground.to_local(target_position)
	)

	return (
		abs(target_cell.x - boss_cell.x) <= BOSS_FOOTPRINT_RADIUS
		and abs(target_cell.y - boss_cell.y) <= BOSS_FOOTPRINT_RADIUS
	)


func can_occupy_position(target_position: Vector2) -> bool:
	var scene := get_tree().current_scene

	var ground: TileMapLayer = scene.get_node_or_null("Ground") as TileMapLayer
	var walls: TileMapLayer = scene.get_node_or_null("Walls") as TileMapLayer

	if ground == null or walls == null:
		print("BLOQUEO: no se encuentra Ground o Walls")
		return false

	var center_cell: Vector2i = ground.local_to_map(
		ground.to_local(target_position)
	)

	print("Comprobando footprint 3x3 desde: ", center_cell)

	for x in range(-BOSS_FOOTPRINT_RADIUS, BOSS_FOOTPRINT_RADIUS + 1):
		for y in range(-BOSS_FOOTPRINT_RADIUS, BOSS_FOOTPRINT_RADIUS + 1):
			var cell: Vector2i = center_cell + Vector2i(x, y)

			# Comprobar que existe suelo.
			if ground.get_cell_source_id(cell) == -1:
				print("BLOQUEO: no hay suelo en ", cell)
				return false

			# Convertir la casilla de Ground a coordenadas de Walls.
			var world_position: Vector2 = ground.to_global(
				ground.map_to_local(cell)
			)

			var wall_cell: Vector2i = walls.local_to_map(
				walls.to_local(world_position)
			)

			# Comprobar paredes.
			if walls.get_cell_source_id(wall_cell) != -1:
				print("BLOQUEO: pared en ", wall_cell)
				return false

			# Comprobar que Mila no ocupa esa casilla.
			if player != null and is_instance_valid(player):
				var player_cell: Vector2i = ground.local_to_map(
					ground.to_local(player.global_position)
				)

				if cell == player_cell:
					print("BLOQUEO: Mila ocupa ", cell)
					return false

			# Comprobar otros enemigos.
			for other in get_tree().get_nodes_in_group("Enemy"):
				if other == self or not is_instance_valid(other):
					continue

				if not other is CharacterBody2D:
					continue

				var other_cell: Vector2i = ground.local_to_map(
					ground.to_local(other.global_position)
				)

				if cell == other_cell:
					print("BLOQUEO: otro enemigo ocupa ", cell)
					return false

	return true


func occupies_attack_cell(
	target_cell: Vector2i,
	ground: TileMapLayer
) -> bool:
	var boss_cell: Vector2i = ground.local_to_map(
		ground.to_local(global_position)
	)

	return (
		abs(target_cell.x - boss_cell.x) <= BOSS_FOOTPRINT_RADIUS
		and abs(target_cell.y - boss_cell.y) <= BOSS_FOOTPRINT_RADIUS
	)


func check_boss_music() -> void:
	if boss_music_started or is_dead:
		return

	if not is_instance_valid(player):
		return

	var distance: float = global_position.distance_to(
		player.global_position
	)

	if distance <= MUSIC_START_DISTANCE:
		boss_music_started = true

		var peak = get_tree().current_scene

		if peak.has_method("start_boss_music"):
			peak.start_boss_music()
