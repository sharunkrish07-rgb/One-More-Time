
extends Node

signal wave_started(wave_number: int)
signal wave_finished(wave_number: int)
signal all_waves_finished

@export var intermission_time: float = 2.0
@export var wave_health_reward: int = 1
@export var enemy_death_wait: float = 1.0

@onready var card_spawner = $"../Spawners/card_spawner"
@onready var bowling_ball_spawner = $"../Spawners/BowlingBallSpawner"
@onready var casino_coin_spawner = $"../Spawners/CasinoCoinSpawner"
@onready var flower_spawner = $"../Spawners/FlowerSpawner"
@onready var alterego_spawner = $"../Spawners/AlteregoSpawner"

@onready var wave_clear_sound: AudioStreamPlayer2D = $"wave clear"
@onready var game_done_sound: AudioStreamPlayer2D = $"game done"

@onready var wave_label: Label = $"../UI/WaveLabel"
@onready var timer_label: Label = $"../UI/TimerLabel"

@onready var death_panel: Panel = $"../UI/DeathPanel"
@onready var game_over_label: Label = $"../UI/DeathPanel/GameOverLabel"
@onready var thanks_label: Label = $"../UI/DeathPanel/ThanksLabel"
@onready var restart_button: Button = $"../UI/DeathPanel/RestartButton"

var current_wave := 0
var game_over := false
var player: Node2D
var camera: Camera2D

var waves := [
	{"duration": 20.0, "enemies": ["cards"], "speed": 1.0},
	{"duration": 20.0, "enemies": ["cards"], "speed": 1.15},
	{"duration": 20.0, "enemies": ["casino"], "speed": 1.0},
	{"duration": 20.0, "enemies": ["cards", "casino"], "speed": 0.90},
	{"duration": 25.0, "enemies": ["cards", "casino", "bowling"], "speed": 1.35},
	{"duration": 30.0, "enemies": ["cards", "casino", "bowling", "alterego"], "speed": 1.45},
	{"duration": 30.0, "enemies": ["cards", "casino", "bowling", "alterego"], "speed": 1.5},
	{"duration": 30.0, "enemies": ["cards", "casino", "bowling", "alterego"], "speed": 1.7},
	{"duration": 35.0, "enemies": ["cards", "casino", "bowling", "alterego", "flower"], "speed": 1.7},
	{"duration": 35.0, "enemies": ["cards", "casino", "bowling", "alterego", "flower"], "speed": 1.9},
	{"duration": 20.0, "enemies": ["cards", "casino", "bowling", "alterego", "flower"], "speed": 2.2}
]


func _ready() -> void:
	death_panel.hide()
	thanks_label.hide()

	camera = get_viewport().get_camera_2d()

	if not restart_button.pressed.is_connected(_on_restart_button_pressed):
		restart_button.pressed.connect(_on_restart_button_pressed)

	player = get_tree().get_first_node_in_group("player") as Node2D

	if not is_instance_valid(player):
		push_error("WaveManager: Player not found!")
		return

	if player.has_signal("died"):
		if not player.died.is_connected(_on_player_died):
			player.died.connect(_on_player_died)
	else:
		push_error("WaveManager: Player has no died signal!")

	stop_all_spawners()
	start_next_wave()


# CAMERA SHAKE

func shake_camera(amount: float, duration: float) -> void:
	if not is_instance_valid(camera):
		camera = get_viewport().get_camera_2d()

	if not is_instance_valid(camera):
		return

	var elapsed := 0.0

	while elapsed < duration:
		if not is_instance_valid(camera):
			return

		camera.shake(amount)

		await get_tree().create_timer(0.08).timeout
		elapsed += 0.08


# START NEXT WAVE

func start_next_wave() -> void:
	if game_over:
		return

	if current_wave >= waves.size():
		show_victory()
		return

	current_wave += 1

	var wave_data: Dictionary = waves[current_wave - 1]

	wave_label.text = "WAVE %d / %d" % [current_wave, waves.size()]

	print("WAVE ", current_wave, " STARTED!")

	configure_wave(wave_data)
	wave_started.emit(current_wave)

	var remaining_time: float = wave_data["duration"]

	while remaining_time > 0.0:
		if game_over or not is_inside_tree():
			return

		timer_label.text = "%02d:%02d" % [
			int(remaining_time) / 60,
			int(remaining_time) % 60
		]

		await get_tree().create_timer(1.0).timeout
		remaining_time -= 1.0

	if game_over or not is_inside_tree():
		return

	timer_label.text = "00:00"

	stop_all_spawners()

	wave_clear_sound.play()

	kill_remaining_enemies()

	wave_finished.emit(current_wave)

	print("WAVE ", current_wave, " FINISHED!")

	if is_instance_valid(player) and player.has_method("gain_wave_health"):
		var reward := wave_health_reward

		if current_wave >= 6:
			reward = 2

		for i in range(reward):
			player.gain_wave_health()

		print("HEALTH REWARD: ", reward)

	await get_tree().create_timer(enemy_death_wait).timeout

	if game_over or not is_inside_tree():
		return

	if current_wave < waves.size():
		timer_label.text = "NEXT WAVE"

		await get_tree().create_timer(intermission_time).timeout

		if game_over or not is_inside_tree():
			return

		start_next_wave()
	else:
		show_victory()


