extends CharacterBody2D

var is_action_locked : bool = false  # Bloqueo de inputs durante acciones

# Señal para movimiento simple (simultáneo)
signal player_moved
signal player_action_completed
var has_key : bool = false
var is_in_canopy: bool = false

var facing_direction : Vector2 = Vector2.DOWN  # Hacia dónde mira el jugador

# Sistema de auto-caminar (mantener P)
var auto_walk_cooldown : float = 0.0
const AUTO_WALK_DELAY : float = 0.12  # Segundos entre pasos automáticos

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var attack_sound: AudioStreamPlayer = $AttackSound
@onready var miss_sound: AudioStreamPlayer = $MissSound
@onready var hammer_sound: AudioStreamPlayer = $HammerSound
@onready var death_sound: AudioStreamPlayer = $DeathSound
@onready var energy_damage_sound: AudioStreamPlayer = $EnergyDamageSound

var last_animation: String = "walk_down"
var has_entered_dungeon: bool = false

var is_jumping: bool = false
const JUMP_RANGE: int = 2
const JUMP_DURATION: float = 0.4
const JUMP_HEIGHT: float = 24.0

var jump_indicator: Node2D

var is_receiving_damage: bool = false
var flash_material: ShaderMaterial
var original_material: Material

const MAZE_DAMAGE: int = 5

const HEALTH_METER_PATH: NodePath = ^"../CanvasLayer/HealthMeter"
const DANGER_BLINK_INTERVAL: float = 0.4

@onready var world_danger_icon: Sprite2D = get_node_or_null("WorldDangerIcon")

var world_danger_active: bool = false
var world_danger_blink_timer: float = 0.0

var is_dead: bool = false

var hook_anchor_highlights: Array[Sprite2D] = []
var tile_anchor_highlights_active: bool = false

@export var hidden_wood: Node2D

func _ready() -> void:
	if Global.has_saved_player_direction:
		facing_direction = Global.player_facing_direction
	else:
		facing_direction = Vector2.DOWN

	update_animation(facing_direction)
	$AnimatedSprite2D.z_as_relative = false
	$AnimatedSprite2D.z_index = 2
	
	update_world_danger_icon()

	if not Global.health_changed.is_connected(_on_world_health_changed):
		Global.health_changed.connect(_on_world_health_changed)
		
	
	# Crear el indicador de destinos del salto.
	var indicator_script = preload("res://Scripts/JumpIndicator.gd")
	jump_indicator = indicator_script.new()

	var scene := get_tree().current_scene
	if scene != null:
		scene.add_child.call_deferred(jump_indicator)
		jump_indicator.z_index = 1

func get_world_layer(layer_name: String) -> TileMapLayer:
	var world = get_tree().current_scene
	if world == null:
		return null

	return world.get_node_or_null(layer_name) as TileMapLayer


func _physics_process(delta):
	
	update_world_danger_blink(delta)
	
	# Decrementar el cooldown de auto-walk
	if auto_walk_cooldown > 0:
		auto_walk_cooldown -= delta
	
	player_input()
	update_jump_indicator()

func player_input() -> void:
	if is_action_locked:

		if Input.is_action_just_pressed("attack"):
			print("⚠️ No puedes atacar ahora mismo. Debe acabar el flujo de combate (turno del prota y del enemigo).")
		return
		
	var input_dir = Vector2.ZERO
	var is_auto_walking = Input.is_action_pressed("auto_walk")
	
	# Acelerar únicamente las animaciones de caminar en auto-walk.
	animated_sprite.speed_scale = 3.0 if is_auto_walking else 1.3


	
	# Comprobar si el grid está activo (modo puntería)
	var grid_active = false
	if $FacingIndicator:
		grid_active = $FacingIndicator.show_indicator

	# Comprobar si el gancho está desplegado
	var hook_active = $Hook.path.size() > 0

	# No permitir cambiar la dirección con el grid mientras el gancho está activo
	if hook_active:
		grid_active = true
		
	# Activar o desactivar el brillo de todos los anclajes.
	update_anchor_grid_highlights(grid_active)
	
	# Detectar dirección según el modo
	if is_auto_walking and not grid_active:
		# MODO AUTO-WALK: movimiento continuo
		if Input.is_action_pressed("move_right"):
			input_dir.x += 1
		if Input.is_action_pressed("move_left"):
			input_dir.x -= 1
		if Input.is_action_pressed("move_down"):
			input_dir.y += 1
		if Input.is_action_pressed("move_up"):
			input_dir.y -= 1
		
		if input_dir != Vector2.ZERO and auto_walk_cooldown > 0:
			input_dir = Vector2.ZERO
	else:
		# MODO NORMAL o MODO PUNTERÍA: una pulsación = un paso
		# Movimiento cardinal (WASD)
		if Input.is_action_just_pressed("move_right"):
			input_dir.x += 1
		if Input.is_action_just_pressed("move_left"):
			input_dir.x -= 1
		if Input.is_action_just_pressed("move_down"):
			input_dir.y += 1
		if Input.is_action_just_pressed("move_up"):
			input_dir.y -= 1
		
		# Movimiento diagonal (QEZC)
		if Input.is_action_just_pressed("move_up_left"):
			input_dir = Vector2(-1, -1)
		if Input.is_action_just_pressed("move_up_right"):
			input_dir = Vector2(1, -1)
		if Input.is_action_just_pressed("move_down_left"):
			input_dir = Vector2(-1, 1)
		if Input.is_action_just_pressed("move_down_right"):
			input_dir = Vector2(1, 1)
	
	# Si hay dirección válida
	if input_dir != Vector2.ZERO:

		# Solo permitir cambiar la dirección si el gancho está retraído
		if not hook_active:
			facing_direction = input_dir.normalized()
			update_animation(facing_direction)

			# SOLO MOVERSE SI EL GRID NO ESTÁ ACTIVO
			if not grid_active:
					
				move(input_dir)

				if is_auto_walking:
					auto_walk_cooldown = AUTO_WALK_DELAY

				if is_action_locked:
					return
	
	# ATAQUE que usa la dirección actual
	if Input.is_action_just_pressed("attack"):
		try_attack(facing_direction)
	# ATAQUE CON MAZO
	if Input.is_action_just_pressed("hammer_attack"):
		try_hammer_attack(facing_direction)
	# Salto
	if Input.is_action_just_pressed("jump"):
		perform_jump(facing_direction)
	

