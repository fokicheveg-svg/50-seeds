extends Node3D

class GardenVirtualJoystick extends Control:
    signal moved(direction: Vector2)

    var knob_position := Vector2.ZERO
    var active := false
    var active_finger := -1
    var radius := 82.0
    var knob_radius := 35.0
    var deadzone := 0.12

    func _ready() -> void:
        custom_minimum_size = Vector2(210, 210)
        size = Vector2(210, 210)
        mouse_filter = Control.MOUSE_FILTER_STOP
        z_index = 20
        queue_redraw()

    func _draw() -> void:
        var center := size * 0.5
        # A larger, layered base makes the movement area easier to see.
        draw_circle(center, radius + 9.0, Color(0.02, 0.04, 0.06, 0.22))
        draw_circle(center, radius, Color(0.08, 0.10, 0.12, 0.52))
        draw_arc(center, radius, 0.0, TAU, 72, Color(1, 1, 1, 0.72), 3.0)
        draw_arc(center, radius * 0.58, 0.0, TAU, 56, Color(1, 1, 1, 0.16), 2.0)
        draw_line(center + Vector2(-radius * 0.42, 0), center + Vector2(radius * 0.42, 0), Color(1, 1, 1, 0.13), 2.0)
        draw_line(center + Vector2(0, -radius * 0.42), center + Vector2(0, radius * 0.42), Color(1, 1, 1, 0.13), 2.0)
        var knob := center + knob_position * radius
        draw_circle(knob + Vector2(0, 4), knob_radius, Color(0, 0, 0, 0.22))
        draw_circle(knob, knob_radius, Color(0.82, 0.91, 1.0, 0.96))
        draw_arc(knob, knob_radius, 0.0, TAU, 56, Color(1, 1, 1, 1.0), 3.0)
        draw_circle(knob, 7.0, Color(0.28, 0.42, 0.56, 0.65))

    func _gui_input(event: InputEvent) -> void:
        if event is InputEventScreenTouch:
            if event.pressed:
                if active:
                    return
                active = true
                active_finger = event.index
                _update_stick(event.position)
            elif active and event.index == active_finger:
                _release_stick()
            accept_event()
        elif event is InputEventScreenDrag:
            if active and event.index == active_finger:
                _update_stick(event.position)
                accept_event()
        elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
            if event.pressed:
                if active:
                    return
                active = true
                active_finger = -1
                _update_stick(event.position)
            else:
                _release_stick()
            accept_event()
        elif event is InputEventMouseMotion and active and active_finger == -1:
            _update_stick(event.position)
            accept_event()

    func _release_stick() -> void:
        active = false
        active_finger = -1
        knob_position = Vector2.ZERO
        moved.emit(Vector2.ZERO)
        queue_redraw()

    func _update_stick(local_position: Vector2) -> void:
        var offset := local_position - size * 0.5
        var raw_offset := offset / radius
        knob_position = raw_offset.limit_length(1.0)
        var strength := knob_position.length()
        var output := Vector2.ZERO
        if strength > deadzone:
            var scaled_strength := (strength - deadzone) / (1.0 - deadzone)
            output = knob_position.normalized() * scaled_strength
        # Up on screen means forward in the garden.
        moved.emit(Vector2(output.x, -output.y))
        queue_redraw()


const STARTING_SEEDS := 50
const WALK_SPEED := 4.2
const RUN_SPEED := 7.0
const GROW_SECONDS := 35.0

var seeds := STARTING_SEEDS
var coins := 0
var plots: Array[Dictionary] = []
var player: CharacterBody3D
var camera_pivot: Node3D
var camera: Camera3D
var hud_label: Label
var message_label: Label
var index_dialog: Window
var index_text: Label
var shop_dialog: Window
var shop_balance_label: Label
var shop_seed_panel: VBoxContainer
var shop_upgrade_panel: VBoxContainer
var shop_upgrade_label: Label
var shop_cosmetic_panel: VBoxContainer
var shop_cosmetic_balance_label: Label
var shop_item_panel: VBoxContainer
var lock_item_button: Button
var unlock_item_button: Button
var lock_item_status: Label
var lock_item_count := 0
var lock_mode_active := false
var unlock_mode_active := false
var wizard_hat_button: Button
var palm_hoodie_button: Button
var wizard_hat_purchased := false
var palm_hoodie_purchased := false
var wizard_hat_equipped := false
var palm_hoodie_equipped := false
var wizard_hat_root: Node3D
var palm_hoodie_root: Node3D
var default_hat_brim: MeshInstance3D
var default_hat_crown: MeshInstance3D
var extra_bed_tier := 0
var growth_speed_tier := 0
var growth_speed_multiplier := 1.0
var plant_index: Dictionary = {}
var crop_rng := RandomNumberGenerator.new()
var recent_rolls: Array[String] = []
var interact_button: Button
var water_button: Button
var move_input := Vector2.ZERO
var touch_look := false
var camera_touch_index := -1
var last_touch := Vector2.ZERO
var is_running := false
var footstep_timer := 0.0
var autosave_enabled := true
var autosave_elapsed := 0.0
var dog_count := 0
var cat_count := 0
var dragon_count := 0
var alchemist_count := 0
var alchemist_timer := 0.0
var potion_inventory: Dictionary = {}
var potion_effect_timers: Dictionary = {}
var potion_slot_buttons: Array[Button] = []
var potion_status_label: Label
var potion_aura: MeshInstance3D
var roblox_helper: Node3D
var retro_button: Button
var alchemist_shop_panel: VBoxContainer
var alchemist_shop_button: Button
var dog_timer := 0.0
var cat_timer := 0.0
var dragon_timer := 0.0
var pet_food_boosts: Dictionary = {}
var feed_dialog: Window
var pet_visual_root: Node3D
var pet_wander_targets: Dictionary = {}
var pet_idle_timers: Dictionary = {}
var playground_purchased := false
var race_track_purchased := false
var race_track_shop_button: Button
var playground_shop_button: Button
var playground_root: Node3D
var playground_wheel: Node3D
var playground_carousel: Node3D
var rainbow_car: CharacterBody3D
var driving_rainbow_car := false
var rainbow_car_speed := 0.0
var rainbow_car_ramp_cooldown := 0.0
var sitting_seat: Node3D
var save_dialog: Window
var autosave_checkbox: CheckBox
const SAVE_PATH := "user://save_slot_1.json"
const AUTOSAVE_INTERVAL := 15.0

func _ready() -> void:
    crop_rng.randomize()
    _make_world()
    _make_player()
    _make_ui()
    _refresh_pet_visuals()
    _update_hud()
    _refresh_potion_inventory_ui()

func _pet_cooldown(base_seconds: float, pet_count: int, pet_kind: String) -> float:
    var duplicate_count := maxi(pet_count - 1, 0)
    var reduction := minf(float(duplicate_count) * 0.10, 0.50)
    var food_multiplier := 0.8 if float(pet_food_boosts.get(pet_kind, 0.0)) > 0.0 else 1.0
    return base_seconds * (1.0 - reduction) * food_multiplier


func _pet_upgrade_text(pet_count: int) -> String:
    var duplicate_count := maxi(pet_count - 1, 0)
    var reduction_percent := mini(duplicate_count * 10, 50)
    return "Перезарядка питомца улучшена: -%d%%!" % reduction_percent


func _process(delta: float) -> void:
    if autosave_enabled:
        autosave_elapsed += delta
        if autosave_elapsed >= AUTOSAVE_INTERVAL:
            autosave_elapsed = 0.0
            _save_game(false)
    for pet_kind in pet_food_boosts.keys():
        pet_food_boosts[pet_kind] = maxf(float(pet_food_boosts[pet_kind]) - delta, 0.0)
    if dog_count > 0:
        dog_timer += delta
        if dog_timer >= _pet_cooldown(20.0, dog_count, "dog"):
            dog_timer = 0.0
            _dog_collect_random_fruit()
    if cat_count > 0:
        cat_timer += delta
        if cat_timer >= _pet_cooldown(30.0, cat_count, "cat"):
            cat_timer = 0.0
            _cat_apply_random_mutation()
    for effect_id in potion_effect_timers.keys():
        potion_effect_timers[effect_id] = maxf(float(potion_effect_timers[effect_id]) - delta, 0.0)
    if alchemist_count > 0:
        alchemist_timer += delta
        if alchemist_timer >= 60.0:
            alchemist_timer = 0.0
            _give_random_potion()
    if potion_effect_timers.get("magnet", 0.0) > 0.0:
        _potion_magnet_tick()
    if potion_effect_timers.get("invisible", 0.0) > 0.0 and is_instance_valid(player):
        player.visible = false
    elif potion_effect_timers.get("ghost", 0.0) > 0.0 and is_instance_valid(player):
        player.visible = true
    if potion_effect_timers.get("invisible", 0.0) <= 0.0 and potion_effect_timers.get("ghost", 0.0) <= 0.0 and is_instance_valid(player):
        player.visible = true
    if potion_effect_timers.get("giant", 0.0) > 0.0:
        player.scale = Vector3.ONE * 2.0
    elif potion_effect_timers.get("tiny", 0.0) > 0.0:
        player.scale = Vector3.ONE * 0.5
    elif is_instance_valid(player):
        player.scale = Vector3.ONE
    _refresh_potion_inventory_ui()
    if is_instance_valid(retro_button):
        retro_button.visible = potion_effect_timers.get("roblox", 0.0) > 0.0
    if alchemist_count > 0:
        pass
    if dragon_count > 0:
        dragon_timer += delta
        if dragon_timer >= _pet_cooldown(50.0, dragon_count, "dragon"):
            dragon_timer = 0.0
            _dragon_roar_fire()
    _update_pet_wander(delta)
    if is_instance_valid(roblox_helper) and is_instance_valid(player):
        var helper_target := player.global_position + Vector3(1.0, 0.0, 0.0)
        roblox_helper.global_position = roblox_helper.global_position.move_toward(helper_target, delta * 4.0)
    _update_potion_aura()
    if is_instance_valid(playground_wheel):
        playground_wheel.rotate_z(delta * 0.32)
    if is_instance_valid(playground_carousel):
        playground_carousel.rotate_y(delta * 0.65)
    if is_instance_valid(playground_wheel):
        for cabin in playground_wheel.get_children():
            if cabin is Node3D and cabin.name.begins_with("FerrisCabin"):
                cabin.rotation.z = -playground_wheel.rotation.z
    _update_playground_interact_button()
    var garden_growth_bonus := 1.0
    if _has_booster("crystalbush"):
        garden_growth_bonus = 1.0 + 0.20 * _get_booster_mutation_multiplier("crystalbush")
    var potion_growth_rate := 0.35 if potion_effect_timers.get("slow_world", 0.0) > 0.0 else 1.0
    for plot in plots:
        if plot["planted"] and not plot["ripe"]:
            plot["growth"] = minf(plot["growth"] + delta * growth_speed_multiplier * garden_growth_bonus * potion_growth_rate, GROW_SECONDS)
            if plot["growth"] >= GROW_SECONDS:
                plot["ripe"] = true
                _set_plant_look(plot, true)
                _say("Готово! Можно собирать урожай.")

func _physics_process(delta: float) -> void:
    if player == null:
        return
    if driving_rainbow_car and is_instance_valid(rainbow_car):
        var drive_input: float = move_input.y
        var steer_input: float = move_input.x
        if Input.is_action_pressed("move_forward"): drive_input += 1.0
        if Input.is_action_pressed("move_back"): drive_input -= 1.0
        if Input.is_action_pressed("move_left"): steer_input -= 1.0
        if Input.is_action_pressed("move_right"): steer_input += 1.0
        drive_input = clampf(drive_input, -1.0, 1.0)
        steer_input = clampf(steer_input, -1.0, 1.0)
        var target_speed: float = drive_input * 18.0
        var acceleration: float = 13.0 if absf(drive_input) > 0.05 else 7.0
        rainbow_car_speed = move_toward(rainbow_car_speed, target_speed, acceleration * delta)
        if absf(rainbow_car_speed) > 0.25:
            rainbow_car.rotate_y(-steer_input * delta * 1.65 * clampf(absf(rainbow_car_speed) / 8.0, 0.35, 1.4) * signf(rainbow_car_speed))
        var car_forward: Vector3 = -rainbow_car.global_transform.basis.z
        rainbow_car.velocity.x = car_forward.x * rainbow_car_speed
        rainbow_car.velocity.z = car_forward.z * rainbow_car_speed
        rainbow_car_ramp_cooldown = maxf(rainbow_car_ramp_cooldown - delta, 0.0)
        if not rainbow_car.is_on_floor():
            rainbow_car.velocity.y -= 24.0 * delta
        else:
            rainbow_car.velocity.y = -0.5
            var local_car_pos: Vector3 = rainbow_car.position
            var crossing_ramp: bool = absf(local_car_pos.x) < 3.2 and absf(absf(local_car_pos.z) - 21.0) < 3.0
            if crossing_ramp and absf(rainbow_car_speed) > 8.0 and rainbow_car_ramp_cooldown <= 0.0:
                rainbow_car.velocity.y = 7.8
                rainbow_car_ramp_cooldown = 1.5
                _say("🚗💨 Трамплин! Прыжок!")
        rainbow_car.move_and_slide()
        player.global_position = rainbow_car.global_position + Vector3(0, 0.72, 0)
        player.rotation.y = rainbow_car.rotation.y
        player.velocity = Vector3.ZERO
        return
    if is_instance_valid(sitting_seat):
        var wants_move := move_input.length() > 0.15 or Input.is_action_pressed("move_forward") or Input.is_action_pressed("move_back") or Input.is_action_pressed("move_left") or Input.is_action_pressed("move_right")
        if wants_move:
            sitting_seat = null
        else:
            player.global_position = sitting_seat.global_position + Vector3(0, 0.85, 0)
            player.velocity = Vector3.ZERO
            return
    # Движение относительно направления камеры: вверх стика всегда ведёт вперёд по взгляду.
    # Берём только горизонтальные оси camera_pivot, чтобы наклон камеры вверх/вниз не влиял на движение.
    var input_dir := move_input
    if Input.is_action_pressed("move_forward"): input_dir.y += 1.0
    if Input.is_action_pressed("move_back"): input_dir.y -= 1.0
    if Input.is_action_pressed("move_left"): input_dir.x -= 1.0
    if Input.is_action_pressed("move_right"): input_dir.x += 1.0
    input_dir = input_dir.limit_length(1.0)
    var speed := RUN_SPEED if is_running or Input.is_key_pressed(KEY_SHIFT) else WALK_SPEED
    if potion_effect_timers.get("speed", 0.0) > 0.0:
        speed *= 2.0
    if potion_effect_timers.get("turbo", 0.0) > 0.0:
        speed *= 3.0
    var camera_basis := camera_pivot.global_transform.basis
    var camera_forward := -camera_basis.z
    var camera_right := camera_basis.x
    camera_forward.y = 0.0
    camera_right.y = 0.0
    camera_forward = camera_forward.normalized()
    camera_right = camera_right.normalized()
    var direction := (camera_right * input_dir.x + camera_forward * input_dir.y).normalized()
    player.velocity.x = direction.x * speed
    player.velocity.z = direction.z * speed
    if potion_effect_timers.get("flight", 0.0) > 0.0:
        player.velocity.y = 2.0
    elif not player.is_on_floor():
        var gravity_scale := 0.25 if potion_effect_timers.get("feather", 0.0) > 0.0 or potion_effect_timers.get("moon", 0.0) > 0.0 else 1.0
        player.velocity.y -= 20.0 * gravity_scale * get_physics_process_delta_time()
    else:
        if Input.is_action_just_pressed("jump"):
            player.velocity.y = 6.5 * (2.0 if potion_effect_timers.get("jump", 0.0) > 0.0 or potion_effect_timers.get("moon", 0.0) > 0.0 else 1.0)
            _play_sfx("jump")
    player.move_and_slide()
    if player.is_on_floor() and direction.length() > 0.1:
        footstep_timer -= delta
        if footstep_timer <= 0.0:
            _play_sfx("step")
            footstep_timer = 0.42 if speed == WALK_SPEED else 0.30
    else:
        footstep_timer = 0.0
    if direction.length() > 0.1:
        var target_y := atan2(-direction.x, -direction.z)
        player.rotation.y = lerp_angle(player.rotation.y, target_y, 0.18)

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo:
        if event.keycode == KEY_E or event.keycode == KEY_F:
            _interact()
        elif event.keycode == KEY_Q:
            _water_nearest()

    # Camera control is restricted to the right half of the screen.
    # The left joystick finger is tracked separately by the joystick Control.
    if event is InputEventScreenTouch:
        if event.pressed:
            var screen_size := get_viewport().get_visible_rect().size
            var in_camera_zone: bool = event.position.x > screen_size.x * 0.52
            if in_camera_zone and camera_touch_index == -1:
                camera_touch_index = event.index
                touch_look = true
        elif event.index == camera_touch_index:
            camera_touch_index = -1
            touch_look = false
    elif event is InputEventScreenDrag:
        if touch_look and event.index == camera_touch_index:
            camera_pivot.rotate_y(-event.relative.x * 0.006)
            camera.rotation.x = clampf(camera.rotation.x - event.relative.y * 0.004, -0.65, 0.25)

func _make_world() -> void:
    var env := WorldEnvironment.new()
    var environment := Environment.new()
    environment.background_mode = Environment.BG_SKY
    var sky_material := ProceduralSkyMaterial.new()
    sky_material.sky_top_color = Color(0.12, 0.42, 0.82)
    sky_material.sky_horizon_color = Color(0.62, 0.82, 0.96)
    sky_material.sky_curve = 0.18
    sky_material.ground_bottom_color = Color(0.24, 0.32, 0.24)
    sky_material.ground_horizon_color = Color(0.68, 0.78, 0.72)
    sky_material.ground_curve = 0.12
    sky_material.sun_angle_max = 18.0
    sky_material.sun_curve = 0.12
    var sky := Sky.new()
    sky.sky_material = sky_material
    environment.sky = sky
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color(0.72, 0.80, 0.92)
    environment.ambient_light_energy = 0.85
    environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    env.environment = environment
    add_child(env)

    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-48, -30, 0)
    sun.light_color = Color(1.0, 0.96, 0.86)
    sun.light_energy = 1.15
    sun.shadow_enabled = true
    add_child(sun)

    _make_cloud_cluster(Vector3(-17.0, 16.0, -13.0), 1.0)
    _make_cloud_cluster(Vector3(15.0, 18.0, -17.0), 0.85)
    _make_cloud_cluster(Vector3(-18.0, 17.0, 12.0), 0.9)
    _make_cloud_cluster(Vector3(18.0, 16.0, 13.0), 1.05)
    _make_cloud_cluster(Vector3(0.0, 20.0, -21.0), 0.75)

    _box(self, Vector3(8, -0.25, 0), Vector3(64, 0.5, 48), Color(0.28, 0.55, 0.24), true, "Grass")
    _box(self, Vector3(0, -0.05, 0), Vector3(13, 0.08, 34), Color(0.48, 0.43, 0.34), false, "Path")
    _box(self, Vector3(0, -0.04, 0), Vector3(34, 0.08, 13), Color(0.48, 0.43, 0.34), false, "CrossPath")

    # Eight garden beds, each starts empty.
    var positions := [
        Vector3(-7, 0, -8), Vector3(-3.5, 0, -8), Vector3(0, 0, -8), Vector3(3.5, 0, -8),
        Vector3(-7, 0, 8), Vector3(-3.5, 0, 8), Vector3(0, 0, 8), Vector3(3.5, 0, 8)
    ]
    for i in positions.size():
        _make_plot(positions[i], i)

    for x in [-19.0, 19.0]:
        for z in [-18.0, -9.0, 0.0, 9.0, 18.0]:
            _make_tree(Vector3(x, 0, z))
    for z in [-19.0, 19.0]:
        for x in [-15.0, -7.0, 7.0, 15.0]:
            _make_tree(Vector3(x, 0, z))

    _make_fence()

