
extends CharacterBody2D

@export_group("Combat")
@export var damage: int = 1
@export var damage_interval: float = 0.5

@export_group("Timing")
@export var void_duration: float = 7.0

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var damage_area: Area2D = $Area2D

var touching_player: Node2D
var damage_timer: float = 0.0

var is_active: bool = false
var is_dead: bool = false


func _ready() -> void:
	add_to_group("enemies")

	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING

	damage_area.monitoring = false
	damage_area.body_entered.connect(_on_body_entered)
	damage_area.body_exited.connect(_on_body_exited)

# explode
	animated_sprite.play("explosion")
	await animated_sprite.animation_finished

	if not is_inside_tree():
		return

# regain
	animated_sprite.play("regain")
	await animated_sprite.animation_finished

	if not is_inside_tree():
		return

# 3. void show
	animated_sprite.play("void")
	is_active = true
	damage_area.set_deferred("monitoring", true)

# 7 sec timer
	await get_tree().create_timer(void_duration).timeout

	if is_inside_tree():
		disappear()


func _physics_process(delta: float) -> void:
	if is_dead or not is_active:
		return

	_update_damage(delta)


# take damage

func _update_damage(delta: float) -> void:
	if not is_instance_valid(touching_player):
		return

	damage_timer -= delta

	if damage_timer <= 0.0:
		_hit_player(touching_player)


func _hit_player(body: Node2D) -> void:
	damage_timer = damage_interval
	body.take_damage(damage, global_position)


func _on_body_entered(body: Node2D) -> void:
	if is_dead or not is_active:
		return

	if body.is_in_group("player") and body.has_method("take_damage"):
		touching_player = body
		_hit_player(body)


func _on_body_exited(body: Node2D) -> void:
	if body == touching_player:
		touching_player = null


# DISAPPEAR

func disappear() -> void:
	if is_dead:
		return

	is_dead = true
	is_active = false
	touching_player = null

	damage_area.set_deferred("monitoring", false)
	damage_area.set_deferred("monitorable", false)

	set_collision_layer_value(2, false)
	set_collision_mask(0)

	queue_free()