func finish_player_turn() -> void:
	if not is_inside_tree():
		return

	if Global.health <= 0:
		return
	
	# Comprobar si Mila está exactamente sobre una escalera.
	for stair in get_tree().get_nodes_in_group("MinimapStairs"):
		if not is_instance_valid(stair):
			continue

		if stair.has_method("check_player_on_stairs"):
			if await stair.check_player_on_stairs(self):
				return

	print("MILA: buscando EnemyManager...")

	var enemies_node = get_tree().get_first_node_in_group("EnemyManager")

	if enemies_node == null:
		print("ERROR: No se ha encontrado EnemyManager")

	elif not enemies_node.has_method("process_enemy_turn"):
		push_error(
			"EnemyManager incorrecto: " +
			str(enemies_node.name) +
			" | Tipo: " +
			str(enemies_node.get_class())
		)

	else:
		print("MILA: EnemyManager encontrado: ", enemies_node.name)
		print("MILA: ejecutando turno enemigo...")
		
		await enemies_node.process_enemy_turn()

		if not is_inside_tree():
			return

		if Global.health <= 0:
			return

		print("MILA: turno enemigo finalizado")

	await get_tree().create_timer(0.1).timeout

	is_action_locked = false

	print("🔓 BLOQUEO DESACTIVADO: ", is_action_locked)
	print("🎬 EFECTO DE DAÑO ACTIVO: ", is_receiving_damage)
	print("🎨 MATERIAL ACTUAL: ", $AnimatedSprite2D.material)
	print("🎨 MATERIAL ORIGINAL: ", original_material)

	player_action_completed.emit()
	print("MILA: controles desbloqueados")




func move(direction: Vector2) -> void:
	if $Hook.path.size() > 0:
		return
	
	if is_action_locked:
		return

	# Convertir la dirección a movimiento de grid (48 píxeles por eje)
	var grid_movement = Vector2.ZERO
	
	if direction.x > 0:
		grid_movement.x = 48
	elif direction.x < 0:
		grid_movement.x = -48
	
	if direction.y > 0:
		grid_movement.y = 48
	elif direction.y < 0:
		grid_movement.y = -48

	var target_pos: Vector2 = global_position + grid_movement
	
	# Impedir que Mila entre en una casilla ocupada por un anclaje.
	if is_anchor_occupied(target_pos):
		return
	
	# Movimiento y salto automático dentro de Canopy.
	if is_in_canopy:
		var canopy = get_world_layer("Canopy")

		if canopy == null:
			return

		var target_cell = canopy.local_to_map(
			canopy.to_local(target_pos)
		)

		var step_direction := Vector2i(
			int(sign(direction.x)),
			int(sign(direction.y))
		)

		# CASO 1: Movimiento diagonal hacia una copa
		# con las dos casillas ortogonales vacías.
		if step_direction.x != 0 and step_direction.y != 0:

			var current_cell = canopy.local_to_map(
				canopy.to_local(global_position)
			)

			var horizontal_cell = current_cell + Vector2i(step_direction.x, 0)
			var vertical_cell = current_cell + Vector2i(0, step_direction.y)

			var horizontal_empty = canopy.get_cell_source_id(horizontal_cell) == -1
			var vertical_empty = canopy.get_cell_source_id(vertical_cell) == -1

			if horizontal_empty and vertical_empty:
				if canopy.get_cell_source_id(target_cell) != -1:
					perform_jump(direction, false, true)
					return

		# CASO 2: La casilla siguiente está vacía.
		# Buscar una copa a dos casillas.
		if canopy.get_cell_source_id(target_cell) == -1:

			var jump_cell = target_cell + step_direction

			if canopy.get_cell_source_id(jump_cell) != -1:
				perform_jump(direction, false)

			return

	if $Hook.is_tile_occupied(target_pos):
		return

	# Comprobar si hay un enemigo o jefe bloqueando la casilla destino.
	var ground = get_node_or_null("../Ground")

	if ground != null:
		var target_cell = ground.local_to_map(
			ground.to_local(target_pos)
		)

		for enemy in get_tree().get_nodes_in_group("Enemy"):
			if not is_instance_valid(enemy):
				continue

			var enemy_cell = ground.local_to_map(
				ground.to_local(enemy.global_position)
			)

			# Bloquear la casilla ocupada por cualquier enemigo.
			if enemy_cell == target_cell:
				return

			if enemy.has_method("blocks_player_position"):
				if enemy.blocks_player_position(target_pos):
					return


	if not is_in_canopy:
		# Aquí permanece TODO tu bloque actual del raycast,
		# sin cambiar su contenido.
		# Raycast solo para paredes y rocas
		var space_rid = get_world_2d().space
		var space_state = PhysicsServer2D.space_get_direct_state(space_rid)

		var query = PhysicsRayQueryParameters2D.create(
			global_position,
			target_pos
		)
		query.exclude = [get_rid()]
		query.collision_mask = 1  # Solo colisiona con el layer 1 (paredes/rocas)

		var result = space_state.intersect_ray(query)

		if not result.is_empty():
			# Bloquear cualquier colisión detectada en la casilla destino.
			if result.collider is TileMapLayer:
				return

			if result.collider.is_in_group("Wall"):
				return
			
			if result.collider.is_in_group("Rock"):
				
				if result.collider.has_method("try_push"):
					if result.collider.try_push(grid_movement):
						is_action_locked = true
						position += grid_movement
						
						Global.consume_energy(1)
						Global.register_turn()
						
						player_moved.emit()
						await finish_player_turn()
				return

	
	is_action_locked = true
	update_animation(direction)
	position += grid_movement
	
	Global.consume_energy(0.1)
	Global.register_turn()
	
	player_moved.emit()
	await finish_player_turn()


