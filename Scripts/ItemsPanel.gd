extends HBoxContainer

const GREY := Color(0.355, 0.355, 0.355, 0.09)
const NORMAL := Color.WHITE


func _ready() -> void:
	print("ITEMS PANEL INICIADO")

	Global.item_progress_changed.connect(update_items)
	update_items()


func update_items() -> void:
	print("ACTUALIZANDO ICONOS")

	$WoodIcon.modulate = NORMAL if Global.has_wood_piece else GREY
	$MetalIcon.modulate = NORMAL if Global.has_metal_piece else GREY
	$FeatherIcon.modulate = NORMAL if Global.has_magic_feather else GREY
