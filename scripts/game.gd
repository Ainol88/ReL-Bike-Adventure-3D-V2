extends Node3D

const FINISH_DISTANCE := 220.0
var distance := 0.0
var finished := false
var bike: CharacterBody3D
var hud: Label
var progress: ProgressBar
var wheel_nodes: Array[Node3D] = []

func _ready() -> void:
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
    var desired := Vector3(bike.position.x * 0.45, bike.position.y + 3.8, bike.position.z + 8.0)
    camera.position = camera.position.lerp(desired, min(delta * 4.0, 1.0))
    camera.look_at(bike.position + Vector3(0, 0.8, -7), Vector3.UP)

    for wheel in wheel_nodes:
        wheel.rotate_object_local(Vector3(0, 0, 1), delta * bike.speed / 0.43)

    progress.value = distance / FINISH_DISTANCE * 100.0
    hud.text = "JARAK %dm / %dm     KECEPATAN %d km/j" % [int(distance), int(FINISH_DISTANCE), int(bike.speed * 3.6)]
    if distance >= FINISH_DISTANCE:
        finished = true
        hud.text = "FINISH! SELAMAT, KAMU BERHASIL!"
        bike.speed = 0.0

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

func _mat(color: Color) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = color
    m.roughness = 0.85
    return m

func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
    var mesh := BoxMesh.new()
    mesh.size = size
    var node := MeshInstance3D.new()
    node.mesh = mesh
    node.position = pos
    node.material_override = _mat(color)
    parent.add_child(node)
    return node

func _build_world() -> void:
    _box(self, Vector3(100, 0.2, 300), Vector3(0, -0.25, -110), Color(0.19, 0.38, 0.18))
    _box(self, Vector3(8, 0.12, 260), Vector3(0, -0.12, -110), Color(0.19, 0.19, 0.20))
    for z in range(0, -240, -10):
        _box(self, Vector3(0.16, 0.035, 4.0), Vector3(0, -0.045, z), Color(0.92, 0.86, 0.68))
    for side in [-1, 1]:
        for z in range(0, -240, -16):
            var x: float = float(side) * randf_range(8.0, 14.0)
            _box(self, Vector3(0.45, 2.5, 0.45), Vector3(x, 1.1, z), Color(0.27, 0.15, 0.07))
            var crown := SphereMesh.new()
            crown.radius = 1.8
            crown.height = 3.6
            var tree := MeshInstance3D.new()
            tree.mesh = crown
            tree.position = Vector3(x, 3.6, z)
            tree.material_override = _mat(Color(0.10, randf_range(0.28, 0.42), 0.13))
            add_child(tree)
    _box(self, Vector3(9, 0.25, 0.5), Vector3(0, 3.0, -FINISH_DISTANCE), Color(0.85, 0.08, 0.06))
    _box(self, Vector3(0.35, 3.0, 0.5), Vector3(-4.2, 1.5, -FINISH_DISTANCE), Color(0.9, 0.9, 0.9))
    _box(self, Vector3(0.35, 3.0, 0.5), Vector3(4.2, 1.5, -FINISH_DISTANCE), Color(0.9, 0.9, 0.9))
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-48, -25, 0)
    sun.light_energy = 1.35
    add_child(sun)
    var env := Environment.new()
    env.background_mode = Environment.BG_SKY
    env.sky = Sky.new()
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.65, 0.72, 0.8)
    env.ambient_light_energy = 0.8
    $WorldEnvironment.environment = env

func _rod(parent: Node3D, a: Vector3, b: Vector3, radius: float, color: Color) -> MeshInstance3D:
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
    part.material_override = _mat(color)
    parent.add_child(part)
    return part

func _build_wheel(center: Vector3) -> Node3D:
    var wheel := Node3D.new()
    wheel.position = center
    bike.add_child(wheel)

    var tire := MeshInstance3D.new()
    var tire_mesh := TorusMesh.new()
    tire_mesh.inner_radius = 0.355
    tire_mesh.outer_radius = 0.425
    tire_mesh.rings = 24
    tire_mesh.ring_segments = 12
    tire.mesh = tire_mesh
    tire.material_override = _mat(Color(0.025, 0.028, 0.032))
    wheel.add_child(tire)

    var rim := MeshInstance3D.new()
    var rim_mesh := TorusMesh.new()
    rim_mesh.inner_radius = 0.325
    rim_mesh.outer_radius = 0.345
    rim_mesh.rings = 24
    rim_mesh.ring_segments = 8
    rim.mesh = rim_mesh
    rim.material_override = _mat(Color(0.68, 0.72, 0.76))
    wheel.add_child(rim)

    var hub := MeshInstance3D.new()
    var hub_mesh := CylinderMesh.new()
    hub_mesh.top_radius = 0.065
    hub_mesh.bottom_radius = 0.065
    hub_mesh.height = 0.16
    hub.mesh = hub_mesh
    hub.rotation.z = PI / 2
    hub.material_override = _mat(Color(0.42, 0.45, 0.48))
    wheel.add_child(hub)

    for i in range(12):
        var angle: float = TAU * float(i) / 12.0
        var outer := Vector3(cos(angle) * 0.33, sin(angle) * 0.33, 0)
        _rod(wheel, Vector3.ZERO, outer, 0.009, Color(0.72, 0.75, 0.78))

    wheel.rotation.y = PI / 2
    return wheel

