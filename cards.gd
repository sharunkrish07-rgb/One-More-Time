
extends CharacterBody2D

@onready var death_sfx: AudioStreamPlayer2D = $death

@export_group("Combat")
@export var speed: float = 150.0
@export var damage: int = 1
@export var max_health: int = 1
@export var damage_interval: float = 0.5

@export_group("Separation")
@export var separation_radius: float = 45.0
@export var separation_strength: float = 1.5
@export_range(0.0, 1.0) var near_separation: float = 0.35

@export_group("Surround")
@export var flank_strength: float = 1.2
@export var commit_distance: float = 60.0
@export var contact_range: float = 25.0
@export var acceleration: float = 1200.0

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var damage_area: Area2D = $Area2D

var health: int
var player: Node2D
var touching_player: Node2D
var damage_timer: float = 0.0
var side_bias: float = 0.0
var speed_variation: float = 1.0
var is_dead: bool = false


func _ready() -> void:
	_fit_damage_area()
	add_to_group("cards")
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING

	health = max_health

	animated_sprite.play("default")

	side_bias = randf_range(-0.25, 0.25)
	speed_variation = randf_range(0.9, 1.1)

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
	var desired := Vector2.ZERO

	if distance > 2.0:
		desired = _steer(offset / distance, distance) * speed * speed_variation

	velocity = velocity.move_toward(desired, acceleration * delta)
	move_and_slide()

	if absf(velocity.x) > 10.0:
		animated_sprite.flip_h = velocity.x < 0.0


func _death_camera_shake() -> void:
	var camera := get_viewport().get_camera_2d()

	if is_instance_valid(camera) and camera.has_method("shake"):
		camera.shake(15.0)

func take_damage(amount: int = 1) -> void:
	if is_dead:
		return

	health = maxi(health - amount, 0)

	if health <= 0:
		die()


func die() -> void:
	death_sfx.play()
	_death_camera_shake()
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	if is_dead:
		return

	is_dead = true
	velocity = Vector2.ZERO
	remove_from_group("cards")
	damage_area.set_deferred("monitoring", false)
	damage_area.set_deferred("monitorable", false)
	set_collision_layer_value(2, false)
	set_collision_mask_value(1, false)
	animated_sprite.play("explosion")
	await animated_sprite.animation_finished
	queue_free()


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


# MOVEMENT AND SURROUND


func _steer(to_player: Vector2, distance: float) -> Vector2:
	var from_player: Vector2 = -to_player
	var player_center: Vector2 = _center(player)
	var my_center: Vector2 = _center(self)
	var my_angle: float = from_player.angle()
	var angle_push: float = 0.0
	var separation := Vector2.ZERO

	for other: Node2D in get_tree().get_nodes_in_group("cards"):
		if other == self:
			continue

		var tie: float = 1.0 if get_instance_id() > other.get_instance_id() else -1.0

		var other_angle: float = (_center(other) - player_center).angle()
		var diff: float = wrapf(my_angle - other_angle, -PI, PI)
		var side: float = tie if absf(diff) < 0.01 else signf(diff)
		var crowding: float = 1.0 - absf(diff) / PI
		angle_push += side * crowding * crowding

		var away: Vector2 = my_center - _center(other)
		var gap: float = away.length()

		if gap < separation_radius:
			var away_dir: Vector2 = away / gap if gap > 0.01 else Vector2.RIGHT * tie
			separation += away_dir * (1.0 - gap / separation_radius)

	var flank_fade: float = smoothstep(commit_distance, commit_distance * 2.5, distance)
	var tangent: Vector2 = from_player.rotated(PI / 2.0)
	var flank: float = (clampf(angle_push, -1.0, 1.0) + side_bias) * flank_strength * flank_fade

	separation = separation.limit_length(1.0)
	var along: float = separation.dot(to_player)

	if along < 0.0:
		separation -= to_player * along

	var closeness: float = smoothstep(contact_range, commit_distance, distance)
	var weight: float = separation_strength * lerpf(near_separation, 1.0, closeness)
	return (to_player + tangent * flank + separation * weight).normalized()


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
