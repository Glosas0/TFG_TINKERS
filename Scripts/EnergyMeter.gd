extends Control

@onready var energy_progress: TextureProgressBar = $EnergyProgress
@onready var energy_label: Label = $EnergyLabel


func _ready() -> void:
	update_energy(Global.energy, Global.max_energy)
	Global.energy_changed.connect(_on_energy_changed)


func update_energy(current_energy: int, maximum_energy: int) -> void:
	energy_progress.max_value = maximum_energy
	energy_progress.value = current_energy
	energy_label.text = str(current_energy) + "/" + str(maximum_energy)


func _on_energy_changed(current_energy: int, maximum_energy: int) -> void:
	update_energy(current_energy, maximum_energy)