func try_attack(direction: Vector2) -> void:
	if $Hook.path.size() > 0:
		return

	if is_action_locked:
		return

	# Bloquear acciones durante el ataque.
	is_action_locked = true
	Global.consume_energy(0.1)
	Global.register_turn()

	# Reproducir animación de ataque.
	var animation_name = get_attack_animation(direction)
	animated_sprite.sprite_frames.set_animation_loop(animation_name, false)
	animated_sprite.speed_scale = 1.0
	animated_sprite.play(animation_name)
	

	# Pequeño impulso visual hacia delante.
	var original_position = animated_sprite.position
	var attack_offset = direction.normalized() * 7.0

	var attack_tween = create_tween()
	attack_tween.tween_property(
		animated_sprite,
		"position",
		original_position + attack_offset,
		0.07
	)
	attack_tween.tween_property(
		animated_sprite,
		"position",
		original_position,
		0.10
	)

	# Esperar a que termine la animación y el desplazamiento.
	if animated_sprite.animation == animation_name:
		await animated_sprite.animation_finished

	if attack_tween.is_running():
		await attack_tween.finished

	animated_sprite.position = original_position
	update_animation(direction)

	# Comprobar enemigos mediante las casillas de la cuadrícula.
	var ground = get_node_or_null("../Ground")

	if ground != null:
		var player_cell = ground.local_to_map(
			ground.to_local(global_position)
		)

		var attack_direction := Vector2i(
			int(sign(direction.x)),
			int(sign(direction.y))
		)

		var target_cell = player_cell + attack_direction

		print("❤️ Vida actual: ", Global.health)

		var enemy_found = false

		for enemy in get_tree().get_nodes_in_group("Enemy"):
			if not is_instance_valid(enemy):
				continue

			var enemy_cell = ground.local_to_map(
				ground.to_local(enemy.global_position)
			)

			var is_targeted := false

			if enemy.has_method("occupies_attack_cell"):
				is_targeted = enemy.occupies_attack_cell(target_cell, ground)
			else:
				is_targeted = enemy_cell == target_cell

			if is_targeted:
				enemy_found = true

				if randf() < 0.92:
					# Obtener el ataque actual de Mila.
					var damage: int = Global.attack_power

					# Reproducir sonido de ataque.
					attack_sound.play()

					DialogueManager.show_notification(
						"[color=#f2d75c][b]Mila[/b][/color] ha infligido "
						+ "[color=#ff6464][b]%d puntos de daño[/b][/color] a "
						+ "[color=#e69b45][b]%s[/b][/color]."
						% [damage, enemy.name],
						1.0,
						false
					)

					await enemy.take_damage(damage)
					print("⚔️ Mila ha infligido ", damage, " puntos de daño.")

				else:
					# Reproducir sonido de FALLO de ataque de Mila.
					miss_sound.play()
					DialogueManager.show_notification(
					"[color=#f2d75c][b]Mila[/b][/color] ha fallado el ataque contra "
					+ "[color=#e69b45][b]%s[/b][/color]." % enemy.enemy_display_name,
					1.0,
					false
								)
					print("❌ ¡Has fallado el ataque!")

				break

		if not enemy_found:
			DialogueManager.show_notification(
				"[color=#f2d75c][b]Mila[/b][/color] ha atacado al aire.",
				1.0
			)
			print("⚔️ No hay ningún enemigo en esa casilla.")

	print("MILA: ataque terminado, pasando el turno")

	await get_tree().create_timer(0.20).timeout
	await finish_player_turn()

	print("MILA: turno completado, controles desbloqueados")

	
func try_hammer_attack(direction: Vector2) -> void:
	if is_action_locked:
		return

	if $Hook.path.size() > 0:
		return

	is_action_locked = true
	
	Global.consume_energy(5)
	Global.register_turn()
	
	var hammer_damage: int = Global.attack_power + MAZE_DAMAGE

	var animation_name = get_hammer_animation(direction)
	animated_sprite.speed_scale = 1.0
	animated_sprite.play(animation_name)
	
	# Pequeño impulso visual hacia delante.
	var original_position = animated_sprite.position
	var attack_offset = direction.normalized() * 7.0

	var attack_tween = create_tween()
	attack_tween.tween_property(
		animated_sprite,
		"position",
		original_position + attack_offset,
		0.15
	)
	attack_tween.tween_property(
		animated_sprite,
		"position",
		original_position,
		0.12
	)

	# Esperar hasta el tercer fotograma (índice 2).
	while animated_sprite.animation == animation_name and animated_sprite.frame < 2:
		await animated_sprite.frame_changed

	# Comprobar el objetivo en el momento del impacto.
	if animated_sprite.animation == animation_name:
		#Sonido de ATAQUE DEL MAZO
		hammer_sound.play()

		# Primero intentar destruir una pared.
		destroy_wall_in_front(direction)

		# Buscar enemigos en la casilla situada delante de Mila.
		var ground = get_node_or_null("../Ground")

		if ground != null:
			var player_cell = ground.local_to_map(
				ground.to_local(global_position)
			)

			var attack_direction := Vector2i(
				int(sign(direction.x)),
				int(sign(direction.y))
			)

			var target_cell = player_cell + attack_direction
			
			print("=== DIAGNÓSTICO MARTILLO ===")
			print("Casilla de Mila: ", player_cell)
			print("Casilla objetivo: ", target_cell)

			for enemy in get_tree().get_nodes_in_group("Enemy"):
				if enemy is CharacterBody2D:
					var enemy_cell: Vector2i = ground.local_to_map(
						ground.to_local(enemy.global_position)
					)
					print(
						"Enemigo: ", enemy.name,
						" | Casilla: ", enemy_cell,
						" | Posición: ", enemy.global_position,
						" | Detecta casilla: ",
						enemy.occupies_attack_cell(target_cell, ground)
						if enemy.has_method("occupies_attack_cell")
						else enemy_cell == target_cell
					)

			for enemy in get_tree().get_nodes_in_group("Enemy"):
				if not is_instance_valid(enemy):
					continue

				var enemy_cell = ground.local_to_map(
					ground.to_local(enemy.global_position)
				)

				var is_targeted := false

				if enemy.has_method("occupies_attack_cell"):
					is_targeted = enemy.occupies_attack_cell(target_cell, ground)
				else:
					is_targeted = enemy_cell == target_cell

				if is_targeted:
					
					DialogueManager.show_notification(
						(
							"[color=#f2d75c][b]Mila[/b][/color] ha golpeado con su "
							+ "[color=#d6a45c][b]mazo[/b][/color] e infligido "
							+ "[color=#ff6464][b]%d puntos de daño[/b][/color] a "
							+ "[color=#e69b45][b]%s[/b][/color]."
						) % [hammer_damage, enemy.enemy_display_name],
						1.0,
						false
					)
					print("🔨 ¡Mila golpea con el martillo! Daño: ", hammer_damage)
					
					# Aplicar el daño sin esperar a que termine la muerte del enemigo.
					# Esperar a que termine la reacción al daño del enemigo.
					await enemy.take_damage(hammer_damage)
					break
			

	# Esperar a que termine la animación del martillo.
	if animated_sprite.animation == animation_name and animated_sprite.is_playing():
		await animated_sprite.animation_finished

	if attack_tween.is_running():
		await attack_tween.finished

	# Asegurar que vuelve a su posición original.
	animated_sprite.position = original_position
		
	# Volver a la animación de andar en la misma dirección.
	update_animation(direction)
	
	# Pequeña pausa antes de que los enemigos respondan.
	await get_tree().create_timer(0.20).timeout

	await finish_player_turn()