func _make_player() -> void:
    player = CharacterBody3D.new()
    player.name = "Player"
    player.position = Vector3(0, 1.1, 15)
    add_child(player)
    var capsule := CapsuleMesh.new()
    capsule.radius = 0.38
    capsule.height = 1.7
    var body_mesh := MeshInstance3D.new()
    body_mesh.mesh = capsule
    body_mesh.position.y = 0.85
    body_mesh.material_override = _mat(Color(0.18, 0.42, 0.85))
    player.add_child(body_mesh)

    # Simple straw hat: wide brim and a smaller crown.
    var hat_brim := MeshInstance3D.new()
    var brim_mesh := CylinderMesh.new()
    brim_mesh.top_radius = 0.62
    brim_mesh.bottom_radius = 0.62
    brim_mesh.height = 0.09
    hat_brim.mesh = brim_mesh
    hat_brim.name = "DefaultHatBrim"
    default_hat_brim = hat_brim
    hat_brim.position = Vector3(0, 1.72, 0)
    hat_brim.material_override = _mat(Color(0.82, 0.68, 0.34))
    player.add_child(hat_brim)

    var hat_crown := MeshInstance3D.new()
    var crown_mesh := CylinderMesh.new()
    crown_mesh.top_radius = 0.29
    crown_mesh.bottom_radius = 0.34
    crown_mesh.height = 0.34
    hat_crown.mesh = crown_mesh
    hat_crown.name = "DefaultHatCrown"
    default_hat_crown = hat_crown
    hat_crown.position = Vector3(0, 1.91, 0)
    hat_crown.material_override = _mat(Color(0.91, 0.78, 0.45))
    player.add_child(hat_crown)

    # Косметическая шляпа волшебника — изначально скрыта.
    wizard_hat_root = Node3D.new()
    wizard_hat_root.name = "WizardHat"
    player.add_child(wizard_hat_root)
    var wizard_brim := MeshInstance3D.new()
    var wizard_brim_mesh := CylinderMesh.new()
    wizard_brim_mesh.top_radius = 0.58
    wizard_brim_mesh.bottom_radius = 0.68
    wizard_brim_mesh.height = 0.10
    wizard_brim.mesh = wizard_brim_mesh
    wizard_brim.position.y = 1.76
    wizard_brim.material_override = _mat(Color(0.22, 0.08, 0.48))
    wizard_hat_root.add_child(wizard_brim)
    var wizard_cone := MeshInstance3D.new()
    var wizard_cone_mesh := CylinderMesh.new()
    wizard_cone_mesh.top_radius = 0.025
    wizard_cone_mesh.bottom_radius = 0.34
    wizard_cone_mesh.height = 0.95
    wizard_cone.mesh = wizard_cone_mesh
    wizard_cone.position = Vector3(0, 2.25, 0)
    wizard_cone.rotation_degrees.z = -8
    wizard_cone.material_override = _mat(Color(0.28, 0.10, 0.62))
    wizard_hat_root.add_child(wizard_cone)
    var wizard_star := MeshInstance3D.new()
    var wizard_star_mesh := SphereMesh.new()
    wizard_star_mesh.radius = 0.075
    wizard_star_mesh.height = 0.15
    wizard_star.mesh = wizard_star_mesh
    wizard_star.position = Vector3(0, 2.32, -0.30)
    wizard_star.material_override = _mat(Color(1.0, 0.82, 0.18))
    wizard_hat_root.add_child(wizard_star)
    wizard_hat_root.visible = false

    # Кофта с пальмами. Силуэт и рисунок создаются простыми 3D-фигурами.
    palm_hoodie_root = Node3D.new()
    palm_hoodie_root.name = "PalmHoodie"
    player.add_child(palm_hoodie_root)
    var hoodie_body := MeshInstance3D.new()
    var hoodie_body_mesh := BoxMesh.new()
    hoodie_body_mesh.size = Vector3(0.79, 0.78, 0.53)
    hoodie_body.mesh = hoodie_body_mesh
    hoodie_body.position = Vector3(0, 0.94, 0)
    hoodie_body.material_override = _mat(Color(0.16, 0.48, 0.30))
    palm_hoodie_root.add_child(hoodie_body)
    for side in [-1.0, 1.0]:
        var sleeve := MeshInstance3D.new()
        var sleeve_mesh := BoxMesh.new()
        sleeve_mesh.size = Vector3(0.23, 0.68, 0.48)
        sleeve.mesh = sleeve_mesh
        sleeve.position = Vector3(side * 0.46, 0.96, 0)
        sleeve.material_override = _mat(Color(0.12, 0.40, 0.25))
        palm_hoodie_root.add_child(sleeve)
    var palm_trunk := MeshInstance3D.new()
    var palm_trunk_mesh := CylinderMesh.new()
    palm_trunk_mesh.top_radius = 0.018
    palm_trunk_mesh.bottom_radius = 0.025
    palm_trunk_mesh.height = 0.22
    palm_trunk.mesh = palm_trunk_mesh
    palm_trunk.position = Vector3(0, 0.96, -0.274)
    palm_trunk.material_override = _mat(Color(0.38, 0.20, 0.08))
    palm_hoodie_root.add_child(palm_trunk)
    for i in range(5):
        var palm_leaf := MeshInstance3D.new()
        var palm_leaf_mesh := CapsuleMesh.new()
        palm_leaf_mesh.radius = 0.035
        palm_leaf_mesh.height = 0.24
        palm_leaf.mesh = palm_leaf_mesh
        var leaf_angle := TAU * float(i) / 5.0
        palm_leaf.position = Vector3(cos(leaf_angle) * 0.09, 1.08 + sin(leaf_angle) * 0.07, -0.28)
        palm_leaf.rotation.z = -leaf_angle * 0.45
        palm_leaf.rotation.x = leaf_angle * 0.25
        palm_leaf.material_override = _mat(Color(0.10, 0.72, 0.24))
        palm_hoodie_root.add_child(palm_leaf)
    palm_hoodie_root.visible = false

    var shape := CollisionShape3D.new()
    var capsule_shape := CapsuleShape3D.new()
    capsule_shape.radius = 0.38
    capsule_shape.height = 1.7
    shape.shape = capsule_shape
    shape.position.y = 0.85
    player.add_child(shape)

    camera_pivot = Node3D.new()
    camera_pivot.position.y = 1.45
    player.add_child(camera_pivot)
    camera = Camera3D.new()
    camera.position = Vector3(0, 2.2, 5.5)
    camera.rotation_degrees.x = -12
    camera.current = true
    camera_pivot.add_child(camera)

func _make_plot(pos: Vector3, index: int) -> void:
    var plot_root := Node3D.new()
    plot_root.position = pos
    add_child(plot_root)
    _box(plot_root, Vector3.ZERO, Vector3(2.7, 0.28, 2.7), Color(0.38, 0.22, 0.12), true, "Soil")
    _box(plot_root, Vector3(0, 0.16, 0), Vector3(2.45, 0.08, 2.45), Color(0.24, 0.14, 0.08), false, "Dirt")

    # Four low wooden boards frame the garden bed.
    var wood := Color(0.48, 0.29, 0.13)
    _box(plot_root, Vector3(0, 0.27, -1.38), Vector3(2.9, 0.18, 0.18), wood, false, "WoodBorderBack")
    _box(plot_root, Vector3(0, 0.27, 1.38), Vector3(2.9, 0.18, 0.18), wood, false, "WoodBorderFront")
    _box(plot_root, Vector3(-1.38, 0.27, 0), Vector3(0.18, 0.18, 2.9), wood, false, "WoodBorderLeft")
    _box(plot_root, Vector3(1.38, 0.27, 0), Vector3(0.18, 0.18, 2.9), wood, false, "WoodBorderRight")
    var label := Label3D.new()
    label.text = "Грядка %d" % (index + 1)
    label.position = Vector3(0, 0.5, -1.7)
    label.font_size = 32
    label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    plot_root.add_child(label)
    plots.append({
        "root": plot_root, "planted": false, "ripe": false,
        "growth": 0.0, "plant": null, "index": index,
        "watered": false, "kind": "", "mutation": "", "water_outline": null, "locked": false, "food_bowl": false, "bowl_visual": null
    })
    # Blue glowing border appears after this bed is watered.
    var outline := Node3D.new()
    outline.position.y = 0.23
    plot_root.add_child(outline)
    var glow := StandardMaterial3D.new()
    glow.albedo_color = Color(0.08, 0.45, 1.0)
    glow.emission_enabled = true
    glow.emission = Color(0.04, 0.28, 1.0)
    glow.emission_energy_multiplier = 1.8
    glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    var bars := [
        [Vector3(0, 0, -1.28), Vector3(2.55, 0.045, 0.055)],
        [Vector3(0, 0, 1.28), Vector3(2.55, 0.045, 0.055)],
        [Vector3(-1.28, 0, 0), Vector3(0.055, 0.045, 2.55)],
        [Vector3(1.28, 0, 0), Vector3(0.055, 0.045, 2.55)]
    ]
    for bar in bars:
        var edge := MeshInstance3D.new()
        var edge_mesh := BoxMesh.new()
        edge_mesh.size = bar[1]
        edge.mesh = edge_mesh
        edge.position = bar[0]
        edge.material_override = glow
        outline.add_child(edge)
    outline.visible = false
    plots[plots.size() - 1]["water_outline"] = outline

func _make_cloud_cluster(pos: Vector3, cloud_scale: float) -> void:
    # Простые мягкие облака из нескольких белых сфер, без физики и текстур.
    var cloud_root := Node3D.new()
    cloud_root.position = pos
    add_child(cloud_root)
    var cloud_material := StandardMaterial3D.new()
    cloud_material.albedo_color = Color(0.96, 0.985, 1.0)
    cloud_material.roughness = 1.0
    cloud_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    var puffs := [
        [Vector3(-1.0, 0.0, 0.0), Vector3(1.35, 0.62, 0.82)],
        [Vector3(-0.25, 0.28, 0.0), Vector3(1.45, 0.92, 0.95)],
        [Vector3(0.75, 0.08, 0.0), Vector3(1.5, 0.68, 0.88)],
        [Vector3(1.45, -0.05, 0.08), Vector3(1.0, 0.52, 0.72)]
    ]
    for puff in puffs:
        var cloud := MeshInstance3D.new()
        var cloud_mesh := SphereMesh.new()
        cloud_mesh.radius = 1.0
        cloud_mesh.height = 2.0
        cloud.mesh = cloud_mesh
        cloud.position = puff[0]
        cloud.scale = puff[1] * cloud_scale
        cloud.material_override = cloud_material
        cloud_root.add_child(cloud)


func _make_tree(pos: Vector3) -> void:
    var trunk := _box(self, pos + Vector3(0, 1.0, 0), Vector3(0.45, 2.0, 0.45), Color(0.34, 0.19, 0.09), false, "TreeTrunk")
    var crown := MeshInstance3D.new()
    var mesh := SphereMesh.new()
    mesh.radius = 1.25
    mesh.height = 2.5
    crown.mesh = mesh
    crown.position = pos + Vector3(0, 2.7, 0)
    crown.material_override = _mat(Color(0.12, 0.38, 0.15))
    add_child(crown)

func _make_fence() -> void:
    for i in range(-23, 40):
        _box(self, Vector3(i * 1.0, 0.45, -22), Vector3(0.12, 0.9, 0.12), Color(0.55, 0.35, 0.18), false)
        _box(self, Vector3(i * 1.0, 0.45, 22), Vector3(0.12, 0.9, 0.12), Color(0.55, 0.35, 0.18), false)
    _box(self, Vector3(8, 0.65, -22), Vector3(63, 0.12, 0.12), Color(0.55, 0.35, 0.18), false)
    _box(self, Vector3(8, 0.65, 22), Vector3(63, 0.12, 0.12), Color(0.55, 0.35, 0.18), false)

func _make_ui() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    var panel := PanelContainer.new()
    panel.position = Vector2(16, 14)
    panel.custom_minimum_size = Vector2(270, 76)
    layer.add_child(panel)

    index_dialog = Window.new()
    index_dialog.title = "Индекс растений"
    index_dialog.size = Vector2i(430, 500)
    index_dialog.min_size = Vector2i(360, 320)
    index_dialog.transient = true
    index_dialog.exclusive = true
    layer.add_child(index_dialog)
    index_dialog.close_requested.connect(index_dialog.hide)

    var index_layout := VBoxContainer.new()
    index_layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    index_dialog.add_child(index_layout)

    var index_scroll := ScrollContainer.new()
    index_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    index_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    index_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    index_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
    index_layout.add_child(index_scroll)

    index_text = Label.new()
    index_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    index_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    index_text.custom_minimum_size = Vector2(380, 0)
    index_scroll.add_child(index_text)

    var index_close_button := Button.new()
    index_close_button.text = "Закрыть"
    index_close_button.custom_minimum_size = Vector2(0, 44)
    index_close_button.pressed.connect(index_dialog.hide)
    index_layout.add_child(index_close_button)

    # Seed shop: one universal seed type, with random crops after planting.
    shop_dialog = Window.new()
    shop_dialog.title = "Магазин семян"
    shop_dialog.size = Vector2i(440, 430)
    shop_dialog.min_size = Vector2i(380, 360)
    shop_dialog.transient = true
    shop_dialog.exclusive = true
    layer.add_child(shop_dialog)
    shop_dialog.close_requested.connect(shop_dialog.hide)

    var shop_contents := VBoxContainer.new()
    shop_contents.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    shop_contents.add_theme_constant_override("separation", 10)
    shop_dialog.add_child(shop_contents)

    var tabs := HBoxContainer.new()
    tabs.add_theme_constant_override("separation", 8)
    shop_contents.add_child(tabs)
    var seeds_tab := Button.new()
    seeds_tab.text = "🌱 Семена"
    seeds_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    seeds_tab.pressed.connect(func(): _show_shop_tab(true))
    tabs.add_child(seeds_tab)
    var upgrades_tab := Button.new()
    upgrades_tab.text = "🔧 Улучшения"
    upgrades_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    upgrades_tab.pressed.connect(func(): _show_shop_tab(false))
    tabs.add_child(upgrades_tab)
    var cosmetics_tab := Button.new()
    cosmetics_tab.text = "✨ Косметика"
    cosmetics_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    cosmetics_tab.pressed.connect(_show_cosmetics_tab)
    tabs.add_child(cosmetics_tab)
    var pets_tab := Button.new()
    pets_tab.text = "🐾 Питомцы"
    pets_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    pets_tab.pressed.connect(_show_alchemist_tab)
    tabs.add_child(pets_tab)
    var items_tab := Button.new()
    items_tab.text = "🔒 Предметы"
    items_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    items_tab.pressed.connect(_show_items_tab)
    tabs.add_child(items_tab)

    var shop_scroll := ScrollContainer.new()
    shop_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    shop_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    shop_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    shop_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
    shop_contents.add_child(shop_scroll)

    shop_seed_panel = VBoxContainer.new()
    shop_seed_panel.add_theme_constant_override("separation", 10)
    shop_scroll.add_child(shop_seed_panel)
    var shop_description := Label.new()
    shop_description.text = "Универсальные семена — результат случайный!\nТеперь в саду 38 видов растений. Чем реже фрукт, тем дороже его продажа."
    shop_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    shop_seed_panel.add_child(shop_description)
    shop_balance_label = Label.new()
    shop_balance_label.add_theme_font_size_override("font_size", 20)
    shop_seed_panel.add_child(shop_balance_label)
    var buy_one_button := Button.new()
    buy_one_button.text = "Купить 1× семя — 5 монет"
    buy_one_button.custom_minimum_size = Vector2(0, 48)
    buy_one_button.pressed.connect(func(): _buy_seed_pack(1, 5))
    shop_seed_panel.add_child(buy_one_button)
    var buy_ten_button := Button.new()
    buy_ten_button.text = "Купить 10× семян — 45 монет"
    buy_ten_button.custom_minimum_size = Vector2(0, 48)
    buy_ten_button.pressed.connect(func(): _buy_seed_pack(10, 45))
    shop_seed_panel.add_child(buy_ten_button)

    shop_upgrade_panel = VBoxContainer.new()
    shop_upgrade_panel.add_theme_constant_override("separation", 10)
    shop_scroll.add_child(shop_upgrade_panel)
    shop_upgrade_label = Label.new()
    shop_upgrade_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    shop_upgrade_panel.add_child(shop_upgrade_label)
    var beds_button := Button.new()
    beds_button.text = "Купить ещё 4 грядки"
    beds_button.custom_minimum_size = Vector2(0, 52)
    beds_button.pressed.connect(_buy_bed_upgrade)
    shop_upgrade_panel.add_child(beds_button)
    var growth_button := Button.new()
    growth_button.text = "Улучшить скорость созревания"
    growth_button.custom_minimum_size = Vector2(0, 52)
    growth_button.pressed.connect(_buy_growth_upgrade)
    shop_upgrade_panel.add_child(growth_button)
    shop_upgrade_panel.hide()

    shop_cosmetic_panel = VBoxContainer.new()
    shop_cosmetic_panel.add_theme_constant_override("separation", 10)
    shop_scroll.add_child(shop_cosmetic_panel)
    var cosmetic_description := Label.new()
    cosmetic_description.text = "Украшай своего персонажа! Купленные предметы сразу надеваются."
    cosmetic_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    shop_cosmetic_panel.add_child(cosmetic_description)
    shop_cosmetic_balance_label = Label.new()
    shop_cosmetic_balance_label.add_theme_font_size_override("font_size", 20)
    shop_cosmetic_panel.add_child(shop_cosmetic_balance_label)
    wizard_hat_button = Button.new()
    wizard_hat_button.custom_minimum_size = Vector2(0, 52)
    wizard_hat_button.pressed.connect(_toggle_wizard_hat)
    shop_cosmetic_panel.add_child(wizard_hat_button)
    palm_hoodie_button = Button.new()
    palm_hoodie_button.custom_minimum_size = Vector2(0, 52)
    palm_hoodie_button.pressed.connect(_toggle_palm_hoodie)
    shop_cosmetic_panel.add_child(palm_hoodie_button)
    shop_cosmetic_panel.hide()

    shop_item_panel = VBoxContainer.new()
    shop_item_panel.add_theme_constant_override("separation", 10)
    shop_scroll.add_child(shop_item_panel)
    var item_description := Label.new()
    item_description.text = "Предметы для сада. Замок защищает выбранное растение от случайного сбора."
    item_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    shop_item_panel.add_child(item_description)
    lock_item_status = Label.new()
    lock_item_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    shop_item_panel.add_child(lock_item_status)
    lock_item_button = Button.new()
    lock_item_button.custom_minimum_size = Vector2(0, 54)
    lock_item_button.pressed.connect(_use_or_buy_lock)
    shop_item_panel.add_child(lock_item_button)
    unlock_item_button = Button.new()
    unlock_item_button.custom_minimum_size = Vector2(0, 54)
    unlock_item_button.pressed.connect(_use_unlock_item)
    shop_item_panel.add_child(unlock_item_button)
    playground_shop_button = Button.new()
    playground_shop_button.custom_minimum_size = Vector2(0, 58)
    playground_shop_button.pressed.connect(_buy_playground)
    shop_item_panel.add_child(playground_shop_button)
    race_track_shop_button = Button.new()
    race_track_shop_button.custom_minimum_size = Vector2(0, 58)
    race_track_shop_button.pressed.connect(_buy_race_track)
    shop_item_panel.add_child(race_track_shop_button)
    shop_item_panel.hide()

    alchemist_shop_panel = VBoxContainer.new()
    alchemist_shop_panel.add_theme_constant_override("separation", 10)
    shop_scroll.add_child(alchemist_shop_panel)
    var alchemist_info := Label.new()
    alchemist_info.text = "🧪 Алхимик — 15 000 монет. Каждые 60 секунд кладёт случайное зелье в инвентарь внизу экрана. Зелья можно накапливать."
    alchemist_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    alchemist_shop_panel.add_child(alchemist_info)
    alchemist_shop_button = Button.new()
    alchemist_shop_button.custom_minimum_size = Vector2(0, 58)
    alchemist_shop_button.pressed.connect(_buy_alchemist)
    alchemist_shop_panel.add_child(alchemist_shop_button)
    alchemist_shop_panel.hide()

    var shop_close_button := Button.new()
    shop_close_button.text = "Закрыть"
    shop_close_button.pressed.connect(shop_dialog.hide)
    shop_contents.add_child(shop_close_button)

    var index_button := Button.new()
    index_button.text = "Индекс"
    index_button.position = Vector2(-330, 16)
    index_button.anchor_left = 1
    index_button.anchor_right = 1
    index_button.custom_minimum_size = Vector2(145, 54)
    index_button.pressed.connect(_open_plant_index)
    layer.add_child(index_button)

    var shop_button := Button.new()
    shop_button.text = "Магазин"
    shop_button.position = Vector2(-170, 16)
    shop_button.anchor_left = 1
    shop_button.anchor_right = 1
    shop_button.custom_minimum_size = Vector2(150, 54)
    shop_button.pressed.connect(_open_shop)
    layer.add_child(shop_button)

    var potion_bar := PanelContainer.new()
    potion_bar.anchor_left = 0.5
    potion_bar.anchor_right = 0.5
    potion_bar.anchor_top = 1.0
    potion_bar.anchor_bottom = 1.0
    potion_bar.position = Vector2(-250, -272)
    potion_bar.custom_minimum_size = Vector2(500, 62)
    potion_bar.mouse_filter = Control.MOUSE_FILTER_STOP
    layer.add_child(potion_bar)
    var potion_layout := VBoxContainer.new()
    potion_layout.add_theme_constant_override("separation", 2)
    potion_bar.add_child(potion_layout)
    potion_status_label = Label.new()
    potion_status_label.text = "🧪 Зелья появятся здесь после покупки алхимика"
    potion_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    potion_layout.add_child(potion_status_label)
    var potion_slots := HBoxContainer.new()
    potion_slots.alignment = BoxContainer.ALIGNMENT_CENTER
    potion_slots.add_theme_constant_override("separation", 4)
    potion_layout.add_child(potion_slots)
    for slot_index in range(8):
        var slot_button := Button.new()
        slot_button.custom_minimum_size = Vector2(54, 38)
        slot_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        slot_button.text = "—"
        slot_button.pressed.connect(_use_potion_slot.bind(slot_index))
        potion_slots.add_child(slot_button)
        potion_slot_buttons.append(slot_button)
    retro_button = Button.new()
    retro_button.text = "🟠 Ретро-луч"
    retro_button.position = Vector2(-170, -220)
    retro_button.anchor_left = 1.0
    retro_button.anchor_right = 1.0
    retro_button.anchor_top = 1.0
    retro_button.anchor_bottom = 1.0
    retro_button.custom_minimum_size = Vector2(150, 48)
    retro_button.pressed.connect(_fire_retro_potion)
    retro_button.visible = false
    layer.add_child(retro_button)

    var save_button := Button.new()
    save_button.text = "Сохранения"
    save_button.position = Vector2(-500, 16)
    save_button.anchor_left = 1
    save_button.anchor_right = 1
    save_button.custom_minimum_size = Vector2(155, 54)
    save_button.pressed.connect(_open_save_dialog)
    layer.add_child(save_button)

    save_dialog = Window.new()
    save_dialog.title = "Сохранение игры"
    save_dialog.size = Vector2i(390, 260)
    save_dialog.min_size = Vector2i(340, 230)
    save_dialog.transient = true
    save_dialog.exclusive = true
    layer.add_child(save_dialog)
    save_dialog.close_requested.connect(save_dialog.hide)
    var save_layout := VBoxContainer.new()
    save_layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    save_dialog.add_child(save_layout)
    var save_info := Label.new()
    save_info.text = "Слот 1 — загружается вручную. Автозагрузка выключена."
    save_layout.add_child(save_info)
    var save_now_button := Button.new()
    save_now_button.text = "Сохранить в слот 1"
    save_now_button.custom_minimum_size = Vector2(0, 48)
    save_now_button.pressed.connect(func(): _save_game(true))
    save_layout.add_child(save_now_button)
    var load_button := Button.new()
    load_button.text = "Загрузить слот 1"
    load_button.custom_minimum_size = Vector2(0, 48)
    load_button.pressed.connect(_load_game)
    save_layout.add_child(load_button)
    autosave_checkbox = CheckBox.new()
    autosave_checkbox.text = "Автосохранение каждые 15 секунд"
    autosave_checkbox.button_pressed = autosave_enabled
    autosave_checkbox.toggled.connect(_set_autosave_enabled)
    save_layout.add_child(autosave_checkbox)
    var save_close_button := Button.new()
    save_close_button.text = "Закрыть"
    save_close_button.pressed.connect(save_dialog.hide)
    save_layout.add_child(save_close_button)

    hud_label = Label.new()
    hud_label.add_theme_font_size_override("font_size", 22)
    panel.add_child(hud_label)

    message_label = Label.new()
    message_label.position = Vector2(16, 105)
    message_label.add_theme_font_size_override("font_size", 20)
    message_label.add_theme_color_override("font_color", Color.WHITE)
    layer.add_child(message_label)

    var interact := Button.new()
    interact_button = interact
    interact.text = "Посадить / собрать"
    interact.position = Vector2(-210, -145)
    interact.anchor_left = 1
    interact.anchor_top = 1
    interact.anchor_right = 1
    interact.anchor_bottom = 1
    interact.custom_minimum_size = Vector2(190, 62)
    interact.pressed.connect(_interact)
    layer.add_child(interact)

    var water := Button.new()
    water.text = "Полить"
    water.position = Vector2(-210, -75)
    water.anchor_left = 1
    water.anchor_top = 1
    water.anchor_right = 1
    water.anchor_bottom = 1
    water.custom_minimum_size = Vector2(190, 58)
    water.pressed.connect(_water_nearest)
    layer.add_child(water)

    var jump := Button.new()
    jump.text = "Прыжок"
    jump.position = Vector2(-420, -75)
    jump.anchor_left = 1
    jump.anchor_top = 1
    jump.anchor_right = 1
    jump.anchor_bottom = 1
    jump.custom_minimum_size = Vector2(110, 58)
    jump.pressed.connect(func():
        player.velocity.y = 6.5 * (2.0 if potion_effect_timers.get("jump", 0.0) > 0.0 or potion_effect_timers.get("moon", 0.0) > 0.0 else 1.0)
        _play_sfx("jump")
    )
    layer.add_child(jump)

    var run := Button.new()
    run.text = "Бег"
    run.position = Vector2(20, -75)
    run.anchor_top = 1
    run.anchor_bottom = 1
    run.custom_minimum_size = Vector2(110, 58)
    run.button_down.connect(func(): is_running = true)
    run.button_up.connect(func(): is_running = false)
    layer.add_child(run)

    # Analog joystick on the lower-left side. Camera is controlled only
    # by swiping on the open right half of the screen.
    var joystick := GardenVirtualJoystick.new()
    joystick.name = "GardenVirtualJoystick"
    joystick.position = Vector2(16, -226)
    joystick.anchor_top = 1
    joystick.anchor_bottom = 1
    joystick.moved.connect(func(direction: Vector2): move_input = direction)
    layer.add_child(joystick)

