extends Area2D
class_name WoodenLog

enum State { GROUNDED, HELD, SWINGING, THROWN }

@export var normal_texture: Texture2D
@export var thrown_texture: Texture2D
@export var throw_speed: float = 220.0
@export var max_throw_distance: float = 90.0
@export var shadow_ground_offset: float = 6.0  # Distance below log when resting on ground
@export var shadow_throw_offset: float = 14.0  # Extra downward offset while airborne
@export var max_arc_height: float = 12.0       # Peak upward lift of the log sprite
@export var swing_duration: float = 0.45
@export var swing_reach: float = 18.0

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
			shadow.position = Vector2(0, shadow_ground_offset)
			shadow.rotation = 0.0
			shadow.scale = Vector2.ONE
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
			hitbox_shape.rotation = 0.0
			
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
			shadow.position = Vector2(0, shadow_throw_offset)
			shadow.rotation = flight_angle # Keeps the oval shadow aligned with the log's direction
			distance_traveled = 0.0
		
		State.SWINGING:
			pickup_shape.set_deferred("disabled", true)
			hitbox_shape.set_deferred("disabled", true)
			if normal_texture:
				log_sprite.texture = normal_texture
			shadow.visible = false

func _physics_process(delta: float) -> void:
	if current_state != State.THROWN:
		return
		
	var progress: float = clamp(distance_traveled / max_throw_distance, 0.0, 1.0)
	# Slow down gradually as it loses momentum (starts at 100% speed, drops to 55%)
	var current_speed: float = lerp(throw_speed, throw_speed * 0.55, progress)
	var arc_factor: float = sin(progress * PI) # 0.0 at start/end, 1.0 at peak
	
	var step: Vector2 = throw_direction * current_speed * delta
	global_position += step
	distance_traveled += step.length()
	
	# Lower, heavier arc (peaking at 8px instead of 14px)
	var arc_height: float = sin(progress * PI) * 8.0
	log_sprite.position.y = -2.0 - arc_height
	log_sprite.position.y = -2.0 - (arc_factor * max_arc_height)
	shadow.position.y = lerp(shadow_ground_offset, shadow_throw_offset, arc_factor)
	# Slightly shrink shadow at the peak of the throw for extra depth
	var shadow_scale: float = lerp(1.0, 0.75, arc_factor)
	shadow.scale = Vector2(shadow_scale, shadow_scale)
	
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
	if (current_state != State.THROWN and current_state != State.SWINGING) or body == thrower:
		return
	_handle_impact(body)

func _on_area_entered(area: Area2D) -> void:
	if (current_state != State.THROWN and current_state != State.SWINGING) or area == thrower:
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
		if current_state == State.THROWN:
			set_state(State.GROUNDED)
		return
		
	# 3. Hit a solid wall or unbreakable obstacle -> drop to the ground
	if current_state == State.THROWN:
		set_state(State.GROUNDED)

# --- Pickup Handler ---

func _on_pickup_area_body_entered(body: Node2D) -> void:
	if current_state == State.GROUNDED and body.has_method("pick_up_log"):
		body.pick_up_log(self)

#func swing(dir: Vector2, owner_node: Node2D) -> void:
	#if current_state != State.HELD:
		#return
		#
	#thrower = owner_node
	#set_state(State.SWINGING)
	#
	## Reset local position so the handle stays anchored in the player's hands
	#position = Vector2.ZERO
	#
	## Determine facing direction (account for CarryPoint scale.x = -1 when facing left)
	#var strike_dir: Vector2 = dir.normalized() if dir != Vector2.ZERO else Vector2.DOWN
	#var parent_mirror: float = sign(get_parent().scale.x) if get_parent() else 1.0
	#
	## Base angle pointing in the player's facing direction
	#var base_angle: float = strike_dir.angle() + deg_to_rad(sprite_angle_offset_deg)
	#if parent_mirror < 0.0:
		#base_angle = -base_angle + PI
		#
	## Keep hitbox aimed straight ahead at the impact zone in front of the player
	#hitbox_shape.rotation = base_angle
	#
	## Calculate the "overhead" angle vs. the "slammed down" angle
	## When facing right/left, negative rotation lifts the big end UP, positive slams it DOWN
	#var overhead_angle: float = base_angle - deg_to_rad(100.0)
	#var slam_angle: float = base_angle + deg_to_rad(25.0)
	#
	## Adjust wind-up/slam angles if facing straight UP or DOWN so the chop still reads clearly
	#if abs(strike_dir.y) > abs(strike_dir.x):
		#if strike_dir.y > 0: # Facing DOWN: lift high (-110 deg) and chop straight down (+90 deg)
			#overhead_angle = deg_to_rad(-125.0)
			#slam_angle = deg_to_rad(90.0)
		#else: # Facing UP: lift back (+110 deg) and chop forward (-90 deg)
			#overhead_angle = deg_to_rad(125.0)
			#slam_angle = deg_to_rad(-90.0)
			#
	## Start at current angle and animate the chop
	#log_sprite.rotation = base_angle
	#var tween: Tween = create_tween()
	#
	## 1. Wind-up: raise the big end overhead (fast, easing out at the top)
	#tween.tween_property(log_sprite, "rotation", overhead_angle, swing_duration * 0.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	#tween.tween_callback(func(): hitbox_shape.set_deferred("disabled", false))
	## 2. Chop: slam the big end straight down onto the ground (fast acceleration)
	#tween.tween_property(log_sprite, "rotation", slam_angle, swing_duration * 0.35).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_EXPO)
	#
	## 3. Impact pause: hold the log on the ground briefly so the hit feels heavy
	#tween.tween_interval(swing_duration * 0.25)
	#
	## 4. Return to normal carry pose
	#tween.tween_callback(_finish_swing)
