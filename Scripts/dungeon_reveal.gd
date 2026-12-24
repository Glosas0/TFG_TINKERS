extends CanvasLayer

@onready var overlay: ColorRect = $WhiteOverlay


func _ready() -> void:
	# El blanco local ya no es necesario.
	overlay.visible = false

	# Retiramos el blanco global para revelar la mazmorra.
	await SceneTransition.fade_from_white(0.8)