func _update_playground_interact_button() -> void:
    if not is_instance_valid(interact_button):
        return
    if driving_rainbow_car:
        interact_button.text = "Выйти из машины"
        return
    if is_instance_valid(rainbow_car) and is_instance_valid(player) and player.global_position.distance_to(rainbow_car.global_position) < 3.5:
        interact_button.text = "Сесть за руль"
        return
    if is_instance_valid(sitting_seat):
        interact_button.text = "Встать"
        return
    var near_seat := _get_nearest_playground_seat(3.0)
    interact_button.text = "Сесть" if near_seat != null else "Посадить / собрать"

func _get_nearest_playground_seat(max_distance: float = 2.6) -> Node3D:
    if not playground_purchased or not is_instance_valid(playground_root) or not is_instance_valid(player):
        return null
    var seats := playground_root.find_children("*Seat", "MeshInstance3D", true, false)
    var nearest: Node3D = null
    var nearest_distance := max_distance
    for item in seats:
        if not item is Node3D:
            continue
        var distance := player.global_position.distance_to(item.global_position)
        if distance < nearest_distance:
            nearest_distance = distance
            nearest = item as Node3D
    return nearest

func _interact() -> void:
    if driving_rainbow_car:
        driving_rainbow_car = false
        rainbow_car_speed = 0.0
        player.visible = true
        player.global_position = rainbow_car.global_position + Vector3(1.8, 0.5, 0.0)
        _say("Ты вышел из радужной машины.")
        return
    if is_instance_valid(rainbow_car) and player.global_position.distance_to(rainbow_car.global_position) < 3.5:
        driving_rainbow_car = true
        sitting_seat = null
        rainbow_car_speed = 0.0
        player.visible = false
        player.global_position = rainbow_car.global_position + Vector3(0, 0.72, 0)
        _say("Ты за рулём! Стик вверх — газ, вниз — назад, влево и вправо — поворот.")
        return
    if is_instance_valid(sitting_seat):
        sitting_seat = null
        _say("Ты встал с аттракциона.")
        return
    if _try_sit_playground():
        return
    var plot := _nearest_plot()
    if plot.is_empty():
        _say("Подойди поближе к грядке.")
        return
    if unlock_mode_active and not bool(plot.get("locked", false)):
        _say("На этом растении нет замка.")
        return
    if unlock_mode_active and bool(plot.get("locked", false)):
        plot["locked"] = false
        lock_item_count = maxi(lock_item_count - 1, 0)
        unlock_mode_active = false
        var old_label = plot["plant"].get_node_or_null("LockLabel") if is_instance_valid(plot.get("plant")) else null
        if old_label != null:
            old_label.queue_free()
        _update_shop_labels()
        _save_game(false)
        _say("🔓 Замок снят! Теперь растение можно собрать.")
        return
    if lock_mode_active and not bool(plot.get("planted", false)):
        _say("Рядом нет растения для замка. Подойди к посаженному растению.")
        return
    if lock_mode_active and bool(plot.get("locked", false)):
        _say("Это растение уже заблокировано!")
        return
    if lock_mode_active and bool(plot.get("planted", false)):
        plot["locked"] = true
        lock_item_count = maxi(lock_item_count - 1, 0)
        lock_mode_active = false
        _add_lock_label(plot)
        _update_shop_labels()
        _save_game(false)
        _say("🔒 Растение заблокировано! Его нельзя собрать.")
        return
    if bool(plot.get("locked", false)):
        _say("🔒 Это растение заблокировано и его нельзя собрать.")
        return
    if bool(plot.get("food_bowl", false)):
        _show_pet_feed_choice(plot)
        return
    if not plot["planted"]:
        if seeds <= 0:
            _say("Семена закончились! Собери урожай и купи новые.")
            return
        seeds -= 1
        plot["planted"] = true
        plot["growth"] = 0.0
        plot["watered"] = false
        var roll := crop_rng.randf_range(0.0, 100.0)
        # Яйцо занимает 5% выпадений; бустеры сохраняют свои 5%.
        var adjusted_roll := (roll - 5.0) / 95.0 * 100.0
        if roll < 5.0:
            plot["kind"] = "egg"
        elif adjusted_roll >= 95.0:
            var booster_roll := adjusted_roll - 95.0
            if booster_roll < 1.5 and not _has_booster("goldflower"):
                plot["kind"] = "goldflower"
            elif booster_roll < 3.0 and not _has_booster("crystalbush"):
                plot["kind"] = "crystalbush"
            elif booster_roll < 3.5 and not _has_booster("rainbowtree"):
                plot["kind"] = "rainbowtree"
            elif booster_roll < 5.0 and not _has_booster("shadowmushroom"):
                plot["kind"] = "shadowmushroom"
            else:
                plot["kind"] = "regular"
        else:
            var normal_roll := adjusted_roll / 95.0 * 100.0
            if normal_roll >= 99.783:
                if normal_roll < 99.863:
                    plot["kind"] = "heartflower"
                elif normal_roll < 99.913:
                    plot["kind"] = "stormberry"
                elif normal_roll < 99.938:
                    plot["kind"] = "voidfruit"
                elif normal_roll < 99.958:
                    plot["kind"] = "rainbowcrystal"
                elif normal_roll < 99.973:
                    plot["kind"] = "snowplum"
                elif normal_roll < 99.985:
                    plot["kind"] = "runetree"
                elif normal_roll < 99.994:
                    plot["kind"] = "galaxypear"
                elif normal_roll < 99.999:
                    plot["kind"] = "divinelily"
                else:
                    plot["kind"] = "absolute"
            else:
                normal_roll = normal_roll / 99.783 * 100.0
                if normal_roll < 12.9:
                    plot["kind"] = "regular"
                elif normal_roll < 18.9:
                    plot["kind"] = "lemon"
                elif normal_roll < 22.9:
                    plot["kind"] = "raspberry"
                elif normal_roll < 25.4:
                    plot["kind"] = "blueberry"
                elif normal_roll < 26.9:
                    plot["kind"] = "coconut"
                elif normal_roll < 27.9:
                    plot["kind"] = "avocado"
                elif normal_roll < 46.5:
                    plot["kind"] = "banana"
                elif normal_roll < 55.8:
                    plot["kind"] = "dragon"
                elif normal_roll < 66.96:
                    plot["kind"] = "apple"
                elif normal_roll < 74.4:
                    plot["kind"] = "orange"
                elif normal_roll < 79.98:
                    plot["kind"] = "grapes"
                elif normal_roll < 83.7:
                    plot["kind"] = "watermelon"
                elif normal_roll < 86.49:
                    plot["kind"] = "pineapple"
                elif normal_roll < 88.35:
                    plot["kind"] = "kiwi"
                elif normal_roll < 89.745:
                    plot["kind"] = "mango"
                elif normal_roll < 90.675:
                    plot["kind"] = "peach"
                elif normal_roll < 91.605:
                    plot["kind"] = "cherry"
                elif normal_roll < 93.0:
                    plot["kind"] = "starfruit"
                elif normal_roll < 99.0:
                    plot["kind"] = "peas"
                elif normal_roll < 99.35:
                    plot["kind"] = "moonberry"
                elif normal_roll < 99.55:
                    plot["kind"] = "emberpepper"
                elif normal_roll < 99.70:
                    plot["kind"] = "crystalpear"
                elif normal_roll < 99.80:
                    plot["kind"] = "cloudberry"
                elif normal_roll < 99.87:
                    plot["kind"] = "sunlotus"
                elif normal_roll < 99.92:
                    plot["kind"] = "ghostberry"
                elif normal_roll < 99.95:
                    plot["kind"] = "meteorfruit"
                elif normal_roll < 99.97:
                    plot["kind"] = "voidorchid"
                elif normal_roll < 99.985:
                    plot["kind"] = "ancientseed"
                else:
                    plot["kind"] = "aurorafruit"
        var mutations: Array[String] = []
        var mutation_bonus := (5.0 * _get_booster_mutation_multiplier("rainbowtree") if _has_booster("rainbowtree") else 0.0) + (8.0 if potion_effect_timers.get("luck", 0.0) > 0.0 else 0.0)
        if _roll_mutation(35.0, mutation_bonus):
            mutations.append("gold")
        if _roll_mutation(10.0, mutation_bonus):
            mutations.append("diamond")
        if _roll_mutation(20.0, mutation_bonus):
            mutations.append("big")
        if _roll_mutation(5.0, mutation_bonus):
            mutations.append("rainbow")
        if _roll_mutation(1.0, mutation_bonus):
            mutations.append("colossal")
        if _roll_mutation(7.0, mutation_bonus):
            mutations.append("huge")
        if _roll_mutation(30.0, mutation_bonus + (8.0 if potion_effect_timers.get("luck", 0.0) > 0.0 else 0.0)):
            mutations.append("frozen")
        if plot["kind"] == "egg":
            mutations.clear()
        plot["mutation"] = mutations
        var rolled_crop := _crop_info(str(plot["kind"]), mutations)
        recent_rolls.append("%s — %s (мутации: %s, число: %.2f)" % [str(rolled_crop["name"]), str(rolled_crop.get("rarity", "Обычное")), str(rolled_crop["mutation_name"]), roll])
        if recent_rolls.size() > 20:
            recent_rolls.pop_front()
        if is_instance_valid(plot["water_outline"]):
            plot["water_outline"].visible = false
        _spawn_plant(plot)
        if crop_rng.randf() < 0.03:
            plot["food_bowl"] = true
            _make_food_bowl(plot)
            _say("🥣 Появилась миска с угощением! Нажми «Собрать», чтобы выбрать питомца.")
        _play_sfx("plant")
        _say("Семя посажено! Поливай его и подожди немного.")
    elif plot["ripe"]:
        if str(plot.get("kind", "")) == "egg":
            var pet_roll := crop_rng.randf()
            if pet_roll < 0.20:
                var was_duplicate := dragon_count > 0
                dragon_count += 1
                if was_duplicate:
                    _say("🐉 Повторный дракон! " + _pet_upgrade_text(dragon_count))
                else:
                    _say("🥚 Яйцо вылупилось! Ты получил ДРАКОНА 🐉")
            elif pet_roll < 0.60:
                var was_duplicate := cat_count > 0
                cat_count += 1
                if was_duplicate:
                    _say("🐱 Повторная кошка! " + _pet_upgrade_text(cat_count))
                else:
                    _say("🥚 Яйцо вылупилось! Ты получил кошку 🐱")
            else:
                var was_duplicate := dog_count > 0
                dog_count += 1
                if was_duplicate:
                    _say("🐶 Повторная собака! " + _pet_upgrade_text(dog_count))
                else:
                    _say("🥚 Яйцо вылупилось! Ты получил собаку 🐶")
            _clear_plot_crop(plot)
            _refresh_pet_visuals()
            _update_hud()
            _save_game(false)
            _play_sfx("harvest")
            return
        var crop_data := _crop_info(str(plot["kind"]), plot.get("mutation", []))
        var reward: int = int(crop_data["price"])
        if potion_effect_timers.get("double", 0.0) > 0.0:
            reward *= 2
        if potion_effect_timers.get("golden", 0.0) > 0.0:
            reward *= 5
        if _has_booster("goldflower"):
            var gold_bonus := 0.15 * _get_booster_mutation_multiplier("goldflower")
            reward = int(round(float(reward) * (1.0 + gold_bonus)))
        if _has_booster("shadowmushroom"):
            var shadow_bonus := 0.10 * _get_booster_mutation_multiplier("shadowmushroom")
            reward = int(round(float(reward) * (1.0 + shadow_bonus)))
        var crop_name: String = str(crop_data["name"])
        plant_index[crop_name] = int(plant_index.get(crop_name, 0)) + 1
        plot["planted"] = false
        plot["ripe"] = false
        plot["growth"] = 0.0
        plot["watered"] = false
        plot["kind"] = ""
        plot["mutation"] = []
        if is_instance_valid(plot["water_outline"]):
            plot["water_outline"].visible = false
        if is_instance_valid(plot["plant"]):
            plot["plant"].queue_free()
        plot["plant"] = null
        coins += reward
        _play_sfx("harvest")
        _update_hud()
        _update_shop_labels()
        _say("%s собраны! +%d монет." % [crop_name, reward])
    else:
        _say("Растение ещё растёт. Не забывай поливать!")


func _make_food_bowl(plot: Dictionary) -> void:
    var old_bowl = plot.get("bowl_visual")
    if is_instance_valid(old_bowl):
        old_bowl.queue_free()
    var bowl := Node3D.new()
    bowl.name = "PetFoodBowl"
    bowl.position = Vector3(0.0, 0.18, 1.05)
    var dish := MeshInstance3D.new()
    var dish_mesh := CylinderMesh.new()
    dish_mesh.top_radius = 0.42
    dish_mesh.bottom_radius = 0.30
    dish_mesh.height = 0.16
    dish.mesh = dish_mesh
    dish.material_override = _mat(Color(0.25, 0.72, 1.0))
    bowl.add_child(dish)
    var food := MeshInstance3D.new()
    var food_mesh := SphereMesh.new()
    food_mesh.radius = 0.22
    food_mesh.height = 0.16
    food.mesh = food_mesh
    food.position.y = 0.12
    food.material_override = _mat(Color(1.0, 0.72, 0.18))
    bowl.add_child(food)
    plot["root"].add_child(bowl)
    plot["bowl_visual"] = bowl


func _show_pet_feed_choice(plot: Dictionary) -> void:
    if is_instance_valid(feed_dialog):
        feed_dialog.queue_free()
    feed_dialog = Window.new()
    feed_dialog.title = "Кому дать угощение?"
    feed_dialog.size = Vector2i(360, 280)
    feed_dialog.unresizable = true
    var panel := VBoxContainer.new()
    panel.add_theme_constant_override("separation", 10)
    feed_dialog.add_child(panel)
    var title := Label.new()
    title.text = "Выбери питомца для кормления:"
    panel.add_child(title)
    if dog_count > 0:
        var dog_button := Button.new()
        dog_button.text = "🐶 Покормить собаку"
        dog_button.pressed.connect(func(): _feed_pet("dog", plot))
        panel.add_child(dog_button)
    if cat_count > 0:
        var cat_button := Button.new()
        cat_button.text = "🐱 Покормить кошку"
        cat_button.pressed.connect(func(): _feed_pet("cat", plot))
        panel.add_child(cat_button)
    if dragon_count > 0:
        var dragon_button := Button.new()
        dragon_button.text = "🐉 Покормить дракона"
        dragon_button.pressed.connect(func(): _feed_pet("dragon", plot))
        panel.add_child(dragon_button)
    var cancel_button := Button.new()
    cancel_button.text = "Отмена"
    cancel_button.pressed.connect(func(): feed_dialog.hide())
    panel.add_child(cancel_button)
    add_child(feed_dialog)
    feed_dialog.popup_centered()


func _feed_pet(kind: String, plot: Dictionary) -> void:
    if not bool(plot.get("food_bowl", false)):
        return
    plot["food_bowl"] = false
    var bowl = plot.get("bowl_visual")
    if is_instance_valid(bowl):
        bowl.queue_free()
    plot["bowl_visual"] = null
    pet_food_boosts[kind] = 60.0
    if is_instance_valid(feed_dialog):
        feed_dialog.hide()
    var pet_name := "собаку" if kind == "dog" else ("кошку" if kind == "cat" else "дракона")
    _save_game(false)
    _say("🥣 Ты покормил %s! Перезарядка его способности снижена ещё на 20%% на 1 минуту." % pet_name)


func _clear_plot_crop(plot: Dictionary) -> void:
    var bowl = plot.get("bowl_visual")
    if is_instance_valid(bowl):
        bowl.queue_free()
    plot["bowl_visual"] = null
    plot["food_bowl"] = false
    plot["planted"] = false
    plot["ripe"] = false
    plot["growth"] = 0.0
    plot["watered"] = false
    plot["kind"] = ""
    plot["mutation"] = []
    if is_instance_valid(plot.get("water_outline")):
        plot["water_outline"].visible = false
    if is_instance_valid(plot.get("plant")):
        plot["plant"].queue_free()
    plot["plant"] = null


func _get_crop_reward(plot: Dictionary) -> int:
    var crop_data := _crop_info(str(plot.get("kind", "")), plot.get("mutation", []))
    var reward := int(crop_data["price"])
    if _has_booster("goldflower"):
        reward = int(round(float(reward) * (1.0 + 0.15 * _get_booster_mutation_multiplier("goldflower"))))
    if _has_booster("shadowmushroom"):
        reward = int(round(float(reward) * (1.0 + 0.10 * _get_booster_mutation_multiplier("shadowmushroom"))))
    return reward


func _dog_collect_random_fruit() -> void:
    var candidates: Array[Dictionary] = []
    for plot in plots:
        var kind := str(plot.get("kind", ""))
        if bool(plot.get("planted", false)) and bool(plot.get("ripe", false)) and not bool(plot.get("locked", false)) and not ["egg", "goldflower", "crystalbush", "rainbowtree", "shadowmushroom"].has(kind):
            candidates.append(plot)
    if candidates.is_empty():
        return
    var target: Dictionary = candidates[crop_rng.randi_range(0, candidates.size() - 1)]
    var crop_data := _crop_info(str(target["kind"]), target.get("mutation", []))
    var crop_name := str(crop_data["name"])
    var reward := _get_crop_reward(target)
    plant_index[crop_name] = int(plant_index.get(crop_name, 0)) + 1
    _clear_plot_crop(target)
    coins += reward
    _update_hud()
    _update_shop_labels()
    _say("🐶 Собака собрала %s! +%d монет." % [crop_name, reward])
    _save_game(false)


func _cat_apply_random_mutation() -> void:
    var mutation_ids := ["gold", "diamond", "big", "rainbow", "colossal", "huge", "frozen"]
    var candidates: Array[Dictionary] = []
    for plot in plots:
        var kind := str(plot.get("kind", ""))
        if not bool(plot.get("planted", false)) or kind == "egg":
            continue
        var current: Array = plot.get("mutation", []) if plot.get("mutation", []) is Array else []
        if current.size() >= mutation_ids.size():
            continue
        var has_available := false
        for mutation_id in mutation_ids:
            if not current.has(mutation_id):
                has_available = true
                break
        if has_available:
            candidates.append(plot)
    if candidates.is_empty():
        return
    var target: Dictionary = candidates[crop_rng.randi_range(0, candidates.size() - 1)]
    var current_mutations: Array = target.get("mutation", []) if target.get("mutation", []) is Array else []
    var available_mutations: Array[String] = []
    for mutation_id in mutation_ids:
        if not current_mutations.has(mutation_id):
            available_mutations.append(mutation_id)
    if available_mutations.is_empty():
        return
    var chosen_mutation: String = available_mutations[crop_rng.randi_range(0, available_mutations.size() - 1)]
    var cat_model = pet_visual_root.get_node_or_null("CatPet") if is_instance_valid(pet_visual_root) else null
    if is_instance_valid(cat_model):
        var tween := create_tween()
        tween.tween_property(cat_model, "global_position", target["root"].global_position + Vector3(0, 0.45, 0), 0.7)
        tween.tween_callback(func(): _finish_cat_mutation(target, chosen_mutation))
        tween.tween_property(cat_model, "global_position", player.global_position + Vector3(3.0, 0.0, -2.5), 0.7)
    else:
        _finish_cat_mutation(target, chosen_mutation)


func _finish_cat_mutation(target: Dictionary, chosen_mutation: String) -> void:
    if not bool(target.get("planted", false)) or str(target.get("kind", "")) == "egg":
        return
    var current_mutations: Array = target.get("mutation", []) if target.get("mutation", []) is Array else []
    if current_mutations.size() >= 7 or current_mutations.has(chosen_mutation):
        return
    current_mutations.append(chosen_mutation)
    target["mutation"] = current_mutations
    var old_plant = target.get("plant")
    if is_instance_valid(old_plant):
        old_plant.queue_free()
    target["plant"] = null
    _spawn_plant(target)
    if bool(target.get("ripe", false)):
        _set_plant_look(target, true)
    _update_hud()
    _say("🐱 Кошка наложила мутацию «%s»!" % str(_crop_info(str(target["kind"]), current_mutations)["mutation_name"]))
    _save_game(false)


func _refresh_pet_visuals() -> void:
    if not is_instance_valid(player):
        return
    if is_instance_valid(pet_visual_root):
        pet_visual_root.queue_free()
    pet_wander_targets.clear()
    pet_idle_timers.clear()
    pet_visual_root = Node3D.new()
    pet_visual_root.name = "PetCompanions"
    add_child(pet_visual_root)
    if dog_count > 0:
        _make_pet_model(pet_visual_root, "dog", Vector3(-3.0, 0.0, 2.5), dog_count)
    if cat_count > 0:
        _make_pet_model(pet_visual_root, "cat", Vector3(3.0, 0.0, -2.5), cat_count)
    if dragon_count > 0:
        _make_pet_model(pet_visual_root, "dragon", Vector3(0.0, 0.0, 4.0), dragon_count)
    if alchemist_count > 0:
        _make_pet_model(pet_visual_root, "alchemist", Vector3(2.0, 0.0, 3.0), alchemist_count)
    for pet in pet_visual_root.get_children():
        pet_wander_targets[pet.name] = pet.global_position
        pet_idle_timers[pet.name] = randf_range(1.0, 4.0)


