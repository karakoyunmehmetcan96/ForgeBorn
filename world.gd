extends Node3D

# Eklemek istediğin tüm modellerin isim listeleri
var tree_files = [
	"TwistedTree_1.gltf", "TwistedTree_2.gltf", "TwistedTree_3.gltf", "TwistedTree_4.gltf", "TwistedTree_5.gltf",
	"CommonTree_1.gltf", "CommonTree_2.gltf", "CommonTree_3.gltf", "CommonTree_4.gltf", "CommonTree_5.gltf",
	"DeadTree_1.gltf", "DeadTree_2.gltf", "DeadTree_3.gltf", "DeadTree_4.gltf", "DeadTree_5.gltf",
	"Pine_1.gltf", "Pine_2.gltf", "Pine_3.gltf", "Pine_4.gltf", "Pine_5.gltf"
]

var rock_files = [
	"Rock_Medium_1.gltf", "Rock_Medium_2.gltf", "Rock_Medium_3.gltf",
	"Pebble_Round_1.gltf", "Pebble_Round_2.gltf", "Pebble_Round_3.gltf",
	"Pebble_Square_1.gltf", "Pebble_Square_2.gltf"
]

var detail_files = [
	"Bush_Common.gltf", "Bush_Common_Flowers.gltf", "Fern_1.gltf",
	"Flower_3_Group.gltf", "Flower_4_Group.gltf", "Grass_Common_Short.gltf",
	"Grass_Common_Tall.gltf", "Mushroom_Common.gltf", "Clover_2.gltf"
]

var loaded_trees: Array[PackedScene] = []
var loaded_rocks: Array[PackedScene] = []
var loaded_details: Array[PackedScene] = []

var map_size = 40.0 # Haritanın yayılma genişliği
var safe_zone_radius = 8.0 # Ortadaki açık savaş alanı

func _ready():
	randomize()
	_load_assets()
	_generate_map()

# Dosyaları güvenli bir şekilde hafızaya alma
func _load_assets():
	for fileName in tree_files:
		var path = "res://" + fileName
		if ResourceLoader.exists(path):
			loaded_trees.append(load(path))

	for fileName in rock_files:
		var path = "res://" + fileName
		if ResourceLoader.exists(path):
			loaded_rocks.append(load(path))

	for fileName in detail_files:
		var path = "res://" + fileName
		if ResourceLoader.exists(path):
			loaded_details.append(load(path))

func _generate_map():
	# 1. Ağaçları Dağıt (35 Adet)
	if loaded_trees.size() > 0:
		for i in range(35):
			var scene = loaded_trees.pick_random()
			var obj = scene.instantiate()
			_spawn_object(obj, true, 0.8, 1.3)

	# 2. Kayaları Dağıt (20 Adet)
	if loaded_rocks.size() > 0:
		for i in range(20):
			var scene = loaded_rocks.pick_random()
			var obj = scene.instantiate()
			_spawn_object(obj, true, 0.7, 1.4)

	# 3. Çalı, Ot ve Çiçekleri Dağıt (30 Adet - Çarpışmasız, içinden geçilebilir)
	if loaded_details.size() > 0:
		for i in range(30):
			var scene = loaded_details.pick_random()
			var obj = scene.instantiate()
			_spawn_object(obj, false, 0.9, 1.2)

func _spawn_object(obj: Node3D, add_solid_collision: bool, min_s: float, max_s: float):
	add_child(obj)
	obj.global_position = _get_random_position()
	obj.rotation.y = randf_range(0, TAU)
	
	var s = randf_range(min_s, max_s)
	obj.scale = Vector3(s, s, s)
	
	if add_solid_collision:
		_add_collision(obj)

# Ortadaki meydanı boş bırakan pozisyon hesabı
func _get_random_position() -> Vector3:
	var pos = Vector3.ZERO
	while true:
		var rx = randf_range(-map_size, map_size)
		var rz = randf_range(-map_size, map_size)
		pos = Vector3(rx, 0, rz)
		if pos.length() > safe_zone_radius:
			break
	return pos

# Ağaç ve büyük kayalara otomatik çarpışma alanı ekleme
func _add_collision(obj: Node3D):
	var static_body = StaticBody3D.new()
	var collision = CollisionShape3D.new()
	var shape = CylinderShape3D.new()
	shape.radius = 1.0
	shape.height = 3.5
	
	collision.shape = shape
	static_body.add_child(collision)
	obj.add_child(static_body)
