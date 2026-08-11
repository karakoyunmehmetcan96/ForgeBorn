extends Button

func _pressed():
	print("👉 ZIPlAMA BUTONUNA BASTIN!")
	var player = get_tree().get_first_node_in_group("Player")
	if player and player.has_method("trigger_jump"):
		player.trigger_jump()
	else:
		print("❌ HATA: Player grubu veya trigger_jump fonksiyonu bulunamadı!")