func _update_pet_wander(delta: float) -> void:
    if not is_instance_valid(pet_visual_root) or not is_instance_valid(player):
        return
    for pet in pet_visual_root.get_children():
        if not pet is Node3D:
            continue
        var key := str(pet.name)
        var idle := float(pet_idle_timers.get(key, 0.0)) - delta
        var target: Vector3 = pet_wander_targets.get(key, pet.global_position)
        if idle <= 0.0 or pet.global_position.distance_to(target) < 0.22:
            var angle := randf_range(0.0, TAU)
            var distance := randf_range(2.0, 6.0)
            target = player.global_position + Vector3(cos(angle) * distance, 0.0, sin(angle) * distance)
            target.x = clampf(target.x, -20.0, 20.0)
            target.z = clampf(target.z, -19.0, 19.0)
            pet_wander_targets[key] = target
            pet_idle_timers[key] = randf_range(3.0, 7.0)
        else:
            pet_idle_timers[key] = idle
        var pet_node: Node3D = pet as Node3D
        if key == "DragonPet":
            target.y = 5.2
            pet_wander_targets[key] = target
            pet_node.position.y = 5.2 + sin(Time.get_ticks_msec() * 0.0025) * 0.28
            var dragon_wings := [pet_node.get_node_or_null("DragonWingL"), pet_node.get_node_or_null("DragonWingR")]
            for wing_index in range(dragon_wings.size()):
                var dragon_wing = dragon_wings[wing_index]
                if is_instance_valid(dragon_wing):
                    dragon_wing.rotation.z = sin(Time.get_ticks_msec() * 0.012) * 0.55 * (-1.0 if wing_index == 0 else 1.0)
        var delta_pos: Vector3 = Vector3.ZERO
        delta_pos.x = target.x - pet_node.global_position.x
        delta_pos.z = target.z - pet_node.global_position.z
        if delta_pos.length() > 0.22:
            var pet_speed := 2.0 if key == "DragonPet" else 1.25
            pet_node.global_position += delta_pos.normalized() * minf(delta * pet_speed, delta_pos.length())
            pet_node.rotation.y = atan2(-delta_pos.x, -delta_pos.z)
        else:
            pet_node.scale.y = lerpf(pet_node.scale.y, 0.78, minf(delta * 2.0, 1.0))


func _make_pet_model(parent: Node3D, pet_type: String, offset: Vector3, amount: int) -> void:
    var pet := Node3D.new()
    pet.position = player.global_position + offset
    pet.name = "DogPet" if pet_type == "dog" else ("CatPet" if pet_type == "cat" else ("DragonPet" if pet_type == "dragon" else "AlchemistPet"))
    parent.add_child(pet)
    var body := MeshInstance3D.new()
    var body_mesh := SphereMesh.new()
    body_mesh.radius = 0.38
    body_mesh.height = 0.72
    body.mesh = body_mesh
    body.position.y = 0.43 if pet_type != "dragon" else 0.75
    body.scale = Vector3(1.15, 0.85, 0.85) if pet_type != "dragon" else Vector3(3.2, 1.35, 1.45)
    body.material_override = _mat(Color(0.66, 0.39, 0.20) if pet_type == "dog" else (Color(0.68, 0.70, 0.75) if pet_type == "cat" else (Color(0.78, 0.20, 0.08) if pet_type == "dragon" else Color(0.20, 0.62, 0.34))))
    pet.add_child(body)
    var head := MeshInstance3D.new()
    var head_mesh := SphereMesh.new()
    head_mesh.radius = 0.28 if pet_type != "dragon" else 0.62
    head.mesh = head_mesh
    head.position = Vector3(0, 0.83, -0.22) if pet_type != "dragon" else Vector3(0, 1.0, -2.0)
    head.material_override = _mat(Color(0.75, 0.48, 0.28) if pet_type == "dog" else (Color(0.78, 0.80, 0.84) if pet_type == "cat" else (Color(0.95, 0.32, 0.08) if pet_type == "dragon" else Color(0.94, 0.78, 0.30))))
    pet.add_child(head)
    for side in [-1.0, 1.0]:
        var ear := MeshInstance3D.new()
        var ear_mesh := SphereMesh.new()
        ear_mesh.radius = 0.14
        ear.mesh = ear_mesh
        ear.position = Vector3(side * 0.22, 1.08, -0.22) if pet_type != "dragon" else Vector3(side * 0.48, 1.65, -2.05)
        ear.scale = Vector3(0.65, 1.45, 0.55) if pet_type == "dog" else (Vector3(0.55, 1.8, 0.45) if pet_type == "cat" else Vector3(1.0, 0.65, 2.0))
        ear.material_override = _mat(Color(0.42, 0.22, 0.12) if pet_type == "dog" else (Color(0.48, 0.52, 0.60) if pet_type == "cat" else Color(0.35, 0.08, 0.04)))
        pet.add_child(ear)
    var nose := MeshInstance3D.new()
    var nose_mesh := SphereMesh.new()
    nose_mesh.radius = 0.055
    nose.mesh = nose_mesh
    nose.position = Vector3(0, 0.80, -0.49) if pet_type != "dragon" else Vector3(0, 0.95, -2.62)
    nose.material_override = _mat(Color(0.08, 0.06, 0.05))
    pet.add_child(nose)
    if pet_type == "alchemist":
        var hat_brim := MeshInstance3D.new()
        var brim_mesh := CylinderMesh.new()
        brim_mesh.top_radius = 0.38
        brim_mesh.bottom_radius = 0.38
        brim_mesh.height = 0.10
        hat_brim.mesh = brim_mesh
        hat_brim.position.y = 1.18
        hat_brim.material_override = _mat(Color(0.20, 0.12, 0.38))
        pet.add_child(hat_brim)
        var hat_top := MeshInstance3D.new()
        var cone_mesh := CylinderMesh.new()
        cone_mesh.top_radius = 0.02
        cone_mesh.bottom_radius = 0.25
        cone_mesh.height = 0.48
        hat_top.mesh = cone_mesh
        hat_top.position.y = 1.46
        hat_top.material_override = _mat(Color(0.28, 0.16, 0.52))
        pet.add_child(hat_top)
        var flask := MeshInstance3D.new()
        var flask_mesh := SphereMesh.new()
        flask_mesh.radius = 0.16
        flask.mesh = flask_mesh
        flask.position = Vector3(0.48, 0.35, -0.15)
        flask.material_override = _mat(Color(0.10, 0.95, 0.48))
        pet.add_child(flask)
    var count_label := Label3D.new()
    count_label.text = "×%d" % amount
    count_label.position = Vector3(0, 1.38, 0) if pet_type != "dragon" else Vector3(0, 3.1, 0)
    count_label.font_size = 24
    count_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    pet.add_child(count_label)
    if pet_type == "dragon":
        for side in [-1.0, 1.0]:
            var wing := MeshInstance3D.new()
            var wing_mesh := SphereMesh.new()
            wing_mesh.radius = 0.30
            wing.mesh = wing_mesh
            wing.name = "DragonWingL" if side < 0.0 else "DragonWingR"
            wing.position = Vector3(side * 1.35, 1.15, 0.15)
            wing.scale = Vector3(4.0, 0.18, 2.4)
            wing.rotation.z = side * -0.35
            wing.material_override = _mat(Color(0.55, 0.07, 0.025))
            pet.add_child(wing)
        var tail := MeshInstance3D.new()
        var tail_mesh := CylinderMesh.new()
        tail_mesh.top_radius = 0.025
        tail_mesh.bottom_radius = 0.13
        tail_mesh.height = 2.8
        tail.mesh = tail_mesh
        tail.position = Vector3(0, 0.5, 2.45)
        tail.rotation.x = PI * 0.35
        tail.material_override = _mat(Color(0.72, 0.12, 0.025))
        pet.add_child(tail)


func _dragon_roar_fire() -> void:
    if not is_instance_valid(pet_visual_root):
        return
    var dragon := pet_visual_root.get_node_or_null("DragonPet")
    if not is_instance_valid(dragon):
        return
    var affected := 0
    for plot in plots:
        if not bool(plot.get("planted", false)) or str(plot.get("kind", "")) == "egg":
            continue
        var plot_root = plot.get("root")
        if not is_instance_valid(plot_root):
            continue
        var offset: Vector3 = plot_root.global_position - dragon.global_position
        if absf(offset.x) > 6.0 or absf(offset.z) > 6.0:
            continue
        var current: Array = plot.get("mutation", []) if plot.get("mutation", []) is Array else []
        if current.has("fire"):
            continue
        current.append("fire")
        plot["mutation"] = current
        var old_plant = plot.get("plant")
        if is_instance_valid(old_plant):
            old_plant.queue_free()
        plot["plant"] = null
        _spawn_plant(plot)
        if bool(plot.get("ripe", false)):
            _set_plant_look(plot, true)
        affected += 1
    var roar := MeshInstance3D.new()
    var roar_mesh := SphereMesh.new()
    roar_mesh.radius = 1.0
    roar.mesh = roar_mesh
    roar.position = dragon.position + Vector3(0, -4.5, -0.5)
    roar.scale = Vector3(6.0, 0.12, 6.0)
    var roar_material := _mat(Color(1.0, 0.28, 0.025, 0.72))
    roar_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    roar.material_override = roar_material
    pet_visual_root.add_child(roar)
    var roar_text := Label3D.new()
    roar_text.text = "РРРР-РАААР! 🔥"
    roar_text.font_size = 40
    roar_text.position = dragon.position + Vector3(0, 1.8, -1.0)
    roar_text.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    roar_text.modulate = Color(1.0, 0.38, 0.08)
    pet_visual_root.add_child(roar_text)
    var tween := create_tween()
    tween.tween_property(roar, "scale", Vector3(5.5, 0.9, 6.5), 0.45)
    tween.tween_property(roar_material, "albedo_color:a", 0.0, 0.25)
    tween.tween_callback(roar.queue_free)
    var text_tween := create_tween()
    text_tween.tween_interval(0.8)
    text_tween.tween_callback(roar_text.queue_free)
    _say("🐉 Дракон зарычал огнём! Огненная мутация: %d растений." % affected)
    if affected > 0:
        _update_hud()
        _save_game(false)


func _show_shop_tab(show_seeds: bool) -> void:
    shop_seed_panel.visible = show_seeds
    shop_upgrade_panel.visible = not show_seeds
    shop_cosmetic_panel.hide()
    shop_item_panel.hide()
    alchemist_shop_panel.hide()
    _update_shop_labels()


func _show_cosmetics_tab() -> void:
    shop_seed_panel.hide()
    shop_upgrade_panel.hide()
    shop_cosmetic_panel.show()
    shop_item_panel.hide()
    alchemist_shop_panel.hide()
    _update_shop_labels()


func _show_items_tab() -> void:
    shop_seed_panel.hide()
    shop_upgrade_panel.hide()
    shop_cosmetic_panel.hide()
    shop_item_panel.show()
    alchemist_shop_panel.hide()
    _update_shop_labels()


func _show_alchemist_tab() -> void:
    shop_seed_panel.hide()
    shop_upgrade_panel.hide()
    shop_cosmetic_panel.hide()
    shop_item_panel.hide()
    alchemist_shop_panel.show()
    _update_shop_labels()




func _update_potion_aura() -> void:
    if not is_instance_valid(player):
        return
    var aura_color := Color.TRANSPARENT
    if potion_effect_timers.get("electricity", 0.0) > 0.0:
        aura_color = Color(1.0, 0.92, 0.18)
    elif potion_effect_timers.get("fire_aura", 0.0) > 0.0:
        aura_color = Color(1.0, 0.28, 0.05)
    elif potion_effect_timers.get("ice", 0.0) > 0.0:
        aura_color = Color(0.25, 0.85, 1.0)
    elif potion_effect_timers.get("rainbow", 0.0) > 0.0:
        aura_color = Color(0.78, 0.28, 1.0)
    elif potion_effect_timers.get("ghost", 0.0) > 0.0:
        aura_color = Color(0.55, 0.78, 1.0)
    if aura_color == Color.TRANSPARENT:
        if is_instance_valid(potion_aura):
            potion_aura.queue_free()
            potion_aura = null
        return
    if not is_instance_valid(potion_aura):
        potion_aura = MeshInstance3D.new()
        potion_aura.name = "PotionAura"
        var ring := TorusMesh.new()
        ring.inner_radius = 0.72
        ring.outer_radius = 0.82
        potion_aura.mesh = ring
        potion_aura.rotation.x = PI * 0.5
        potion_aura.position.y = 0.12
        player.add_child(potion_aura)
    var aura_material := potion_aura.material_override as StandardMaterial3D
    if aura_material == null:
        aura_material = StandardMaterial3D.new()
        aura_material.emission_enabled = true
        aura_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        potion_aura.material_override = aura_material
    aura_material.albedo_color = aura_color
    aura_material.emission = aura_color
    potion_aura.rotation.y += 0.04


func _spawn_roblox_helper() -> void:
    if is_instance_valid(roblox_helper):
        roblox_helper.queue_free()
    roblox_helper = Node3D.new()
    roblox_helper.name = "RobloxPotionHelper"
    add_child(roblox_helper)
    roblox_helper.global_position = player.global_position + Vector3(1.8, 0.0, 0.0)
    _box(roblox_helper, Vector3(0, 0.78, 0), Vector3(0.55, 0.72, 0.32), Color(0.1, 0.35, 0.95))
    _box(roblox_helper, Vector3(0, 1.32, 0), Vector3(0.48, 0.48, 0.42), Color(1.0, 0.78, 0.35))
    _box(roblox_helper, Vector3(-0.17, 0.22, 0), Vector3(0.18, 0.48, 0.2), Color(0.12, 0.18, 0.65))
    _box(roblox_helper, Vector3(0.17, 0.22, 0), Vector3(0.18, 0.48, 0.2), Color(0.12, 0.18, 0.65))
    var launcher := MeshInstance3D.new()
    var launcher_mesh := BoxMesh.new()
    launcher_mesh.size = Vector3(0.18, 0.18, 0.72)
    launcher.mesh = launcher_mesh
    launcher.position = Vector3(0.42, 0.78, -0.32)
    launcher.material_override = _mat(Color(0.95, 0.45, 0.08))
    roblox_helper.add_child(launcher)


func _buy_alchemist() -> void:
    if alchemist_count > 0:
        _say("Алхимик уже куплен!")
        return
    if coins < 15000:
        _say("Не хватает монет! Алхимик стоит 15 000.")
        return
    coins -= 15000
    alchemist_count = 1
    alchemist_timer = 0.0
    _refresh_pet_visuals()
    _update_hud()
    _update_shop_labels()
    _save_game(false)
    _say("🧪 Алхимик нанят! Первое случайное зелье появится через 60 секунд.")


func _potion_catalog() -> Array[Dictionary]:
    return [
        {"id":"speed","name":"Скорость","icon":"⚡","duration":30.0,"desc":"Бег ×2 на 30 секунд."},
        {"id":"jump","name":"Суперпрыжок","icon":"🦘","duration":30.0,"desc":"Усиленный прыжок на 30 секунд."},
        {"id":"magnet","name":"Магнит","icon":"🧲","duration":45.0,"desc":"Собирает готовые доступные плоды. Незрелые и заблокированные растения не трогает."},
        {"id":"luck","name":"Удача","icon":"🍀","duration":60.0,"desc":"Небольшой бонус к шансам мутаций на 60 секунд."},
        {"id":"invisible","name":"Невидимость","icon":"👻","duration":20.0,"desc":"Персонаж становится невидимым на 20 секунд."},
        {"id":"giant","name":"Гигант","icon":"🗿","duration":30.0,"desc":"Персонаж увеличивается в 2 раза на 30 секунд."},
        {"id":"tiny","name":"Миниатюра","icon":"🐜","duration":30.0,"desc":"Персонаж уменьшается в 2 раза на 30 секунд."},
        {"id":"feather","name":"Лёгкость","icon":"🪶","duration":30.0,"desc":"Падение замедляется на 30 секунд."},
        {"id":"turbo","name":"Турбо","icon":"💨","duration":10.0,"desc":"Бег ×3 на 10 секунд."},
        {"id":"double","name":"Двойной сбор","icon":"🍎","duration":30.0,"desc":"Собранные плоды дают ×2 монет на 30 секунд."},
        {"id":"rainbow","name":"Радуга","icon":"🌈","duration":60.0,"desc":"Радужное сияние вокруг персонажа на 60 секунд."},
        {"id":"ice","name":"Ледяной след","icon":"❄️","duration":30.0,"desc":"Оставляет ледяной след на 30 секунд."},
        {"id":"fire_aura","name":"Огненная аура","icon":"🔥","duration":30.0,"desc":"Огненное свечение вокруг персонажа на 30 секунд."},
        {"id":"moon","name":"Лунная гравитация","icon":"🌙","duration":30.0,"desc":"Прыжки выше, падение медленнее на 30 секунд."},
        {"id":"teleport","name":"Телепорт","icon":"🌀","duration":0.0,"desc":"Перемещает в случайную точку сада."},
        {"id":"golden","name":"Золотое прикосновение","icon":"🟡","duration":0.0,"desc":"Следующий собранный плод получает ×5 к награде."},
        {"id":"ghost","name":"Призрачный режим","icon":"🫥","duration":45.0,"desc":"Персонаж становится полупрозрачным на 45 секунд."},
        {"id":"electricity","name":"Электричество","icon":"⚡","duration":30.0,"desc":"Электрические искры вокруг персонажа на 30 секунд."},
        {"id":"slow_world","name":"Замедление мира","icon":"⏳","duration":15.0,"desc":"Рост растений временно замедляется на 15 секунд."},
        {"id":"chaos","name":"Хаос","icon":"🎲","duration":20.0,"desc":"Запускает случайное временное усиление на 20 секунд."},
        {"id":"flight","name":"Полёт","icon":"🪽","duration":5.0,"desc":"Свободный полёт на 5 секунд. Направление задаётся стиком."},
        {"id":"electric_chair","name":"Электрический стул","icon":"⚡","duration":0.0,"desc":"50% — комичный электрический эффект; 50% — гроза с молнией и мутацией Шокированный ×20."},
        {"id":"roblox","name":"Roblox","icon":"🟠","duration":30.0,"desc":"На 30 секунд появляется кнопка Ретро-луч. Попадание по плоду даёт Ретро ×40."}
    ]


func _give_random_potion() -> void:
    var catalog := _potion_catalog()
    var potion: Dictionary = catalog[randi() % catalog.size()]
    var potion_id := str(potion["id"])
    if not potion_inventory.has(potion_id) and potion_inventory.size() >= 8:
        _say("🧪 Алхимик приготовил %s, но инвентарь полон!" % potion["name"])
        return
    potion_inventory[potion_id] = int(potion_inventory.get(potion_id, 0)) + 1
    _refresh_potion_inventory_ui()
    _say("🧪 Алхимик приготовил зелье «%s»!" % potion["name"])
    _save_game(false)


func _refresh_potion_inventory_ui() -> void:
    if not is_instance_valid(potion_status_label):
        return
    var ids: Array = potion_inventory.keys()
    ids.sort()
    var active_count := 0
    for button_index in range(potion_slot_buttons.size()):
        var slot_button := potion_slot_buttons[button_index]
        if button_index < ids.size():
            var potion_id := str(ids[button_index])
            var amount := int(potion_inventory.get(potion_id, 0))
            var info: Dictionary = {}
            for entry in _potion_catalog():
                if str(entry["id"]) == potion_id:
                    info = entry
                    break
            slot_button.text = "%s\n×%d" % [str(info.get("icon", "🧪")), amount]
            slot_button.tooltip_text = str(info.get("name", potion_id)) + ": " + str(info.get("desc", ""))
            slot_button.disabled = amount <= 0
            active_count += amount
        else:
            slot_button.text = "—"
            slot_button.tooltip_text = ""
            slot_button.disabled = true
    potion_status_label.text = "🧪 Зелья: %d шт. · Нажми ячейку, чтобы выпить" % active_count


func _use_potion_slot(slot_index: int) -> void:
    var ids: Array = potion_inventory.keys()
    ids.sort()
    if slot_index < 0 or slot_index >= ids.size():
        return
    var potion_id := str(ids[slot_index])
    if int(potion_inventory.get(potion_id, 0)) <= 0:
        return
    potion_inventory[potion_id] = int(potion_inventory[potion_id]) - 1
    if int(potion_inventory[potion_id]) <= 0:
        potion_inventory.erase(potion_id)
    var info: Dictionary = {}
    for entry in _potion_catalog():
        if str(entry["id"]) == potion_id:
            info = entry
            break
    var duration := float(info.get("duration", 0.0))
    if duration > 0.0:
        potion_effect_timers[potion_id] = float(potion_effect_timers.get(potion_id, 0.0)) + duration
    match potion_id:
        "teleport":
            player.global_position = Vector3(randf_range(-18.0, 18.0), 0.8, randf_range(-17.0, 17.0))
        "electric_chair":
            if randf() < 0.5:
                potion_effect_timers["electricity"] = float(potion_effect_timers.get("electricity", 0.0)) + 2.0
                _say("⚡ Комичный электрический эффект! Вокруг персонажа вспыхнули искры.")
            else:
                _trigger_potion_thunder()
        "chaos":
            var choices := ["speed","jump","magnet","luck","rainbow","ice","fire_aura","electricity","flight"]
            var chosen := str(choices[randi() % choices.size()])
            potion_effect_timers[chosen] = float(potion_effect_timers.get(chosen, 0.0)) + 20.0
            _say("🎲 Хаос! Выпало усиление: %s на 20 секунд." % chosen)
        "roblox":
            _spawn_roblox_helper()
            _say("🟠 Roblox! К тебе подбежал кубический помощник и выдал игрушечный ретро-излучатель. Нажми «Ретро-луч» рядом с плодом!")
        "golden":
            potion_effect_timers["golden"] = float(potion_effect_timers.get("golden", 0.0)) + 300.0
            _say("🟡 Золотое прикосновение: следующий плод даст ×5 монет.")
        "flight":
            _say("🪽 Полёт активирован на 5 секунд!")
        "magnet":
            _say("🧲 Магнит включён! Он собирает только созревшие и незаблокированные плоды.")
        _:
            _say("🧪 Зелье «%s»: %s" % [str(info.get("name", "Неизвестно")), str(info.get("desc", ""))])
    if potion_id == "invisible":
        player.visible = false
    elif potion_id == "ghost":
        player.visible = true
        player.visible = true
    _refresh_potion_inventory_ui()
    _save_game(false)


func _potion_magnet_tick() -> void:
    if not is_instance_valid(player):
        return
    for plot in plots:
        if not bool(plot.get("planted", false)) or not bool(plot.get("ripe", false)) or bool(plot.get("locked", false)):
            continue
        if player.global_position.distance_to(plot["root"].global_position) > 9.0:
            continue
        var crop_data := _crop_info(str(plot["kind"]), plot.get("mutation", []))
        var reward := int(crop_data["price"])
        if potion_effect_timers.get("double", 0.0) > 0.0:
            reward *= 2
        if potion_effect_timers.get("golden", 0.0) > 0.0:
            reward *= 5
            potion_effect_timers["golden"] = 0.0
        var crop_name := str(crop_data["name"])
        plant_index[crop_name] = int(plant_index.get(crop_name, 0)) + 1
        coins += reward
        _clear_plot_crop(plot)
        _say("🧲 Магнит притянул %s! +%d монет." % [crop_name, reward])
        _update_hud()
        _update_shop_labels()


