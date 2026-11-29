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

var last_animation: String = "walk_down"

var is_jumping: bool = false
const JUMP_RANGE: int = 2
const JUMP_DURATION: float = 0.4
const JUMP_HEIGHT: float = 24.0


func _physics_process(delta):
	# Decrementar el cooldown de auto-walk
	if auto_walk_cooldown > 0:
		auto_walk_cooldown -= delta
	
	player_input()

func player_input() -> void:
	if is_action_locked:
		# Si intentas atacar mientras estás bloqueado, mostrar mensaje
		if Input.is_action_just_pressed("attack"):
			print("⚠️ No puedes atacar ahora mismo. Debe acabar el flujo de combate (turno del prota y del enemigo).")
		return
	
	var input_dir = Vector2.ZERO
	var is_auto_walking = Input.is_action_pressed("auto_walk")
	
	# Comprobar si el grid está activo (modo puntería)
	var grid_active = false
	if $FacingIndicator:
		grid_active = $FacingIndicator.show_indicator

	# Comprobar si el gancho está desplegado
	var hook_active = $Hook.path.size() > 0

	# No permitir cambiar la dirección con el grid mientras el gancho está activo
	if hook_active:
		grid_active = true
	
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
	
	# ATAQUE que usa la dirección actual
	if Input.is_action_just_pressed("attack"):
		try_attack(facing_direction)
	# ATAQUE CON MAZO
	if Input.is_action_just_pressed("hammer_attack"):
		try_hammer_attack(facing_direction)
	# Salto
	if Input.is_action_just_pressed("jump"):
		perform_jump(facing_direction)
	
	# Gancho
	if Input.is_action_just_pressed("hook_drag"):
		$Hook.engage_enemy()
	if Input.is_action_just_pressed("hook_release"):
		$Hook.release_enemy()
	if Input.is_action_just_pressed("hook_attract"):
		$Hook.attract_selected_enemy()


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
	
	# Movimiento y salto automático dentro de Canopy.
	if is_in_canopy:
		var canopy = get_node_or_null("/root/Hub/Canopy")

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

	# NUEVO: Comprobar si hay un enemigo en la casilla destino
	for enemy in get_tree().get_nodes_in_group("Enemy"):
		if is_instance_valid(enemy):
			if enemy.global_position.distance_to(target_pos) < 10.0:
				return  # Casilla ocupada por enemigo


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
						position += grid_movement
						player_moved.emit()
				return
	
	update_animation(direction)
	position += grid_movement
	player_moved.emit()

func try_attack(direction: Vector2) -> void:
	if $Hook.path.size() > 0:
		return
	
	# 1. BLOQUEAR INPUTS AL INICIO
	print("🔒 BLOQUEANDO INPUTS - Inicio del turno del jugador")
	is_action_locked = true

	var space_rid = get_world_2d().space
	var space_state = PhysicsServer2D.space_get_direct_state(space_rid)
	var query = PhysicsRayQueryParameters2D.create(global_position, global_position + Vector2(48, 48) * direction)
	query.exclude = [get_rid()]
	var result = space_state.intersect_ray(query)
	
	print("❤️ Vida actual: ", Global.health)

	if not result.is_empty():
		if result.collider.is_in_group("Enemy"):
			if randf() < 0.92:
				await result.collider.take_damage(1)
				print("⚔️ ¡Golpeaste al enemigo!")
			else:
				print("❌ ¡Has fallado el ataque!")
	
	# 2. Esperar directamente a que los enemigos terminen su turno
	print("⏳ Esperando a que los enemigos terminen su turno...")
	var enemies_node = get_tree().get_first_node_in_group("EnemyManager")
	if enemies_node:
		await enemies_node.process_enemy_turn()
		print("✅ Enemigos terminaron su turno")
	
	# 3. Pequeña pausa de transición y DESBLOQUEAR
	await get_tree().create_timer(0.1).timeout
	print("🔓 DESBLOQUEANDO INPUTS - Flujo de combate completado")
	is_action_locked = false


