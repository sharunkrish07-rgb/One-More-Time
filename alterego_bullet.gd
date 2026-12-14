extends Area2D

@export var speed: float = 90.0
@export var low_gravity: float = 30.0
@export var size: float = 1.8
@export var damage: int = 1

var target := Vector2.ZERO
var velocity := Vector2.ZERO
var life: float = 3.0
var is_dead := false
var sprite: AnimatedSprite2D


func _ready() -> void:
	scale = Vector2.ONE * size
	z_index = 10

	sprite = find_children("*", "AnimatedSprite2D", true, false)[0]
	sprite.play("default")

	var time := clampf(global_position.distance_to(target) / speed, 0.5, 3.0)
	velocity = (target - global_position) / time
	velocity.y -= 0.5 * low_gravity * time

	body_entered.connect(_on_hit)
	area_entered.connect(_on_hit)


func _physics_process(delta: float) -> void:
	if is_dead:
		return

	velocity.y += low_gravity * delta
	position += velocity * delta

	life -= delta
	if life <= 0.0:
		die()


func _on_hit(other: Node2D) -> void:
	if is_dead:
		return

	if other.is_in_group("player_bullets"):
		other.queue_free()
		die()
	elif other is PhysicsBody2D or other is TileMapLayer:
		if other.is_in_group("enemies") or other.is_in_group("alteregos"):
			return
		if other.is_in_group("player") and other.has_method("take_damage"):
			other.take_damage(damage)
		die()


func die() -> void:
	is_dead = true
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)

	var frames := sprite.sprite_frames
	if not frames.has_animation("explosion"):
		queue_free()
		return

	frames.set_animation_loop("explosion", false)
	sprite.animation_finished.connect(queue_free)
	sprite.play("explosion")
