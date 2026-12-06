@tool
extends StaticBody2D
class_name BreakableFence

enum FenceType {
	HORIZONTAL_TOP_1,
	HORIZONTAL_TOP_2,
	HORIZONTAL_TOP_3,
	VERTICAL_LEFT_1,
	VERTICAL_LEFT_2,
	VERTICAL_LEFT_3,
	VERTICAL_RIGHT_1,
	VERTICAL_RIGHT_2,
	VERTICAL_RIGHT_3,
	CORNER_TL_1,
	CORNER_TL_2,
	CORNER_TL_3,
	CORNER_TR_1,
	CORNER_TR_2,
	CORNER_TR_3,
	CORNER_BL_1,
	CORNER_BL_2,
	CORNER_BL_3,
	CORNER_BR_1,
	CORNER_BR_2,
	CORNER_BR_3
}

@export var fence_type: FenceType = FenceType.HORIZONTAL_TOP_1:
	set(value):
		fence_type = value
		_update_fence_visuals()

## Assign an AtlasTexture cropped from your sprite sheet for each fence piece
@export var fence_textures: Dictionary[FenceType, Texture2D] = {}

## Optional: assign a broken post AtlasTexture to leave rubble behind instead of deleting
@export var broken_stump_texture: Texture2D

@onready var fence_sprite: Sprite2D = $FenceSprite
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var splinter_particles: GPUParticles2D = $SplinterParticles

var is_broken: bool = false

func _ready() -> void:
	_update_fence_visuals()

func _update_fence_visuals() -> void:
	if not is_node_ready():
		return
		
	if fence_textures.has(fence_type) and fence_textures[fence_type] != null:
		fence_sprite.texture = fence_textures[fence_type]
		
	if collision_shape and collision_shape.shape is RectangleShape2D:
		var rect: RectangleShape2D = collision_shape.shape.duplicate()
		var type_name: String = FenceType.keys()[fence_type]
		
		if type_name.begins_with("VERTICAL_LEFT"):
			rect.size = Vector2(8, 32)
			collision_shape.position = Vector2(-10, 0) # Aligns with left-edge post in 32x32 tile
		elif type_name.begins_with("VERTICAL_RIGHT"):
			rect.size = Vector2(8, 32)
			collision_shape.position = Vector2(10, 0)  # Aligns with right-edge post in 32x32 tile
		elif type_name.begins_with("CORNER"):
			rect.size = Vector2(20, 20)
			collision_shape.position = Vector2(0, 4)
		else:
			rect.size = Vector2(32, 10)
			collision_shape.position = Vector2(0, 8)   # Aligns with bottom rail of horizontal fence
			
		collision_shape.shape = rect

func break_apart() -> void:
	if is_broken or Engine.is_editor_hint():
		return
	is_broken = true
	
	# 1. Disable collision immediately so the player and thrown log pass through
	collision_shape.set_deferred("disabled", true)
	
	# 2. Swap to broken stump texture if provided, otherwise hide the intact sprite
	if broken_stump_texture:
		fence_sprite.texture = broken_stump_texture
	else:
		fence_sprite.visible = false
		
	# 3. Trigger wood-chip burst
	if splinter_particles:
		splinter_particles.emitting = true
		await get_tree().create_timer(splinter_particles.lifetime).timeout
		
	# 4. Free the node unless a broken stump texture was left behind
	if not broken_stump_texture:
		queue_free()
