class_name BreakableCar
extends StaticBody2D

@export var intact_texture: Texture2D
@export var damaged_stage_1_texture: Texture2D # After Hit 1 (scratched / dented)
@export var damaged_stage_2_texture: Texture2D # After Hit 2 (wrecked / smoking)
@export var particle_tint: Color = Color(0.85, 0.25, 0.2, 1.0) # Match car paint color

@onready var sprite: Sprite2D = $Sprite2D
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var smash_particles: GPUParticles2D = $SmashParticles
@onready var smash_sound: AudioStreamPlayer2D = $SmashSound

var _hits_taken: int = 0
var _is_destroyed: bool = false

func _ready() -> void:
	add_to_group("breakable_cars")
	smash_particles.modulate = particle_tint
	if intact_texture:
		sprite.texture = intact_texture

func take_hit() -> void:
	if _is_destroyed:
		return

	_hits_taken += 1
	_play_hit_sound()

	match _hits_taken:
		1:
			if damaged_stage_1_texture:
				sprite.texture = damaged_stage_1_texture
			_play_hit_shake()
		2:
			if damaged_stage_2_texture:
				sprite.texture = damaged_stage_2_texture
			_play_hit_shake()
		_:
			_destroy_car()

func _play_hit_sound() -> void:
	if smash_sound.stream:
		smash_sound.pitch_scale = randf_range(0.92, 1.08)
		smash_sound.play()
		
func _play_hit_shake() -> void:
	# Quick horizontal rattle + flash so the player feels the impact
	var base_x := sprite.position.x
	var tween := create_tween()
	sprite.modulate = Color(1.5, 1.5, 1.5, 1.0)
	tween.tween_property(sprite, "position:x", base_x + 4.0, 0.04)
	tween.tween_property(sprite, "position:x", base_x - 4.0, 0.04)
	tween.tween_property(sprite, "position:x", base_x, 0.04)
	tween.parallel().tween_property(sprite, "modulate", Color.WHITE, 0.12)

func _destroy_car() -> void:
	_is_destroyed = true
	sprite.visible = false
	collision_shape.set_deferred("disabled", true)

	smash_particles.restart()
	smash_particles.emitting = true
	

	# Wait for particles and sound to finish before freeing the node
	await get_tree().create_timer(0.8).timeout
	queue_free()
