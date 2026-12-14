
extends Node2D

@export var card_scene: PackedScene
@export var spawn_interval: float = 2.0
@export var spawn_count: int = 2
@export var screen_margin: float = 60.0
@export var min_spawn_distance: float = 250.0

var spawning := false
var speed_multiplier := 1.0
var current_wave := 1
var loop_running := false

var rng := RandomNumberGenerator.new()
var player: Node2D
var cards: Array[Node] = []


func _ready() -> void:
	rng.randomize()


func _process(_delta: float) -> void:
	if is_instance_valid(player) and player.dead:
		stop_wave()
		_clear_spawned()


func start_wave(multiplier: float = 1.0, wave_number: int = 1) -> void:
	speed_multiplier = maxf(multiplier, 0.01)
	current_wave = wave_number
	spawning = true

	start_spawning()


func stop_wave() -> void:
	spawning = false


func start_spawning() -> void:
	if loop_running:
		return

	loop_running = true

	while is_inside_tree() and spawning:
		for i in range(spawn_count):
			if not spawning:
				break

			spawn_enemy()

		var current_interval := spawn_interval

		match current_wave:
			1:
				current_interval = 3.0
			2:
				current_interval = 3.0
			3, 4:
				current_interval = 3.0
			_:
				current_interval = 4.0

		await get_tree().create_timer(
			current_interval / speed_multiplier
		).timeout

	loop_running = false


func spawn_enemy() -> void:
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Node2D

	if card_scene == null or not is_instance_valid(player) or player.dead:
		return

	var card = card_scene.instantiate()
	get_tree().current_scene.add_child(card)

	card.global_position = _get_spawn_position()
	cards.append(card)


func _get_spawn_position() -> Vector2:
	var viewport_size := get_viewport_rect().size
	var inverse := get_viewport().get_canvas_transform().affine_inverse()

	var best_position := player.global_position
	var best_distance := -1.0

	for i in range(50):
		var screen_position := Vector2(
			rng.randf_range(screen_margin, viewport_size.x - screen_margin),
			rng.randf_range(screen_margin, viewport_size.y - screen_margin)
		)

		var world_position: Vector2 = inverse * screen_position
		var distance := world_position.distance_to(player.global_position)

		if distance >= min_spawn_distance:
			return world_position

		if distance > best_distance:
			best_distance = distance
			best_position = world_position

	return best_position


func _clear_spawned() -> void:
	for card in cards:
		if is_instance_valid(card):
			card.queue_free()

	cards.clear()
