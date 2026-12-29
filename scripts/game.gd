extends Node3D

const FINISH_DISTANCE: float = 300.0
var distance: float = 0.0
var finished: bool = false
var bike: CharacterBody3D
var hud: Label
var progress: ProgressBar
var wheel_nodes: Array[Node3D] = []
var rider_parts: Array[Node3D] = []
var pedal_crank: Node3D
var pedal_phase: float = 0.0
var rider_legs: Array[Node3D] = []
var rider_upper_body: Node3D
var dust_particles: CPUParticles3D
var active_touches: Dictionary = {}
var scenery_seed: int = 8812

func _ready() -> void:
    randomize()
    _setup_input()
    _build_world()
    bike = $Bike
    _build_bike_visual()
    _build_hud()

func _process(delta: float) -> void:
    if finished:
        return
    distance = clamp(-bike.position.z, 0.0, FINISH_DISTANCE)
    var camera := $Camera3D as Camera3D
    var desired := Vector3(bike.position.x * 0.35, bike.position.y + 3.15, bike.position.z + 7.8)
    camera.position = camera.position.lerp(desired, min(delta * 3.2, 1.0))
    camera.look_at(bike.position + Vector3(0.0, 1.0, -5.5), Vector3.UP)

    for wheel in wheel_nodes:
        wheel.rotate_object_local(Vector3.UP, delta * bike.speed / 0.43)
    if pedal_crank:
        pedal_phase += delta * max(bike.speed, 0.0) * 1.8
        pedal_crank.rotation.x = pedal_phase
    for i in range(rider_legs.size()):
        var phase_offset: float = 0.0 if i == 0 else PI
        rider_legs[i].rotation.x = sin(pedal_phase + phase_offset) * 0.48
    if rider_upper_body:
        var steer_amount := Input.get_axis("steer_left", "steer_right")
        rider_upper_body.rotation.z = lerp(rider_upper_body.rotation.z, -steer_amount * 0.10, min(delta * 5.0, 1.0))
        rider_upper_body.rotation.x = sin(pedal_phase * 2.0) * 0.018
    if dust_particles:
        dust_particles.emitting = bike.speed > 2.0

    progress.value = distance / FINISH_DISTANCE * 100.0
    hud.text = "JARAK  %dm / %dm       KECEPATAN  %d km/j" % [int(distance), int(FINISH_DISTANCE), int(bike.speed * 3.6)]
    if distance >= FINISH_DISTANCE:
        finished = true
        hud.text = "FINISH!  KAMU HEBAT!"
        bike.speed = 0.0

func _input(event: InputEvent) -> void:
    # InputEventScreenTouch supports separate finger indices, so gas and steering
    # can remain pressed together on Android.
    if event is InputEventScreenTouch:
        var touch := event as InputEventScreenTouch
        if touch.pressed:
            var action := _touch_action_at(touch.position)
            if action != "":
                active_touches[touch.index] = action
                Input.action_press(action)
        elif active_touches.has(touch.index):
            var action_to_release: String = active_touches[touch.index]
            Input.action_release(action_to_release)
            active_touches.erase(touch.index)

func _touch_action_at(point: Vector2) -> String:
    var screen := get_viewport().get_visible_rect().size
    var button_y := screen.y - 112.0
    if point.y < button_y or point.y > button_y + 82.0:
        return ""
    if Rect2(26.0, button_y, 78.0, 82.0).has_point(point):
        return "steer_left"
    if Rect2(116.0, button_y, 78.0, 82.0).has_point(point):
        return "steer_right"
    if Rect2(screen.x - 104.0, button_y, 86.0, 82.0).has_point(point):
        return "accelerate"
    if Rect2(screen.x - 202.0, button_y, 86.0, 82.0).has_point(point):
        return "brake"
    return ""

func _setup_input() -> void:
    _bind_key("accelerate", KEY_W)
    _bind_key("accelerate", KEY_UP)
    _bind_key("brake", KEY_S)
    _bind_key("brake", KEY_DOWN)
    _bind_key("steer_left", KEY_A)
    _bind_key("steer_left", KEY_LEFT)
    _bind_key("steer_right", KEY_D)
    _bind_key("steer_right", KEY_RIGHT)

