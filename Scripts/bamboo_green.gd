
extends "res://Scripts/enemy.gd"

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D

var is_receiving_damage: bool = false
var original_material: Material
var flash_material: ShaderMaterial

var experience_reward: int = 20


func _ready() -> void:
	super._ready()
	add_to_group("Enemy")

	animated_sprite.play("idle")

	setup_damage_shader()

	$AnimatedSprite2D.z_as_relative = false
	$AnimatedSprite2D.z_index = 1

	apply_floor_scaling()


func apply_floor_scaling() -> void:
	var floor_number: int = Global.current_floor
	var tier: int = 0

	if floor_number >= 10:
		tier = 3
	elif floor_number >= 7:
		tier = 2
	elif floor_number >= 4:
		tier = 1

	# Escalar vida, daño y experiencia.
	match tier:
		0:
			max_health = 4
			damage = 2
			experience_reward = 20

		1:
			max_health = 6
			damage = 4
			experience_reward = 30

		2:
			max_health = 12
			damage = 8
			experience_reward = 40

		3:
			max_health = 16
			damage = 16
			experience_reward = 50

	# Aparecer siempre con la vida completa.
	health = max_health

	# Cambiar el color según el envejecimiento de las hojas.
	match tier:
		0:
			# Verde original.
			animated_sprite.modulate = Color.WHITE

		1:
			# Amarillo claro.
			animated_sprite.modulate = Color("#f4e58a")

		2:
			# Marrón claro.
			animated_sprite.modulate = Color("#c69a68")

		3:
			# Rojo.
			animated_sprite.modulate = Color("#e45b55")

	print(
		"Bambú - Piso: ", floor_number,
		" | Vida: ", health, "/", max_health,
		" | Daño: ", damage,
		" | Experiencia: ", experience_reward
	)


func setup_damage_shader() -> void:
	original_material = animated_sprite.material

	var damage_shader = Shader.new()
	damage_shader.code = """
	shader_type canvas_item;

	uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
	uniform vec4 flash_color : source_color = vec4(1.0, 0.85, 0.15, 1.0);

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


func take_damage(amount: int) -> void:
	if is_dead or is_receiving_damage:
		return

	# Calcular el daño real según la vida restante.
	var actual_damage: int = min(amount, health)
	health -= actual_damage

	# Registrar el daño infligido por Mila.
	Global.register_damage_dealt(actual_damage)

	print("Bamboo Green recibe daño: ", actual_damage)
	print("Vida restante: ", health)

	# Notificar el daño.
	DialogueManager.show_notification(
		(
			"[color=#f2d75c][b]Mila[/b][/color] ha infligido "
			+ "[color=#ff6464][b]%d puntos de daño[/b][/color] a "
			+ "[color=#e69b45][b]%s[/b][/color]."
		) % [actual_damage, enemy_display_name],
		1.0,
		false
	)

	# Mostrar el número de daño.
	show_damage_number(actual_damage)

	# Si ha muerto, contabilizarlo una sola vez.
	if health <= 0:
		is_dead = true

		# Registrar la derrota y conceder experiencia.
		Global.register_enemy_defeated()
		Global.gain_experience(experience_reward)

		death_sound.play()
		await die()
		return

	# Si sigue vivo, reproducir el efecto de impacto.
	await play_damage_effect()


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
	damage_label.position = animated_sprite.position + Vector2(-5, -20)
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


func play_damage_effect() -> void:
	if is_receiving_damage:
		return

	is_receiving_damage = true

	animated_sprite.material = flash_material

	var original_position = position

	flash_material.set_shader_parameter("flash_amount", 1.0)

	var flash_tween = create_tween()
	flash_tween.tween_method(
		func(value: float):
			flash_material.set_shader_parameter("flash_amount", value),
		1.0,
		0.0,
		0.22
	)

	var movement_tween = create_tween()
	movement_tween.set_trans(Tween.TRANS_BACK)
	movement_tween.set_ease(Tween.EASE_OUT)

	movement_tween.tween_property(
		self,
		"position",
		original_position - Vector2(0, 5),
		0.07
	)

	movement_tween.tween_property(
		self,
		"position",
		original_position + Vector2(0, 2),
		0.08
	)

	movement_tween.tween_property(
		self,
		"position",
		original_position,
		0.09
	)

	await movement_tween.finished

	flash_tween.kill()
	flash_material.set_shader_parameter("flash_amount", 0.0)

	animated_sprite.material = original_material
	is_receiving_damage = false


func die() -> void:
	# Evitar que Bamboo vuelva a participar en los turnos.
	remove_from_group("Enemy")

	print("Bamboo Green: ¡Desintegrándose!")

	var death_shader = Shader.new()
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

	var death_material = ShaderMaterial.new()
	death_material.shader = death_shader

	animated_sprite.material = death_material

	# Desintegración progresiva.
	var tween = create_tween()

	tween.tween_method(
		func(value: float):
			death_material.set_shader_parameter(
				"dissolve_amount",
				value
			),
		0.0,
		1.0,
		0.65
	)

	await tween.finished

	queue_free()