func _trigger_potion_thunder() -> void:
    var targets: Array = []
    for plot in plots:
        if bool(plot.get("planted", false)):
            targets.append(plot)
    if targets.is_empty():
        _say("🌩️ Гроза началась, но в саду пока нет растений.")
        return
    var target: Dictionary = targets[randi() % targets.size()]
    var mutations: Array = target.get("mutation", [])
    if not mutations.has("shocked"):
        mutations.append("shocked")
    target["mutation"] = mutations
    _spawn_plant(target)
    if bool(target.get("locked", false)):
        _add_lock_label(target)
    var lightning := MeshInstance3D.new()
    var lightning_mesh := CylinderMesh.new()
    lightning_mesh.top_radius = 0.08
    lightning_mesh.bottom_radius = 0.32
    lightning_mesh.height = 7.0
    lightning.mesh = lightning_mesh
    lightning.position = Vector3(0, 4.0, 0)
    lightning.material_override = _mat(Color(1.0, 0.92, 0.18))
    target["root"].add_child(lightning)
    get_tree().create_timer(0.7).timeout.connect(func():
        if is_instance_valid(lightning):
            lightning.queue_free()
    )
    _say("🌩️ МОЛНИЯ! Растение получило мутацию «Шокированный» ×20! Даже замок не защитил его от грозы.")
    _save_game(false)


func _fire_retro_potion() -> void:
    if potion_effect_timers.get("roblox", 0.0) <= 0.0:
        return
    var target: Dictionary = {}
    var best_distance := 14.0
    for plot in plots:
        if not bool(plot.get("planted", false)) or not bool(plot.get("ripe", false)):
            continue
        var distance := player.global_position.distance_to(plot["root"].global_position)
        if distance < best_distance:
            best_distance = distance
            target = plot
    if target.is_empty():
        _say("🟠 Подойди поближе к созревшему плоду, чтобы попасть ретро-лучом.")
        return
    var mutations: Array = target.get("mutation", [])
    if not mutations.has("retro"):
        mutations.append("retro")
    target["mutation"] = mutations
    _spawn_plant(target)
    if bool(target.get("locked", false)):
        _add_lock_label(target)
    _say("🟠 Попадание! Плод стал оранжевым и получил мутацию «Ретро» ×40.")
    if is_instance_valid(roblox_helper):
        roblox_helper.queue_free()
        roblox_helper = null
    _save_game(false)


func _refresh_potion_inventory_ui_placeholder() -> void:
    pass


func _update_cosmetic_labels() -> void:
    shop_cosmetic_balance_label.text = "Твой баланс: %d монет" % coins
    if wizard_hat_purchased:
        wizard_hat_button.text = "🧙 Волшебная шляпа — " + ("Снять" if wizard_hat_equipped else "Надеть")
    else:
        wizard_hat_button.text = "🧙 Купить шляпу волшебника — 120 монет"
    if palm_hoodie_purchased:
        palm_hoodie_button.text = "🌴 Кофта с пальмами — " + ("Снять" if palm_hoodie_equipped else "Надеть")
    else:
        palm_hoodie_button.text = "🌴 Купить кофту с пальмами — 200 монет"
    wizard_hat_button.disabled = false
    palm_hoodie_button.disabled = false


func _buy_wizard_hat() -> void:
    if wizard_hat_purchased:
        return
    if coins < 120:
        _say("Не хватает монет! Нужно 120.")
        return
    coins -= 120
    wizard_hat_purchased = true
    wizard_hat_equipped = true
    _apply_hat_equipment()
    _update_shop_labels()
    _update_hud()
    _say("Куплена шляпа волшебника! Она уже надета.")


func _buy_palm_hoodie() -> void:
    if palm_hoodie_purchased:
        return
    if coins < 200:
        _say("Не хватает монет! Нужно 200.")
        return
    coins -= 200
    palm_hoodie_purchased = true
    palm_hoodie_equipped = true
    _apply_hoodie_equipment()
    _update_shop_labels()
    _update_hud()
    _say("Куплена кофта с пальмами! Она уже надета.")


func _apply_hat_equipment() -> void:
    if is_instance_valid(default_hat_brim):
        default_hat_brim.visible = not wizard_hat_equipped
    if is_instance_valid(default_hat_crown):
        default_hat_crown.visible = not wizard_hat_equipped
    if is_instance_valid(wizard_hat_root):
        wizard_hat_root.visible = wizard_hat_equipped


func _apply_hoodie_equipment() -> void:
    if is_instance_valid(palm_hoodie_root):
        palm_hoodie_root.visible = palm_hoodie_equipped


func _toggle_wizard_hat() -> void:
    if not wizard_hat_purchased:
        _buy_wizard_hat()
        return
    wizard_hat_equipped = not wizard_hat_equipped
    _apply_hat_equipment()
    _update_shop_labels()
    _say("Волшебная шляпа " + ("надета." if wizard_hat_equipped else "снята. Вернулась соломенная шляпа."))


func _toggle_palm_hoodie() -> void:
    if not palm_hoodie_purchased:
        _buy_palm_hoodie()
        return
    palm_hoodie_equipped = not palm_hoodie_equipped
    _apply_hoodie_equipment()
    _update_shop_labels()
    _say("Кофта с пальмами " + ("надета." if palm_hoodie_equipped else "снята."))


func _update_shop_labels() -> void:
    shop_balance_label.text = "Твой баланс: %d монет    Семян: %d" % [coins, seeds]
    if is_instance_valid(lock_item_status):
        lock_item_status.text = "Замков в инвентаре: %d\nЦена: 1000 монет за 1 шт.\n%s" % [lock_item_count, ("Режим установки включён: подойди к растению и нажми «Посадить / собрать»." if lock_mode_active else ("Режим разблокировки включён: выбери защищённое растение." if unlock_mode_active else "Замок можно поставить или снять с растения. Каждый раз расходуется один замок."))]
    if is_instance_valid(lock_item_button):
        lock_item_button.text = ("Отменить установку" if lock_mode_active else "🔒 Использовать замок") if lock_item_count > 0 else "🔒 Купить замок — 1000 монет"
    if is_instance_valid(unlock_item_button):
        unlock_item_button.text = ("Отменить разблокировку" if unlock_mode_active else "🔓 Использовать замок для разблокировки")
        unlock_item_button.disabled = lock_item_count <= 0
    if is_instance_valid(playground_shop_button):
        playground_shop_button.text = "🎡 Детская площадка — куплено" if playground_purchased else "🎠 Купить детскую площадку — 1 500 монет"
        playground_shop_button.disabled = playground_purchased
    if is_instance_valid(race_track_shop_button):
        race_track_shop_button.text = "🏁 Гоночная трасса — куплено" if race_track_purchased else "🏎️ Купить гоночную трассу — 2 500 монет"
        race_track_shop_button.disabled = race_track_purchased or not playground_purchased
    _update_cosmetic_labels()
    if is_instance_valid(alchemist_shop_button):
        alchemist_shop_button.text = "🧪 Алхимик — куплен" if alchemist_count > 0 else "Купить алхимика — 15 000 монет"
        alchemist_shop_button.disabled = alchemist_count > 0
    var prices := [100, 200, 350, 550]
    var bed_status := ""
    if extra_bed_tier >= prices.size():
        bed_status = "Все дополнительные грядки уже открыты!\nВсего грядок: %d" % plots.size()
    else:
        bed_status = "Грядки: %d\nСледующие 4 грядки: %d монет." % [plots.size(), prices[extra_bed_tier]]
    var growth_prices := [150, 300, 500, 800]
    var growth_status := ""
    if growth_speed_tier >= growth_prices.size():
        growth_status = "Скорость созревания максимальная: ×%.2f" % growth_speed_multiplier
    else:
        var next_multiplier: float = [1.25, 1.5, 1.75, 2.0][growth_speed_tier]
        growth_status = "Скорость созревания: ×%.2f\nСледующее улучшение: ×%.2f за %d монет." % [growth_speed_multiplier, next_multiplier, growth_prices[growth_speed_tier]]
    shop_upgrade_label.text = bed_status + "\n\nУСКОРЕНИЕ РОСТА\n" + growth_status


func _buy_bed_upgrade() -> void:
    var prices := [100, 200, 350, 550]
    if extra_bed_tier >= prices.size():
        _say("Ты уже открыл все дополнительные грядки!")
        return
    var price: int = prices[extra_bed_tier]
    if coins < price:
        _say("Не хватает монет! Нужно: %d, у тебя: %d." % [price, coins])
        return
    coins -= price
    var row_z_values := [-12.0, 12.0, -16.0, 16.0]
    var z: float = row_z_values[extra_bed_tier]
    var xs := [-7.0, -3.5, 0.0, 3.5]
    for x in xs:
        _make_plot(Vector3(x, 0, z), plots.size())
    extra_bed_tier += 1
    _update_shop_labels()
    _update_hud()
    _say("Готово! В саду появилось ещё 4 грядки.")


func _try_sit_playground() -> bool:
    var nearest := _get_nearest_playground_seat(3.0)
    if nearest == null:
        return false
    sitting_seat = nearest
    player.global_position = nearest.global_position + Vector3(0, 0.85, 0)
    player.velocity = Vector3.ZERO
    _say("Ты сел! Нажми «Посадить / собрать» или начни двигаться, чтобы встать.")
    return true


func _buy_race_track() -> void:
    if race_track_purchased:
        _say("Гоночная трасса уже куплена!")
        return
    if not playground_purchased:
        _say("Сначала нужна детская площадка.")
        return
    if coins < 2500:
        _say("Не хватает монет! Для гоночной трассы нужно 2 500.")
        return
    coins -= 2500
    race_track_purchased = true
    _build_race_track()
    _update_shop_labels()
    _update_hud()
    _save_game(false)
    _say("🏁 Гоночная трасса куплена! Теперь можно устраивать заезды и прыгать с трамплина.")

func _buy_playground() -> void:
    if playground_purchased:
        _say("Детская площадка уже куплена!")
        return
    if coins < 1500:
        _say("Не хватает монет! Для площадки нужно 1 500.")
        return
    coins -= 1500
    playground_purchased = true
    _build_playground()
    _update_shop_labels()
    _update_hud()
    _save_game(false)
    _say("🎡 Детская площадка построена на дальнем краю карты!")


func _build_race_track() -> void:
    if not race_track_purchased or not is_instance_valid(playground_root):
        return
    if playground_root.has_node("RaceTrackBack"):
        return
    # Большой квадратный трек 50 x 50 игровых метров с четырьмя ровными прямыми.
    var track_color := Color(0.12, 0.13, 0.16)
    var edge_color := Color(0.96, 0.72, 0.12)
    _box(playground_root, Vector3(0, 0.58, -21.0), Vector3(50.0, 0.16, 5.0), track_color, true, "RaceTrackBack")
    _box(playground_root, Vector3(0, 0.58, 21.0), Vector3(50.0, 0.16, 5.0), track_color, true, "RaceTrackFront")
    _box(playground_root, Vector3(-21.0, 0.58, 0.0), Vector3(5.0, 0.16, 50.0), track_color, true, "RaceTrackLeft")
    _box(playground_root, Vector3(21.0, 0.58, 0.0), Vector3(5.0, 0.16, 50.0), track_color, true, "RaceTrackRight")
    # Контрастные края по внешней и внутренней сторонам трассы.
    for offset in [-23.35, -18.65, 18.65, 23.35]:
        _box(playground_root, Vector3(0, 0.69, offset), Vector3(50.0, 0.045, 0.12), edge_color, false, "TrackEdge")
        _box(playground_root, Vector3(offset, 0.69, 0), Vector3(0.12, 0.045, 50.0), edge_color, false, "TrackEdge")
    # Пунктирная центральная разметка на всех четырёх прямых.
    for p in range(-22, 23, 4):
        _box(playground_root, Vector3(float(p), 0.685, -21.0), Vector3(1.8, 0.025, 0.13), Color(0.96, 0.96, 0.90), false, "TrackMark")
        _box(playground_root, Vector3(float(p), 0.685, 21.0), Vector3(1.8, 0.025, 0.13), Color(0.96, 0.96, 0.90), false, "TrackMark")
        _box(playground_root, Vector3(-21.0, 0.685, float(p)), Vector3(0.13, 0.025, 1.8), Color(0.96, 0.96, 0.90), false, "TrackMark")
        _box(playground_root, Vector3(21.0, 0.685, float(p)), Vector3(0.13, 0.025, 1.8), Color(0.96, 0.96, 0.90), false, "TrackMark")
    # Два настоящих наклонных трамплина: визуальная часть и коллизия вращаются вместе.
    for ramp_data in [
        {"pos": Vector3(0, 0.88, 21.0), "rot": Vector3(0, 0, -0.20), "name": "RaceRampFront"},
        {"pos": Vector3(0, 0.88, -21.0), "rot": Vector3(0, 0, 0.20), "name": "RaceRampBack"}
    ]:
        var ramp_body := StaticBody3D.new()
        ramp_body.name = str(ramp_data["name"])
        ramp_body.position = ramp_data["pos"]
        ramp_body.rotation = ramp_data["rot"]
        playground_root.add_child(ramp_body)
        var ramp_mesh := MeshInstance3D.new()
        var ramp_box := BoxMesh.new()
        ramp_box.size = Vector3(5.0, 0.42, 5.5)
        ramp_mesh.mesh = ramp_box
        ramp_mesh.material_override = _mat(Color(1.0, 0.38, 0.08))
        ramp_body.add_child(ramp_mesh)
        var ramp_shape := CollisionShape3D.new()
        var ramp_collision := BoxShape3D.new()
        ramp_collision.size = ramp_box.size
        ramp_shape.shape = ramp_collision
        ramp_body.add_child(ramp_shape)


func _build_playground() -> void:
    if is_instance_valid(playground_root):
        return
    playground_root = Node3D.new()
    playground_root.name = "FloatingPlayground"
    playground_root.position = Vector3(39.0, 0.0, 0.0)
    add_child(playground_root)
    var grass := _box(playground_root, Vector3.ZERO, Vector3(58, 1.0, 58), Color(0.30, 0.66, 0.30), true, "IslandGrass")
    _box(playground_root, Vector3(0, -0.65, 0), Vector3(58.5, 1.0, 58.5), Color(0.48, 0.34, 0.22), false, "IslandRock")
    # A level path connects the playground island to the main land.
    _box(self, Vector3(30.5, 0.12, 0), Vector3(18.0, 0.24, 4.0), Color(0.62, 0.48, 0.30), true, "PlaygroundBridge")
    var wheel_base := _box(playground_root, Vector3(-7.0, 1.2, -3.0), Vector3(2.2, 2.4, 2.2), Color(0.55, 0.36, 0.22), true, "FerrisWheelBase")
    playground_wheel = Node3D.new()
    playground_wheel.name = "FerrisWheelRotating"
    playground_wheel.position = Vector3(-7.0, 7.0, -3.0)
    playground_root.add_child(playground_wheel)
    var rim := MeshInstance3D.new()
    var rim_mesh := TorusMesh.new()
    rim_mesh.inner_radius = 4.1
    rim_mesh.outer_radius = 4.45
    rim.mesh = rim_mesh
    rim.rotation_degrees.x = 90
    rim.material_override = _mat(Color(0.95, 0.35, 0.18))
    playground_wheel.add_child(rim)
    for i in range(8):
        var a := TAU * float(i) / 8.0
        var spoke := _box(playground_wheel, Vector3(cos(a) * 2.25, sin(a) * 2.25, 0), Vector3(0.14, 8.8, 0.14), Color(0.95, 0.78, 0.28), false, "WheelSpoke")
        spoke.rotation.z = -a
        var cabin := Node3D.new()
        cabin.name = "FerrisCabin_%d" % i
        cabin.position = Vector3(cos(a) * 4.3, sin(a) * 4.3, 0.0)
        playground_wheel.add_child(cabin)
        var cabin_color: Color = [Color(0.15,0.65,0.95),Color(0.95,0.25,0.35),Color(0.95,0.75,0.15),Color(0.35,0.8,0.35)][i % 4]
        _box(cabin, Vector3(0, -0.05, 0), Vector3(1.75, 0.18, 1.45), cabin_color, true, "CabinFloor")
        _box(cabin, Vector3(-0.82, 0.68, 0), Vector3(0.12, 1.25, 1.45), cabin_color.darkened(0.12), true, "CabinLeftWall")
        _box(cabin, Vector3(0.82, 0.68, 0), Vector3(0.12, 1.25, 1.45), cabin_color.darkened(0.12), true, "CabinRightWall")
        _box(cabin, Vector3(0, 0.68, -0.68), Vector3(1.75, 1.25, 0.12), cabin_color.darkened(0.12), true, "CabinBackWall")
        _box(cabin, Vector3(0, 1.35, 0), Vector3(1.9, 0.16, 1.6), cabin_color.lightened(0.15), true, "CabinRoof")
        _box(cabin, Vector3(0, 0.18, 0.28), Vector3(1.35, 0.22, 0.72), Color(0.22, 0.16, 0.12), true, "FerrisSeat")
    for side in [-1.0, 1.0]:
        _box(playground_root, Vector3(-7.0 + side * 0.65, 4.2, -3.0), Vector3(0.22, 5.8, 0.22), Color(0.42, 0.42, 0.48), false, "WheelSupport")
    # Радужная машинка с простым 3D-кузовом и четырьмя колёсами.
    rainbow_car = CharacterBody3D.new()
    rainbow_car.name = "RainbowRaceCar"
    rainbow_car.position = Vector3(-21.0, 0.685, 21.0)
    rainbow_car.rotation.y = PI * 0.5
    rainbow_car.floor_max_angle = deg_to_rad(48.0)
    rainbow_car.floor_snap_length = 0.35
    playground_root.add_child(rainbow_car)
    var car_collision := CollisionShape3D.new()
    var car_collision_shape := BoxShape3D.new()
    car_collision_shape.size = Vector3(1.85, 0.65, 2.75)
    car_collision.shape = car_collision_shape
    car_collision.position = Vector3(0, 0.30, 0)
    rainbow_car.add_child(car_collision)
    _box(rainbow_car, Vector3(0, 0.48, 0), Vector3(2.0, 0.55, 3.0), Color(0.95, 0.18, 0.28), false, "CarBody")
    _box(rainbow_car, Vector3(0, 0.91, -0.12), Vector3(1.35, 0.62, 1.45), Color(0.18, 0.72, 0.98), false, "CarCabin")
    var stripe_colors := [Color(1.0,0.12,0.12), Color(1.0,0.55,0.08), Color(1.0,0.9,0.12), Color(0.18,0.85,0.28), Color(0.12,0.5,1.0), Color(0.62,0.2,0.95)]
    for i in range(stripe_colors.size()):
        _box(rainbow_car, Vector3(-0.82 + float(i) * 0.328, 0.79, 0.08), Vector3(0.28, 0.045, 2.45), stripe_colors[i], false, "RainbowStripe")
    for side in [-1.0, 1.0]:
        for z in [-0.95, 0.95]:
            var wheel := MeshInstance3D.new()
            var wheel_mesh := CylinderMesh.new()
            wheel_mesh.top_radius = 0.34
            wheel_mesh.bottom_radius = 0.34
            wheel_mesh.height = 0.22
            wheel.mesh = wheel_mesh
            wheel.position = Vector3(side * 1.02, 0.32, z)
            wheel.rotation_degrees.z = 90
            wheel.material_override = _mat(Color(0.06, 0.06, 0.07))
            wheel.name = "CarWheel"
            rainbow_car.add_child(wheel)
    var car_seat := MeshInstance3D.new()
    var car_seat_mesh := BoxMesh.new()
    car_seat_mesh.size = Vector3(0.8, 0.18, 0.8)
    car_seat.mesh = car_seat_mesh
    car_seat.position = Vector3(0, 0.84, 0.25)
    car_seat.material_override = _mat(Color(0.12, 0.12, 0.16))
    car_seat.name = "CarSeat"
    rainbow_car.add_child(car_seat)
    var car_label := Label3D.new()
    car_label.text = "🌈 РАДУЖНАЯ ГОНКА"
    car_label.position = Vector3(0, 1.7, 0)
    car_label.font_size = 30
    car_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    rainbow_car.add_child(car_label)

    playground_carousel = Node3D.new()
    playground_carousel.name = "CarouselRotating"
    playground_carousel.position = Vector3(5.0, 1.0, -3.0)
    playground_root.add_child(playground_carousel)
    var carousel_deck := _box(playground_carousel, Vector3(0, 0.35, 0), Vector3(5.2, 0.35, 5.2), Color(0.95, 0.72, 0.22), true, "CarouselDeck")
    for i in range(6):
        var a := TAU * float(i) / 6.0
        var seat := _box(playground_carousel, Vector3(cos(a) * 2.0, 0.9, sin(a) * 2.0), Vector3(0.95, 0.9, 0.95), [Color(0.95,0.25,0.35),Color(0.15,0.65,0.95),Color(0.35,0.8,0.35)][i % 3], true, "CarouselSeat")
        _box(playground_carousel, Vector3(cos(a) * 2.0, 1.65, sin(a) * 2.0), Vector3(0.12, 1.3, 0.12), Color(0.9,0.85,0.55), false, "CarouselPole")
    _box(playground_root, Vector3(0, 0.7, 7.0), Vector3(5.5, 0.6, 2.0), Color(0.55, 0.32, 0.16), true, "BenchSeat")
    _box(playground_root, Vector3(0, 1.25, 7.8), Vector3(5.5, 1.0, 0.25), Color(0.55, 0.32, 0.16), false, "BenchBack")
    # Swing set with two seats.
    _box(playground_root, Vector3(8.0, 3.1, 7.0), Vector3(0.22, 6.0, 0.22), Color(0.2,0.35,0.75), false, "SwingBeam")
    _box(playground_root, Vector3(8.0, 5.9, 7.0), Vector3(5.0, 0.25, 0.25), Color(0.2,0.35,0.75), false, "SwingTop")
    for x in [6.5, 9.5]:
        _box(playground_root, Vector3(x, 3.9, 7.0), Vector3(0.10, 3.8, 0.10), Color(0.85,0.85,0.9), false, "SwingChain")
        _box(playground_root, Vector3(x, 1.9, 7.0), Vector3(1.0, 0.22, 0.8), Color(0.95,0.35,0.25), true, "SwingSeat")
    # Slide, ladder and colorful climbing structure.
    _box(playground_root, Vector3(-1.0, 2.0, 7.0), Vector3(2.4, 0.3, 3.8), Color(0.15,0.65,0.95), true, "Slide")
    _box(playground_root, Vector3(-2.2, 2.1, 5.5), Vector3(0.25, 3.5, 0.25), Color(0.95,0.65,0.15), false, "SlideLadder")
    for z in [4.8,5.5,6.2,6.9]:
        _box(playground_root, Vector3(-2.2, 0.8, z), Vector3(0.9,0.12,0.12), Color(0.95,0.65,0.15), false, "LadderRung")
    var sign := Label3D.new()
    sign.text = "ДЕТСКАЯ ПЛОЩАДКА 🎡"
    sign.position = Vector3(0, 3.0, -11.0)
    sign.font_size = 48
    sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    playground_root.add_child(sign)


func _open_shop() -> void:
    _update_shop_labels()
    _show_shop_tab(true)
    shop_dialog.popup_centered()