func try_hammer_attack(direction: Vector2) -> void:
	if is_action_locked:
		return

	if $Hook.path.size() > 0:
		return

	is_action_locked = true

	var animation_name = get_hammer_animation(direction)
	animated_sprite.play(animation_name)

	# Esperar hasta el tercer fotograma (índice 2).
	while animated_sprite.animation == animation_name and animated_sprite.frame < 2:
		await animated_sprite.frame_changed

	# Comprobar y destruir la pared en el momento del impacto.
	if animated_sprite.animation == animation_name:
		destroy_wall_in_front(direction)

	# Esperar a que termine la animación.
	if animated_sprite.animation == animation_name:
		await animated_sprite.animation_finished
		
	# Volver a la animación de andar en la misma dirección.
	update_animation(direction)

	# Turno de los enemigos.
	var enemies_node = get_tree().get_first_node_in_group("EnemyManager")
	if enemies_node:
		await enemies_node.process_enemy_turn()

	await get_tree().create_timer(0.1).timeout

	is_action_locked = false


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



func destroy_wall_in_front(direction: Vector2) -> void:
	var walls = get_node_or_null("/root/Hub/Walls")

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

	# Destruir el bloque golpeado.
	walls.erase_cell(wall_cell)

	print("=== TILES ANTES DEL SEGUNDO GOLPE ===")
	print("Arriba: ", walls.get_cell_atlas_coords(wall_cell + Vector2i(0, -1)))
	print("Abajo: ", walls.get_cell_atlas_coords(wall_cell + Vector2i(0, 1)))
	print("Arriba derecha: ", walls.get_cell_atlas_coords(wall_cell + Vector2i(1, -1)))
	print("Abajo derecha: ", walls.get_cell_atlas_coords(wall_cell + Vector2i(1, 1)))
	print("Derecha: ", walls.get_cell_atlas_coords(wall_cell + Vector2i(1, 0)))
	print("Dos a la derecha: ", walls.get_cell_atlas_coords(wall_cell + Vector2i(2, 0)))
	print("Arriba dos a la derecha: ", walls.get_cell_atlas_coords(wall_cell + Vector2i(2, -1)))
	print("Abajo dos a la derecha: ", walls.get_cell_atlas_coords(wall_cell + Vector2i(2, 1)))
	


	# Abertura en una pared derecha.
	if step_direction == Vector2i.RIGHT:
		var arriba = wall_cell + Vector2i(0, -1)
		var arriba_derecha = wall_cell + Vector2i(1, -1)
		var derecha = wall_cell + Vector2i(1, 0)
		var abajo_derecha = wall_cell + Vector2i(1, 1)
		var abajo = wall_cell + Vector2i(0, 1)

			# Comprobar si el siguiente bloque ya no es destructible.
		var siguiente_cell = wall_cell + Vector2i(1, 0)
		var siguiente_tile = walls.get_cell_tile_data(siguiente_cell)
		
		var penultimo_siguiente_cell = wall_cell + Vector2i(2, 0)
		var penultimo_siguiente_tile = walls.get_cell_tile_data(penultimo_siguiente_cell)

		var es_penultimo_bloque = (
			siguiente_tile != null
			and siguiente_tile.get_custom_data("Destructible") == true
			and (
				penultimo_siguiente_tile == null
				or penultimo_siguiente_tile.get_custom_data("Destructible") != true
			)
		)
		
		var es_ultimo_bloque = (
			siguiente_tile == null
			or siguiente_tile.get_custom_data("Destructible") != true
		)

		if es_ultimo_bloque:
			update_wall_tile(walls, arriba, source_id, Vector2i(2, 44))
			update_wall_tile(walls, arriba_derecha, source_id, Vector2i(4, 43))
			update_wall_tile(walls, derecha, source_id, Vector2i(2, 43))
			update_wall_tile(walls, abajo_derecha, source_id, Vector2i(4, 42))
			update_wall_tile(walls, abajo, source_id, Vector2i(2, 42))
		
		elif es_penultimo_bloque:
			# Piezas especiales del penúltimo bloque.
			update_wall_tile(walls, arriba, source_id, Vector2i(1, 44))
			update_wall_tile(walls, arriba_derecha, source_id, Vector2i(5, 43))
			update_wall_tile(walls, derecha, source_id, Vector2i(3, 44))
			update_wall_tile(walls, abajo_derecha, source_id, Vector2i(5, 42))
			update_wall_tile(walls, abajo, source_id, Vector2i(1, 42))
		
		else:
			# Bloques iniciales e intermedios.
			if walls.get_cell_atlas_coords(arriba) == Vector2i(3, 43):
				update_wall_tile(walls, arriba, source_id, Vector2i(1, 44))
			else:
				update_wall_tile(walls, arriba, source_id, Vector2i(0, 44))

			update_wall_tile(walls, arriba_derecha, source_id, Vector2i(3, 43))
			update_wall_tile(walls, derecha, source_id, Vector2i(0, 43))
			update_wall_tile(walls, abajo_derecha, source_id, Vector2i(3, 42))

			if walls.get_cell_atlas_coords(abajo) == Vector2i(3, 42):
				update_wall_tile(walls, abajo, source_id, Vector2i(1, 42))
			else:
				update_wall_tile(walls, abajo, source_id, Vector2i(0, 42))



		


	print("¡Pared destruida en la casilla: ", wall_cell, "!")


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