func _bind_key(action: String, keycode: Key) -> void:
    if not InputMap.has_action(action):
        InputMap.add_action(action)
    var ev := InputEventKey.new()
    ev.physical_keycode = keycode
    InputMap.action_add_event(action, ev)

func _mat(color: Color, roughness: float = 0.82, metallic: float = 0.0) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = color
    m.roughness = roughness
    m.metallic = metallic
    return m

func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color, roughness: float = 0.82) -> MeshInstance3D:
    var mesh := BoxMesh.new()
    mesh.size = size
    var node := MeshInstance3D.new()
    node.mesh = mesh
    node.position = pos
    node.material_override = _mat(color, roughness)
    parent.add_child(node)
    return node

func _sphere(parent: Node3D, radius: float, pos: Vector3, color: Color, scale: Vector3 = Vector3.ONE) -> MeshInstance3D:
    var mesh := SphereMesh.new()
    mesh.radius = radius
    mesh.height = radius * 2.0
    mesh.radial_segments = 16
    mesh.rings = 10
    var node := MeshInstance3D.new()
    node.mesh = mesh
    node.position = pos
    node.scale = scale
    node.material_override = _mat(color)
    parent.add_child(node)
    return node

func _rod(parent: Node3D, a: Vector3, b: Vector3, radius: float, color: Color, metallic: float = 0.0) -> MeshInstance3D:
    var direction: Vector3 = b - a
    var mesh := CylinderMesh.new()
    mesh.top_radius = radius
    mesh.bottom_radius = radius
    mesh.height = direction.length()
    mesh.radial_segments = 10
    var part := MeshInstance3D.new()
    part.mesh = mesh
    part.position = (a + b) * 0.5
    part.quaternion = Quaternion(Vector3.UP, direction.normalized())
    part.material_override = _mat(color, 0.42, metallic)
    parent.add_child(part)
    return part