func _build_bike_visual() -> void:
    var frame := Color(0.035, 0.22, 0.72)
    var dark := Color(0.055, 0.06, 0.07)
    var metal := Color(0.62, 0.67, 0.72)
    var rear := Vector3(0, 0.55, 0.82)
    var front := Vector3(0, 0.55, -0.82)
    var crank := Vector3(0, 0.57, 0.08)
    var seat := Vector3(0, 1.12, 0.38)
    var head_low := Vector3(0, 0.91, -0.52)
    var head_high := Vector3(0, 1.22, -0.62)

    # Dua roda MTB lengkap dengan ban, velg, hub dan jari-jari.
    wheel_nodes.append(_build_wheel(rear))
    wheel_nodes.append(_build_wheel(front))

    # Rangka utama sepeda berbentuk diamond.
    _rod(bike, rear, crank, 0.045, frame)
    _rod(bike, crank, seat, 0.045, frame)
    _rod(bike, seat, rear, 0.045, frame)
    _rod(bike, seat, head_low, 0.045, frame)
    _rod(bike, crank, head_low, 0.045, frame)
    _rod(bike, head_low, head_high, 0.065, metal)

    # Garpu depan dan crown.
    _rod(bike, head_low, front, 0.035, metal)
    _rod(bike, head_high, Vector3(0, 1.28, -0.68), 0.045, dark)
    _rod(bike, Vector3(-0.34, 1.28, -0.68), Vector3(0.34, 1.28, -0.68), 0.035, dark)
    _rod(bike, Vector3(-0.34, 1.28, -0.68), Vector3(-0.42, 1.23, -0.68), 0.045, dark)
    _rod(bike, Vector3(0.34, 1.28, -0.68), Vector3(0.42, 1.23, -0.68), 0.045, dark)

    # Tiang dan sadel.
    _rod(bike, seat, Vector3(0, 1.28, 0.43), 0.035, metal)
    _box(bike, Vector3(0.38, 0.09, 0.20), Vector3(0, 1.32, 0.43), dark)

    # Crankset, pedal dan rantai sederhana.
    _rod(bike, Vector3(-0.12, 0.57, 0.08), Vector3(0.12, 0.57, 0.08), 0.055, metal)
    _rod(bike, Vector3(0, 0.57, 0.08), Vector3(0.27, 0.57, 0.08), 0.025, metal)
    _rod(bike, Vector3(0, 0.57, 0.08), Vector3(-0.27, 0.57, 0.08), 0.025, metal)
    _box(bike, Vector3(0.22, 0.045, 0.10), Vector3(0.29, 0.57, 0.08), dark)
    _box(bike, Vector3(0.22, 0.045, 0.10), Vector3(-0.29, 0.57, 0.08), dark)
    _rod(bike, Vector3(0.045, 0.57, 0.08), Vector3(0.045, 0.55, 0.82), 0.012, metal)
    _rod(bike, Vector3(-0.045, 0.57, 0.08), Vector3(-0.045, 0.55, 0.82), 0.012, metal)

    # Pengendara sementara; akan diganti model karakter 3D khusus pada tahap berikut.
    _box(bike, Vector3(0.43, 0.58, 0.34), Vector3(0, 1.72, -0.02), Color(0.92, 0.20, 0.055))
    var helmet := MeshInstance3D.new()
    var helmet_mesh := SphereMesh.new()
    helmet_mesh.radius = 0.25
    helmet_mesh.height = 0.42
    helmet.mesh = helmet_mesh
    helmet.position = Vector3(0, 2.18, -0.16)
    helmet.material_override = _mat(Color(0.96, 0.72, 0.04))
    bike.add_child(helmet)
    _rod(bike, Vector3(-0.16, 1.82, -0.12), Vector3(-0.34, 1.30, -0.60), 0.075, Color(0.88, 0.48, 0.31))
    _rod(bike, Vector3(0.16, 1.82, -0.12), Vector3(0.34, 1.30, -0.60), 0.075, Color(0.88, 0.48, 0.31))

func _build_hud() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    hud = Label.new()
    hud.position = Vector2(24, 18)
    hud.add_theme_font_size_override("font_size", 23)
    hud.add_theme_color_override("font_color", Color.WHITE)
    hud.add_theme_color_override("font_shadow_color", Color.BLACK)
    hud.add_theme_constant_override("shadow_offset_x", 2)
    hud.add_theme_constant_override("shadow_offset_y", 2)
    layer.add_child(hud)

    progress = ProgressBar.new()
    progress.position = Vector2(24, 55)
    progress.size = Vector2(300, 18)
    progress.show_percentage = false
    layer.add_child(progress)

    var hint := Label.new()
    hint.text = "UJI DESKTOP: W/↑ GAS   S/↓ REM   A/← KIRI   D/→ KANAN"
    hint.position = Vector2(24, 82)
    hint.add_theme_font_size_override("font_size", 14)
    hint.add_theme_color_override("font_color", Color.WHITE)
    layer.add_child(hint)

    _make_touch_button(layer, "◀", Vector2(28, -105), "steer_left", Vector2(82, 82))
    _make_touch_button(layer, "▶", Vector2(122, -105), "steer_right", Vector2(82, 82))
    _make_touch_button(layer, "REM", Vector2(-205, -105), "brake", Vector2(88, 82), true)
    _make_touch_button(layer, "GAS", Vector2(-105, -105), "accelerate", Vector2(88, 82), true)

func _make_touch_button(layer: CanvasLayer, caption: String, offset: Vector2, action: String, dimensions: Vector2, right_side := false) -> void:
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
    var action_name := ""
    func _ready() -> void:
        add_theme_font_size_override("font_size", 23)
        button_down.connect(func(): Input.action_press(action_name))
        button_up.connect(func(): Input.action_release(action_name))