func get_hammer_animation(direction: Vector2) -> String:
	if direction.x > 0 and direction.y < 0:
		return "hammer_up_right"
	elif direction.x > 0 and direction.y > 0:
		return "hammer_down_right"
	elif direction.x < 0 and direction.y < 0:
		return "hammer_up_left"
	elif direction.x < 0 and direction.y > 0:
		return "hammer_down_left"
	elif direction.x > 0:
		return "hammer_right"
	elif direction.x < 0:
		return "hammer_left"
	elif direction.y < 0:
		return "hammer_up"
	else:
		return "hammer_down"


func get_attack_animation(direction: Vector2) -> String:
	if direction.x > 0 and direction.y < 0:
		return "attack_up_right"
	elif direction.x > 0 and direction.y > 0:
		return "attack_down_right"
	elif direction.x < 0 and direction.y < 0:
		return "attack_up_left"
	elif direction.x < 0 and direction.y > 0:
		return "attack_down_left"
	elif direction.x > 0:
		return "attack_right"
	elif direction.x < 0:
		return "attack_left"
	elif direction.y < 0:
		return "attack_up"
	else:
		return "attack_down"

func destroy_wall_in_front(direction: Vector2) -> void:
	var walls = get_world_layer("Walls")

	if walls == null:
		return

	var step_direction = Vector2i(
		int(sign(direction.x)),
		int(sign(direction.y))
	)

	var target_position = global_position + Vector2(step_direction) * 48.0
	var wall_cell = walls.local_to_map(walls.to_local(target_position))

	var tile_data = walls.get_cell_tile_data(wall_cell)

	if tile_data == null:
		print("No hay ninguna pared delante.")
		return

	if tile_data.get_custom_data("Destructible") != true:
		print("Esta pared no se puede destruir.")
		return

	var source_id = walls.get_cell_source_id(wall_cell)
	var atlas_coords = walls.get_cell_atlas_coords(wall_cell)

	# Crear los fragmentos de la propia textura.
	create_wall_debris(walls, wall_cell, source_id, atlas_coords)

	# Destruir el bloque original.
	walls.erase_cell(wall_cell)
	
	# Mostrar la madera únicamente si está detrás de este muro.
	if hidden_wood != null and is_instance_valid(hidden_wood):
		var wood_cell := walls.local_to_map(
			walls.to_local(hidden_wood.global_position)
		)

		if wood_cell == wall_cell:
			hidden_wood.show()
			hidden_wood = null

	#print("=== TILES ANTES DEL SEGUNDO GOLPE ===")
	#print("Arriba: ", walls.get_cell_atlas_coords(wall_cell + Vector2i(0, -1)))
	#print("Abajo: ", walls.get_cell_atlas_coords(wall_cell + Vector2i(0, 1)))
	#print("Arriba derecha: ", walls.get_cell_atlas_coords(wall_cell + Vector2i(1, -1)))
	#print("Abajo derecha: ", walls.get_cell_atlas_coords(wall_cell + Vector2i(1, 1)))
	#print("Derecha: ", walls.get_cell_atlas_coords(wall_cell + Vector2i(1, 0)))
	#print("Dos a la derecha: ", walls.get_cell_atlas_coords(wall_cell + Vector2i(2, 0)))
	#print("Arriba dos a la derecha: ", walls.get_cell_atlas_coords(wall_cell + Vector2i(2, -1)))
	#print("Abajo dos a la derecha: ", walls.get_cell_atlas_coords(wall_cell + Vector2i(2, 1)))
	#
#
#
	## Abertura en una pared derecha.
	#if step_direction == Vector2i.RIGHT:
		#var arriba = wall_cell + Vector2i(0, -1)
		#var arriba_derecha = wall_cell + Vector2i(1, -1)
		#var derecha = wall_cell + Vector2i(1, 0)
		#var abajo_derecha = wall_cell + Vector2i(1, 1)
		#var abajo = wall_cell + Vector2i(0, 1)
#
			## Comprobar si el siguiente bloque ya no es destructible.
		#var siguiente_cell = wall_cell + Vector2i(1, 0)
		#var siguiente_tile = walls.get_cell_tile_data(siguiente_cell)
		#
		#var penultimo_siguiente_cell = wall_cell + Vector2i(2, 0)
		#var penultimo_siguiente_tile = walls.get_cell_tile_data(penultimo_siguiente_cell)
#
		#var es_penultimo_bloque = (
			#siguiente_tile != null
			#and siguiente_tile.get_custom_data("Destructible") == true
			#and (
				#penultimo_siguiente_tile == null
				#or penultimo_siguiente_tile.get_custom_data("Destructible") != true
			#)
		#)
		#
		#var es_ultimo_bloque = (
			#siguiente_tile == null
			#or siguiente_tile.get_custom_data("Destructible") != true
		#)