func _build_world() -> void:
    # Tanah, bahu jalan, dan lintasan balap.
    _box(self, Vector3(180, 0.25, 390), Vector3(0, -0.42, -145), Color(0.18, 0.34, 0.15))
    _build_track_ribbon(10.5, -0.20, 8.0, -342.0, Color(0.34, 0.245, 0.15))
    _build_track_ribbon(0.16, -0.065, 8.0, -342.0, Color(0.92, 0.88, 0.70), -4.85)
    _build_track_ribbon(0.16, -0.065, 8.0, -342.0, Color(0.92, 0.88, 0.70), 4.85)
    for z in range(8, -330, -12):
        var center_x := _track_center_x(float(z))
        var marker := _box(self, Vector3(0.18, 0.035, 5.2), Vector3(center_x, _track_height(float(z)) - 0.065, float(z)), Color(0.95, 0.88, 0.62))
        marker.rotation.y = -_track_heading(float(z))

    # Bukit hijau sebagai latar jauh.
    for i in range(14):
        var side: float = -1.0 if i % 2 == 0 else 1.0
        var z: float = -float(i) * 25.0 - 18.0
        var hill := _sphere(self, 1.0, Vector3(side * randf_range(24.0, 42.0), -1.0, z), Color(0.20, randf_range(0.32, 0.42), 0.18), Vector3(randf_range(10.0, 17.0), randf_range(5.0, 9.0), 18.0))
        hill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

    # Pohon tropis di kedua sisi lintasan.
    for side in [-1, 1]:
        for z in range(4, -330, -14):
            var x: float = float(side) * randf_range(8.5, 15.5)
            var trunk_h: float = randf_range(2.8, 4.2)
            _rod(self, Vector3(x, 0.0, float(z)), Vector3(x, trunk_h, float(z)), 0.18, Color(0.27, 0.15, 0.075))
            _sphere(self, randf_range(1.25, 1.9), Vector3(x, trunk_h + 0.9, float(z)), Color(randf_range(0.07, 0.12), randf_range(0.28, 0.40), 0.10), Vector3(1.0, 1.15, 1.0))
            if int(abs(z)) % 3 == 0:
                _sphere(self, 0.75, Vector3(x + float(side) * 0.9, trunk_h + 0.65, float(z) - 0.45), Color(0.12, 0.36, 0.13), Vector3(1.2, 1.0, 1.1))

    # Lapisan kanopi tambahan agar hutan terasa lebih lebat dan bertingkat.
    for i in range(34):
        var side: float = -1.0 if i % 2 == 0 else 1.0
        var z: float = -randf_range(8.0, 320.0)
        var x: float = side * randf_range(9.0, 19.0)
        var crown_y: float = randf_range(4.2, 7.0)
        _sphere(self, randf_range(1.0, 1.65), Vector3(x, crown_y, z), Color(randf_range(0.055, 0.10), randf_range(0.22, 0.34), 0.075), Vector3(1.35, 0.72, 1.15))
        # Cabang-cabang lebar pada pohon tropis.
        for branch in range(3):
            var angle: float = TAU * float(branch) / 3.0
            var start := Vector3(x, crown_y - 0.25, z)
            var finish := start + Vector3(cos(angle) * 1.45, randf_range(0.15, 0.55), sin(angle) * 1.45)
            _rod(self, start, finish, 0.055, Color(0.22, 0.13, 0.065))

    # Semak tropis, pakis, dan tanaman rendah di bahu lintasan.
    for i in range(95):
        var side: float = -1.0 if i % 2 == 0 else 1.0
        var z: float = -randf_range(2.0, 325.0)
        var x: float = side * randf_range(5.5, 8.4)
        var green := Color(randf_range(0.055, 0.12), randf_range(0.24, 0.40), randf_range(0.07, 0.13))
        _sphere(self, randf_range(0.28, 0.58), Vector3(x, 0.12, z), green, Vector3(1.35, 0.65, 1.0))
        if i % 3 == 0:
            for frond in range(5):
                var angle: float = TAU * float(frond) / 5.0
                var base := Vector3(x, 0.10, z)
                var tip := base + Vector3(cos(angle) * 0.62, randf_range(0.20, 0.48), sin(angle) * 0.62)
                _rod(self, base, tip, 0.025, Color(0.12, 0.34, 0.10))

    # Permukaan tanah bertekstur: kerikil dan gumpalan tanah tersebar di lintasan.
    for i in range(210):
        var pebble_z: float = -randf_range(3.0, 320.0)
        var pebble_x: float = randf_range(-4.55, 4.55)
        var pebble_size: float = randf_range(0.025, 0.075)
        var pebble_color := Color(randf_range(0.20, 0.38), randf_range(0.15, 0.27), randf_range(0.09, 0.16))
        _sphere(self, pebble_size, Vector3(pebble_x, -0.075, pebble_z), pebble_color, Vector3(1.8, 0.28, 1.25))

    # Batu kecil dan semak di tepi jalan.
    for i in range(42):
        var side: float = -1.0 if i % 2 == 0 else 1.0
        var z: float = -randf_range(4.0, 320.0)
        _sphere(self, randf_range(0.18, 0.42), Vector3(side * randf_range(6.0, 8.0), 0.0, z), Color(0.25, 0.30, 0.20), Vector3(1.3, 0.7, 1.0))

    # Rintangan batu pada jalur: disusun bergantian agar pemain perlu menghindar.
    _build_rock_obstacle(-58.0, -2.1, 0.62)
    _build_rock_obstacle(-132.0, 2.0, 0.72)
    _build_rock_obstacle(-270.0, -0.4, 0.68)

    # Jembatan kayu di atas lembah, mengikuti kelokan lintasan.
    _build_bridge(-178.0, -226.0)

    # Gerbang finis dan papan penanda.
    var finish_x := _track_center_x(-FINISH_DISTANCE)
    _box(self, Vector3(0.35, 4.2, 0.4), Vector3(finish_x - 5.0, _track_height(-FINISH_DISTANCE) + 2.1, -FINISH_DISTANCE), Color(0.88, 0.88, 0.84))
    _box(self, Vector3(0.35, 4.2, 0.4), Vector3(finish_x + 5.0, _track_height(-FINISH_DISTANCE) + 2.1, -FINISH_DISTANCE), Color(0.88, 0.88, 0.84))
    _box(self, Vector3(10.3, 0.42, 0.5), Vector3(finish_x, _track_height(-FINISH_DISTANCE) + 4.05, -FINISH_DISTANCE), Color(0.82, 0.10, 0.075))
    _box(self, Vector3(10.0, 0.12, 0.54), Vector3(finish_x, _track_height(-FINISH_DISTANCE) + 3.72, -FINISH_DISTANCE), Color(0.96, 0.82, 0.12))
    for i in range(10):
        _box(self, Vector3(1.0, 0.14, 0.58), Vector3(finish_x - 4.5 + float(i), _track_height(-FINISH_DISTANCE), -FINISH_DISTANCE), Color(0.94, 0.94, 0.90) if i % 2 == 0 else Color(0.12, 0.12, 0.12))

    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-48, -28, 0)
    sun.light_energy = 1.25
    sun.shadow_enabled = true
    add_child(sun)

    var env := Environment.new()
    env.background_mode = Environment.BG_SKY
    var sky := Sky.new()
    var sky_mat := ProceduralSkyMaterial.new()
    sky_mat.sky_top_color = Color(0.12, 0.34, 0.60)
    sky_mat.sky_horizon_color = Color(0.62, 0.78, 0.88)
    sky_mat.ground_bottom_color = Color(0.12, 0.20, 0.10)
    sky_mat.ground_horizon_color = Color(0.40, 0.52, 0.34)
    sky.sky_material = sky_mat
    env.sky = sky
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.70, 0.76, 0.82)
    env.ambient_light_energy = 0.8
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    $WorldEnvironment.environment = env


