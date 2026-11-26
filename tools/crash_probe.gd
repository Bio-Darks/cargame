extends Node
## Developer crash probe: drives the taxi into a facade and reports the impact.
## Run with `-- --autostart --crashprobe`.

var main


func _ready() -> void:
	main = get_parent()
	_run()


func _run() -> void:
	await get_tree().create_timer(3.6).timeout
	if not main.state == main.State.PLAYING:
		await get_tree().create_timer(1.5).timeout

	var records: Array = main.city._building_records
	if records.is_empty():
		print("CRASHPROBE no buildings")
		get_tree().quit()
		return
	var rec: Dictionary = records[0]
	var pos: Vector3 = rec["pos"]
	var size: Vector3 = rec["size"]
	var start := Vector3(pos.x, 0.0, pos.z + size.z * 0.5 + 26.0)
	main.taxi.global_position = start
	main.taxi.stop_now()
	main.taxi.look_at(Vector3(pos.x, 0.0, pos.z), Vector3.UP)
	main.taxi.crashed.connect(func(s: float) -> void: print("CRASHPROBE impact strength=", s))
	print("CRASHPROBE start=", start, " building_pos=", pos, " size=", size,
		" yaw=", main.taxi.rotation.y)

	main.hud.gas_pressed = true
	for i in 4:
		await get_tree().create_timer(0.8).timeout
		print("CRASHPROBE t=", i, " pos=", main.taxi.global_position,
			" speed_kmh=", main.taxi.get_speed_kmh(),
			" damage=", snappedf(main.taxi.get_damage(), 0.01))
	main.hud.gas_pressed = false
	await get_tree().create_timer(0.6).timeout
	print("CRASHPROBE crashes=", main.economy.crashes,
		" damage=", snappedf(main.taxi.get_damage(), 0.01),
		" speed_kmh=", main.taxi.get_speed_kmh(),
		" pos=", main.taxi.global_position)
	get_tree().quit()
