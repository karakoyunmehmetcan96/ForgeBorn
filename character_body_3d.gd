extends CharacterBody3D

# ==============================================================================
# 1. BÖLÜM: DÜŞMAN SINIFI (INNER CLASS) - YAPAY ZEKA VE CAN SİSTEMİ
# ==============================================================================
class Enemy extends CharacterBody3D:
	var max_health: float = 1000.0
	var current_health: float = 1000.0
	var mesh_node: MeshInstance3D = null

	var hp_sprite: Sprite3D = null
	var hp_viewport: SubViewport = null
	var hp_bar: ProgressBar = null
	var hide_timer: SceneTreeTimer = null

	# --- YAPAY ZEKA (AI) DEĞİŞKENLERİ ---
	var player_target: Node3D = null
	var aggro_radius: float = 10.0 
	var attack_radius: float = 2.2 
	var move_speed: float = 2.8 
	var can_attack: bool = true
	var attack_cooldown: float = 2.0 

	func _init():
		add_to_group("Enemy")

	func _ready():
		current_health = max_health
		if has_node("MeshInstance3D"):
			mesh_node = $MeshInstance3D

		_setup_health_bar()

	func _setup_health_bar():
		hp_viewport = SubViewport.new()
		hp_viewport.size = Vector2i(160, 14)
		hp_viewport.transparent_bg = true
		hp_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(hp_viewport)

		var bg_style = StyleBoxFlat.new()
		bg_style.bg_color = Color(0.05, 0.05, 0.05, 0.95)
		bg_style.border_width_left = 2
		bg_style.border_width_top = 2
		bg_style.border_width_right = 2
		bg_style.border_width_bottom = 2
		bg_style.border_color = Color(0.0, 0.0, 0.0, 1.0)
		bg_style.corner_radius_top_left = 1
		bg_style.corner_radius_top_right = 1
		bg_style.corner_radius_bottom_left = 1
		bg_style.corner_radius_bottom_right = 1

		var fill_style = StyleBoxFlat.new()
		fill_style.bg_color = Color(0.85, 0.15, 0.15)
		fill_style.corner_radius_top_left = 1
		fill_style.corner_radius_top_right = 1
		fill_style.corner_radius_bottom_left = 1
		fill_style.corner_radius_bottom_right = 1

		hp_bar = ProgressBar.new()
		hp_bar.size = Vector2(160, 14)
		hp_bar.max_value = max_health
		hp_bar.value = current_health
		hp_bar.show_percentage = false
		hp_bar.add_theme_stylebox_override("background", bg_style)
		hp_bar.add_theme_stylebox_override("fill", fill_style)
		hp_viewport.add_child(hp_bar)

		hp_sprite = Sprite3D.new()
		hp_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		hp_sprite.no_depth_test = true
		hp_sprite.texture = hp_viewport.get_texture()
		hp_sprite.position = Vector3(0, 2.2, 0)
		hp_sprite.scale = Vector3(0.65, 0.65, 0.65)
		hp_sprite.modulate.a = 0.0 
		add_child(hp_sprite)

	func take_damage(amount: float, attacker_pos: Vector3 = Vector3.ZERO):
		current_health -= amount
		current_health = clamp(current_health, 0.0, max_health)
		
		_update_health_bar()
		_flash_red()
		_show_floating_damage(amount)

		if attacker_pos != Vector3.ZERO:
			var push_dir = (global_position - attacker_pos).normalized()
			push_dir.y = 0.0 
			velocity += push_dir * 3.0
			
			player_target = get_tree().get_nodes_in_group("Player")[0]

		if current_health <= 0:
			queue_free()

	func _show_floating_damage(amount: float):
		var dmg_label = Label3D.new()
		dmg_label.text = str(amount)
		dmg_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		dmg_label.no_depth_test = true
		dmg_label.font_size = 55
		dmg_label.outline_size = 12
		dmg_label.outline_render_priority = 0

		if amount >= 150.0:
			dmg_label.modulate = Color(1.0, 0.3, 0.05)
			dmg_label.pixel_size = 0.015
			dmg_label.text = str(amount) + "!"
		else:
			dmg_label.modulate = Color(0.85, 0.65, 0.0)
			dmg_label.pixel_size = 0.009

		var random_offset = Vector3(randf_range(-0.7, 0.7), randf_range(1.0, 1.8), randf_range(-0.7, 0.7))
		dmg_label.global_position = global_position + random_offset

		get_tree().root.add_child(dmg_label)

		var tween = dmg_label.create_tween().set_parallel(true)
		tween.tween_property(dmg_label, "global_position:y", dmg_label.global_position.y + 1.5, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(dmg_label, "modulate:a", 0.0, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.chain().tween_callback(dmg_label.queue_free)

	func _update_health_bar():
		if hp_bar:
			var tween = create_tween()
			tween.tween_property(hp_bar, "value", current_health, 0.15)

		if hp_sprite:
			hp_sprite.modulate.a = 1.0 
			if hide_timer:
				hide_timer.disconnect("timeout", Callable(self, "_fade_out_bar"))
			hide_timer = get_tree().create_timer(3.5)
			hide_timer.timeout.connect(_fade_out_bar)

	func _fade_out_bar():
		if hp_sprite and current_health > 0:
			var tween = create_tween()
			tween.tween_property(hp_sprite, "modulate:a", 0.0, 0.5)

	func _physics_process(delta):
		if not is_on_floor():
			velocity.y -= 9.8 * delta
			
		if not is_instance_valid(player_target):
			var players = get_tree().get_nodes_in_group("Player")
			if players.size() > 0:
				player_target = players[0]
				
		if is_instance_valid(player_target) and current_health > 0:
			var dist = global_position.distance_to(player_target.global_position)
			
			if dist <= attack_radius:
				velocity.x = move_toward(velocity.x, 0, 10.0 * delta)
				velocity.z = move_toward(velocity.z, 0, 10.0 * delta)
				
				var look_dir = (player_target.global_position - global_position).normalized()
				var target_rot = atan2(look_dir.x, look_dir.z)
				rotation.y = lerp_angle(rotation.y, target_rot, 0.15)
				
				_attack_player()
				
			elif dist <= aggro_radius:
				var dir = (player_target.global_position - global_position).normalized()
				dir.y = 0 
				velocity.x = dir.x * move_speed
				velocity.z = dir.z * move_speed
				
				var target_rot = atan2(dir.x, dir.z)
				rotation.y = lerp_angle(rotation.y, target_rot, 0.15)
			else:
				velocity.x = move_toward(velocity.x, 0, 10.0 * delta)
				velocity.z = move_toward(velocity.z, 0, 10.0 * delta)
		else:
			velocity.x = move_toward(velocity.x, 0, 10.0 * delta)
			velocity.z = move_toward(velocity.z, 0, 10.0 * delta)
			
		move_and_slide()

	func _attack_player():
		if not can_attack:
			return
			
		can_attack = false
		
		get_tree().create_timer(0.4).timeout.connect(func():
			if is_instance_valid(player_target) and current_health > 0:
				var dist = global_position.distance_to(player_target.global_position)
				if dist <= attack_radius + 0.5: 
					if player_target.has_method("take_damage"):
						player_target.take_damage(40.0, global_position) 
		)
		
		get_tree().create_timer(attack_cooldown).timeout.connect(func(): can_attack = true)

	func _flash_red():
		if mesh_node:
			var mat = mesh_node.get_surface_override_material(0)
			if not mat and mesh_node.mesh:
				mat = StandardMaterial3D.new()
				mesh_node.set_surface_override_material(0, mat)
			if mat:
				var orig_color = mat.albedo_color
				mat.albedo_color = Color(1.0, 0.1, 0.1)
				get_tree().create_timer(0.10).timeout.connect(func(): mat.albedo_color = orig_color)


# ==============================================================================
# 2. BÖLÜM: KARAKTER VE YETENEK/HASAR SİSTEMİ
# ==============================================================================

@onready var ui = $"../game_ui" if has_node("../game_ui") else null
@onready var ui_control = $Control if has_node("Control") else null

# --- OYUNCU CAN VE ÖLÜM SİSTEMİ ---
var player_max_health: float = 1000.0
var player_current_health: float = 1000.0
var is_dead = false 

var player_hp_canvas: CanvasLayer = null
var player_hp_bg: ColorRect = null 
var player_hp_fill: ColorRect = null 

var walk_speed = 3.0 
var run_speed = 7.5  
const JUMP_VELOCITY = 5.0 
var gravity = ProjectSettings.get_setting("physics/3d/default_gravity")

@onready var camera_3d = $Camera3D
var anim_player: AnimationPlayer
var model_node: Node3D

var trail_mesh_instance: MeshInstance3D = null
var immediate_mesh: ImmediateMesh = null
var trail_material: StandardMaterial3D = null

var tip_node: Node3D = null
var trail_points: Array[Vector3] = []
var max_points = 14

var stomp_fire_particles: GPUParticles3D = null
var stomp_ring_mesh: MeshInstance3D = null
var ring_material: StandardMaterial3D = null

var has_ground_impact_triggered = false
var current_attack_type = "" 
var has_dealt_single_damage = false 

var damage_cooldown_timer = 0.0
var damage_interval = 0.18 

var current_hit_count = 0 
var max_hits = 0 

var locked_enemy: Node3D = null 
var lock_timer: SceneTreeTimer = null 
var max_lock_distance = 7.0 

var camera_angle_h = 0.0
var camera_angle_v = -20.0
var camera_sensitivity = 0.25 

var jump_delay = 0.30 

var is_attacking = false
var is_holding_attack = false
var walk_anim_name = ""

var combo_step = 1 
var combo_buffered = false 
var combo_reset_timer: SceneTreeTimer = null

var was_in_air = false 
var is_landing = false
var is_jumping_prep = false

var attack_anim_speed = 1.4
var skill_anim_speed = 1.6

var skill1_cooldown = 1.5
var skill2_cooldown = 2.5
var skill3_cooldown = 4.0
var skill4_cooldown = 6.0

var can_use_skill1 = true
var can_use_skill2 = true
var can_use_skill3 = true
var can_use_skill4 = true

var is_dashing = false
var dash_speed = 0.0

func _init():
	add_to_group("Player")

func _ready():
	player_current_health = player_max_health
	_setup_player_hud() 
	
	if camera_3d:
		camera_3d.current = true
	
	var model_resource = load("res://walk.fbx")
	if model_resource:
		model_node = model_resource.instantiate()
		add_child(model_node)
		anim_player = model_node.get_node_or_null("AnimationPlayer")
		
		if anim_player:
			anim_player.animation_finished.connect(_on_anim_finished)

			var initial_anim_list = anim_player.get_animation_list()
			if initial_anim_list.size() > 0:
				walk_anim_name = initial_anim_list[0]

			_load_and_add_anim("res://attack.fbx", "attack")
			_load_and_add_anim("res://attack2.fbx", "attack2")
			_load_and_add_anim("res://attack3.fbx", "attack3")
			_load_and_add_anim("res://skill1.fbx", "skill1")
			_load_and_add_anim("res://skill2.fbx", "skill2")
			_load_and_add_anim("res://skill3.fbx", "skill3")
			_load_and_add_anim("res://skill4.fbx", "skill4")
			_load_and_add_anim("res://jump.fbx", "jump")
			_load_and_add_anim("res://run.fbx", "run")
			_load_and_add_anim("res://death.fbx", "death")

	_clear_all_trees_unconditionally()

	var dummy = get_node_or_null("../DummyEnemy")
	if dummy:
		dummy.add_to_group("Enemy")
		dummy.global_position = global_position + Vector3(0, 0.5, -3.0)
		
		if not (dummy is Enemy):
			dummy.set_script(Enemy)

	_connect_ui_signals()
	_setup_line_trail()
	_setup_shield_fire_effects()

# --- ZIPLAMA FONKSİYONU ---
func trigger_jump():
	if is_on_floor() and not is_attacking and not is_jumping_prep and not is_dead:
		is_jumping_prep = true
		
		if anim_player and anim_player.has_animation("jump"):
			anim_player.play("jump", -1, 1.4)

		get_tree().create_timer(jump_delay).timeout.connect(func():
			if is_jumping_prep:
				velocity.y = JUMP_VELOCITY
				is_jumping_prep = false
		)

func _on_jump_pressed():
	trigger_jump()

func _setup_player_hud():
	player_hp_canvas = CanvasLayer.new()
	add_child(player_hp_canvas)
	
	player_hp_bg = ColorRect.new()
	player_hp_bg.size = Vector2(250, 6) 
	player_hp_bg.position = Vector2(25, 25)
	player_hp_bg.color = Color(0.05, 0.05, 0.05, 0.95)
	
	player_hp_fill = ColorRect.new()
	player_hp_fill.size = Vector2(248, 4) 
	player_hp_fill.position = Vector2(1, 1) 
	player_hp_fill.color = Color(0.2, 0.8, 0.2)
	
	player_hp_bg.add_child(player_hp_fill)
	player_hp_canvas.add_child(player_hp_bg)

func take_damage(amount: float, attacker_pos: Vector3 = Vector3.ZERO):
	if is_dead:
		return 
		
	player_current_health -= amount
	player_current_health = clamp(player_current_health, 0.0, player_max_health)
	
	if player_hp_fill:
		var hp_ratio = player_current_health / player_max_health
		var target_width = hp_ratio * 248.0 
		
		var tween = create_tween()
		tween.tween_property(player_hp_fill, "size:x", target_width, 0.2)
		
		if hp_ratio > 0.50:
			player_hp_fill.color = Color(0.2, 0.8, 0.2) 
		elif hp_ratio > 0.25:
			player_hp_fill.color = Color(0.85, 0.75, 0.1) 
		else:
			player_hp_fill.color = Color(0.85, 0.15, 0.15) 
	
	if attacker_pos != Vector3.ZERO:
		var push_dir = (global_position - attacker_pos).normalized()
		push_dir.y = 0.0 
		velocity += push_dir * 5.0 
		
	if player_current_health <= 0:
		is_dead = true
		print("💀 OYUNCU ÖLDÜ!")
		_die()

func _die():
	is_attacking = false
	is_dashing = false
	
	if anim_player and anim_player.has_animation("death"):
		anim_player.play("death")
	else:
		if model_node:
			var tween = create_tween()
			tween.tween_property(model_node, "rotation_degrees:x", -90.0, 0.4) 
			tween.tween_property(model_node, "position:y", -0.4, 0.4) 

func _clear_all_trees_unconditionally():
	var count = 0
	for child in get_children():
		if "tree" in child.name.to_lower() or "twisted" in child.name.to_lower():
			child.queue_free()
			count += 1

	if model_node:
		for child in model_node.get_children():
			if "tree" in child.name.to_lower() or "twisted" in child.name.to_lower():
				child.queue_free()
				count += 1

	var world_node = get_parent()
	if world_node:
		for child in world_node.get_children():
			if "tree" in child.name.to_lower() or "twisted" in child.name.to_lower():
				var dist = child.global_position.distance_to(global_position)
				if dist < 12.0:
					child.queue_free()
					count += 1
					
	print("🌳 Toplam temizlenen ağaç objesi: ", count)

func _setup_line_trail():
	immediate_mesh = ImmediateMesh.new()
	trail_mesh_instance = MeshInstance3D.new()
	trail_mesh_instance.mesh = immediate_mesh
	
	get_tree().root.call_deferred("add_child", trail_mesh_instance)

	trail_material = StandardMaterial3D.new()
	trail_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	trail_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	trail_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	trail_material.albedo_color = Color(1.0, 0.25, 0.05, 0.85)
	
	trail_mesh_instance.material_override = trail_material

	tip_node = Node3D.new()
	tip_node.name = "SwordTipMarker"

	var skel: Skeleton3D = _find_skeleton(model_node) if model_node else null
	if skel:
		var attachment = BoneAttachment3D.new()
		var possible_bones = ["mixamorig_RightHand", "RightHand", "RightHandItem", "Hand.R"]
		
		for b_name in possible_bones:
			if skel.find_bone(b_name) != -1:
				attachment.bone_name = b_name
				break
		
		skel.add_child(attachment)
		attachment.add_child(tip_node)
		tip_node.position = Vector3(0.0, 1.1, 0.0)

func _setup_shield_fire_effects():
	var torus = TorusMesh.new()
	torus.inner_radius = 0.72
	torus.outer_radius = 0.80
	
	stomp_ring_mesh = MeshInstance3D.new()
	stomp_ring_mesh.mesh = torus
	stomp_ring_mesh.name = "ShieldGroundRing"
	stomp_ring_mesh.visible = false
	
	ring_material = StandardMaterial3D.new()
	ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ring_material.albedo_color = Color(1.0, 0.08, 0.02, 0.95)
	stomp_ring_mesh.material_override = ring_material
	
	add_child(stomp_ring_mesh)

	stomp_fire_particles = GPUParticles3D.new()
	stomp_fire_particles.name = "ShieldFireBurst"
	stomp_fire_particles.emitting = false
	stomp_fire_particles.amount = 140
	stomp_fire_particles.lifetime = 0.55
	stomp_fire_particles.one_shot = true
	stomp_fire_particles.explosiveness = 0.95
	
	var fire_mat = ParticleProcessMaterial.new()
	fire_mat.direction = Vector3(0, 0.6, 1.0)
	fire_mat.spread = 75.0
	fire_mat.initial_velocity_min = 6.0
	fire_mat.initial_velocity_max = 11.0
	fire_mat.gravity = Vector3(0, -14.0, 0)
	fire_mat.scale_min = 0.06
	fire_mat.scale_max = 0.16
	stomp_fire_particles.process_material = fire_mat
	
	var fire_quad = QuadMesh.new()
	fire_quad.size = Vector2(0.12, 0.12)
	var std_f = StandardMaterial3D.new()
	std_f.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	std_f.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	std_f.albedo_color = Color(1.0, 0.25, 0.02)
	fire_quad.material = std_f
	stomp_fire_particles.draw_pass_1 = fire_quad
	
	add_child(stomp_fire_particles)

func _trigger_shield_impact():
	has_ground_impact_triggered = true
	
	var impact_pos = global_position + (model_node.global_transform.basis.z * 0.8)
	impact_pos.y = global_position.y + 0.05

	if stomp_ring_mesh:
		stomp_ring_mesh.global_position = impact_pos
		stomp_ring_mesh.visible = true
		stomp_ring_mesh.scale = Vector3(0.2, 0.2, 0.2)
		
		var deep_red = Color(1.0, 0.05, 0.01, 0.95)
		var fade_red = Color(1.0, 0.35, 0.0, 0.0)
		
		ring_material.albedo_color = deep_red
		
		var tween = create_tween()
		tween.set_parallel(true)
		tween.tween_property(stomp_ring_mesh, "scale", Vector3(2.4, 0.3, 2.4), 0.35)
		tween.tween_property(ring_material, "albedo_color", fade_red, 0.35)
		tween.chain().tween_callback(func(): stomp_ring_mesh.visible = false)

	if stomp_fire_particles:
		stomp_fire_particles.global_position = impact_pos
		stomp_fire_particles.restart()
		stomp_fire_particles.emitting = true

	_deal_area_damage(impact_pos, 2.5, 75.0)

	if camera_3d:
		var orig_pos = camera_3d.position
		var tween = create_tween()
		tween.tween_property(camera_3d, "position", orig_pos + Vector3(0, -0.25, 0), 0.04)
		tween.tween_property(camera_3d, "position", orig_pos + Vector3(0, 0.15, 0), 0.04)
		tween.tween_property(camera_3d, "position", orig_pos, 0.05)

func _process_smart_attack_damage(delta: float, progress: float):
	var forward_point = global_position + (model_node.global_transform.basis.z * 1.5)

	match current_attack_type:
		"combo_1":
			if current_hit_count == 0 and progress > 0.10:
				_deal_area_damage(forward_point, 1.8, 25.0)
				current_hit_count += 1
			elif current_hit_count == 1 and progress > 0.35:
				_deal_area_damage(forward_point, 1.8, 25.0)
				current_hit_count += 1
			elif current_hit_count == 2 and progress > 0.60:
				_deal_area_damage(forward_point, 1.8, 25.0)
				current_hit_count += 1

		"combo_2":
			if current_hit_count == 0 and progress > 0.15:
				_deal_area_damage(forward_point, 1.8, 25.0)
				current_hit_count += 1
			elif current_hit_count == 1 and progress > 0.45:
				_deal_area_damage(forward_point, 1.8, 25.0)
				current_hit_count += 1

		"skill1", "skill2":
			if current_hit_count == 0 and progress > 0.20:
				_deal_area_damage(forward_point, 2.2, 30.0)
				current_hit_count += 1
			elif current_hit_count == 1 and progress > 0.45:
				_deal_area_damage(forward_point, 2.2, 30.0)
				current_hit_count += 1
			elif current_hit_count == 2 and progress > 0.70:
				_deal_area_damage(forward_point, 2.2, 30.0)
				current_hit_count += 1

		"skill3":
			if progress > 0.50 and progress < 0.65 and not has_dealt_single_damage:
				_deal_area_damage(forward_point, 2.5, 150.0)
				has_dealt_single_damage = true

		"skill4":
			if progress > 0.55 and progress < 0.70 and not has_dealt_single_damage:
				_deal_area_damage(forward_point, 3.0, 250.0)
				has_dealt_single_damage = true

func _deal_area_damage(center: Vector3, radius: float, amount: float):
	var enemies = get_tree().get_nodes_in_group("Enemy")
	for enemy in enemies:
		if is_instance_valid(enemy):
			var dist = center.distance_to(enemy.global_position)
			if dist <= radius:
				if enemy.has_method("take_damage"):
					enemy.take_damage(amount, global_position)
					_lock_onto_enemy(enemy)

func _lock_onto_enemy(enemy: Node3D):
	locked_enemy = enemy
	
	if lock_timer:
		lock_timer.disconnect("timeout", Callable(self, "_unlock_enemy"))
	
	lock_timer = get_tree().create_timer(2.2)
	lock_timer.timeout.connect(_unlock_enemy)

func _unlock_enemy():
	locked_enemy = null

func _process(delta):
	if is_dead:
		return 

	if not is_instance_valid(tip_node) or not is_instance_valid(immediate_mesh):
		return

	if is_attacking and combo_step != 3:
		var current_pos = tip_node.global_position
		trail_points.append(current_pos)

		if trail_points.size() > max_points:
			trail_points.pop_front()
	else:
		if trail_points.size() > 0:
			trail_points.pop_front()

	_draw_trail_line()

func _draw_trail_line():
	immediate_mesh.clear_surfaces()
	
	if trail_points.size() < 2:
		return

	immediate_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, trail_material)
	
	var count = trail_points.size()
	for i in range(count):
		var p = trail_points[i]
		var progress = float(i) / float(count)
		
		var alpha = progress * 0.85
		trail_material.albedo_color.a = alpha
		
		var offset = Vector3(0, 0.025 * progress, 0)
		
		immediate_mesh.surface_add_vertex(p + offset)
		immediate_mesh.surface_add_vertex(p - offset)
		
	immediate_mesh.surface_end()

func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node
	for child in node.get_children():
		var res = _find_skeleton(child)
		if res:
			return res
	return null

func _load_and_add_anim(file_path: String, anim_name_in_lib: String):
	if ResourceLoader.exists(file_path):
		var res = load(file_path)
		if res:
			var temp = res.instantiate()
			var temp_anim_player = temp.get_node_or_null("AnimationPlayer")
			if temp_anim_player:
				var list = temp_anim_player.get_animation_list()
				if list.size() > 0:
					var anim = temp_anim_player.get_animation(list[0])
					_make_anim_in_place(anim)
					var lib = anim_player.get_animation_library("")
					if lib:
						lib.add_animation(anim_name_in_lib, anim)

func _make_anim_in_place(anim: Animation):
	for track_idx in anim.get_track_count():
		var path = str(anim.track_get_path(track_idx))
		if "Hips" in path or "Root" in path:
			if anim.track_get_type(track_idx) == Animation.TYPE_POSITION_3D:
				anim.track_set_enabled(track_idx, false)

func _connect_ui_signals():
	var active_ui = ui if ui else ui_control
	if active_ui:
		if active_ui.has_signal("attack_pressed") and not active_ui.attack_pressed.is_connected(_on_attack_pressed):
			active_ui.attack_pressed.connect(_on_attack_pressed)
		if active_ui.has_signal("attack_released") and not active_ui.attack_released.is_connected(_on_attack_released):
			active_ui.attack_released.connect(_on_attack_released)
			
		if active_ui.has_signal("jump_pressed") and not active_ui.jump_pressed.is_connected(_on_jump_pressed):
			active_ui.jump_pressed.connect(_on_jump_pressed)
			
		if active_ui.has_signal("skill1_pressed") and not active_ui.skill1_pressed.is_connected(_on_skill1_pressed):
			active_ui.skill1_pressed.connect(_on_skill1_pressed)
		if active_ui.has_signal("skill2_pressed") and not active_ui.skill2_pressed.is_connected(_on_skill2_pressed):
			active_ui.skill2_pressed.connect(_on_skill2_pressed)
		if active_ui.has_signal("skill3_pressed") and not active_ui.skill3_pressed.is_connected(_on_skill3_pressed):
			active_ui.skill3_pressed.connect(_on_skill3_pressed)
		if active_ui.has_signal("skill4_pressed") and not active_ui.skill4_pressed.is_connected(_on_skill4_pressed):
			active_ui.skill4_pressed.connect(_on_skill4_pressed)

func _physics_process(delta):
	if is_dead:
		velocity.x = 0.0
		velocity.z = 0.0
		if not is_on_floor():
			velocity.y -= gravity * delta
		move_and_slide()
		return 

	if not is_on_floor() and not is_jumping_prep:
		was_in_air = true
		velocity.y -= gravity * delta
	elif was_in_air and is_on_floor():
		was_in_air = false
		velocity.x = 0.0
		velocity.z = 0.0
		is_landing = true
		get_tree().create_timer(0.15).timeout.connect(func(): is_landing = false)

	if Input.is_action_just_pressed("player_jump"):
		trigger_jump()

	var input_dir = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var cam_basis = Basis(Vector3.UP, deg_to_rad(camera_angle_h))
	var direction = (cam_basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()

	var move_speed_multiplier = clamp(input_dir.length(), 0.0, 1.0)
	var current_max_speed = 0.0
	var current_anim_speed = 1.0
	var target_movement_anim = walk_anim_name
	
	if move_speed_multiplier > 0.65:
		current_max_speed = run_speed
		if anim_player and anim_player.has_animation("run"):
			target_movement_anim = "run"
			current_anim_speed = 1.0
		else:
			current_anim_speed = 1.8 
	elif move_speed_multiplier > 0.1:
		current_max_speed = walk_speed
		current_anim_speed = 1.0

	if is_instance_valid(locked_enemy):
		var dist_to_enemy = global_position.distance_to(locked_enemy.global_position)
		if dist_to_enemy > max_lock_distance:
			_unlock_enemy()
		elif model_node:
			var look_dir = (locked_enemy.global_position - global_position).normalized()
			look_dir.y = 0
			if look_dir != Vector3.ZERO:
				var target_rot = atan2(look_dir.x, look_dir.z)
				model_node.rotation.y = lerp_angle(model_node.rotation.y, target_rot, 0.20)
	elif direction and model_node:
		var target_rot = atan2(direction.x, direction.z)
		model_node.rotation.y = lerp_angle(model_node.rotation.y, target_rot, 0.25)

	if is_jumping_prep:
		velocity.x = 0.0
		velocity.y = 0.0
		velocity.z = 0.0
	elif is_attacking and anim_player and anim_player.is_playing():
		var remaining = anim_player.current_animation_length - anim_player.current_animation_position
		var progress = anim_player.current_animation_position / anim_player.current_animation_length
		
		_process_smart_attack_damage(delta, progress)

		if combo_step == 3 and (current_attack_type == "combo_3" or current_attack_type == "attack3"):
			if progress > 0.60 and not has_ground_impact_triggered:
				_trigger_shield_impact()

		if combo_step == 1 and remaining < (anim_player.current_animation_length * 0.30):
			is_dashing = false
			dash_speed = 0.0
			if combo_buffered or is_holding_attack:
				combo_step = 2
				_execute_combo_step()

		elif combo_step == 2 and remaining < (anim_player.current_animation_length * 0.25):
			is_dashing = false
			dash_speed = 0.0
			if combo_buffered or is_holding_attack:
				combo_step = 3
				_execute_combo_step()

		elif combo_step == 3 and remaining < (anim_player.current_animation_length * 0.35):
			is_dashing = false
			dash_speed = 0.0

		elif remaining < 0.1: 
			is_dashing = false
			dash_speed = 0.0

		if is_dashing and model_node:
			var forward_dir = model_node.global_transform.basis.z
			velocity.x = forward_dir.x * dash_speed
			velocity.z = forward_dir.z * dash_speed
		else:
			velocity.x = 0.0
			velocity.z = 0.0
	elif is_landing:
		velocity.x = 0.0
		velocity.z = 0.0
	else:
		if direction:
			velocity.x = direction.x * current_max_speed
			velocity.z = direction.z * current_max_speed
		else:
			velocity.x = move_toward(velocity.x, 0, walk_speed)
			velocity.z = move_toward(velocity.z, 0, walk_speed)

	move_and_slide()

	if camera_3d:
		var target_cam_pos = global_position + (cam_basis * Vector3(0, 2.5, 3))
		if is_instance_valid(locked_enemy):
			var center_point = (global_position + locked_enemy.global_position) / 2.0
			target_cam_pos = center_point + (cam_basis * Vector3(0, 3.0, 4.0))

		camera_3d.global_position = camera_3d.global_position.lerp(target_cam_pos, 0.12)
		camera_3d.rotation_degrees.x = lerp_angle(deg_to_rad(camera_3d.rotation_degrees.x), deg_to_rad(camera_angle_v), 0.20) * (180.0 / PI)
		camera_3d.rotation_degrees.y = lerp_angle(deg_to_rad(camera_angle_h), deg_to_rad(camera_angle_h), 0.20) * (180.0 / PI)

	if anim_player and not is_attacking and is_on_floor() and not was_in_air and not is_jumping_prep and target_movement_anim != "":
		var horizontal_velocity = Vector3(velocity.x, 0, velocity.z)
		if horizontal_velocity.length() > 0.1:
			if anim_player.current_animation != target_movement_anim and not anim_player.current_animation.begins_with("attack") and anim_player.current_animation != "jump":
				anim_player.play(target_movement_anim, -1, current_anim_speed)
			elif anim_player.current_animation == target_movement_anim:
				anim_player.speed_scale = current_anim_speed
		else:
			if anim_player.current_animation == target_movement_anim:
				anim_player.stop()

func _on_attack_pressed():
	if is_dead:
		return
		
	is_holding_attack = true
	if is_attacking:
		combo_buffered = true
	else:
		_execute_combo_step()

func _execute_combo_step():
	if not anim_player:
		return

	is_attacking = true
	is_dashing = true
	combo_buffered = false
	has_ground_impact_triggered = false
	has_dealt_single_damage = false
	current_hit_count = 0 

	var current_anim = "attack"
	
	match combo_step:
		1:
			current_anim = "attack"
			current_attack_type = "combo_1"
			dash_speed = 3.0
		2:
			current_anim = "attack2" if anim_player.has_animation("attack2") else "attack"
			current_attack_type = "combo_2"
			dash_speed = 4.0
		3:
			current_anim = "attack3" if anim_player.has_animation("attack3") else "attack"
			current_attack_type = "combo_3"
			dash_speed = 5.0

	anim_player.play(current_anim, -1, attack_anim_speed)

func _on_attack_released():
	is_holding_attack = false

func _on_anim_finished(anim_name):
	is_dashing = false
	dash_speed = 0.0
	velocity.x = 0.0
	velocity.z = 0.0

	if anim_name.begins_with("attack"):
		if combo_buffered or is_holding_attack:
			combo_step += 1
			if combo_step > 3:
				combo_step = 1
			_execute_combo_step()
		else:
			is_attacking = false
			is_holding_attack = false
			
			combo_reset_timer = get_tree().create_timer(0.8)
			combo_reset_timer.timeout.connect(func():
				if not is_attacking:
					combo_step = 1
			)
	else:
		is_attacking = false
		is_holding_attack = false

func _on_skill1_pressed():
	if not is_dead:
		_play_skill("skill1", skill1_cooldown, func(): can_use_skill1 = true, can_use_skill1, true, 4.4)

func _on_skill2_pressed():
	if not is_dead:
		_play_skill("skill2", skill2_cooldown, func(): can_use_skill2 = true, can_use_skill2, true, 5.6)

func _on_skill3_pressed():
	if not is_dead:
		_play_skill("skill3", skill3_cooldown, func(): can_use_skill3 = true, can_use_skill3, true, 6.0)

func _on_skill4_pressed():
	if not is_dead:
		_play_skill("skill4", skill4_cooldown, func(): can_use_skill4 = true, can_use_skill4, false, 0.0)

func _play_skill(anim_name: String, cooldown_time: float, reset_callback: Callable, is_ready: bool, should_dash: bool, speed: float):
	if is_ready and not is_attacking and anim_player:
		match anim_name:
			"skill1": can_use_skill1 = false
			"skill2": can_use_skill2 = false
			"skill3": can_use_skill3 = false
			"skill4": can_use_skill4 = false
			
		is_attacking = true
		is_dashing = should_dash
		dash_speed = speed
		current_attack_type = anim_name
		has_ground_impact_triggered = false
		has_dealt_single_damage = false
		current_hit_count = 0 
		
		var target_anim = anim_name if anim_player.has_animation(anim_name) else "attack"
		anim_player.play(target_anim, -1, skill_anim_speed)
		get_tree().create_timer(cooldown_time).timeout.connect(reset_callback)

func _input(event):
	if is_dead:
		return
		
	if event is InputEventScreenDrag:
		var vp_size = get_viewport().size
		if event.position.x > (vp_size.x / 3.0):
			var rel_x = clamp(event.relative.x, -40.0, 40.0)
			var rel_y = clamp(event.relative.y, -40.0, 40.0)

			camera_angle_h -= rel_x * camera_sensitivity
			camera_angle_v = clamp(camera_angle_v - rel_y * camera_sensitivity, -50.0, 10.0)
			
			camera_angle_h = fmod(camera_angle_h + 180.0, 360.0) - 180.0

	if event is InputEventScreenTouch and not event.pressed:
		is_holding_attack = false