func _track_center_x(z: float) -> float:
    return sin((-z) * 0.026) * 4.0 + sin((-z) * 0.010 + 0.8) * 2.0

func _track_heading(z: float) -> float:
    return atan((_track_center_x(z - 0.5) - _track_center_x(z + 0.5)))

func _smooth_bump(distance: float, center: float, half_width: float) -> float:
    var t: float = clamp(1.0 - abs(distance - center) / half_width, 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)

func _track_height(z: float) -> float:
    var d: float = -z
    # Bukit tanah: tanjakan bertahap lalu turunan.
    var hill: float = 2.0 * _smooth_bump(d, 96.0, 28.0)
    # Jembatan kayu sedikit lebih tinggi dari lembah di bawahnya.
    var bridge: float = 1.25 * _smooth_bump(d, 202.0, 38.0)
    return hill + bridge

func _build_rock_obstacle(z: float, lane: float, radius: float) -> void:
    var obstacle := StaticBody3D.new()
    obstacle.position = Vector3(_track_center_x(z) + lane, _track_height(z) + radius * 0.68, z)
    add_child(obstacle)
    var rock := MeshInstance3D.new()
    var mesh := SphereMesh.new()
    mesh.radius = radius
    mesh.height = radius * 1.55
    mesh.radial_segments = 9
    mesh.rings = 6
    rock.mesh = mesh
    rock.scale = Vector3(1.25, 0.82, 1.05)
    rock.rotation = Vector3(0.13, 0.4, -0.18)
    rock.material_override = _mat(Color(0.29, 0.30, 0.27), 0.96)
    obstacle.add_child(rock)
    var collision := CollisionShape3D.new()
    var shape := SphereShape3D.new()
    shape.radius = radius * 0.82
    collision.shape = shape
    obstacle.add_child(collision)

func _build_bridge(z_start: float, z_end: float) -> void:
    var step: float = 4.0
    var z: float = z_start
    while z >= z_end:
        var x: float = _track_center_x(z)
        var deck := _box(self, Vector3(9.8, 0.22, 4.2), Vector3(x, _track_height(z) - 0.06, z), Color(0.34, 0.20, 0.095))
        deck.rotation.y = -_track_heading(z)
        # Papan melintang di atas geladak kayu.
        for side in [-1.0, 1.0]:
            var rail := _box(self, Vector3(0.18, 0.82, 4.2), Vector3(x + side * 4.65, _track_height(z) + 0.42, z), Color(0.25, 0.14, 0.065))
            rail.rotation.y = -_track_heading(z)
        z -= step
    for support_z in [z_start - 5.0, (z_start + z_end) * 0.5, z_end + 5.0]:
        var sx: float = _track_center_x(support_z)
        for side in [-1.0, 1.0]:
            _rod(self, Vector3(sx + side * 4.2, -0.2, support_z), Vector3(sx + side * 4.2, _track_height(support_z), support_z), 0.16, Color(0.24, 0.13, 0.06))

