
extends Label

signal dialogue_finished

@export var letter_delay: float = 0.05

@onready var sound_1: AudioStreamPlayer2D = $"1"
@onready var sound_2: AudioStreamPlayer2D = $"2"
@onready var sound_3: AudioStreamPlayer2D = $"3"


func _ready() -> void:
	hide()
	text = ""


func play_dialogue() -> void:
	show()

	await type_text("UH!", sound_1)

	await get_tree().create_timer(1.0).timeout

	await type_text("IT'S A GAME MACHINE", sound_2)

	await get_tree().create_timer(2.0).timeout

	await type_text("LETS TRY THIS GAME!", sound_3)

	await get_tree().create_timer(2.0).timeout

	hide()
	dialogue_finished.emit()


func type_text(message: String, sound: AudioStreamPlayer2D) -> void:
	text = ""

	sound.stop()

	for character in message:
		text += character

		if character != " " and character not in [".", ",", "!", "?"]:
			sound.play()

		await get_tree().create_timer(letter_delay).timeout

	sound.stop()