func _buy_growth_upgrade() -> void:
    var prices := [150, 300, 500, 800]
    var multipliers := [1.25, 1.5, 1.75, 2.0]
    if growth_speed_tier >= prices.size():
        _say("Скорость созревания уже максимальная!")
        return
    var price: int = prices[growth_speed_tier]
    if coins < price:
        _say("Не хватает монет! Нужно: %d, у тебя: %d." % [price, coins])
        return
    coins -= price
    growth_speed_tier += 1
    growth_speed_multiplier = multipliers[growth_speed_tier - 1]
    _update_shop_labels()
    _update_hud()
    _say("Рост ускорен! Теперь растения растут в %.2f раза быстрее." % growth_speed_multiplier)

func _use_or_buy_lock() -> void:
    if lock_item_count > 0:
        lock_mode_active = not lock_mode_active
        unlock_mode_active = false
        _update_shop_labels()
        _say("Режим установки замка " + ("включён. Подойди к растению и нажми «Посадить / собрать»." if lock_mode_active else "отменён."))
        return
    if coins < 1000:
        _say("Не хватает монет! Для замка нужно 1000.")
        return
    coins -= 1000
    lock_item_count += 1
    _update_shop_labels()
    _update_hud()
    _say("Куплен замок! Открой «Предметы» и нажми «Использовать замок».")


func _use_unlock_item() -> void:
    if lock_item_count <= 0:
        _say("Сначала купи замок за 1000 монет.")
        return
    unlock_mode_active = not unlock_mode_active
    lock_mode_active = false
    _update_shop_labels()
    _say("Режим разблокировки " + ("включён. Подойди к защищённому растению и нажми «Посадить / собрать»." if unlock_mode_active else "отменён."))


func _buy_seed_pack(amount: int, price: int) -> void:
    if coins < price:
        _say("Не хватает монет! Нужно: %d, у тебя: %d." % [price, coins])
        return
    coins -= price
    seeds += amount
    _update_shop_labels()
    _say("Куплено семян: %d×! Потрачено %d монет." % [amount, price])
    _update_hud()

func _open_plant_index() -> void:
    var lines: Array[String] = ["Растения, которые ты вырастил и собрал:"]
    if plant_index.is_empty():
        lines.append("Пока здесь пусто. Вырасти и собери первое растение!")
    else:
        for crop_name in plant_index.keys():
            lines.append("%s — собрано: %d" % [str(crop_name), int(plant_index[crop_name])])
    lines.append("")
    lines.append("Последние выпадения (до 20):")
    if recent_rolls.is_empty():
        lines.append("Пока посадок не было.")
    else:
        for i in range(recent_rolls.size() - 1, -1, -1):
            lines.append("%d. %s" % [recent_rolls.size() - i, recent_rolls[i]])
    index_text.text = "\n".join(lines)
    index_dialog.popup_centered()


func _water_nearest() -> void:
    var plot := _nearest_plot()
    if plot.is_empty() or not plot["planted"]:
        _say("Рядом нет посаженного растения.")
        return
    plot["watered"] = true
    _play_sfx("water")
    if is_instance_valid(plot["water_outline"]):
        plot["water_outline"].visible = true
    plot["growth"] = minf(plot["growth"] + 8.0, GROW_SECONDS)
    if plot["growth"] >= GROW_SECONDS and not plot["ripe"]:
        plot["ripe"] = true
        _set_plant_look(plot, true)
        _say("Ура! Фрукты созрели.")
    else:
        _say("Полито! Растение стало расти быстрее.")

func _nearest_plot() -> Dictionary:
    var best: Dictionary = {}
    var best_dist := 3.4
    for plot in plots:
        var d: float = player.global_position.distance_to(plot["root"].global_position)
        if d < best_dist:
            best_dist = d
            best = plot
    return best

func _spawn_plant(plot: Dictionary) -> void:
    if is_instance_valid(plot.get("plant")):
        plot["plant"].queue_free()
    var root := Node3D.new()
    plot["root"].add_child(root)
    plot["plant"] = root

    if plot["kind"] == "egg":
        var egg := MeshInstance3D.new()
        var egg_mesh := SphereMesh.new()
        egg_mesh.radius = 0.58
        egg_mesh.height = 1.45
        egg.mesh = egg_mesh
        egg.position = Vector3(0, 0.95, 0)
        egg.scale = Vector3(0.82, 1.0, 0.82)
        egg.material_override = _mat(Color(1.0, 0.91, 0.68))
        egg.name = "PetEgg"
        root.add_child(egg)
        for stripe_index in range(3):
            var stripe := MeshInstance3D.new()
            var stripe_mesh := TorusMesh.new()
            stripe_mesh.inner_radius = 0.48
            stripe_mesh.outer_radius = 0.53
            stripe.mesh = stripe_mesh
            stripe.position = Vector3(0, 0.58 + float(stripe_index) * 0.37, 0)
            stripe.scale = Vector3(0.86, 0.86, 0.86)
            stripe.material_override = _mat(Color(0.95, 0.60 + float(stripe_index) * 0.12, 0.24))
            stripe.name = "EggStripe%d" % stripe_index
            root.add_child(stripe)
    elif plot["kind"] == "banana":
        # Banana tree: sturdy trunk, broad tropical leaves and a yellow bunch.
        var trunk := _box(root, Vector3(0, 0.95, 0), Vector3(0.32, 1.9, 0.32), Color(0.48, 0.34, 0.18), false, "BananaTrunk")
        for i in range(7):
            var angle := TAU * float(i) / 7.0
            var leaf := MeshInstance3D.new()
            var leaf_mesh := SphereMesh.new()
            leaf_mesh.radius = 0.75
            leaf_mesh.height = 0.18
            leaf.mesh = leaf_mesh
            leaf.position = Vector3(cos(angle) * 0.62, 1.95 + (0.12 if i % 2 == 0 else 0.0), sin(angle) * 0.62)
            leaf.scale = Vector3(1.0, 0.7, 0.34)
            leaf.rotation.y = -angle
            leaf.material_override = _mat(Color(0.12, 0.48, 0.18))
            leaf.name = "BananaLeaf"
            root.add_child(leaf)
        for i in range(5):
            var banana := MeshInstance3D.new()
            var banana_mesh := CapsuleMesh.new()
            banana_mesh.radius = 0.105
            banana_mesh.height = 0.58
            banana.mesh = banana_mesh
            banana.position = Vector3(0.28 + (float(i % 2) * 0.12), 1.28 - float(i) * 0.12, 0.08)
            banana.rotation_degrees.z = -18.0 + float(i) * 7.0
            banana.material_override = _mat(Color(0.98, 0.78, 0.12))
            banana.name = "BananaFruit"
            root.add_child(banana)
    elif plot["kind"] == "dragon":
        # Dragon-fruit cactus with pink fruit and green scales.
        _box(root, Vector3(0, 0.72, 0), Vector3(0.22, 1.35, 0.22), Color(0.12, 0.42, 0.20), false, "DragonStem")
        for side in [-1.0, 1.0]:
            _box(root, Vector3(side * 0.34, 0.95, 0), Vector3(0.72, 0.16, 0.18), Color(0.14, 0.48, 0.22), false, "DragonBranch")
        var dragon_fruit := MeshInstance3D.new()
        var dragon_mesh := SphereMesh.new()
        dragon_mesh.radius = 0.34
        dragon_mesh.height = 0.62
        dragon_fruit.mesh = dragon_mesh
        dragon_fruit.position = Vector3(0.28, 1.55, 0.02)
        dragon_fruit.scale = Vector3(0.9, 1.0, 0.9)
        dragon_fruit.material_override = _mat(Color(0.92, 0.12, 0.42))
        dragon_fruit.name = "DragonFruit"
        root.add_child(dragon_fruit)
        for i in range(5):
            var scale_leaf := MeshInstance3D.new()
            var scale_mesh := SphereMesh.new()
            scale_mesh.radius = 0.16
            scale_mesh.height = 0.12
            scale_leaf.mesh = scale_mesh
            var angle := TAU * float(i) / 5.0
            scale_leaf.position = dragon_fruit.position + Vector3(cos(angle) * 0.28, sin(angle) * 0.25, 0.0)
            scale_leaf.scale = Vector3(1.0, 0.45, 0.5)
            scale_leaf.material_override = _mat(Color(0.18, 0.62, 0.24))
            scale_leaf.name = "DragonScale"
            root.add_child(scale_leaf)
    else:
        _spawn_new_crop_visual(root, str(plot["kind"]))

    _apply_crop_mutation(plot, root)
    _add_booster_info_label(plot, root)
    if bool(plot.get("locked", false)):
        _add_lock_label(plot)


func _add_lock_label(plot: Dictionary) -> void:
    if not is_instance_valid(plot.get("plant")):
        return
    if plot["plant"].get_node_or_null("LockLabel") != null:
        return
    var label := Label3D.new()
    label.name = "LockLabel"
    label.text = "ЗАБЛОКИРОВАНО 🔒"
    label.position = Vector3(0, 3.65, 0)
    label.font_size = 34
    label.modulate = Color(1.0, 0.82, 0.20)
    label.outline_size = 9
    label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    plot["plant"].add_child(label)


func _add_booster_info_label(plot: Dictionary, plant_root: Node3D) -> void:
    var kind := str(plot.get("kind", ""))
    if not ["goldflower", "crystalbush", "rainbowtree", "shadowmushroom"].has(kind):
        return
    var mutation_multiplier := _mutation_multiplier_for_list(plot.get("mutation", []))
    var label_text := "БУСТЕР"
    match kind:
        "goldflower":
            label_text += "\\n+%d%% к цене плодов" % int(round(15.0 * mutation_multiplier))
        "crystalbush":
            label_text += "\\n+%d%% к скорости роста" % int(round(20.0 * mutation_multiplier))
        "rainbowtree":
            label_text += "\\n+%d п.п. к шансу мутаций" % int(round(5.0 * mutation_multiplier))
        "shadowmushroom":
            label_text += "\\n+%d%% к доходу" % int(round(10.0 * mutation_multiplier))
    var label := Label3D.new()
    label.name = "BoosterInfoLabel"
    label.text = label_text
    label.position = Vector3(0, 3.35, 0)
    label.font_size = 30
    label.modulate = Color(0.45, 1.0, 0.62)
    label.outline_size = 8
    label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    var mutation_value: Variant = plot.get("mutation", [])
    var mutations: Array = mutation_value if mutation_value is Array else []
    if mutations.has("huge"):
        label.position = Vector3(0, 0.72, 0)
        label.scale = Vector3.ONE * 0.2
    plant_root.add_child(label)


func _crop_info(kind: String, mutation: Variant = []) -> Dictionary:
    var crops := {
        "egg": {"name": "Яйцо питомца", "price": 0, "rarity": "Особое · 5% выпадений"},
        "regular": {"name": "Клубника", "price": 5},
        "lemon": {"name": "Лимон", "price": 10, "rarity": "Обычное · 3% обычных выпадений"},
        "blueberry": {"name": "Черника", "price": 14, "rarity": "Обычное · 3% обычных выпадений"},
        "coconut": {"name": "Кокос", "price": 18, "rarity": "Обычное · 3% обычных выпадений"},
        "avocado": {"name": "Авокадо", "price": 22, "rarity": "Обычное · 3% обычных выпадений"},
        "raspberry": {"name": "Малина", "price": 12, "rarity": "Обычное · 3% обычных выпадений"},
        "banana": {"name": "Банан", "price": 10},
        "dragon": {"name": "Драконий фрукт", "price": 25},
        "apple": {"name": "Яблоко", "price": 8},
        "orange": {"name": "Апельсин", "price": 12},
        "grapes": {"name": "Виноград", "price": 16},
        "watermelon": {"name": "Арбуз", "price": 20},
        "pineapple": {"name": "Ананас", "price": 30},
        "kiwi": {"name": "Киви", "price": 35},
        "mango": {"name": "Манго", "price": 45},
        "peach": {"name": "Персик", "price": 50},
        "cherry": {"name": "Вишня", "price": 60},
        "starfruit": {"name": "Карамбола", "price": 80},
        "peas": {"name": "Горох", "price": 19},
        "moonberry": {"name": "Лунная ягода", "price": 120, "rarity": "Редкое · 0,35% обычных выпадений"},
        "emberpepper": {"name": "Угольный перец", "price": 220, "rarity": "Очень редкое · 0,20% обычных выпадений"},
        "crystalpear": {"name": "Кристальная груша", "price": 400, "rarity": "Очень редкое · 0,15% обычных выпадений"},
        "cloudberry": {"name": "Облачная ягода", "price": 650, "rarity": "Эпическое · 0,10% обычных выпадений"},
        "sunlotus": {"name": "Солнечный лотос", "price": 1000, "rarity": "Эпическое · 0,07% обычных выпадений"},
        "ghostberry": {"name": "Призрачная ягода", "price": 1600, "rarity": "Легендарное · 0,05% обычных выпадений"},
        "meteorfruit": {"name": "Метеорный плод", "price": 2600, "rarity": "Легендарное · 0,03% обычных выпадений"},
        "voidorchid": {"name": "Орхидея пустоты", "price": 4200, "rarity": "Мифическое · 0,02% обычных выпадений"},
        "ancientseed": {"name": "Древнее семя", "price": 7000, "rarity": "Мифическое · 0,015% обычных выпадений"},
        "aurorafruit": {"name": "Плод авроры", "price": 12000, "rarity": "Божественное · 0,015% обычных выпадений"},
        "heartflower": {"name": "Сердцецвет", "price": 900, "rarity": "Редкое · 0,08% обычных выпадений"},
        "stormberry": {"name": "Грозовая ягода", "price": 1800, "rarity": "Очень редкое · 0,05% обычных выпадений"},
        "voidfruit": {"name": "Пустотный плод", "price": 5500, "rarity": "Мифическое · 0,025% обычных выпадений"},
        "rainbowcrystal": {"name": "Радужный кристалл", "price": 7000, "rarity": "Мифическое · 0,02% обычных выпадений"},
        "snowplum": {"name": "Снежная слива", "price": 9000, "rarity": "Мифическое · 0,015% обычных выпадений"},
        "runetree": {"name": "Рунное дерево", "price": 13000, "rarity": "Мифическое · 0,012% обычных выпадений"},
        "galaxypear": {"name": "Галактическая груша", "price": 18000, "rarity": "Легендарное · 0,009% обычных выпадений"},
        "divinelily": {"name": "Божественная лилия", "price": 30000, "rarity": "Божественное · 0,005% обычных выпадений"},
        "absolute": {"name": "Абсолютный плод", "price": 75000, "rarity": "Абсолютное · 0,001% обычных выпадений"},
        "goldflower": {"name": "Золотой цветок", "price": 20},
        "crystalbush": {"name": "Кристаллический куст", "price": 30},
        "rainbowtree": {"name": "Радужное дерево", "price": 65},
        "shadowmushroom": {"name": "Теневой гриб", "price": 40}
    }
    var result: Dictionary = crops.get(kind, {"name": "Неизвестный фрукт", "price": 1}).duplicate()
    var mutation_data := {
        "fire": {"name": "Огненный", "multiplier": 7.0},
        "shocked": {"name": "Шокированный", "multiplier": 20.0},
        "retro": {"name": "Ретро", "multiplier": 40.0},
        "gold": {"name": "Золотой", "multiplier": 1.25},
        "diamond": {"name": "Алмазный", "multiplier": 2.0},
        "big": {"name": "Большой", "multiplier": 1.5},
        "rainbow": {"name": "Радужный", "multiplier": 5.0},
        "colossal": {"name": "Колоссальный", "multiplier": 10.0},
        "huge": {"name": "Огромный", "multiplier": 4.0},
        "frozen": {"name": "Замороженный", "multiplier": 1.30}
    }
    var mutation_list: Array = []
    if mutation is Array:
        mutation_list = mutation
    elif str(mutation) != "":
        mutation_list = [str(mutation)]
    var mutation_names: Array[String] = []
    var total_multiplier := 1.0
    for mutation_id in mutation_list:
        var mutation_info: Dictionary = mutation_data.get(str(mutation_id), {})
        if not mutation_info.is_empty():
            mutation_names.append(str(mutation_info["name"]))
            total_multiplier *= float(mutation_info["multiplier"])
    result["mutation_name"] = ", ".join(mutation_names) if not mutation_names.is_empty() else "нет"
    result["price"] = int(round(float(result["price"]) * total_multiplier))
    if not mutation_names.is_empty():
        result["name"] = "%s %s" % [" + ".join(mutation_names), str(result["name"]).to_lower()]
    return result


func _apply_crop_mutation(plot: Dictionary, plant_root: Node3D) -> void:
    var mutation_value: Variant = plot.get("mutation", [])
    var mutations: Array = mutation_value if mutation_value is Array else ([str(mutation_value)] if str(mutation_value) != "" else [])
    if mutations.is_empty():
        return

    var crop_data := _crop_info(str(plot["kind"]), mutations)
    var mutation_label := Label3D.new()
    mutation_label.name = "MutationLabel"
    mutation_label.text = str(crop_data["mutation_name"])
    mutation_label.position = Vector3(0, 2.55, 0)
    mutation_label.font_size = 24
    mutation_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    mutation_label.modulate = Color(1.0, 0.88, 0.24)
    if mutations.has("huge"):
        mutation_label.scale = Vector3.ONE * 0.2
    plant_root.add_child(mutation_label)
    if mutations.has("retro"):
        for mesh_node in plant_root.find_children("*", "MeshInstance3D", true, false):
            mesh_node.material_override = _mat(Color(1.0, 0.43, 0.08))
        var retro_ring := MeshInstance3D.new()
        retro_ring.name = "RetroYellowRing"
        var retro_mesh := TorusMesh.new()
        retro_mesh.inner_radius = 0.85
        retro_mesh.outer_radius = 0.98
        retro_ring.mesh = retro_mesh
        retro_ring.position.y = 0.12
        retro_ring.rotation.x = PI * 0.5
        retro_ring.material_override = _mat(Color(1.0, 0.9, 0.05))
        plant_root.add_child(retro_ring)

    var fruit_nodes: Array[MeshInstance3D] = []
    _find_mutation_fruits(plant_root, fruit_nodes)
    var has_gold: bool = mutations.has("gold")
    var has_diamond: bool = mutations.has("diamond")
    var has_rainbow: bool = mutations.has("rainbow")
    var size_multiplier := 1.0
    if mutations.has("big"):
        size_multiplier *= 1.5
    if mutations.has("colossal"):
        size_multiplier *= 10.0
    if mutations.has("huge"):
        plant_root.scale = Vector3.ONE * 5.0

    if has_rainbow:
        var rainbow_shader := Shader.new()
        rainbow_shader.code = "shader_type spatial;\nvoid fragment() {\n float h = fract(TIME * 0.35 + UV.x * 0.45 + UV.y * 0.2);\n vec3 p = abs(fract(h + vec3(0.0, 0.6667, 0.3333)) * 6.0 - 3.0);\n ALBEDO = clamp(p - 1.0, 0.0, 1.0);\n EMISSION = ALBEDO * 0.22;\n ROUGHNESS = 0.28;\n}"
        var rainbow_material := ShaderMaterial.new()
        rainbow_material.shader = rainbow_shader
        for fruit in fruit_nodes:
            fruit.material_override = rainbow_material
    elif mutations.has("frozen"):
        var ice_material := StandardMaterial3D.new()
        ice_material.albedo_color = Color(0.48, 0.88, 1.0)
        ice_material.metallic = 0.28
        ice_material.roughness = 0.16
        ice_material.emission_enabled = true
        ice_material.emission = Color(0.18, 0.62, 1.0)
        ice_material.emission_energy_multiplier = 0.55
        for fruit in fruit_nodes:
            fruit.material_override = ice_material
    elif has_gold or has_diamond:
        var combined_material := StandardMaterial3D.new()
        if has_gold and has_diamond:
            combined_material.albedo_color = Color(0.35, 0.78, 0.88)
            combined_material.metallic = 0.8
            combined_material.emission_enabled = true
            combined_material.emission = Color(0.95, 0.62, 0.12)
            combined_material.emission_energy_multiplier = 0.45
        elif has_gold:
            combined_material.albedo_color = Color(1.0, 0.68, 0.06)
            combined_material.metallic = 0.65
        else:
            combined_material.albedo_color = Color(0.25, 0.88, 1.0)
            combined_material.metallic = 0.45
            combined_material.roughness = 0.12
        for fruit in fruit_nodes:
            fruit.material_override = combined_material

    for fruit in fruit_nodes:
        fruit.scale *= size_multiplier


func _find_mutation_fruits(node: Node, found: Array[MeshInstance3D]) -> void:
    for child in node.get_children():
        if child is MeshInstance3D:
            var node_name := str(child.name)
            if node_name.contains("Fruit") or node_name.contains("Grape") or node_name.contains("Banana") or node_name.contains("PeaPod") or node_name == "PineappleBody" or node_name == "Cherry":
                found.append(child as MeshInstance3D)
        _find_mutation_fruits(child, found)


func _spawn_new_crop_visual(root: Node3D, kind: String) -> void:
    # Each crop gets its own silhouette and fruit arrangement.
    match kind:
        "apple", "orange", "mango", "peach":
            _make_small_fruit_tree(root, kind)
        "lemon", "blueberry", "coconut", "avocado", "raspberry":
            _make_common_crop_plant(root, kind)
        "grapes":
            _make_grape_vine(root)
        "watermelon":
            _make_watermelon_vine(root)
        "pineapple":
            _make_pineapple_plant(root)
        "kiwi":
            _make_kiwi_vine(root)
        "cherry":
            _make_cherry_tree(root)
        "starfruit":
            _make_starfruit_plant(root)
        "peas":
            _make_pea_plant(root)
        "moonberry", "emberpepper", "crystalpear", "cloudberry", "sunlotus", "ghostberry", "meteorfruit", "voidorchid", "ancientseed", "aurorafruit":
            _make_extra_crop_plant(root, kind)
        "heartflower", "stormberry", "voidfruit", "rainbowcrystal", "snowplum", "runetree", "galaxypear", "divinelily", "absolute":
            _make_approved_crop_plant(root, kind)
        "goldflower":
            _make_booster_plant(root, "goldflower")
        "crystalbush":
            _make_booster_plant(root, "crystalbush")
        "rainbowtree":
            _make_booster_plant(root, "rainbowtree")
        "shadowmushroom":
            _make_booster_plant(root, "shadowmushroom")
        _:
            _make_small_fruit_tree(root, "apple")