func _build_track_ribbon(width: float, y: float, z_start: float, z_end: float, color: Color, offset: float = 0.0) -> void:
    var vertices := PackedVector3Array()
    var indices := PackedInt32Array()
    var steps := int(abs(z_end - z_start) / 1.5)
    for i in range(steps + 1):
        var z: float = lerp(z_start, z_end, float(i) / float(steps))
        var x: float = _track_center_x(z) + offset
        var road_y: float = y + _track_height(z)
        vertices.append(Vector3(x - width * 0.5, road_y, z))
        vertices.append(Vector3(x + width * 0.5, road_y, z))
        if i < steps:
            var k := i * 2
            indices.append_array(PackedInt32Array([k, k + 2, k + 1, k + 1, k + 2, k + 3]))
    var arrays := []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = vertices
    arrays[Mesh.ARRAY_INDEX] = indices
    var mesh := ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
    var surface := MeshInstance3D.new()
    surface.mesh = mesh
    surface.material_override = _mat(color)
    add_child(surface)

func _build_wheel(center: Vector3) -> Node3D:
    # TorusMesh Godot memakai sumbu Y. Putar seluruh roda 90 darjah pada Z
    # supaya bidang roda tegak dan sejajar arah gerak basikal (bukan melintang).
    var wheel := Node3D.new()
    wheel.position = center
    wheel.rotation.z = PI / 2.0
    bike.add_child(wheel)

    var tire := MeshInstance3D.new()
    var tire_mesh := TorusMesh.new()
    tire_mesh.inner_radius = 0.355
    tire_mesh.outer_radius = 0.425
    tire_mesh.rings = 32
    tire_mesh.ring_segments = 12
    tire.mesh = tire_mesh
    tire.material_override = _mat(Color(0.018, 0.021, 0.024), 0.94)
    wheel.add_child(tire)

    var rim := MeshInstance3D.new()
    var rim_mesh := TorusMesh.new()
    rim_mesh.inner_radius = 0.326
    rim_mesh.outer_radius = 0.345
    rim_mesh.rings = 32
    rim_mesh.ring_segments = 8
    rim.mesh = rim_mesh
    rim.material_override = _mat(Color(0.68, 0.72, 0.76), 0.34, 0.72)
    wheel.add_child(rim)

    var hub := MeshInstance3D.new()
    var hub_mesh := CylinderMesh.new()
    hub_mesh.top_radius = 0.065
    hub_mesh.bottom_radius = 0.065
    hub_mesh.height = 0.19
    hub.mesh = hub_mesh
    hub.material_override = _mat(Color(0.38, 0.42, 0.46), 0.3, 0.8)
    wheel.add_child(hub)

    # Jari-jari dibangun pada bidang XZ sebelum orientasi roda diterapkan.
    for i in range(16):
        var angle: float = TAU * float(i) / 16.0
        var outer := Vector3(cos(angle) * 0.332, 0.0, sin(angle) * 0.332)
        _rod(wheel, Vector3.ZERO, outer, 0.008, Color(0.72, 0.76, 0.80), 0.55)

    # Blok tapak ban MTB.
    for i in range(20):
        var angle: float = TAU * float(i) / 20.0
        var tread := _box(wheel, Vector3(0.075, 0.075, 0.045), Vector3(cos(angle) * 0.416, 0.0, sin(angle) * 0.416), Color(0.035, 0.038, 0.04))
        tread.rotation.y = -angle

    return wheel

