
extends CharacterBody2D

@onready var death_sfx: AudioStreamPlayer2D = $death


@export_group("Movement")
@export var move_speed: float = 110.0
@export var wander_interval: float = 2.0
@export var acceleration: float = 500.0

@export_group("Shooting")
@export var bullet_scene: PackedScene
@export var shoot_interval: float = 1.5

@export_group("Health")
@export var max_health: int = 1

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var bullet_spawn: Marker2D = $Area2D/Marker2D

var player: Node2D
var current_bullet: Node
var health: int
var is_dead := false
var game_ended := false

var wander_direction := Vector2.ZERO
var wander_timer: float = 0.0
var shoot_timer: float = 0.0


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("alteregos")

	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING

	player = get_tree().get_first_node_in_group("player") as Node2D

	health = max_health
	shoot_timer = shoot_interval

	_choose_wander_direction()
	animated_sprite.play("default")


func _physics_process(delta: float) -> void:
	if is_dead or game_ended:
		return

	animated_sprite.play("default")

	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Node2D

	wander_timer -= delta

	if wander_timer <= 0.0:
		_choose_wander_direction()

	velocity = velocity.move_toward(
		wander_direction * move_speed,
		acceleration * delta
	)

	move_and_slide()

	if absf(velocity.x) > 5.0:
		animated_sprite.flip_h = velocity.x < 0.0

	# ONLY SHOOT WHEN THE PREVIOUS BULLET IS GONE
	if not is_instance_valid(current_bullet):
		shoot_timer -= delta

		if shoot_timer <= 0.0:
			shoot()
			shoot_timer = shoot_interval


func _choose_wander_direction() -> void:
	wander_timer = randf_range(
		wander_interval * 0.5,
		wander_interval
	)

	if randf() < 0.2:
		wander_direction = Vector2.ZERO
	else:
		wander_direction = Vector2.RIGHT.rotated(
			randf_range(-PI, PI)
		)


func shoot() -> void:
	if is_dead or game_ended:
		return

	if bullet_scene == null or not is_instance_valid(player):
		return

	current_bullet = bullet_scene.instantiate()

	current_bullet.add_to_group("enemy_bullets")

	current_bullet.position = bullet_spawn.global_position
	current_bullet.target = player.global_position

	get_tree().current_scene.add_child(current_bullet)


func take_damage(amount: int = 1) -> void:
	if is_dead or game_ended:
		return

	health -= amount

	if health <= 0:
		die()


func die() -> void:
	death_sfx.play()
	_death_camera_shake()
	if is_dead:
		return

	is_dead = true
	velocity = Vector2.ZERO

	remove_from_group("enemies")
	remove_from_group("alteregos")

	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)

	$Area2D.set_deferred("monitoring", false)
	$Area2D.set_deferred("monitorable", false)

	var frames := animated_sprite.sprite_frames

	if not frames.has_animation("explosion"):
		queue_free()
		return

	frames.set_animation_loop("explosion", false)

	animated_sprite.animation_finished.connect(queue_free)
	animated_sprite.play("explosion")


func _death_camera_shake() -> void:
	var camera := get_viewport().get_camera_2d()

	if is_instance_valid(camera) and camera.has_method("shake"):
		camera.shake(15.0)
