extends Area2D
class_name WoodenLog

enum State { GROUNDED, HELD, THROWN }

@export var normal_texture: Texture2D
@export var thrown_texture: Texture2D
@export var throw_speed: float = 380.0
@export var max_throw_distance: float = 220.0

# Adjust this if the log image isn't drawn with the big end pointing RIGHT:
# Big end points RIGHT = 0.0
# Big end points DOWN  = -90.0
# Big end points LEFT  = 180.0
# Big end points UP    = 90.0
@export var sprite_angle_offset_deg: float = 0.0

@onready var log_sprite: Sprite2D = $LogSprite
@onready var shadow: Sprite2D = $Shadow
@onready var hitbox_shape: CollisionShape2D = $HitboxShape
@onready var pickup_shape: CollisionShape2D = $PickupArea/PickupShape

var current_state: State = State.GROUNDED
var throw_direction: Vector2 = Vector2.ZERO
var distance_traveled: float = 0.0
var thrower: Node2D = null

func _ready() -> void:
	set_state(State.GROUNDED)

func set_state(new_state: State) -> void:
	current_state = new_state
	
	match current_state:
		State.GROUNDED:
			# Enable pickup, disable damage hitbox, reset height & rotation
			pickup_shape.set_deferred("disabled", false)
			hitbox_shape.set_deferred("disabled", true)
			if normal_texture:
				log_sprite.texture = normal_texture
			rotation = 0.0
			scale = Vector2.ONE
			log_sprite.position = Vector2.ZERO
			log_sprite.rotation = 0.0
			log_sprite.flip_h = false
			shadow.visible = true
			thrower = null
			
		State.HELD:
			# Disable both pickup and damage hitbox while carried
			pickup_shape.set_deferred("disabled", true)
			hitbox_shape.set_deferred("disabled", true)
			if normal_texture:
				log_sprite.texture = normal_texture
			position = Vector2.ZERO
			rotation = 0.0
			scale = Vector2.ONE
			log_sprite.position = Vector2.ZERO
			log_sprite.rotation = 0.0
			log_sprite.flip_h = false
			shadow.visible = false # Player's own shadow handles grounding
			
		State.THROWN:
			# Enable damage hitbox, disable pickup, elevate sprite above shadow
			pickup_shape.set_deferred("disabled", true)
			hitbox_shape.set_deferred("disabled", false)
			if thrown_texture:
				log_sprite.texture = thrown_texture
			rotation = 0.0
			scale = Vector2.ONE
			log_sprite.position = Vector2(0, -10)
			log_sprite.flip_h = false
			# Rotate the sprite (and hitbox if desired) to match throw_direction
			var flight_angle: float = throw_direction.angle() + deg_to_rad(sprite_angle_offset_deg)
			log_sprite.rotation = flight_angle
			hitbox_shape.rotation = flight_angle
			shadow.visible = true
			distance_traveled = 0.0

func _physics_process(delta: float) -> void:
	if current_state != State.THROWN:
		return
		
	var step: Vector2 = throw_direction * throw_speed * delta
	global_position += step
	distance_traveled += step.length()
	
	# Create a slight parabolic arc (rises mid-throw, drops at the end)
	var progress: float = clamp(distance_traveled / max_throw_distance, 0.0, 1.0)
	var arc_height: float = sin(progress * PI) * 14.0
	log_sprite.position.y = -4.0 - arc_height
	
	if distance_traveled >= max_throw_distance:
		set_state(State.GROUNDED)

# Called by the Player when throwing
func throw(dir: Vector2, level_parent: Node, owner_node: Node2D) -> void:
	thrower = owner_node
	# Set direction FIRST so set_state(State.THROWN) calculates the true angle
	throw_direction = dir.normalized() if dir != Vector2.ZERO else Vector2.DOWN
	
	reparent(level_parent, true)
	# Reset any inherited CarryPoint scale/rotation from reparenting
	scale = Vector2.ONE
	rotation = 0.0
	set_state(State.THROWN)

# --- Collision Handlers ---

func _on_body_entered(body: Node2D) -> void:
	if current_state != State.THROWN or body == thrower:
		return
	_handle_impact(body)

func _on_area_entered(area: Area2D) -> void:
	if current_state != State.THROWN or area == thrower:
		return
	_handle_impact(area)

func _handle_impact(target: Node) -> void:
	# 1. Squash enemies (give enemy scripts a squash() or take_damage() method)
	if target.is_in_group("enemies") and target.has_method("squash"):
		target.squash()
		# Do NOT stop the log here if you want a heavy log to plow through multiple enemies!
		return
		
	# 2. Break fences (give breakable fence scenes a break_apart() method)
	if target.is_in_group("breakable_fences") and target.has_method("break_apart"):
		target.break_apart()
		# Slow the log down slightly after smashing a fence, or drop it:
		set_state(State.GROUNDED)
		return
		
	# 3. Hit a solid wall or unbreakable obstacle -> drop to the ground
	set_state(State.GROUNDED)

# --- Pickup Handler ---

func _on_pickup_area_body_entered(body: Node2D) -> void:
	if current_state == State.GROUNDED and body.has_method("pick_up_log"):
		body.pick_up_log(self)