func _build_bike_visual() -> void:
    var frame := Color(0.035, 0.22, 0.76)
    var frame_light := Color(0.08, 0.38, 0.92)
    var dark := Color(0.045, 0.052, 0.06)
    var metal := Color(0.62, 0.68, 0.74)
    var rear := Vector3(0, 0.43, 0.82)
    var front := Vector3(0, 0.43, -0.82)
    var crank := Vector3(0, 0.49, 0.08)
    var seat := Vector3(0, 1.02, 0.38)
    var head_low := Vector3(0, 0.83, -0.52)
    var head_high := Vector3(0, 1.15, -0.62)

    wheel_nodes.append(_build_wheel(rear))
    wheel_nodes.append(_build_wheel(front))

    # Rangka MTB diamond, dibuat simetris pada garis tengah sepeda.
    _rod(bike, rear, crank, 0.046, frame, 0.35)
    _rod(bike, crank, seat, 0.046, frame_light, 0.25)
    _rod(bike, seat, rear, 0.046, frame, 0.35)
    _rod(bike, seat, head_low, 0.046, frame_light, 0.25)
    _rod(bike, crank, head_low, 0.046, frame, 0.35)
    _rod(bike, head_low, head_high, 0.064, metal, 0.7)

    # Fork depan, crown dan handlebar melintang.
    _rod(bike, head_low, front, 0.038, metal, 0.65)
    _rod(bike, head_high, Vector3(0, 1.23, -0.68), 0.045, dark)
    _rod(bike, Vector3(-0.43, 1.23, -0.68), Vector3(0.43, 1.23, -0.68), 0.035, dark)
    _sphere(bike, 0.07, Vector3(-0.43, 1.23, -0.68), dark)
    _sphere(bike, 0.07, Vector3(0.43, 1.23, -0.68), dark)

    # Sadel, seatpost, stem dan grips.
    _rod(bike, seat, Vector3(0, 1.19, 0.43), 0.035, metal, 0.65)
    _box(bike, Vector3(0.39, 0.085, 0.18), Vector3(0, 1.23, 0.43), dark)
    _rod(bike, Vector3(0, 1.18, -0.62), Vector3(0, 1.23, -0.68), 0.055, metal, 0.65)
    _box(bike, Vector3(0.14, 0.09, 0.12), Vector3(-0.40, 1.23, -0.68), dark)
    _box(bike, Vector3(0.14, 0.09, 0.12), Vector3(0.40, 1.23, -0.68), dark)

    # Crank, pedal dan rantai pada kedua sisi.
    pedal_crank = Node3D.new()
    pedal_crank.position = crank
    bike.add_child(pedal_crank)
    for side in [-1.0, 1.0]:
        _rod(pedal_crank, Vector3(side * 0.10, 0, 0), Vector3(side * 0.10, 0, 0.28), 0.025, metal, 0.65)
        _box(pedal_crank, Vector3(0.22, 0.055, 0.10), Vector3(side * 0.10, 0, 0.33), dark)
        _rod(bike, Vector3(side * 0.065, 0.49, 0.08), Vector3(side * 0.065, 0.43, 0.82), 0.012, metal, 0.5)
    _sphere(bike, 0.15, Vector3(0, 0.49, 0.08), dark, Vector3(0.35, 1.0, 1.0))

    # Piringan rem dan kaliper kecil pada roda.
    for z in [0.82, -0.82]:
        var disc := MeshInstance3D.new()
        var disc_mesh := CylinderMesh.new()
        disc_mesh.top_radius = 0.19
        disc_mesh.bottom_radius = 0.19
        disc_mesh.height = 0.018
        disc.mesh = disc_mesh
        disc.position = Vector3(0.095, 0.43, z)
        disc.rotation.z = PI / 2.0
        disc.material_override = _mat(Color(0.66, 0.69, 0.72), 0.3, 0.8)
        bike.add_child(disc)

    # Pengendara dibangun pada pivot agar badan ikut condong ketika berbelok.
    rider_upper_body = Node3D.new()
    rider_upper_body.position = Vector3(0, 1.47, 0.16)
    bike.add_child(rider_upper_body)
    # Kaos marun di dalam kemeja kotak-kotak hitam/putih seperti foto referensi.
    var skin := Color(0.48, 0.255, 0.16)
    var charcoal := Color(0.045, 0.05, 0.06)
    var gray := Color(0.42, 0.44, 0.46)
    var light_gray := Color(0.78, 0.79, 0.77)
    _sphere(rider_upper_body, 0.20, Vector3.ZERO, charcoal, Vector3(0.90, 1.0, 0.92))
    # Kaos merah marun terlihat di bagian tengah kemeja yang terbuka.
    _rod(rider_upper_body, Vector3.ZERO, Vector3(0, 0.45, -0.38), 0.19, Color(0.30, 0.025, 0.045))
    # Dua sisi kemeja flanel kotak-kotak yang terbuka.
    _box(rider_upper_body, Vector3(0.14, 0.39, 0.105), Vector3(-0.115, 0.22, -0.225), charcoal)
    _box(rider_upper_body, Vector3(0.14, 0.39, 0.105), Vector3(0.115, 0.22, -0.225), charcoal)
    # Garis kotak-kotak vertikal dan horizontal pada bagian depan kemeja.
    for side in [-1.0, 1.0]:
        _box(rider_upper_body, Vector3(0.018, 0.38, 0.012), Vector3(side * 0.16, 0.22, -0.286), light_gray)
        _box(rider_upper_body, Vector3(0.018, 0.38, 0.012), Vector3(side * 0.075, 0.22, -0.286), gray)
        _box(rider_upper_body, Vector3(0.135, 0.018, 0.012), Vector3(side * 0.115, 0.12, -0.287), light_gray)
        _box(rider_upper_body, Vector3(0.135, 0.018, 0.012), Vector3(side * 0.115, 0.31, -0.287), gray)
        # Lengan kemeja flanel dan manset gelap.
        _rod(rider_upper_body, Vector3(side * 0.14, 0.35, -0.32), Vector3(side * 0.34, -0.04, -0.76), 0.083, charcoal)
        _rod(rider_upper_body, Vector3(side * 0.31, 0.02, -0.69), Vector3(side * 0.34, -0.04, -0.76), 0.086, gray)
        _sphere(rider_upper_body, 0.075, Vector3(side * 0.34, -0.04, -0.76), charcoal)
    # Kepala dan detail wajah sederhana.
    _sphere(rider_upper_body, 0.22, Vector3(0, 0.58, -0.44), skin, Vector3(0.88, 1.0, 0.88))
    _sphere(rider_upper_body, 0.205, Vector3(0, 0.70, -0.405), Color(0.035, 0.028, 0.025), Vector3(1.0, 0.48, 0.92))
    for side in [-1.0, 1.0]:
        _sphere(rider_upper_body, 0.052, Vector3(side * 0.195, 0.57, -0.43), skin, Vector3(0.72, 1.0, 0.75))
        _sphere(rider_upper_body, 0.025, Vector3(side * 0.075, 0.615, -0.632), Color(0.025, 0.018, 0.015), Vector3(0.85, 1.0, 0.55))
        _rod(rider_upper_body, Vector3(side * 0.12, 0.665, -0.625), Vector3(side * 0.045, 0.68, -0.635), 0.018, Color(0.035, 0.025, 0.02))
    _sphere(rider_upper_body, 0.035, Vector3(0, 0.565, -0.65), skin, Vector3(0.85, 0.85, 0.8))
    _rod(rider_upper_body, Vector3(-0.055, 0.505, -0.625), Vector3(0.055, 0.505, -0.625), 0.012, Color(0.12, 0.035, 0.03))
    # Topi baseball abu-abu seperti topi pada foto, tanpa helm sepeda.
    _sphere(rider_upper_body, 0.245, Vector3(0, 0.755, -0.445), Color(0.25, 0.28, 0.31), Vector3(1.0, 0.62, 1.0))
    # Lidah topi mengarah ke belakang kepala, sesuai posisi topi pada referensi.
    _box(rider_upper_body, Vector3(0.34, 0.035, 0.20), Vector3(0, 0.70, -0.245), Color(0.20, 0.22, 0.25))
    # Tangan tetap memegang setang.
    for side in [-1.0, 1.0]:
        _create_rider_leg(side, dark)

    # Debu halus dari roda belakang ketika sepeda melaju.
    dust_particles = CPUParticles3D.new()
    dust_particles.position = Vector3(0, 0.34, 0.96)
    dust_particles.amount = 28
    dust_particles.lifetime = 0.75
    dust_particles.emitting = false
    dust_particles.direction = Vector3(0, 0.35, 1)
    dust_particles.spread = 28.0
    dust_particles.gravity = Vector3(0, -1.4, 0)
    dust_particles.initial_velocity_min = 0.35
    dust_particles.initial_velocity_max = 1.0
    dust_particles.scale_amount_min = 0.035
    dust_particles.scale_amount_max = 0.10
    dust_particles.color = Color(0.55, 0.43, 0.29, 0.48)
    var dust_mesh := SphereMesh.new()
    dust_mesh.radius = 0.22
    dust_mesh.height = 0.44
    dust_particles.mesh = dust_mesh
    bike.add_child(dust_particles)


