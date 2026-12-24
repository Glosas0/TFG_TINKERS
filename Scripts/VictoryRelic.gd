
extends Area2D

var is_collected: bool = false


func _ready() -> void:
	add_to_group("VictoryRelic")
	body_entered.connect(_on_body_entered)

	# La gema permanece oculta hasta derrotar al jefe.
	hide()
	monitoring = false


func unlock_relic() -> void:
	if is_collected:
		return

	show()
	set_deferred("monitoring", true)


func _on_body_entered(body: Node2D) -> void:
	if is_collected:
		return

	if not body.is_in_group("Player"):
		return

	is_collected = true
	set_deferred("monitoring", false)
	hide()

	# Registrar permanentemente la victoria de Mila.
	Global.register_mountain_victory()

	# Notificación de victoria.
	DialogueManager.show_notification(
		"[color=#f2d75c][b]¡Enhorabuena, Mila![/b][/color] "
		+ "Obtuviste [color=green][b]la Gema Esmeralda[/b][/color]\n"
		+ "¡Has superado la Montaña Nubosa!",
		3.0
	)

	await get_tree().create_timer(3.0).timeout

	if not is_inside_tree():
		return

	# Guardar el resultado sin reiniciar estadísticas.
	Global.run_result = "victory"

	# Fundir la música de Peak antes de cambiar de escena.
	var peak = get_tree().current_scene

	if peak.has_method("fade_out_music"):
		await peak.fade_out_music()

	if not is_inside_tree():
		return

	# Mostrar la pantalla final.
	get_tree().change_scene_to_file(
		"res://Scenes/EndScreen.tscn"
	)
