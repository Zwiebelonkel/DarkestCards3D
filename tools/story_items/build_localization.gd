extends Node


func _ready() -> void:
	for sheet: String in ["cards", "game"]:
		var csv := FileAccess.open("res://localization/%s.csv" % sheet, FileAccess.READ)
		var header := csv.get_csv_line()
		var translations: Array[Translation] = []
		for index in range(1, header.size()):
			var translation := Translation.new()
			translation.locale = header[index]
			translations.append(translation)
		while not csv.eof_reached():
			var row := csv.get_csv_line()
			if row.size() != header.size() or row[0].is_empty():
				continue
			for index in range(translations.size()):
				translations[index].add_message(row[0], row[index + 1])
		for translation in translations:
			assert(ResourceSaver.save(translation, "res://localization/%s.%s.translation" % [sheet, translation.locale]) == OK)
	print("STORY_ITEM_LOCALIZATION: PASS")
	get_tree().quit()