# CONFIGURE WAVE

func configure_wave(data: Dictionary) -> void:
	stop_all_spawners()

	var enemies: Array = data["enemies"]
	var speed: float = data["speed"]

	card_spawner.spawn_count = 1
	casino_coin_spawner.spawn_count = 1

	if current_wave == 1:
		card_spawner.spawn_count = 4
	elif current_wave == 2:
		card_spawner.spawn_count = 3
	elif current_wave == 3:
		casino_coin_spawner.spawn_count = 4

	if "cards" in enemies:
		card_spawner.start_wave(speed, current_wave)

	if "casino" in enemies:
		casino_coin_spawner.start_wave(speed, current_wave)

	if "bowling" in enemies:
		bowling_ball_spawner.start_wave(speed)

	if "alterego" in enemies:
		alterego_spawner.start_wave(speed)

	if "flower" in enemies:
		flower_spawner.start_wave(speed)


# STOP ALL SPAWNERS

func stop_all_spawners() -> void:
	card_spawner.stop_wave()
	casino_coin_spawner.stop_wave()
	bowling_ball_spawner.stop_wave()
	alterego_spawner.stop_wave()
	flower_spawner.stop_wave()


# KILL REMAINING ENEMIES

func kill_remaining_enemies() -> void:
	var enemy_groups: Array[String] = [
		"enemies",
		"cards",
		"casino",
		"bowling",
		"alterego",
		"alteregos",
		"flower"
	]

	var enemies_to_kill: Array[Node] = []

	for group_name in enemy_groups:
		for enemy in get_tree().get_nodes_in_group(group_name):
			if is_instance_valid(enemy) and not enemies_to_kill.has(enemy):
				enemies_to_kill.append(enemy)

	for enemy in enemies_to_kill:
		if not is_instance_valid(enemy):
			continue

		if enemy.has_method("die"):
			enemy.die()

		elif enemy.has_method("take_damage"):
			enemy.take_damage(999999)

		else:
			push_warning(
				"Enemy has no die() or take_damage() method: " +
				enemy.name
			)

	for bullet in get_tree().get_nodes_in_group("enemy_bullets"):
		if is_instance_valid(bullet):
			bullet.queue_free()




# REMOVE ALL ENEMIES

func remove_all_enemies() -> void:
	var groups_to_clear: Array[String] = [
		"enemies",
		"cards",
		"casino",
		"bowling",
		"alterego",
		"alteregos",
		"flower",
		"enemy_bullets"
	]

	var nodes_to_remove: Array[Node] = []

	for group_name in groups_to_clear:
		for node in get_tree().get_nodes_in_group(group_name):
			if is_instance_valid(node) and not nodes_to_remove.has(node):
				nodes_to_remove.append(node)

	for node in nodes_to_remove:
		if is_instance_valid(node):
			node.queue_free()


# DISABLE PLAYER

func disable_player() -> void:
	if not is_instance_valid(player):
		return

	if player.has_method("set_gameplay_enabled"):
		player.set_gameplay_enabled(false)
	else:
		player.set_process(false)
		player.set_physics_process(false)
		player.set_process_input(false)
		player.set_process_unhandled_input(false)

		if player is CharacterBody2D:
			player.velocity = Vector2.ZERO


# END

func end_game() -> void:
	if game_over:
		return

	game_over = true

	stop_all_spawners()
	remove_all_enemies()
	disable_player()


# PLAYER DIED

func _on_player_died() -> void:
	if game_over:
		return

	end_game()

	shake_camera(17.0, 0.5)

	death_panel.show()

	game_over_label.text = "GAME OVER!!!"
	game_over_label.show()
	thanks_label.hide()




func show_victory() -> void:
	if game_over:
		return

	end_game()

	game_done_sound.play()

	shake_camera(30.0, 0.5)

	death_panel.show()

	game_over_label.text = "YOU DID IT!"
	game_over_label.show()

	thanks_label.text = "THANKS FOR PLAYING"
	thanks_label.show()

	wave_label.text = "SUUUPER!"

	all_waves_finished.emit()




# RESTART

func _on_restart_button_pressed() -> void:
	get_tree().reload_current_scene()