func swing(dir: Vector2, owner_node: Node2D) -> void:
	if current_state != State.HELD:
		return
		
	thrower = owner_node
	set_state(State.SWINGING)
	position = Vector2.ZERO
	
	var strike_dir: Vector2 = dir.normalized() if dir != Vector2.ZERO else Vector2.DOWN
	var parent_mirror: float = sign(get_parent().scale.x) if get_parent() else 1.0
	var offset_rad: float = deg_to_rad(sprite_angle_offset_deg)
	
	# Aim the hitbox in the actual strike direction
	var hit_angle: float = strike_dir.angle() + offset_rad
	if parent_mirror < 0.0:
		hit_angle = -hit_angle + PI
	hitbox_shape.rotation = hit_angle
	
	var tween: Tween = create_tween()
	var base_sprite_scale: Vector2 = log_sprite.scale
	
	if abs(strike_dir.y) > abs(strike_dir.x):
		# --- VERTICAL CHOP (UP or DOWN) with foreshortening ---
		if strike_dir.y > 0:
			# FACING DOWN (toward camera):
			# Lift straight up (-90 deg), then chop straight down (+90 deg) through the left-front
			# while squashing scale.x slightly so it looks foreshortened toward the viewer
			var start_down: float = deg_to_rad(-90.0) + offset_rad
			var end_down: float = deg_to_rad(90.0) + offset_rad
			log_sprite.rotation = start_down
			
			# 1. Wind-up: raise straight overhead
			tween.tween_property(log_sprite, "rotation", start_down - deg_to_rad(15.0), swing_duration * 0.40).set_ease(Tween.EASE_OUT)
			
			tween.tween_callback(func(): hitbox_shape.set_deferred("disabled", false))
			
			# 2. Chop straight down in front of the player (passing through 0 deg with foreshortened width)
			tween.set_parallel(true)
			tween.tween_property(log_sprite, "rotation", end_down, swing_duration * 0.35).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_EXPO)
			tween.tween_property(log_sprite, "scale", Vector2(base_sprite_scale.x * 1.15, base_sprite_scale.y * 1.15), swing_duration * 0.35)
			tween.set_parallel(false)
			
		else:
			# FACING UP (away from camera):
			# Start out to the right (0 deg), cock back slightly (+20 deg), and chop straight ahead (-90 deg)
			var start_up: float = deg_to_rad(0.0) + offset_rad
			var windup_up: float = deg_to_rad(20.0) + offset_rad
			var end_up: float = deg_to_rad(-90.0) + offset_rad
			log_sprite.rotation = start_up
			
			# 1. Wind-up: cock back slightly to the right
			tween.tween_property(log_sprite, "rotation", windup_up, swing_duration * 0.40).set_ease(Tween.EASE_OUT)
			
			tween.tween_callback(func(): hitbox_shape.set_deferred("disabled", false))
			
			# 2. Chop forward away from the camera (-90 deg = straight up)
			tween.set_parallel(true)
			tween.tween_property(log_sprite, "rotation", end_up, swing_duration * 0.35).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_EXPO)
			tween.tween_property(log_sprite, "scale", Vector2(base_sprite_scale.x * 0.85, base_sprite_scale.y * 0.85), swing_duration * 0.35)
			tween.set_parallel(false)
			
	else:
		# --- HORIZONTAL CHOP (LEFT or RIGHT) ---
		# CarryPoint scale.x = -1 automatically mirrors left swings cleanly
		var base_horiz: float = offset_rad
		var overhead_angle: float = base_horiz - deg_to_rad(115.0)
		var slam_angle: float = base_horiz + deg_to_rad(35.0)
		log_sprite.rotation = base_horiz
		
		# 1. Wind-up overhead
		tween.tween_property(log_sprite, "rotation", overhead_angle, swing_duration * 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		
		tween.tween_callback(func(): hitbox_shape.set_deferred("disabled", false))
		
		# 2. Slam down in front
		tween.tween_property(log_sprite, "rotation", slam_angle, swing_duration * 0.30).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_EXPO)
		
	# 3. Impact hold & restore scale
	tween.tween_property(log_sprite, "scale", base_sprite_scale, swing_duration * 0.25)
	
	# 4. Return to Held pose
	tween.tween_callback(_finish_swing)

func _finish_swing() -> void:
	if current_state == State.SWINGING:
		set_state(State.HELD)