#
		#if es_ultimo_bloque:
			#update_wall_tile(walls, arriba, source_id, Vector2i(2, 44))
			#update_wall_tile(walls, arriba_derecha, source_id, Vector2i(4, 43))
			#update_wall_tile(walls, derecha, source_id, Vector2i(2, 43))
			#update_wall_tile(walls, abajo_derecha, source_id, Vector2i(4, 42))
			#update_wall_tile(walls, abajo, source_id, Vector2i(2, 42))
		#
		#elif es_penultimo_bloque:
			## Piezas especiales del penúltimo bloque.
			#update_wall_tile(walls, arriba, source_id, Vector2i(1, 44))
			#update_wall_tile(walls, arriba_derecha, source_id, Vector2i(5, 43))
			#update_wall_tile(walls, derecha, source_id, Vector2i(3, 44))
			#update_wall_tile(walls, abajo_derecha, source_id, Vector2i(5, 42))
			#update_wall_tile(walls, abajo, source_id, Vector2i(1, 42))
		#
		#else:
			## Bloques iniciales e intermedios.
			#if walls.get_cell_atlas_coords(arriba) == Vector2i(3, 43):
				#update_wall_tile(walls, arriba, source_id, Vector2i(1, 44))
			#else:
				#update_wall_tile(walls, arriba, source_id, Vector2i(0, 44))
#
			#update_wall_tile(walls, arriba_derecha, source_id, Vector2i(3, 43))
			#update_wall_tile(walls, derecha, source_id, Vector2i(0, 43))
			#update_wall_tile(walls, abajo_derecha, source_id, Vector2i(3, 42))
#
			#if walls.get_cell_atlas_coords(abajo) == Vector2i(3, 42):
				#update_wall_tile(walls, abajo, source_id, Vector2i(1, 42))
			#else:
				#update_wall_tile(walls, abajo, source_id, Vector2i(0, 42))
				

	print("¡Pared destruida en la casilla: ", wall_cell, "!")


func create_wall_debris(
	walls: TileMapLayer,
	wall_cell: Vector2i,
	source_id: int,
	atlas_coords: Vector2i
) -> void:

	var atlas_source = walls.tile_set.get_source(source_id) as TileSetAtlasSource

	if atlas_source == null:
		return

	var wall_texture = atlas_source.texture

	if wall_texture == null:
		return

	# Obtener la región exacta de la textura de la pared.
	var texture_region = atlas_source.get_tile_texture_region(atlas_coords)

	# Dividir la pared en 3x3 fragmentos.
	var pieces := 3

	for x in range(pieces):
		for y in range(pieces):

			var x_start = floori(float(x) * texture_region.size.x / pieces)
			var x_end = floori(float(x + 1) * texture_region.size.x / pieces)

			var y_start = floori(float(y) * texture_region.size.y / pieces)
			var y_end = floori(float(y + 1) * texture_region.size.y / pieces)

			var fragment_region := Rect2i(
				texture_region.position + Vector2i(x_start, y_start),
				Vector2i(x_end - x_start, y_end - y_start)
			)

			# Crear una textura independiente utilizando el atlas original.
			var fragment_texture := AtlasTexture.new()
			fragment_texture.atlas = wall_texture
			fragment_texture.region = fragment_region

			var fragment := Sprite2D.new()
			fragment.texture = fragment_texture
			fragment.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

			walls.add_child(fragment)

			# Posición inicial del fragmento dentro de la baldosa.
			var fragment_offset := Vector2(
				fragment_region.position.x - texture_region.position.x
					+ fragment_region.size.x / 2.0
					- texture_region.size.x / 2.0,
				fragment_region.position.y - texture_region.position.y
					+ fragment_region.size.y / 2.0
					- texture_region.size.y / 2.0
			)

			fragment.position = walls.map_to_local(wall_cell) + fragment_offset
			fragment.z_index = 10

			# Dirección aleatoria de salida.
			var direction := Vector2(
				randf_range(-1.0, 1.0),
				randf_range(-1.0, 1.0)
			).normalized()

			if direction == Vector2.ZERO:
				direction = Vector2.UP

			var distance := randf_range(7.0, 16.0)

			var target_position := (
				fragment.position
				+ direction * distance
				+ Vector2(0, randf_range(5.0, 12.0))
			)

			var duration := randf_range(0.35, 0.55)

			# Animar fragmento.
			var tween := fragment.create_tween()
			tween.set_parallel(true)

			tween.tween_property(
				fragment,
				"position",
				target_position,
				duration
			).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

			tween.tween_property(
				fragment,
				"rotation",
				randf_range(-1.2, 1.2),
				duration
			)

			tween.tween_property(
				fragment,
				"modulate:a",
				0.0,
				duration
			).set_delay(0.12)

			tween.chain().tween_callback(fragment.queue_free)


func update_wall_tile(
	walls: TileMapLayer,
	cell: Vector2i,
	source_id: int,
	atlas_coords: Vector2i
) -> void:
	if walls.get_cell_source_id(cell) == -1:
		return

	walls.set_cell(cell, source_id, atlas_coords)


func update_wall_tile_if_atlas(
	walls: TileMapLayer,
	cell: Vector2i,
	source_id: int,
	expected_atlas: Vector2i,
	new_atlas: Vector2i
) -> void:
	if walls.get_cell_source_id(cell) != source_id:
		return

	if walls.get_cell_atlas_coords(cell) != expected_atlas:
		return

	walls.set_cell(cell, source_id, new_atlas)



