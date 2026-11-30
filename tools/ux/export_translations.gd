extends SceneTree

## Rebuild only the edited CSV catalogs, without starting an editor or
## importing unrelated art. The regular Godot CSV importer remains compatible.
func _initialize() -> void:
	for catalog in ["cards", "game"]:
		var file := FileAccess.open("res://localization/%s.csv" % catalog, FileAccess.READ)
		var header := file.get_csv_line()
		var locales: Array[Translation] = []
		for column in range(1, header.size()):
			var translation := Translation.new()
			translation.locale = header[column]
			locales.append(translation)
		while not file.eof_reached():
			var row := file.get_csv_line()
			if row.size() != header.size() or row[0].is_empty():
				continue
			for column in range(locales.size()):
				locales[column].add_message(row[0], row[column + 1])
		for translation in locales:
			var optimized := OptimizedTranslation.new()
			optimized.generate(translation)
			var error := ResourceSaver.save(optimized, "res://localization/%s.%s.translation" % [catalog, translation.locale])
			if error != OK:
				push_error("Could not export translations: " + error_string(error))
				quit(1)
				return
	print("UX_TRANSLATIONS: PASS")
	quit()
