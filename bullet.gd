
extends Area2D
@export var speed := 900.0
@export var life_time := 2.0
var direction := Vector2.RIGHT


func _ready() -> void:
	add_to_group("player_bullets")
	rotation = direction.angle()
	body_entered.connect(_on_body_entered)
	await get_tree().create_timer(life_time).timeout
	queue_free()

func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("cards"):
		if body.has_method("take_damage"):
			body.take_damage(1)
		queue_free()
	elif body.is_in_group("enemies"):
		if body.has_method("take_damage"):
			body.take_damage(1)
		elif body.has_method("die"):
			body.die()
		queue_free()
