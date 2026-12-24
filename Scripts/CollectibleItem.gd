
@tool
extends Area2D

enum ItemType {
	WOOD,
	METAL,
	FEATHER
}

@export var item_type: ItemType = ItemType.WOOD

@export var item_texture: Texture2D:
	set(value):
		item_texture = value
		update_item_texture()

@export var use_region: bool = false:
	set(value):
		use_region = value
		update_item_texture()

@export var item_region: Rect2 = Rect2(0, 0, 16, 16):
	set(value):
		item_region = value
		update_item_texture()


var collected: bool = false


func _ready() -> void:
	update_item_texture()

	if Engine.is_editor_hint():
		return

	# Comprobar si este objeto ya fue conseguido.
	match item_type:
		ItemType.WOOD:
			if Global.has_wood_piece:
				hide()
				set_deferred("monitoring", false)
				return

		ItemType.METAL:
			if Global.has_metal_piece:
				hide()
				set_deferred("monitoring", false)
				return

		ItemType.FEATHER:
			if Global.has_magic_feather:
				hide()
				set_deferred("monitoring", false)
				return

	body_entered.connect(_on_body_entered)


func update_item_texture() -> void:
	var sprite := get_node_or_null("Sprite2D") as Sprite2D

	if sprite == null:
		return

	sprite.texture = item_texture
	sprite.region_enabled = use_region
	sprite.region_rect = item_region

func _on_body_entered(body: Node2D) -> void:
	print("COLLECTIBLE: algo ha entrado: ", body.name)

	if collected:
		return

	if not body.is_in_group("Player"):
		return

	print("COLLECTIBLE: Mila ha recogido el objeto")
	print("TIPO DE OBJETO: ", item_type)

	collected = true

	var message := ""

	match item_type:
		ItemType.WOOD:
			Global.collect_wood_piece()
			message = "¡Has conseguido la pieza de [color=#B87942]madera[/color]!"

		ItemType.METAL:
			Global.collect_metal_piece()
			message = "¡Has conseguido la pieza de [color=#BFC7D5]metal[/color]!"

		ItemType.FEATHER:
			Global.collect_magic_feather()
			message = "¡Has conseguido la [color=#A78BFA]pluma ancestral[/color]!"

	DialogueManager.show_notification(message, 1.5)
	

	print("ESTADO MADERA: ", Global.has_wood_piece)
	print("ESTADO METAL: ", Global.has_metal_piece)
	print("ESTADO PLUMA: ", Global.has_magic_feather)

	queue_free()
