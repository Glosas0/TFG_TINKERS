
extends Node

var enemies: Array[Node] = []
var player: CharacterBody2D


func _ready() -> void:
	add_to_group("EnemyManager")

	player = get_tree().get_first_node_in_group("Player") as CharacterBody2D

	if player == null:
		push_warning("Enemies: no se encuentra ningún jugador en el grupo Player.")
		return

	check_enemies()


func check_enemies() -> void:
	enemies.clear()

	for enemy in get_tree().get_nodes_in_group("Enemy"):
		if is_instance_valid(enemy):
			enemies.append(enemy)




func process_enemy_turn() -> void:
	print("🔍 Comienza la fase enemiga")

	if not is_instance_valid(player) or not player.is_in_group("Player"):
		return

	check_enemies()

	print("🔍 Enemigos encontrados: ", enemies.size())

	var attackers: Array[Node] = []

	# PRIMERA FASE: movimiento simultáneo.
	for enemy in enemies:
		if not is_instance_valid(player) or not player.is_in_group("Player"):
			return

		if not is_instance_valid(enemy):
			continue

		if not enemy.has_method("process_turn_movement"):
			continue

		var can_attack: bool = enemy.process_turn_movement()

		if can_attack:
			attackers.append(enemy)

	# SEGUNDA FASE: ataques secuenciales.
	for enemy in attackers:
		# Si Mila ha muerto, se cancela toda la fase.
		if not is_instance_valid(player) or not player.is_in_group("Player"):
			return

		if not is_instance_valid(enemy):
			continue

		print("⚔️ Turno de ataque de: ", enemy.name)

		await enemy.execute_turn_attack()

		if not is_inside_tree():
			return

		# Comprobar inmediatamente después del ataque.
		if not is_instance_valid(player) or not player.is_in_group("Player"):
			return

		if not is_instance_valid(enemy):
			continue

		await get_tree().create_timer(0.25).timeout

		if not is_inside_tree():
			return

	print("🔍 Fase enemiga completada")
