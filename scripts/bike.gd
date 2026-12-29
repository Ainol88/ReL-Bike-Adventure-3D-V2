extends CharacterBody3D

@export var acceleration := 11.0
@export var max_speed := 16.0
@export var steering_speed := 6.5
@export var brake_power := 19.0
var speed := 0.0
var lane_x := 0.0

func _physics_process(delta: float) -> void:
    var throttle := Input.get_action_strength("accelerate")
    var brake := Input.get_action_strength("brake")
    speed = move_toward(speed, throttle * max_speed, acceleration * delta)
    speed = move_toward(speed, 0.0, brake * brake_power * delta)

    var steer := Input.get_axis("steer_left", "steer_right")
    lane_x = clamp(lane_x + steer * steering_speed * delta, -3.4, 3.4)
    var track_center := sin((-position.z) * 0.026) * 4.0 + sin((-position.z) * 0.010 + 0.8) * 2.0
    position.x = move_toward(position.x, track_center + lane_x, 10.0 * delta)
    var d: float = -position.z
    var hill_t: float = clamp(1.0 - abs(d - 96.0) / 28.0, 0.0, 1.0)
    hill_t = hill_t * hill_t * (3.0 - 2.0 * hill_t)
    var bridge_t: float = clamp(1.0 - abs(d - 202.0) / 38.0, 0.0, 1.0)
    bridge_t = bridge_t * bridge_t * (3.0 - 2.0 * bridge_t)
    var road_height: float = 2.0 * hill_t + 1.25 * bridge_t
    position.y = move_toward(position.y, road_height, 5.5 * delta)
    var next_center := sin((-position.z + 0.5) * 0.026) * 4.0 + sin((-position.z + 0.5) * 0.010 + 0.8) * 2.0
    var prev_center := sin((-position.z - 0.5) * 0.026) * 4.0 + sin((-position.z - 0.5) * 0.010 + 0.8) * 2.0
    rotation.y = lerp_angle(rotation.y, atan(next_center - prev_center), min(delta * 4.0, 1.0))
    rotation.z = lerp_angle(rotation.z, -steer * 0.12, min(delta * 5.0, 1.0))

    velocity = Vector3(0, 0, -speed)
    move_and_slide()