func _create_rider_leg(side: float, dark: Color) -> void:
    var hip := Node3D.new()
    hip.position = Vector3(side * 0.14, 1.49, 0.12)
    bike.add_child(hip)
    rider_legs.append(hip)

    # Segmen paha, betis, dan sepatu berada pada satu pivot yang bergerak
    # bergantian mengikuti putaran pedal.
    _rod(hip, Vector3.ZERO, Vector3(0.0, -0.31, 0.12), 0.085, Color(0.035, 0.045, 0.065))
    _sphere(hip, 0.075, Vector3(0.0, -0.31, 0.12), Color(0.88, 0.48, 0.31))
    _rod(hip, Vector3(0.0, -0.31, 0.12), Vector3(0.0, -0.72, 0.02), 0.063, Color(0.88, 0.48, 0.31))
    _box(hip, Vector3(0.19, 0.11, 0.29), Vector3(0.0, -0.77, -0.02), Color(0.025, 0.035, 0.055))

func _build_hud() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)

    var panel := PanelContainer.new()
    panel.position = Vector2(18, 16)
    panel.custom_minimum_size = Vector2(370, 82)
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.025, 0.055, 0.08, 0.82)
    style.corner_radius_top_left = 12
    style.corner_radius_top_right = 12
    style.corner_radius_bottom_left = 12
    style.corner_radius_bottom_right = 12
    panel.add_theme_stylebox_override("panel", style)
    layer.add_child(panel)

    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 7)
    panel.add_child(column)
    hud = Label.new()
    hud.add_theme_font_size_override("font_size", 19)
    hud.add_theme_color_override("font_color", Color.WHITE)
    column.add_child(hud)
    progress = ProgressBar.new()
    progress.custom_minimum_size = Vector2(330, 14)
    progress.show_percentage = false
    column.add_child(progress)

    var title := Label.new()
    title.text = "REl BIKE ADVENTURE  •  MTB RACE"
    title.position = Vector2(20, 108)
    title.add_theme_font_size_override("font_size", 13)
    title.add_theme_color_override("font_color", Color(0.94, 0.96, 0.98))
    layer.add_child(title)

    _make_touch_button(layer, "◀", Vector2(26, -112), "steer_left", Vector2(78, 82))
    _make_touch_button(layer, "▶", Vector2(116, -112), "steer_right", Vector2(78, 82))
    _make_touch_button(layer, "REM", Vector2(-202, -112), "brake", Vector2(86, 82), true)
    _make_touch_button(layer, "GAS", Vector2(-104, -112), "accelerate", Vector2(86, 82), true)

func _make_touch_button(layer: CanvasLayer, caption: String, offset: Vector2, action: String, dimensions: Vector2, right_side: bool = false) -> void:
    var button := TouchButton.new()
    button.text = caption
    button.custom_minimum_size = dimensions
    button.size = dimensions
    button.position = Vector2.ZERO
    button.anchor_left = 1.0 if right_side else 0.0
    button.anchor_right = 1.0 if right_side else 0.0
    button.anchor_top = 1.0
    button.anchor_bottom = 1.0
    button.offset_left = offset.x
    button.offset_right = offset.x + dimensions.x
    button.offset_top = offset.y
    button.offset_bottom = offset.y + dimensions.y
    button.action_name = action
    layer.add_child(button)

class TouchButton extends Button:
    var action_name: String = ""
    func _ready() -> void:
        add_theme_font_size_override("font_size", 21)
        # Multi-touch is handled by Main._input using screen-touch indices.