func take_damage(damage_taken: int, attacker_name: String = "Un enemigo") -> void:
	# No bloqueamos ni desbloqueamos aquí.
	# El turno del enemigo mantiene el bloqueo.

	var vida_anterior: int = Global.health

	# Aplicar la defensa de Mila.
	var damage_after_defense: int = maxi(1, damage_taken - Global.defense)

	# Calcular el daño real teniendo en cuenta la vida restante.
	var actual_damage: int = mini(damage_after_defense, vida_anterior)

	Global.health = maxi(vida_anterior - actual_damage, 0)

	# Registrar únicamente el daño realmente recibido.
	Global.register_damage_received(actual_damage)

	Global.health = maxi(vida_anterior - actual_damage, 0)

	Global.register_damage_received(actual_damage)

	Global.health_changed.emit(Global.health, Global.max_health)

	# Sonido exclusivo del daño por agotamiento.
	if attacker_name == "Agotamiento":
		energy_damage_sound.play()

	show_damage_number(actual_damage)

	print("💥 ¡Recibiste ", actual_damage, " de daño!")
	print("🛡️ Defensa de Mila: ", Global.defense)
	print("❤️ Vida: ", vida_anterior, " → ", Global.health)

	if Global.health <= 0:
		print("💀 ¡Mila ha caído!")

		is_action_locked = true
		remove_from_group("Player")

		await die()
	else:
		if flash_material == null:
			setup_damage_shader()

		await play_damage_effect()

	DialogueManager.show_notification(
		"[color=#e69b45][b]%s[/b][/color] hirió a [color=#f2d75c][b]Mila[/b][/color] con [color=#ff6464][b]%d[/b][/color] puntos de daño."
		% [attacker_name, actual_damage],
		1,
		false
	)





func die() -> void:
	is_action_locked = true
	
	is_dead = true
	world_danger_active = false
	world_danger_blink_timer = 0.0

	if world_danger_icon != null:
		world_danger_icon.hide()

	var sprite = $AnimatedSprite2D

	# Shader especial de muerte de Mila.
	var death_shader = Shader.new()
	death_shader.code = """
shader_type canvas_item;

uniform float dissolve_amount : hint_range(0.0, 1.0) = 0.0;

float random_value(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec4 tex_color = texture(TEXTURE, UV) * COLOR;

	// Dividir el sprite en pequeños píxeles.
	vec2 pixel = floor(UV * 32.0);
	float noise = random_value(pixel);

	// Brillo dorado en los bordes de la desintegración.
	float edge = 1.0 - smoothstep(
		0.0,
		0.09,
		abs(noise - dissolve_amount)
	);

	vec3 gold_color = vec3(1.0, 0.82, 0.28);

	tex_color.rgb = mix(
		tex_color.rgb,
		gold_color,
		edge * 1.5
	);

	if (noise < dissolve_amount) {
		discard;
	}

	COLOR = tex_color;
}
"""

	var death_material = ShaderMaterial.new()
	death_material.shader = death_shader
	sprite.material = death_material

	# Primer destello blanco y dorado.
	sprite.modulate = Color(1.0, 0.95, 0.7, 1.0)

	# Recuperar el brillo sin elevar ni desplazar a Mila.
	var flash_tween = create_tween()
	flash_tween.tween_property(
		sprite,
		"modulate",
		Color(1.0, 1.0, 1.0, 1.0),
		0.5
	)

	await flash_tween.finished

	# Reproducir el sonido de muerte.
	death_sound.play()

	# Fundir la música de la mazmorra durante la muerte de Mila.
	var dungeon := get_tree().current_scene

	if dungeon != null and dungeon.has_method("fade_out_dungeon_music"):
		dungeon.fade_out_dungeon_music()
		
	# Desintegración dorada.
	var dissolve_tween = create_tween()

	dissolve_tween.tween_method(
		func(value: float):
			death_material.set_shader_parameter(
				"dissolve_amount",
				value
			),
		0.0,
		1.0,
		1.8
	)

	DialogueManager.show_notification(
		"[color=#f2d75c][b]Mila[/b][/color] ha caído en combate.",
		1
	)

	await dissolve_tween.finished

	# Esperar a que termine el sonido antes de cambiar de escena.
	if death_sound.playing:
		await death_sound.finished

	# Reiniciar los datos de la partida.
	# Global.reset_run()
 
	# Eliminar las notificaciones de combate.
	DialogueManager.clear_notifications()

	# Guardar el resultado de la incursión.
	Global.run_result = "defeat"

	# Mostrar la pantalla final.
	get_tree().change_scene_to_file("res://Scenes/EndScreen.tscn")


func update_animation(direction: Vector2) -> void:
	if direction == Vector2.ZERO:
		return

	var animation_name: String

	if direction.x > 0 and direction.y < 0:
		animation_name = "walk_up_right"
	elif direction.x > 0 and direction.y > 0:
		animation_name = "walk_down_right"
	elif direction.x < 0 and direction.y < 0:
		animation_name = "walk_up_left"
	elif direction.x < 0 and direction.y > 0:
		animation_name = "walk_down_left"
	elif direction.x > 0:
		animation_name = "walk_right"
	elif direction.x < 0:
		animation_name = "walk_left"
	elif direction.y < 0:
		animation_name = "walk_up"
	else:
		animation_name = "walk_down"

	last_animation = animation_name
	animated_sprite.play(animation_name)

func initialize_dungeon_animation() -> void:
	if not has_entered_dungeon:
		facing_direction = Vector2.DOWN
		update_animation(facing_direction)
		has_entered_dungeon = true
	else:
		update_animation(facing_direction)

func update_jump_animation(direction: Vector2) -> void:
	var animation_name: String

	if direction.x > 0 and direction.y < 0:
		animation_name = "jump_up_right"
	elif direction.x > 0 and direction.y > 0:
		animation_name = "jump_down_right"
	elif direction.x < 0 and direction.y < 0:
		animation_name = "jump_up_left"
	elif direction.x < 0 and direction.y > 0:
		animation_name = "jump_down_left"
	elif direction.x > 0:
		animation_name = "jump_right"
	elif direction.x < 0:
		animation_name = "jump_left"
	elif direction.y < 0:
		animation_name = "jump_up"
	else:
		animation_name = "jump_down"

	animated_sprite.play(animation_name)