func take_damage(damage_taken: int) -> void:
	# ⚠️ NO bloqueamos ni desbloqueamos aquí
	# try_attack() mantiene el bloqueo durante todo el turno del enemigo
	
	var vida_anterior = Global.health
	Global.health -= damage_taken
	
	print("💥 ¡Recibiste ", damage_taken, " de daño!")
	print("❤️ Vida: ", vida_anterior, " → ", Global.health)
	
	if Global.health <= 0:
		print("💀 ¡Has muerto!")
		get_tree().reload_current_scene()
	else:
		$AnimationPlayer.play("Hit")
		# ESPERAR a que termine la animación de daño del jugador
		await $AnimationPlayer.animation_finished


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



func perform_jump(direction: Vector2, allow_ground: bool = true, nearest_first: bool = false) -> void:
	if is_jumping or is_action_locked:
		return

	if not is_in_canopy:
		return

	if $Hook.path.size() > 0:
		return

	if direction == Vector2.ZERO:
		direction = facing_direction

	var step_direction := Vector2i(
		int(sign(direction.x)),
		int(sign(direction.y))
	)

	var canopy = get_node_or_null("/root/Hub/Canopy")
	var ground = get_node_or_null("/root/Hub/Ground")
	var walls = get_node_or_null("/root/Hub/Walls")

	if canopy == null or ground == null or walls == null:
		return

	var start_cell = canopy.local_to_map(
		canopy.to_local(global_position)
	)

	var target_layer: TileMapLayer = null
	var target_cell := Vector2i.ZERO

	# Buscar primero el destino más lejano.
	for distance in range(JUMP_RANGE, 0, -1):
		var candidate_cell = start_cell + step_direction * distance

		# Comprobar si existe una plataforma en Canopy.
		if canopy.get_cell_source_id(candidate_cell) != -1:
			target_layer = canopy
			target_cell = candidate_cell
			break

		# Comprobar Ground solamente si el salto lo permite.
		if allow_ground:
			if ground.get_cell_source_id(candidate_cell) != -1:
				if walls.get_cell_source_id(candidate_cell) == -1:
					target_layer = ground
					target_cell = candidate_cell
					break

	# Si no hay destino válido, cancelar el salto.
	if target_layer == null:
		print("No alcanzas con ese salto")
		return



	var target_position = target_layer.to_global(
		target_layer.map_to_local(target_cell)
	)

	# Mantener el ajuste de posición de los pies.
	target_position.x -= 48.0 * 0.042
	target_position.y -= 48.0 * 0.2

	# Comprobar que no haya enemigos en el destino.
	for enemy in get_tree().get_nodes_in_group("Enemy"):
		if is_instance_valid(enemy):
			if enemy.global_position.distance_to(target_position) < 10.0:
				return

	# Iniciar salto.
	is_jumping = true
	is_action_locked = true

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

	player_moved.emit()

	is_jumping = false
	is_action_locked = false