func _make_extra_crop_plant(root: Node3D, kind: String) -> void:
    # Ten extra crops: each gets its own silhouette, fruit shape and palette.
    var stem_color := Color(0.20, 0.43, 0.18)
    var fruit_color := Color(0.55, 0.25, 0.85)
    match kind:
        "moonberry":
            stem_color = Color(0.12, 0.25, 0.42)
            fruit_color = Color(0.48, 0.62, 1.0)
        "emberpepper":
            stem_color = Color(0.20, 0.40, 0.12)
            fruit_color = Color(1.0, 0.20, 0.045)
        "crystalpear":
            stem_color = Color(0.20, 0.48, 0.30)
            fruit_color = Color(0.40, 0.92, 0.88)
        "cloudberry":
            stem_color = Color(0.28, 0.50, 0.24)
            fruit_color = Color(1.0, 0.68, 0.78)
        "sunlotus":
            stem_color = Color(0.12, 0.40, 0.22)
            fruit_color = Color(1.0, 0.78, 0.12)
        "ghostberry":
            stem_color = Color(0.28, 0.30, 0.42)
            fruit_color = Color(0.72, 0.82, 1.0)
        "meteorfruit":
            stem_color = Color(0.34, 0.22, 0.16)
            fruit_color = Color(1.0, 0.36, 0.10)
        "voidorchid":
            stem_color = Color(0.18, 0.12, 0.32)
            fruit_color = Color(0.45, 0.12, 0.72)
        "ancientseed":
            stem_color = Color(0.36, 0.28, 0.12)
            fruit_color = Color(0.72, 0.55, 0.25)
        "aurorafruit":
            stem_color = Color(0.12, 0.42, 0.36)
            fruit_color = Color(0.25, 0.95, 0.78)

    var trunk_height := 1.0
    if kind in ["sunlotus", "voidorchid"]:
        trunk_height = 0.45
    elif kind in ["ancientseed", "meteorfruit"]:
        trunk_height = 1.55
    _box(root, Vector3(0, trunk_height * 0.5, 0), Vector3(0.14, trunk_height, 0.14), stem_color, false, "ExtraCropStem")

    for i in range(5):
        var angle := TAU * float(i) / 5.0
        var leaf_pos := Vector3(cos(angle) * 0.42, trunk_height * 0.72, sin(angle) * 0.42)
        _make_leaf(root, leaf_pos, stem_color, Vector3(0.9, 0.52, 0.65))

    match kind:
        "moonberry":
            # Hanging crescent-like cluster of glowing blue berries.
            for i in range(5):
                var a := TAU * float(i) / 5.0
                _make_round_fruit(root, "MoonFruit", Vector3(cos(a) * 0.34, 1.25 + sin(a) * 0.18, sin(a) * 0.34), fruit_color, 0.19, Vector3.ONE)
            var moon_ring := MeshInstance3D.new()
            var moon_mesh := TorusMesh.new()
            moon_mesh.inner_radius = 0.16
            moon_mesh.outer_radius = 0.24
            moon_ring.mesh = moon_mesh
            moon_ring.position = Vector3(0, 1.72, 0)
            moon_ring.material_override = _mat(Color(0.72, 0.84, 1.0))
            root.add_child(moon_ring)
        "emberpepper":
            for i in range(3):
                var pepper := MeshInstance3D.new()
                var pepper_mesh := CapsuleMesh.new()
                pepper_mesh.radius = 0.14
                pepper_mesh.height = 0.65
                pepper.mesh = pepper_mesh
                pepper.position = Vector3(-0.28 + float(i) * 0.28, 0.88, 0.12)
                pepper.rotation_degrees.z = 18.0 + float(i) * 18.0
                pepper.material_override = _mat(fruit_color)
                pepper.name = "EmberFruit"
                root.add_child(pepper)
        "crystalpear":
            for i in range(2):
                var pear := MeshInstance3D.new()
                var pear_mesh := PrismMesh.new()
                pear_mesh.size = Vector3(0.48, 0.72, 0.42)
                pear.mesh = pear_mesh
                pear.position = Vector3(-0.25 + float(i) * 0.50, 1.15, 0.05)
                pear.rotation_degrees.y = float(i) * 25.0
                pear.material_override = _mat(fruit_color)
                pear.name = "CrystalPearFruit"
                root.add_child(pear)
        "cloudberry":
            for i in range(7):
                var a := TAU * float(i) / 7.0
                _make_round_fruit(root, "CloudFruit", Vector3(cos(a) * 0.30, 0.75 + float(i % 3) * 0.16, sin(a) * 0.30), fruit_color, 0.16, Vector3(1.0, 0.8, 1.0))
        "sunlotus":
            for i in range(8):
                var a := TAU * float(i) / 8.0
                var petal := MeshInstance3D.new()
                var petal_mesh := SphereMesh.new()
                petal_mesh.radius = 0.30
                petal_mesh.height = 0.12
                petal.mesh = petal_mesh
                petal.position = Vector3(cos(a) * 0.38, 0.62, sin(a) * 0.38)
                petal.scale = Vector3(1.0, 0.7, 0.55)
                petal.material_override = _mat(fruit_color)
                petal.name = "SunLotusPetal"
                root.add_child(petal)
            _make_round_fruit(root, "SunLotusFruit", Vector3(0, 0.72, 0), Color(1.0, 0.38, 0.04), 0.20, Vector3.ONE)
        "ghostberry":
            for i in range(4):
                _make_round_fruit(root, "GhostFruit", Vector3(-0.30 + float(i) * 0.20, 1.15 + float(i % 2) * 0.20, 0.05), fruit_color, 0.19, Vector3(0.8, 1.2, 0.8))
            var wisp := MeshInstance3D.new()
            var wisp_mesh := SphereMesh.new()
            wisp_mesh.radius = 0.42
            wisp_mesh.height = 1.05
            wisp.mesh = wisp_mesh
            wisp.position = Vector3(0, 1.12, -0.12)
            wisp.scale = Vector3(0.72, 1.0, 0.72)
            var wisp_mat := _mat(Color(0.68, 0.82, 1.0, 0.42))
            wisp_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
            wisp.material_override = wisp_mat
            wisp.name = "GhostGlow"
            root.add_child(wisp)
        "meteorfruit":
            for i in range(3):
                var rock := MeshInstance3D.new()
                var rock_mesh := PrismMesh.new()
                rock_mesh.size = Vector3(0.48, 0.58, 0.42)
                rock.mesh = rock_mesh
                rock.position = Vector3(-0.30 + float(i) * 0.30, 1.05 + float(i % 2) * 0.24, 0.05)
                rock.rotation_degrees = Vector3(12.0, float(i) * 35.0, 18.0)
                rock.material_override = _mat(fruit_color)
                rock.name = "MeteorFruit"
                root.add_child(rock)
        "voidorchid":
            for i in range(6):
                var a := TAU * float(i) / 6.0
                var petal := MeshInstance3D.new()
                var petal_mesh := SphereMesh.new()
                petal_mesh.radius = 0.30
                petal_mesh.height = 0.12
                petal.mesh = petal_mesh
                petal.position = Vector3(cos(a) * 0.34, 0.92, sin(a) * 0.34)
                petal.scale = Vector3(1.0, 0.55, 0.6)
                petal.material_override = _mat(fruit_color)
                petal.name = "VoidOrchidPetal"
                root.add_child(petal)
            _make_round_fruit(root, "VoidFruit", Vector3(0, 1.05, 0), Color(0.08, 0.04, 0.16), 0.20, Vector3.ONE)
        "ancientseed":
            _box(root, Vector3(0, 1.10, 0), Vector3(0.72, 0.72, 0.72), stem_color, false, "AncientPod")
            _make_round_fruit(root, "AncientFruit", Vector3(0, 1.62, 0), fruit_color, 0.27, Vector3(1.0, 0.8, 1.0))
            for i in range(4):
                var rune := MeshInstance3D.new()
                var rune_mesh := BoxMesh.new()
                rune_mesh.size = Vector3(0.06, 0.40, 0.06)
                rune.mesh = rune_mesh
                rune.position = Vector3(cos(TAU * float(i) / 4.0) * 0.39, 1.10, sin(TAU * float(i) / 4.0) * 0.39)
                rune.material_override = _mat(Color(1.0, 0.82, 0.32))
                rune.name = "AncientRune"
                root.add_child(rune)
        "aurorafruit":
            for i in range(5):
                var a := TAU * float(i) / 5.0
                _make_round_fruit(root, "AuroraFruit", Vector3(cos(a) * 0.36, 1.22 + float(i % 2) * 0.16, sin(a) * 0.36), fruit_color, 0.18, Vector3(0.8, 1.2, 0.8))
            var crown := MeshInstance3D.new()
            var crown_mesh := PrismMesh.new()
            crown_mesh.size = Vector3(0.62, 0.48, 0.62)
            crown.mesh = crown_mesh
            crown.position = Vector3(0, 1.82, 0)
            crown.material_override = _mat(Color(0.55, 0.35, 1.0))
            crown.name = "AuroraCrown"
            root.add_child(crown)


func _make_common_crop_plant(root: Node3D, kind: String) -> void:
    var stem := Color(0.18, 0.46, 0.18)
    var fruit := Color(1.0, 0.82, 0.10)
    match kind:
        "blueberry":
            fruit = Color(0.18, 0.24, 0.78)
        "coconut":
            stem = Color(0.42, 0.25, 0.12)
            fruit = Color(0.48, 0.29, 0.13)
        "avocado":
            fruit = Color(0.30, 0.58, 0.16)
        "raspberry":
            fruit = Color(0.92, 0.08, 0.22)
    _box(root, Vector3(0, 0.62, 0), Vector3(0.14, 1.24, 0.14), stem, false, "CommonCropStem")
    for i in range(5):
        var a := TAU * float(i) / 5.0
        _make_leaf(root, Vector3(cos(a) * 0.4, 1.05, sin(a) * 0.4), stem, Vector3(0.9, 0.52, 0.72))
    var count := 4
    var radius := 0.19
    if kind == "blueberry":
        count = 7
        radius = 0.12
    elif kind == "coconut":
        count = 3
        radius = 0.25
    elif kind == "avocado":
        count = 3
        radius = 0.23
    elif kind == "raspberry":
        count = 5
        radius = 0.16
    for i in range(count):
        var a := TAU * float(i) / float(count)
        var p := Vector3(cos(a) * 0.30, 1.15 + float(i % 2) * 0.20, sin(a) * 0.30)
        _make_round_fruit(root, kind.capitalize() + "Fruit", p, fruit, radius, Vector3(0.85, 1.15, 0.85) if kind == "lemon" else Vector3.ONE)
    if kind == "coconut":
        for i in range(6):
            var a := TAU * float(i) / 6.0
            _make_leaf(root, Vector3(cos(a) * 0.62, 1.85, sin(a) * 0.62), Color(0.12, 0.48, 0.18), Vector3(1.8, 0.35, 0.55))
    elif kind == "avocado":
        _make_round_fruit(root, "AvocadoPit", Vector3(0.30, 1.15, 0.50), Color(0.45, 0.24, 0.10), 0.08, Vector3.ONE)
    elif kind == "raspberry":
        for i in range(5):
            var a := TAU * float(i) / 5.0
            _make_round_fruit(root, "RaspberryBead", Vector3(cos(a) * 0.34, 1.18, sin(a) * 0.34), Color(1.0, 0.24, 0.32), 0.07, Vector3.ONE)

func _make_approved_crop_plant(root: Node3D, kind: String) -> void:
    # Девять новых одобренных растений — отдельные цвета, силуэты и плоды.
    var stem_color := Color(0.18, 0.42, 0.20)
    var fruit_color := Color(1.0, 0.35, 0.58)
    match kind:
        "heartflower":
            stem_color = Color(0.12, 0.48, 0.24)
            fruit_color = Color(1.0, 0.20, 0.48)
        "stormberry":
            stem_color = Color(0.10, 0.24, 0.42)
            fruit_color = Color(0.12, 0.68, 1.0)
        "voidfruit":
            stem_color = Color(0.16, 0.08, 0.28)
            fruit_color = Color(0.48, 0.12, 0.82)
        "rainbowcrystal":
            stem_color = Color(0.18, 0.32, 0.44)
            fruit_color = Color(0.25, 0.92, 0.88)
        "snowplum":
            stem_color = Color(0.32, 0.48, 0.62)
            fruit_color = Color(0.70, 0.92, 1.0)
        "runetree":
            stem_color = Color(0.34, 0.22, 0.10)
            fruit_color = Color(0.72, 0.48, 0.18)
        "galaxypear":
            stem_color = Color(0.20, 0.16, 0.42)
            fruit_color = Color(0.48, 0.30, 0.92)
        "divinelily":
            stem_color = Color(0.22, 0.52, 0.30)
            fruit_color = Color(1.0, 0.88, 0.48)
        "absolute":
            stem_color = Color(0.20, 0.28, 0.42)
            fruit_color = Color(0.92, 0.96, 1.0)

    var tall := kind in ["runetree", "galaxypear", "absolute"]
    var stem_height := 1.45 if tall else 0.85
    _box(root, Vector3(0, stem_height * 0.5, 0), Vector3(0.16, stem_height, 0.16), stem_color, false, "ApprovedCropStem")
    for i in range(5):
        var angle := TAU * float(i) / 5.0
        _make_leaf(root, Vector3(cos(angle) * 0.42, stem_height * 0.72, sin(angle) * 0.42), stem_color, Vector3(0.95, 0.55, 0.68))

    match kind:
        "heartflower":
            for i in range(5):
                var petal := MeshInstance3D.new()
                var petal_mesh := SphereMesh.new()
                petal_mesh.radius = 0.24
                petal_mesh.height = 0.16
                petal.mesh = petal_mesh
                var a := TAU * float(i) / 5.0
                petal.position = Vector3(cos(a) * 0.25, 1.30, sin(a) * 0.25)
                petal.material_override = _mat(fruit_color)
                petal.name = "HeartFlowerPetal"
                root.add_child(petal)
            _make_round_fruit(root, "HeartFlowerFruit", Vector3(0, 1.35, 0), fruit_color, 0.22, Vector3(1.0, 1.0, 0.72))
        "stormberry":
            for i in range(4):
                var a := TAU * float(i) / 4.0
                _make_round_fruit(root, "StormFruit", Vector3(cos(a) * 0.32, 1.18 + float(i % 2) * 0.20, sin(a) * 0.32), fruit_color, 0.19, Vector3.ONE)
            var bolt := MeshInstance3D.new()
            var bolt_mesh := PrismMesh.new()
            bolt_mesh.size = Vector3(0.20, 0.72, 0.16)
            bolt.mesh = bolt_mesh
            bolt.position = Vector3(0, 1.78, 0)
            bolt.rotation_degrees.z = 18.0
            bolt.material_override = _mat(Color(0.78, 0.94, 1.0))
            bolt.name = "StormBolt"
            root.add_child(bolt)
        "voidfruit":
            _make_round_fruit(root, "VoidFruit", Vector3(0, 1.30, 0), fruit_color, 0.36, Vector3(1.0, 1.0, 1.0))
            var halo := MeshInstance3D.new()
            var halo_mesh := TorusMesh.new()
            halo_mesh.inner_radius = 0.43
            halo_mesh.outer_radius = 0.49
            halo.mesh = halo_mesh
            halo.position = Vector3(0, 1.30, 0)
            halo.material_override = _mat(Color(0.22, 0.06, 0.42))
            root.add_child(halo)
        "rainbowcrystal":
            for i in range(3):
                var crystal := MeshInstance3D.new()
                var crystal_mesh := PrismMesh.new()
                crystal_mesh.size = Vector3(0.38, 0.95, 0.34)
                crystal.mesh = crystal_mesh
                crystal.position = Vector3(-0.34 + float(i) * 0.34, 1.12 + float(i % 2) * 0.20, 0)
                crystal.rotation_degrees.z = -10.0 + float(i) * 10.0
                crystal.material_override = _mat([Color(1.0, 0.24, 0.36), Color(0.25, 0.88, 0.48), Color(0.28, 0.52, 1.0)][i])
                crystal.name = "RainbowCrystalFruit"
                root.add_child(crystal)
        "snowplum":
            for i in range(3):
                _make_round_fruit(root, "SnowPlumFruit", Vector3(-0.30 + float(i) * 0.30, 1.10 + float(i % 2) * 0.20, 0.08), fruit_color, 0.22, Vector3(0.9, 1.1, 0.9))
            for i in range(6):
                var flake := MeshInstance3D.new()
                var flake_mesh := PrismMesh.new()
                flake_mesh.size = Vector3(0.10, 0.48, 0.10)
                flake.mesh = flake_mesh
                flake.position = Vector3(cos(TAU * float(i) / 6.0) * 0.46, 1.42, sin(TAU * float(i) / 6.0) * 0.46)
                flake.material_override = _mat(Color(0.88, 0.98, 1.0))
                flake.name = "SnowFlake"
                root.add_child(flake)
        "runetree":
            _box(root, Vector3(0, 1.05, 0), Vector3(0.72, 0.78, 0.72), stem_color, false, "RunePod")
            _make_round_fruit(root, "RuneFruit", Vector3(0, 1.62, 0), fruit_color, 0.30, Vector3.ONE)
            for i in range(4):
                var rune := MeshInstance3D.new()
                var rune_mesh := BoxMesh.new()
                rune_mesh.size = Vector3(0.07, 0.48, 0.07)
                rune.mesh = rune_mesh
                rune.position = Vector3(cos(TAU * float(i) / 4.0) * 0.40, 1.12, sin(TAU * float(i) / 4.0) * 0.40)
                rune.material_override = _mat(Color(1.0, 0.82, 0.28))
                rune.name = "RuneMark"
                root.add_child(rune)
        "galaxypear":
            for i in range(3):
                var pear := MeshInstance3D.new()
                var pear_mesh := SphereMesh.new()
                pear_mesh.radius = 0.28
                pear_mesh.height = 0.72
                pear.mesh = pear_mesh
                pear.position = Vector3(-0.34 + float(i) * 0.34, 1.28 + float(i % 2) * 0.18, 0)
                pear.scale = Vector3(0.85, 1.0, 0.85)
                pear.material_override = _mat(fruit_color)
                pear.name = "GalaxyPearFruit"
                root.add_child(pear)
            var galaxy_ring := MeshInstance3D.new()
            var galaxy_mesh := TorusMesh.new()
            galaxy_mesh.inner_radius = 0.52
            galaxy_mesh.outer_radius = 0.58
            galaxy_ring.mesh = galaxy_mesh
            galaxy_ring.position = Vector3(0, 1.42, 0)
            galaxy_ring.material_override = _mat(Color(0.32, 0.72, 1.0))
            root.add_child(galaxy_ring)
        "divinelily":
            for i in range(8):
                var a := TAU * float(i) / 8.0
                var petal := MeshInstance3D.new()
                var petal_mesh := SphereMesh.new()
                petal_mesh.radius = 0.30
                petal_mesh.height = 0.12
                petal.mesh = petal_mesh
                petal.position = Vector3(cos(a) * 0.38, 0.78, sin(a) * 0.38)
                petal.scale = Vector3(1.0, 0.7, 0.55)
                petal.material_override = _mat(fruit_color)
                petal.name = "DivineLilyPetal"
                root.add_child(petal)
            _make_round_fruit(root, "DivineLilyFruit", Vector3(0, 0.90, 0), Color(1.0, 0.62, 0.12), 0.22, Vector3.ONE)
        "absolute":
            _make_round_fruit(root, "AbsoluteFruit", Vector3(0, 1.68, 0), fruit_color, 0.40, Vector3(1.0, 1.0, 0.85))
            for i in range(3):
                var ring := MeshInstance3D.new()
                var ring_mesh := TorusMesh.new()
                ring_mesh.inner_radius = 0.44 + float(i) * 0.12
                ring_mesh.outer_radius = 0.48 + float(i) * 0.12
                ring.mesh = ring_mesh
                ring.position = Vector3(0, 1.68, 0)
                ring.rotation_degrees.x = 35.0 + float(i) * 55.0
                ring.material_override = _mat([Color(0.95, 0.72, 0.20), Color(0.35, 0.82, 1.0), Color(0.72, 0.35, 1.0)][i])
                ring.name = "AbsoluteHalo"
                root.add_child(ring)


func _make_small_fruit_tree(root: Node3D, kind: String) -> void:
    _box(root, Vector3(0, 0.78, 0), Vector3(0.20, 1.55, 0.20), Color(0.38, 0.22, 0.10), false, "FruitTreeTrunk")
    for i in range(5):
        var angle := TAU * float(i) / 5.0
        _make_leaf(root, Vector3(cos(angle) * 0.48, 1.72 + float(i % 2) * 0.16, sin(angle) * 0.48), Color(0.12, 0.46, 0.16), Vector3(1.0, 0.7, 0.65))
    var fruit_color := Color(0.88, 0.08, 0.06)
    var fruit_scale := Vector3(1.0, 1.0, 1.0)
    match kind:
        "orange":
            fruit_color = Color(1.0, 0.40, 0.025)
            fruit_scale = Vector3(0.95, 0.95, 0.95)
        "mango":
            fruit_color = Color(1.0, 0.55, 0.06)
            fruit_scale = Vector3(0.72, 1.25, 0.78)
        "peach":
            fruit_color = Color(1.0, 0.48, 0.40)
            fruit_scale = Vector3(1.0, 0.95, 1.0)
    for i in range(3):
        var angle := TAU * float(i) / 3.0
        _make_round_fruit(root, kind + "Fruit", Vector3(cos(angle) * 0.42, 1.45 + float(i % 2) * 0.28, sin(angle) * 0.42), fruit_color, 0.22, fruit_scale)


func _make_grape_vine(root: Node3D) -> void:
    _box(root, Vector3(0, 1.15, 0), Vector3(0.12, 0.12, 1.15), Color(0.34, 0.22, 0.10), false, "GrapeVine")
    _make_leaf(root, Vector3(-0.38, 1.55, 0), Color(0.12, 0.48, 0.18), Vector3(1.1, 0.7, 0.8))
    _make_leaf(root, Vector3(0.38, 1.55, 0.05), Color(0.12, 0.48, 0.18), Vector3(1.1, 0.7, 0.8))
    for i in range(9):
        var x := -0.22 + float(i % 3) * 0.22
        var y := 1.18 - float(i / 3) * 0.19
        _make_round_fruit(root, "Grape", Vector3(x, y, 0.16), Color(0.38, 0.12, 0.66), 0.115, Vector3.ONE)


func _make_watermelon_vine(root: Node3D) -> void:
    _box(root, Vector3(0, 0.22, 0), Vector3(1.35, 0.10, 0.18), Color(0.12, 0.42, 0.12), false, "WatermelonVine")
    for p in [Vector3(-0.48, 0.42, 0), Vector3(0.42, 0.42, 0.08), Vector3(0, 0.42, -0.38)]:
        _make_leaf(root, p, Color(0.10, 0.42, 0.12), Vector3(1.0, 0.45, 0.8))
    _make_round_fruit(root, "WatermelonFruit", Vector3(0.18, 0.48, 0.12), Color(0.10, 0.52, 0.18), 0.38, Vector3(1.25, 0.82, 1.0))
    # Pale stripes make the melon recognizable.
    for i in range(5):
        var stripe := MeshInstance3D.new()
        var stripe_mesh := SphereMesh.new()
        stripe_mesh.radius = 0.385
        stripe_mesh.height = 0.62
        stripe.mesh = stripe_mesh
        stripe.position = Vector3(0.18, 0.48, 0.12)
        stripe.scale = Vector3(1.26, 0.83, 0.12)
        stripe.rotation.y = TAU * float(i) / 5.0
        stripe.material_override = _mat(Color(0.72, 0.88, 0.30))
        stripe.name = "MelonStripe"
        root.add_child(stripe)