func get_jump_destination(
	direction: Vector2,
	allow_ground: bool = true
) -> Dictionary:

	if not is_in_canopy:
		return {}

	if direction == Vector2.ZERO:
		direction = facing_direction

	var step_direction := Vector2i(
		int(sign(direction.x)),
		int(sign(direction.y))
	)

	var canopy := get_world_layer("Canopy")
	var ground := get_world_layer("Ground")
	var walls := get_world_layer("Walls")

	if canopy == null or ground == null or walls == null:
		return {}

	var start_cell := canopy.local_to_map(
		canopy.to_local(global_position)
	)

	var target_layer: TileMapLayer = null
	var target_cell := Vector2i.ZERO

	# Mantener la prioridad actual: primero distancia 2 y después 1.
	for distance in range(JUMP_RANGE, 0, -1):
		var candidate_cell := start_cell + step_direction * distance

		if canopy.get_cell_source_id(candidate_cell) != -1:
			target_layer = canopy
			target_cell = candidate_cell
			break

		if allow_ground:
			if ground.get_cell_source_id(candidate_cell) != -1:
				if walls.get_cell_source_id(candidate_cell) == -1:
					target_layer = ground
					target_cell = candidate_cell
					break

	if target_layer == null:
		return {}

	var target_position := target_layer.to_global(
		target_layer.map_to_local(target_cell)
	)
	
	# No permitir aterrizar sobre anclajes.
	var tile_data := target_layer.get_cell_tile_data(target_cell)

	if tile_data != null:
		if tile_data.get_custom_data("HookAnchor") == true:
			return {}

	# Comprobar también los anclajes que son nodos independientes.
	if is_anchor_occupied(target_position):
		return {}

	# Mantener exactamente el ajuste de posición de los pies.
	target_position.x -= 48.0 * 0.042
	target_position.y -= 48.0 * 0.2

	# No permitir aterrizar donde haya un enemigo.
	for enemy in get_tree().get_nodes_in_group("Enemy"):
		if not is_instance_valid(enemy):
			continue

		if enemy.global_position.distance_to(target_position) < 10.0:
			return {}

	var indicator_position := target_layer.to_global(
		target_layer.map_to_local(target_cell)
	)

	return {
		"layer": target_layer,
		"cell": target_cell,
		"position": target_position,
		"indicator_position": indicator_position
	}

func update_jump_indicator() -> void:
	if jump_indicator == null or not is_instance_valid(jump_indicator):
		return

	# El indicador solo aparece cuando el Grid está activado.
	if not $FacingIndicator.show_indicator:
		jump_indicator.set_targets([])
		return

	if not is_in_canopy or is_jumping:
		jump_indicator.set_targets([])
		return

	if $Hook.path.size() > 0:
		jump_indicator.set_targets([])
		return

	var destination := get_jump_destination(facing_direction, true)

	if destination.is_empty():
		jump_indicator.set_targets([])
		return

	var positions: Array[Vector2] = [
		destination["indicator_position"]
	]

	jump_indicator.set_targets(positions)

