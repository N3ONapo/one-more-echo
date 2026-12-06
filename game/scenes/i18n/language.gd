extends Node

const PREF := "user://language.cfg"

func _enter_tree() -> void:
	var cfg := ConfigFile.new()
	cfg.load(PREF)
	var language := str(cfg.get_value("interface", "language", "zh"))
	TranslationServer.set_locale("en" if language == "en" else "zh")

func choose(language: String) -> void:
	if language not in ["en", "zh"]: return
	TranslationServer.set_locale(language)
	var cfg := ConfigFile.new()
	cfg.set_value("interface", "language", language)
	if cfg.save(PREF) != OK: push_warning("Could not save language preference")
