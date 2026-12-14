
extends CharacterBody2D

@export_group("Movement")
@export var speed: float = 220.0
@export var zigzag_strength: float = 180.0
@export var zigzag_frequency: float = 5.0
@export var acceleration: float = 1200.0

@export_group("Combat")
@export var damage: int = 1
@export var max_health: int = 1
@export var damage_interval: float = 0.5

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var damage_area: Area2D = $DamageArea
@onready var death_sfx: AudioStreamPlayer2D = $death

var player: Node2D
var touching_player: Node2D

var health: int = 0
var damage_timer: float = 0.0
var zigzag_time: float = 0.0
var side_bias: float = 0.0

var is_dead: bool = false


func _ready() -> void:
	_fit_damage_area()
	add_to_group("enemies")

	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING

	health = max_health
	side_bias = randf_range(-0.2, 0.2)

	animated_sprite.play("default")

	damage_area.body_entered.connect(_on_body_entered)
	damage_area.body_exited.connect(_on_body_exited)


func _physics_process(delta: float) -> void:
	if is_dead:
		return

	_update_damage(delta)

	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Node2D

		if player == null:
			velocity = Vector2.ZERO
			return

		_link_player()

	var offset: Vector2 = _center(player) - _center(self)
	var distance: float = offset.length()

	if distance <= 1.0:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	var to_player: Vector2 = offset / distance
	var sideways := Vector2(-to_player.y, to_player.x)

	zigzag_time += delta
	var wave := sin(zigzag_time * zigzag_frequency + side_bias)

	var desired := (
		to_player * speed
		+ sideways * wave * zigzag_strength
	)

	var zigzag_fade := clampf(distance / 100.0, 0.25, 1.0)

	desired = (
		to_player * speed
		+ sideways * wave * zigzag_strength * zigzag_fade
	)

	velocity = velocity.move_toward(desired, acceleration * delta)

	move_and_slide()

	if absf(velocity.x) > 10.0:
		animated_sprite.flip_h = velocity.x < 0.0


# PLAYER CONNECTION

func _link_player() -> void:
	var body := player as PhysicsBody2D
	if body:
		collision_mask |= body.collision_layer
		body.collision_mask |= collision_layer
		damage_area.collision_mask = body.collision_layer


func _center(node: Node2D) -> Vector2:
	var shape := node.get_node_or_null("CollisionShape2D") as Node2D
	return shape.global_position if shape else node.global_position


# HEALTH SYSTEM

func take_damage(amount: int = 1) -> void:
	if is_dead:
		return

	health = maxi(health - amount, 0)

	if health <= 0:
		die()


func die() -> void:
	if is_dead:
		return

	is_dead = true

	_death_camera_shake()

	velocity = Vector2.ZERO
	touching_player = null

	remove_from_group("enemies")

	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)

	damage_area.set_deferred("monitoring", false)
	damage_area.set_deferred("monitorable", false)

	set_collision_layer_value(2, false)
	set_collision_mask(0)

	death_sfx.play()

	animated_sprite.play("explosion")

	await animated_sprite.animation_finished

	if death_sfx.playing:
		await death_sfx.finished

	if is_inside_tree():
		queue_free()


# CONTACT DAMAGE
func _update_damage(delta: float) -> void:
	if not is_instance_valid(touching_player) or is_dead:
		return

	damage_timer -= delta

	if damage_timer <= 0.0:
		_hit(touching_player)


func _hit(body: Node2D) -> void:
	damage_timer = damage_interval
	var from := body.global_position + (_center(self) - _center(body))
	body.take_damage(damage, from)


func _on_body_entered(body: Node2D) -> void:
	if is_dead:
		return

	if body.is_in_group("player") and body.has_method("take_damage"):
		touching_player = body
		_hit(body)


func _on_body_exited(body: Node2D) -> void:
	if body == touching_player:
		touching_player = null


# 30% BIGGER DAMAGE AREA
func _fit_damage_area() -> void:
	var body_shape := get_node_or_null("CollisionShape2D") as CollisionShape2D
	var hit_shapes := damage_area.find_children("*", "CollisionShape2D", false, false)

	if body_shape == null or hit_shapes.is_empty():
		push_warning("Missing CollisionShape2D on " + name)
		return

	var hit_shape := hit_shapes[0] as CollisionShape2D
	hit_shape.shape = body_shape.shape
	hit_shape.global_transform = body_shape.global_transform
	hit_shape.scale *= 1.3
	hit_shape.disabled = false


func _death_camera_shake() -> void:
	var camera := get_viewport().get_camera_2d()

	if is_instance_valid(camera) and camera.has_method("shake"):
		camera.shake(15.0)
