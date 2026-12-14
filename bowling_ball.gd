
extends CharacterBody2D

@export_group("Dash")
@export var dash_speed: float = 800.0
@export var warning_duration: float = 1.0
@export var fade_duration: float = 0.2
@export var spawn_margin: float = 64.0
@export var exit_margin: float = 48.0
@export var sprite_angle_offset: float = 90.0

@export_group("Shake")
@export var shake_strength: float = 4.0
@export var shake_degrees: float = 12.0

@export_group("Combat")
@export var damage: int = 1
@export var max_health: int = 3

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var damage_area: Area2D = $DamageArea
@onready var body_shape: CollisionShape2D = $CollisionShape2D
@onready var death_sfx: AudioStreamPlayer2D = $death
@onready var dash_sfx: AudioStreamPlayer2D = $dash

var player: Node2D
var dash_direction := Vector2.ZERO
var shake_sign := 1.0

var health: int = 0
var is_dashing := false
var is_dead := false


func _ready() -> void:
	add_to_group("enemies")
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	health = max_health
	player = get_tree().get_first_node_in_group("player") as Node2D

	damage_area.monitoring = false
	body_shape.disabled = true
	damage_area.body_entered.connect(_on_damage_area_body_entered)

	if is_instance_valid(player):
		add_collision_exception_with(player)

	# Keep art and hitboxes centered on the arrow's position.
	animated_sprite.position = Vector2.ZERO
	animated_sprite.offset = Vector2.ZERO
	animated_sprite.centered = true
	damage_area.position = Vector2.ZERO
	body_shape.position = Vector2.ZERO

	animated_sprite.scale = Vector2.ONE
	animated_sprite.play("arrow")

	call_deferred("_begin_attack")


func _screen_rect() -> Rect2:
	return get_canvas_transform().affine_inverse() * get_viewport_rect()


# WARNING AND ATTACK

func _begin_attack() -> void:
	_death_camera_shake()

	if not is_instance_valid(player):
		queue_free()
		return

	# KEEP THE SPAWN POINT INSIDE THE SCREEN.
	var screen := _screen_rect().grow(-spawn_margin)
	global_position = global_position.clamp(screen.position, screen.end)

	# LOCK THE DIRECTION ONCE.
	var player_body := player.get_node("CollisionShape2D") as Node2D
	dash_direction = global_position.direction_to(player_body.global_position)

	if dash_direction == Vector2.ZERO:
		dash_direction = Vector2.RIGHT

	animated_sprite.global_rotation = dash_direction.angle() + deg_to_rad(sprite_angle_offset)

	var blink_tween := create_tween()
	blink_tween.set_loops()
	blink_tween.set_trans(Tween.TRANS_SINE)
	blink_tween.set_ease(Tween.EASE_IN_OUT)
	blink_tween.tween_property(animated_sprite, "modulate", Color.RED, 0.12)
	blink_tween.tween_property(animated_sprite, "modulate", Color.WHITE, 0.12)

	await get_tree().create_timer(warning_duration).timeout

	blink_tween.kill()

	if not is_inside_tree() or is_dead:
		return

	# Fade 
	var fade_tween := create_tween()
	fade_tween.set_trans(Tween.TRANS_SINE)
	fade_tween.set_ease(Tween.EASE_IN)
	fade_tween.tween_property(animated_sprite, "modulate:a", 0.0, fade_duration)

	await fade_tween.finished

	if not is_inside_tree() or is_dead:
		return

	# Show ball.
	animated_sprite.global_rotation = 0.0
	animated_sprite.modulate = Color.WHITE
	animated_sprite.play("default")

	# Enable collision.
	body_shape.set_deferred("disabled", false)
	damage_area.set_deferred("monitoring", true)

	is_dashing = true

	dash_sfx.play()


# DASH MOVEMENT


func _physics_process(delta: float) -> void:
	if not is_dashing or is_dead:
		return

	global_position += dash_direction * dash_speed * delta

	# Rattle side to side, flipping every physics frame.
	shake_sign = -shake_sign
	animated_sprite.global_position = global_position + dash_direction.orthogonal() * shake_strength * shake_sign
	animated_sprite.global_rotation = deg_to_rad(shake_degrees) * shake_sign

	# Off screen.
	if not _screen_rect().grow(exit_margin).has_point(global_position):
		explode()

# PLAYER DAMAGE


func _on_damage_area_body_entered(body: Node2D) -> void:
	if is_dead or not body.is_in_group("player"):
		return

	if body.has_method("take_damage"):
		body.take_damage(damage, global_position)

	explode()


# ENEMY HEALTH


func take_damage(amount: int = 1) -> void:
	if is_dead:
		return

	health = maxi(health - amount, 0)

	if health <= 0:
		explode()


# EXPLOSION

func explode() -> void:
	if is_dead:
		return

	is_dead = true
	is_dashing = false

	damage_area.set_deferred("monitoring", false)
	body_shape.set_deferred("disabled", true)

	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)

	animated_sprite.position = Vector2.ZERO
	animated_sprite.global_rotation = 0.0
	animated_sprite.modulate = Color.WHITE
	animated_sprite.play("explosion")

	death_sfx.play()

	await animated_sprite.animation_finished

	if death_sfx.playing:
		await death_sfx.finished

	if is_inside_tree():
		queue_free()


func _death_camera_shake() -> void:
	var camera := get_viewport().get_camera_2d()

	if is_instance_valid(camera) and camera.has_method("shake"):
		camera.shake(15.0)
