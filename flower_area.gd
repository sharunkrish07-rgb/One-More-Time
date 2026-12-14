extends Area2D

@export var damage: int = 1


func _ready() -> void:
	add_to_group("flower")
	collision_mask = 0xFFFFFFFF  # detect the player 


func _physics_process(_delta: float) -> void:
	for body in get_overlapping_bodies():
		if body.is_in_group("player") and body.has_method("take_damage"):
			if is_in_group("flower"):
				body.take_damage(damage)
			else:
				body.take_damage(damage, global_position) 
