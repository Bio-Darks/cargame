extends RefCounted
## Persistent high-score storage.

const SAVE_PATH := "user://taxi_nocturno.cfg"


func load_record() -> float:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		return float(cfg.get_value("scores", "best", 0.0))
	return 0.0


func save_record(value: float) -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.set_value("scores", "best", value)
	cfg.save(SAVE_PATH)