func _make_pineapple_plant(root: Node3D) -> void:
    _make_round_fruit(root, "PineappleBody", Vector3(0, 0.86, 0), Color(0.94, 0.62, 0.08), 0.30, Vector3(0.85, 1.35, 0.85))
    for i in range(8):
        var angle := TAU * float(i) / 8.0
        var spine := MeshInstance3D.new()
        var spine_mesh := CapsuleMesh.new()
        spine_mesh.radius = 0.075
        spine_mesh.height = 0.48
        spine.mesh = spine_mesh
        spine.position = Vector3(cos(angle) * 0.20, 1.88, sin(angle) * 0.20)
        spine.rotation.z = -0.32
        spine.material_override = _mat(Color(0.16, 0.52, 0.16))
        spine.name = "PineappleLeaf"
        root.add_child(spine)
    for i in range(3):
        var diamond := MeshInstance3D.new()
        var diamond_mesh := SphereMesh.new()
        diamond_mesh.radius = 0.055
        diamond_mesh.height = 0.07
        diamond.mesh = diamond_mesh
        diamond.position = Vector3(-0.12 + float(i) * 0.12, 0.92 + float(i % 2) * 0.25, 0.27)
        diamond.material_override = _mat(Color(1.0, 0.82, 0.24))
        root.add_child(diamond)


func _make_kiwi_vine(root: Node3D) -> void:
    _box(root, Vector3(0, 0.95, 0), Vector3(0.14, 1.8, 0.14), Color(0.34, 0.22, 0.10), false, "KiwiVine")
    for p in [Vector3(-0.42, 1.45, 0), Vector3(0.42, 1.62, 0.08), Vector3(0, 1.92, -0.28)]:
        _make_leaf(root, p, Color(0.16, 0.48, 0.18), Vector3(1.0, 0.8, 0.8))
    for i in range(3):
        var angle := TAU * float(i) / 3.0
        _make_round_fruit(root, "KiwiFruit", Vector3(cos(angle) * 0.40, 1.15 + float(i % 2) * 0.25, sin(angle) * 0.40), Color(0.48, 0.29, 0.13), 0.20, Vector3(1.0, 1.1, 1.0))


func _make_cherry_tree(root: Node3D) -> void:
    _box(root, Vector3(0, 0.75, 0), Vector3(0.18, 1.5, 0.18), Color(0.38, 0.22, 0.10), false, "CherryTrunk")
    for i in range(4):
        var angle := TAU * float(i) / 4.0
        _make_leaf(root, Vector3(cos(angle) * 0.42, 1.68, sin(angle) * 0.42), Color(0.14, 0.46, 0.16), Vector3(0.9, 0.65, 0.8))
    for i in range(4):
        var x := -0.28 + float(i % 2) * 0.42
        var z := -0.10 + float(i / 2) * 0.22
        _make_round_fruit(root, "Cherry", Vector3(x, 1.30 - float(i % 2) * 0.12, z), Color(0.72, 0.015, 0.06), 0.14, Vector3.ONE)


func _make_pea_plant(root: Node3D) -> void:
    # Невысокий куст гороха с зелёными стручками.
    _box(root, Vector3(0, 0.48, 0), Vector3(0.12, 0.95, 0.12), Color(0.16, 0.42, 0.12), false, "PeaStem")
    for i in range(5):
        var angle := TAU * float(i) / 5.0
        _make_leaf(root, Vector3(cos(angle) * 0.38, 0.72 + float(i % 2) * 0.12, sin(angle) * 0.38), Color(0.12, 0.58, 0.18), Vector3(0.85, 0.48, 0.65))
    for i in range(3):
        var pod := MeshInstance3D.new()
        var pod_mesh := CapsuleMesh.new()
        pod_mesh.radius = 0.075
        pod_mesh.height = 0.48
        pod.mesh = pod_mesh
        pod.position = Vector3(-0.25 + float(i) * 0.25, 0.62 + float(i % 2) * 0.18, 0.18)
        pod.rotation.z = -0.75
        pod.material_override = _mat(Color(0.22, 0.72, 0.16))
        pod.name = "PeaPod"
        root.add_child(pod)


func _make_starfruit_plant(root: Node3D) -> void:
    # A bright golden star-shaped fruit: five raised ridges around its body.
    _box(root, Vector3(0, 0.55, 0), Vector3(0.14, 1.05, 0.14), Color(0.34, 0.22, 0.10), false, "StarfruitStem")
    _make_leaf(root, Vector3(-0.38, 0.92, 0), Color(0.12, 0.48, 0.16), Vector3(0.9, 0.55, 0.7))
    _make_leaf(root, Vector3(0.38, 1.10, 0.05), Color(0.12, 0.48, 0.16), Vector3(0.9, 0.55, 0.7))
    var center := Vector3(0.22, 1.34, 0.02)
    _make_round_fruit(root, "StarfruitCore", center, Color(1.0, 0.78, 0.04), 0.17, Vector3(0.75, 1.45, 0.75))
    for i in range(5):
        var angle := TAU * float(i) / 5.0
        var ridge := MeshInstance3D.new()
        var ridge_mesh := CapsuleMesh.new()
        ridge_mesh.radius = 0.075
        ridge_mesh.height = 0.62
        ridge.mesh = ridge_mesh
        ridge.position = center + Vector3(cos(angle) * 0.13, 0, sin(angle) * 0.13)
        ridge.material_override = _mat(Color(1.0, 0.86, 0.12))
        ridge.name = "StarfruitRidge"
        root.add_child(ridge)
    var leaf_top := MeshInstance3D.new()
    var leaf_mesh := CapsuleMesh.new()
    leaf_mesh.radius = 0.07
    leaf_mesh.height = 0.48
    leaf_top.mesh = leaf_mesh
    leaf_top.position = Vector3(0.22, 1.98, 0.02)
    leaf_top.rotation.z = -0.5
    leaf_top.material_override = _mat(Color(0.12, 0.50, 0.16))
    root.add_child(leaf_top)


func _make_booster_plant(root: Node3D, kind: String) -> void:
    var stem_color := Color(0.16, 0.48, 0.18)
    var bloom_color := Color(1.0, 0.72, 0.08)
    if kind == "crystalbush":
        bloom_color = Color(0.20, 0.82, 1.0)
    elif kind == "rainbowtree":
        bloom_color = Color(0.82, 0.28, 1.0)
    elif kind == "shadowmushroom":
        bloom_color = Color(0.30, 0.12, 0.48)
    _box(root, Vector3(0, 0.48, 0), Vector3(0.14, 0.95, 0.14), stem_color, false, "BoosterStem")
    for i in range(5):
        var angle := TAU * float(i) / 5.0
        _make_leaf(root, Vector3(cos(angle) * 0.38, 0.72, sin(angle) * 0.38), stem_color, Vector3(0.9, 0.5, 0.7))
    if kind == "shadowmushroom":
        var cap := MeshInstance3D.new()
        var cap_mesh := SphereMesh.new()
        cap_mesh.radius = 0.48
        cap_mesh.height = 0.42
        cap.mesh = cap_mesh
        cap.position = Vector3(0, 1.12, 0)
        cap.scale = Vector3(1.0, 0.65, 1.0)
        cap.material_override = _mat(bloom_color)
        cap.name = "BoosterMushroomCap"
        root.add_child(cap)
        var spots := [Vector3(-0.2, 1.25, 0.25), Vector3(0.18, 1.28, 0.20), Vector3(0.0, 1.32, -0.22)]
        for spot in spots:
            _make_round_fruit(root, "BoosterSpot", spot, Color(0.82, 0.58, 1.0), 0.055, Vector3.ONE)
    elif kind == "crystalbush":
        for i in range(3):
            var crystal := MeshInstance3D.new()
            var crystal_mesh := PrismMesh.new()
            crystal_mesh.size = Vector3(0.34, 0.9, 0.34)
            crystal.mesh = crystal_mesh
            crystal.position = Vector3(-0.28 + float(i) * 0.28, 0.92 + float(i % 2) * 0.18, 0)
            crystal.rotation_degrees.z = -8.0 + float(i) * 8.0
            crystal.material_override = _mat(bloom_color)
            crystal.name = "BoosterCrystal"
            root.add_child(crystal)
    elif kind == "rainbowtree":
        for i in range(5):
            var orb := MeshInstance3D.new()
            var orb_mesh := SphereMesh.new()
            orb_mesh.radius = 0.20
            orb.mesh = orb_mesh
            orb.position = Vector3(cos(TAU * float(i) / 5.0) * 0.38, 1.35 + float(i % 2) * 0.12, sin(TAU * float(i) / 5.0) * 0.38)
            orb.material_override = _mat([Color(1, 0.2, 0.2), Color(1, 0.65, 0.1), Color(0.3, 0.9, 0.3), Color(0.2, 0.55, 1), Color(0.75, 0.3, 1)][i])
            orb.name = "BoosterRainbowFruit"
            root.add_child(orb)
    else:
        for i in range(6):
            var petal := MeshInstance3D.new()
            var petal_mesh := SphereMesh.new()
            petal_mesh.radius = 0.22
            petal_mesh.height = 0.12
            petal.mesh = petal_mesh
            var angle := TAU * float(i) / 6.0
            petal.position = Vector3(cos(angle) * 0.27, 1.25, sin(angle) * 0.27)
            petal.scale = Vector3(1.0, 0.7, 0.65)
            petal.material_override = _mat(bloom_color)
            petal.name = "BoosterPetal"
            root.add_child(petal)
        _make_round_fruit(root, "BoosterFlowerCenter", Vector3(0, 1.27, 0), Color(0.95, 0.32, 0.08), 0.15, Vector3.ONE)


func _mutation_multiplier_for_list(mutation_value: Variant) -> float:
    var mutation_data := {
        "gold": 1.25,
        "diamond": 2.0,
        "big": 1.5,
        "rainbow": 5.0,
        "colossal": 10.0,
        "huge": 4.0,
        "frozen": 1.30,
        "fire": 7.0,
        "shocked": 20.0,
        "retro": 40.0
    }
    var mutation_list: Array = mutation_value if mutation_value is Array else ([str(mutation_value)] if str(mutation_value) != "" else [])
    var total_multiplier := 1.0
    for mutation_id in mutation_list:
        total_multiplier *= float(mutation_data.get(str(mutation_id), 1.0))
    return total_multiplier


func _get_booster_mutation_multiplier(kind: String) -> float:
    for plot in plots:
        if bool(plot.get("planted", false)) and str(plot.get("kind", "")) == kind:
            return _mutation_multiplier_for_list(plot.get("mutation", []))
    return 1.0


func _has_booster(kind: String) -> bool:
    for plot in plots:
        if bool(plot.get("planted", false)) and str(plot.get("kind", "")) == kind:
            return true
    return false


func _roll_mutation(base_chance: float, bonus: float) -> bool:
    return crop_rng.randf_range(0.0, 100.0) < minf(base_chance + bonus, 100.0)


func _make_leaf(root: Node3D, pos: Vector3, color: Color, leaf_scale: Vector3) -> void:
    var leaf := MeshInstance3D.new()
    var leaf_mesh := SphereMesh.new()
    leaf_mesh.radius = 0.34
    leaf_mesh.height = 0.16
    leaf.mesh = leaf_mesh
    leaf.position = pos
    leaf.scale = leaf_scale
    leaf.material_override = _mat(color)
    leaf.name = "Leaf"
    root.add_child(leaf)


func _make_round_fruit(root: Node3D, node_name: String, pos: Vector3, color: Color, radius: float, fruit_scale: Vector3) -> void:
    var fruit := MeshInstance3D.new()
    var fruit_mesh := SphereMesh.new()
    fruit_mesh.radius = radius
    fruit_mesh.height = radius * 2.0
    fruit.mesh = fruit_mesh
    fruit.position = pos
    fruit.scale = fruit_scale
    fruit.material_override = _mat(color)
    fruit.name = node_name
    root.add_child(fruit)

func _set_plant_look(plot: Dictionary, ripe: bool) -> void:
    if not is_instance_valid(plot["plant"]):
        return
    var ripe_label: Label3D = plot["plant"].get_node_or_null("RipeLabel") as Label3D
    if ripe:
        if ripe_label == null:
            ripe_label = Label3D.new()
            ripe_label.name = "RipeLabel"
            ripe_label.text = "Созрело!"
            ripe_label.position = Vector3(0, 2.35, 0)
            ripe_label.font_size = 42
            ripe_label.modulate = Color(1.0, 0.88, 0.18)
            ripe_label.outline_size = 8
            ripe_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
            var mutation_value: Variant = plot.get("mutation", [])
            var mutations: Array = mutation_value if mutation_value is Array else []
            if mutations.has("huge"):
                ripe_label.scale = Vector3.ONE * 0.2
            plot["plant"].add_child(ripe_label)
    elif ripe_label != null:
        ripe_label.queue_free()

    # Fruit colors are defined by their species; ripeness is shown by the label.

func _notification(what: int) -> void:
    if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
        if autosave_enabled:
            _save_game(false)

func _open_save_dialog() -> void:
    if save_dialog != null:
        save_dialog.popup_centered()

func _set_autosave_enabled(enabled: bool) -> void:
    autosave_enabled = enabled
    autosave_elapsed = 0.0
    _say("Автосохранение " + ("включено." if enabled else "выключено."))

func _save_game(show_message: bool = true) -> void:
    var saved_plots: Array[Dictionary] = []
    for plot in plots:
        saved_plots.append({"planted": bool(plot["planted"]), "ripe": bool(plot["ripe"]), "growth": float(plot["growth"]), "watered": bool(plot["watered"]), "kind": str(plot["kind"]), "mutation": plot["mutation"] if plot["mutation"] is Array else [], "locked": bool(plot.get("locked", false)), "food_bowl": bool(plot.get("food_bowl", false))})
    var player_position := [0.0, 0.0, 0.0]
    if is_instance_valid(player):
        player_position = [player.global_position.x, player.global_position.y, player.global_position.z]
    var data := {"version": 1, "coins": coins, "seeds": seeds, "dog_count": dog_count, "cat_count": cat_count, "dragon_count": dragon_count, "alchemist_count": alchemist_count, "potion_inventory": potion_inventory, "playground_purchased": playground_purchased, "race_track_purchased": race_track_purchased, "lock_item_count": lock_item_count, "extra_bed_tier": extra_bed_tier, "growth_speed_tier": growth_speed_tier, "wizard_hat_purchased": wizard_hat_purchased, "palm_hoodie_purchased": palm_hoodie_purchased, "wizard_hat_equipped": wizard_hat_equipped, "palm_hoodie_equipped": palm_hoodie_equipped, "plant_index": plant_index, "recent_rolls": recent_rolls, "player_position": player_position, "plots": saved_plots}
    var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
    if file == null:
        if show_message:
            _say("Не удалось сохранить игру. Код ошибки: %d" % FileAccess.get_open_error())
        return
    file.store_string(JSON.stringify(data))
    file.close()
    if show_message:
        _say("Игра сохранена в слот 1!")

func _load_game() -> void:
    if not FileAccess.file_exists(SAVE_PATH):
        _say("Слот 1 пуст. Сначала сохрани игру.")
        return
    var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
    if file == null:
        _say("Не удалось открыть сохранение.")
        return
    var parsed = JSON.parse_string(file.get_as_text())
    file.close()
    if not parsed is Dictionary or int(parsed.get("version", 0)) != 1:
        _say("Сохранение повреждено или несовместимо.")
        return
    coins = int(parsed.get("coins", 0))
    seeds = int(parsed.get("seeds", STARTING_SEEDS))
    lock_item_count = maxi(int(parsed.get("lock_item_count", 0)), 0)
    dog_count = maxi(int(parsed.get("dog_count", 0)), 0)
    cat_count = maxi(int(parsed.get("cat_count", 0)), 0)
    dragon_count = maxi(int(parsed.get("dragon_count", 0)), 0)
    alchemist_count = maxi(int(parsed.get("alchemist_count", 0)), 0)
    potion_inventory = parsed.get("potion_inventory", {}) if parsed.get("potion_inventory", {}) is Dictionary else {}
    playground_purchased = bool(parsed.get("playground_purchased", false))
    race_track_purchased = bool(parsed.get("race_track_purchased", false))
    if is_instance_valid(playground_root):
        playground_root.queue_free()
        playground_root = null
        playground_wheel = null
        playground_carousel = null
    if playground_purchased:
        _build_playground()
        if race_track_purchased:
            _build_race_track()
    dog_timer = 0.0
    cat_timer = 0.0
    lock_mode_active = false
    unlock_mode_active = false
    extra_bed_tier = clampi(int(parsed.get("extra_bed_tier", 0)), 0, 4)
    growth_speed_tier = clampi(int(parsed.get("growth_speed_tier", 0)), 0, 4)
    var multipliers := [1.25, 1.5, 1.75, 2.0]
    growth_speed_multiplier = 1.0 if growth_speed_tier == 0 else multipliers[growth_speed_tier - 1]
    wizard_hat_purchased = bool(parsed.get("wizard_hat_purchased", false))
    palm_hoodie_purchased = bool(parsed.get("palm_hoodie_purchased", false))
    wizard_hat_equipped = bool(parsed.get("wizard_hat_equipped", false)) and wizard_hat_purchased
    palm_hoodie_equipped = bool(parsed.get("palm_hoodie_equipped", false)) and palm_hoodie_purchased
    plant_index = parsed.get("plant_index", {})
    recent_rolls.clear()
    for entry in parsed.get("recent_rolls", []):
        recent_rolls.append(str(entry))
    while plots.size() > 8:
        var removed: Dictionary = plots.pop_back()
        if is_instance_valid(removed.get("root")):
            removed["root"].queue_free()
    var row_z_values := [-12.0, 12.0, -16.0, 16.0]
    var xs := [-7.0, -3.5, 0.0, 3.5]
    for tier in range(extra_bed_tier):
        for x in xs:
            _make_plot(Vector3(x, 0, row_z_values[tier]), plots.size())
    var saved_plots: Array = parsed.get("plots", [])
    for i in range(mini(plots.size(), saved_plots.size())):
        var saved: Dictionary = saved_plots[i]
        var plot: Dictionary = plots[i]
        if is_instance_valid(plot.get("plant")):
            plot["plant"].queue_free()
        plot["plant"] = null
        plot["planted"] = bool(saved.get("planted", false))
        plot["ripe"] = bool(saved.get("ripe", false))
        plot["growth"] = clampf(float(saved.get("growth", 0.0)), 0.0, GROW_SECONDS)
        plot["watered"] = bool(saved.get("watered", false))
        plot["kind"] = str(saved.get("kind", ""))
        plot["mutation"] = saved.get("mutation", []) if saved.get("mutation", []) is Array else []
        plot["locked"] = bool(saved.get("locked", false))
        plot["food_bowl"] = bool(saved.get("food_bowl", false))
        if is_instance_valid(plot.get("water_outline")):
            plot["water_outline"].visible = plot["watered"]
        if plot["planted"] and not plot["kind"].is_empty():
            _spawn_plant(plot)
            if bool(plot.get("food_bowl", false)):
                _make_food_bowl(plot)
            if plot["ripe"] or plot["growth"] >= GROW_SECONDS:
                plot["ripe"] = true
                _set_plant_look(plot, true)
    var saved_position: Array = parsed.get("player_position", [])
    if is_instance_valid(player) and saved_position.size() >= 3:
        player.global_position = Vector3(float(saved_position[0]), float(saved_position[1]), float(saved_position[2]))
        player.velocity = Vector3.ZERO
    _apply_hat_equipment()
    _apply_hoodie_equipment()
    _refresh_pet_visuals()
    _update_hud()
    _refresh_potion_inventory_ui()
    _update_shop_labels()
    _say("Слот 1 загружен вручную!")

func _update_hud() -> void:
    if hud_label:
        var planted := 0
        var ready := 0
        for p in plots:
            if p["planted"]: planted += 1
            if p["ripe"]: ready += 1
        hud_label.text = "🌱 Семена: %d\n🪙 Монеты: %d\n🌳 Растёт: %d   🍎 Готово: %d\n🐶 %d   🐱 %d   🐉 %d   🧪 %d" % [seeds, coins, planted - ready, ready, dog_count, cat_count, dragon_count, alchemist_count]

func _play_sfx(kind: String) -> void:
    # Procedural effects: no external audio files or downloads required.
    var duration := 0.16
    var frequency := 220.0
    var second_frequency := 110.0
    match kind:
        "step":
            duration = 0.075
            frequency = 78.0
            second_frequency = 52.0
        "plant":
            duration = 0.22
            frequency = 420.0
            second_frequency = 620.0
        "water":
            duration = 0.32
            frequency = 560.0
            second_frequency = 760.0
        "harvest":
            duration = 0.30
            frequency = 660.0
            second_frequency = 990.0
        "jump":
            duration = 0.18
            frequency = 260.0
            second_frequency = 420.0

    var sample_rate := 22050
    var sample_count := int(duration * sample_rate)
    var samples := PackedByteArray()
    samples.resize(sample_count * 2)
    for i in range(sample_count):
        var t := float(i) / float(sample_rate)
        var progress := float(i) / float(sample_count)
        var envelope := pow(1.0 - progress, 2.0)
        var wave := 0.0
        if kind == "step":
            wave = (sin(TAU * frequency * t) * 0.65 + randf_range(-1.0, 1.0) * 0.35) * envelope
        elif kind == "water":
            var sweep := lerpf(frequency, second_frequency, progress)
            wave = (sin(TAU * sweep * t) * 0.55 + sin(TAU * (sweep * 1.51) * t) * 0.25) * envelope
        else:
            var sweep := lerpf(frequency, second_frequency, progress)
            wave = (sin(TAU * sweep * t) * 0.7 + sin(TAU * (sweep * 1.5) * t) * 0.2) * envelope
        var sample_value := int(clampi(int(wave * 10000.0), -32767, 32767))
        samples.encode_s16(i * 2, sample_value)

    var audio_stream := AudioStreamWAV.new()
    audio_stream.format = AudioStreamWAV.FORMAT_16_BITS
    audio_stream.mix_rate = sample_rate
    audio_stream.stereo = false
    audio_stream.data = samples

    var audio_player := AudioStreamPlayer.new()
    audio_player.stream = audio_stream
    audio_player.volume_db = -8.0
    add_child(audio_player)
    audio_player.finished.connect(audio_player.queue_free)
    audio_player.play()


func _say(text: String) -> void:
    if message_label:
        message_label.text = text

func _box(parent: Node, pos: Vector3, size: Vector3, color: Color, collision := false, node_name := "Box") -> MeshInstance3D:
    var mesh_instance := MeshInstance3D.new()
    var box := BoxMesh.new()
    box.size = size
    mesh_instance.mesh = box
    mesh_instance.position = pos
    mesh_instance.material_override = _mat(color)
    mesh_instance.name = node_name
    parent.add_child(mesh_instance)
    if collision:
        var body := StaticBody3D.new()
        body.position = pos
        parent.add_child(body)
        var shape := CollisionShape3D.new()
        var box_shape := BoxShape3D.new()
        box_shape.size = size
        shape.shape = box_shape
        body.add_child(shape)
        mesh_instance.position = Vector3.ZERO
        body.add_child(mesh_instance)
    return mesh_instance

func _mat(color: Color) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = 0.9
    return material