func perform_jump(
	direction: Vector2,
	allow_ground: bool = true,
	nearest_first: bool = false
) -> void:

	if is_jumping or is_action_locked:
		return

	if not is_in_canopy:
		return

	if $Hook.path.size() > 0:
		return

	if direction == Vector2.ZERO:
		direction = facing_direction

	var destination := get_jump_destination(direction, allow_ground)

	if destination.is_empty():
		print("No alcanzas con ese salto")
		return

	var canopy := get_world_layer("Canopy")
	var target_layer := destination["layer"] as TileMapLayer
	var target_position: Vector2 = destination["position"]

	# Iniciar salto.
	is_jumping = true
	is_action_locked = true
	
	$JumpSound.play()

	update_jump_animation(direction)

	var original_sprite_y = animated_sprite.position.y

	# Tween de desplazamiento.
	var movement_tween = create_tween()
	movement_tween.tween_property(
		self,
		"global_position",
		target_position,
		JUMP_DURATION
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	# Tween de elevación visual en arco.
	var arc_tween = create_tween()
	arc_tween.tween_property(
		animated_sprite,
		"position:y",
		original_sprite_y - JUMP_HEIGHT,
		JUMP_DURATION / 2.0
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	arc_tween.tween_property(
		animated_sprite,
		"position:y",
		original_sprite_y,
		JUMP_DURATION / 2.0
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)

	await movement_tween.finished
	await arc_tween.finished

	# Actualizar la capa en la que se encuentra Mila.
	is_in_canopy = (target_layer == canopy)

	# Actualizar altura visual respecto a la capa.
	if is_in_canopy:
		z_index = canopy.z_index + 1
	else:
		z_index = 0

	update_animation(direction)

	Global.consume_energy(0.1)
	Global.register_turn()
	player_moved.emit()

	is_jumping = false
	update_jump_indicator()
	$FacingIndicator.z_index = 1

	await finish_player_turn()
	
	
func play_damage_effect() -> void:
	if is_receiving_damage:
		return

	is_receiving_damage = true
	$AnimatedSprite2D.material = flash_material

	var original_position = position

	# Activar el destello.
	flash_material.set_shader_parameter("flash_amount", 1.0)

	# Reducir progresivamente el destello hasta desaparecer.
	var flash_tween = create_tween()
	flash_tween.tween_method(
		func(value: float):
			flash_material.set_shader_parameter("flash_amount", value),
		1.0,
		0.0,
		0.22
	)

	# Movimiento de impacto.
	var movement_tween = create_tween()
	movement_tween.set_trans(Tween.TRANS_BACK)
	movement_tween.set_ease(Tween.EASE_OUT)

	movement_tween.tween_property(
		self, "position",
		original_position - Vector2(0, 5), 0.07
	)
	movement_tween.tween_property(
		self, "position",
		original_position + Vector2(0, 2), 0.08
	)
	movement_tween.tween_property(
		self, "position",
		original_position, 0.09
	)

	await movement_tween.finished

	flash_tween.kill()
	flash_material.set_shader_parameter("flash_amount", 0.0)

	$AnimatedSprite2D.material = original_material
	is_receiving_damage = false

	
func setup_damage_shader() -> void:
	original_material = $AnimatedSprite2D.material
	var damage_shader = Shader.new()
	damage_shader.code = """
	shader_type canvas_item;

	uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
	uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);

	void fragment() {
		vec4 tex = texture(TEXTURE, UV) * COLOR;

		if (flash_amount > 0.001) {
			tex.rgb = mix(tex.rgb, flash_color.rgb, flash_amount);
		}

		COLOR = tex;
	}
	"""

	flash_material = ShaderMaterial.new()
	flash_material.shader = damage_shader
	flash_material.set_shader_parameter("flash_amount", 0.0)

	original_material = $AnimatedSprite2D.material
	$AnimatedSprite2D.material = flash_material

	print("MILA - Flash inicial: ", flash_material.get_shader_parameter("flash_amount"))

func show_damage_number(amount: int) -> void:
	var damage_label = Label.new()
	damage_label.add_theme_font_override(
		"font",
		preload("res://Assets/Kenney Pixel.ttf")
	)
	damage_label.text = "-" + str(amount)

	damage_label.add_theme_font_size_override("font_size", 10)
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
	damage_label.position = $AnimatedSprite2D.position + Vector2(-5, -20)
	damage_label.z_index = 10

	var tween = create_tween()
	tween.set_parallel(true)

	tween.tween_property(
		damage_label,
		"position",
		damage_label.position + Vector2(0, -18),
		0.45
	)

	tween.tween_property(
		damage_label,
		"modulate:a",
		0.0,
		0.45
	)

	tween.chain().tween_callback(damage_label.queue_free)

func get_danger_threshold() -> float:
	var health_meter = get_node_or_null(HEALTH_METER_PATH)

	if health_meter == null:
		return 0.45

	return health_meter.DANGER_THRESHOLD

func update_world_danger_icon() -> void:
	
	if is_dead:
		world_danger_active = false

		if world_danger_icon != null:
			world_danger_icon.hide()

		return
		
	var health_percentage := 1.0

	if Global.max_health > 0:
		health_percentage = (
			float(Global.health) / float(Global.max_health)
		)

	world_danger_active = health_percentage < get_danger_threshold()
	world_danger_blink_timer = 0.0

	# Si esta escena no tiene el icono, no hacemos nada más.
	if world_danger_icon == null:
		return

	world_danger_icon.visible = world_danger_active

	print(
		"Vida: ", Global.health,
		"/", Global.max_health,
		" | Alerta: ", world_danger_active,
		" | Icono visible: ", world_danger_icon.visible,
		" | Textura: ", world_danger_icon.texture
	)


func update_world_danger_blink(delta: float) -> void:
	if is_dead or not world_danger_active:
		return

	if world_danger_icon == null:
		return

	world_danger_blink_timer += delta

	if world_danger_blink_timer >= DANGER_BLINK_INTERVAL:
		world_danger_blink_timer = 0.0
		world_danger_icon.visible = not world_danger_icon.visible


func _on_world_health_changed(_current: int, _maximum: int) -> void:
	update_world_danger_icon()



func is_anchor_occupied(world_position: Vector2) -> bool:
	var ground := get_world_layer("Ground")

	if ground == null:
		return false

	var anchors := get_tree().current_scene.get_node_or_null("Anchors")

	if anchors == null:
		return false

	var target_cell := ground.local_to_map(
		ground.to_local(world_position)
	)

	for anchor in anchors.get_children():
		if not is_instance_valid(anchor):
			continue

		if anchor.has_method("get_grid_cell"):
			if anchor.get_grid_cell() == target_cell:
				return true

	return false
	
func update_anchor_grid_highlights(enabled: bool) -> void:
	var scene := get_tree().current_scene

	if scene == null:
		return

	# ANCLAJES DE LA CAPA ANCHORS.
	var anchors := scene.get_node_or_null("Anchors")

	if anchors != null:
		for anchor in anchors.get_children():
			if not is_instance_valid(anchor):
				continue

			if anchor.has_method("set_grid_highlight_enabled"):
				anchor.set_grid_highlight_enabled(enabled)

	# Evitar reconstruir los sprites en cada actualización.
	if tile_anchor_highlights_active == enabled:
		return

	tile_anchor_highlights_active = enabled

	if enabled:
		for layer_name in ["Stairs", "Canopy"]:
			var layer := scene.get_node_or_null(layer_name) as TileMapLayer

			if layer == null:
				continue

			for cell in layer.get_used_cells():
				var tile_data := layer.get_cell_tile_data(cell)

				if tile_data == null:
					continue

				if tile_data.get_custom_data("HookAnchor") != true:
					continue

				create_tile_anchor_highlight(layer, cell)

	else:
		# Eliminar todos los brillos superpuestos.
		for highlight in hook_anchor_highlights:
			if is_instance_valid(highlight):
				highlight.queue_free()

		hook_anchor_highlights.clear()


func create_tile_anchor_highlight(
	layer: TileMapLayer,
	cell: Vector2i
) -> void:

	var source_id := layer.get_cell_source_id(cell)
	var atlas_coords := layer.get_cell_atlas_coords(cell)

	var atlas_source := (
		layer.tile_set.get_source(source_id)
		as TileSetAtlasSource
	)

	if atlas_source == null:
		return

	var texture := atlas_source.texture

	if texture == null:
		return

	var region := atlas_source.get_tile_texture_region(atlas_coords)

	var atlas_texture := AtlasTexture.new()
	atlas_texture.atlas = texture
	atlas_texture.region = region

	var highlight := Sprite2D.new()
	highlight.texture = atlas_texture
	highlight.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	highlight.position = layer.map_to_local(cell)

	# Ajustar el sprite al tamaño real de la casilla.
	highlight.scale = Vector2(
		float(layer.tile_set.tile_size.x) / region.size.x,
		float(layer.tile_set.tile_size.y) / region.size.y
	)

	highlight.z_index = 1

	# Shader del destello diagonal.
	var shader := Shader.new()

	shader.code = """
shader_type canvas_item;

void fragment() {
	vec4 tex = texture(TEXTURE, UV) * COLOR;

	float sweep_position = mod(TIME * 1.87 - 0.4, 2.8);
	float diagonal = UV.x + UV.y;

	float band = 1.0 - smoothstep(
		0.0,
		0.18,
		abs(diagonal - sweep_position)
	);

	vec3 highlight_color = vec3(1.0, 0.88, 0.48);

	tex.rgb = mix(
		tex.rgb,
		highlight_color,
		band * 0.9
	);

	COLOR = tex;
}
"""

	var material := ShaderMaterial.new()
	material.shader = shader

	highlight.material = material

	layer.add_child(highlight)

	hook_anchor_highlights.append(highlight)
