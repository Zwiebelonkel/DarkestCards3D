extends Node

## Steam keeps one score per account and board. Publish the active slot, even
## when its balance or equipped deck decreases. Lookups never create boards.
signal changed

const BOARDS := ["power_total", "soulcoins_total", "xp_earned"]
const TITLES := ["LB_POWER", "LB_COINS", "LB_XP"]
const TOP_COUNT := 10
const RETRY_MS := 60_000
const UPLOAD_WINDOW_MS := 600_000

var _steam: Object
var _account := 0
var _handles := {}
var _rows := {}
var _errors := {}
var _desired := {}
var _reported := {}
var _retry_find := {}
var _retry_upload := {}
var _upload_times: Array[int] = []
var _pending_names := {}
var _watched := ""
var _read := ""
var _board := ""
var _operation := ""
var _sent := 0
var _deadline := 0
var _next_sample := 0
var _next_tick := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_steam = Engine.get_singleton("Steam") if Engine.has_singleton("Steam") else null
	if _steam != null:
		_steam.connect("leaderboard_find_result", _on_found)
		_steam.connect("leaderboard_score_uploaded", _on_uploaded)
		_steam.connect("leaderboard_scores_downloaded", _on_downloaded)
		_steam.connect("persona_state_change", _on_persona_changed)
	SaveSlots.slots_changed.connect(_sample)


func scores_for_slot() -> Dictionary:
	return {
		"power_total": PlayerProfile.snapshot()["deck_strength"],
		"soulcoins_total": GameCurrency.get_coin_cents() / GameCurrency.CENTS_PER_COIN,
		"xp_earned": GameCurrency.get_total_xp_earned(),
	}


func _sample() -> void:
	var scores := scores_for_slot()
	for key in BOARDS:
		scores[key] = clampi(int(scores[key]), 0, 2147483647)
	if scores != _desired:
		_desired = scores
		changed.emit()
	_next_sample = Time.get_ticks_msec() + 30_000


func request_board(key: String) -> void:
	if key not in BOARDS:
		return
	_watched = key
	_read = key
	_errors.erase(key)
	_retry_find.erase(key)
	_sample()
	changed.emit()


func local_score(key: String) -> int:
	return int(_desired.get(key, 0))


func rows_for(key: String) -> Array:
	return _rows.get(key, [])


func status_for(key: String) -> String:
	if _account == 0:
		return "LB_OFFLINE"
	if _errors.has(key):
		return str(_errors[key])
	if _read == key or not _rows.has(key):
		return "LB_LOADING"
	return "LB_EMPTY" if rows_for(key).is_empty() else ""


func player_name(id: int) -> String:
	var name_text := str(_steam.getFriendPersonaName(id)).strip_edges() if _account != 0 else ""
	if name_text in ["", "[unknown]", "[unassigned]"]:
		return Localization.text("LB_PLAYER")
	return name_text.replace("\n", " ").replace("\r", " ").replace("\t", " ")


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if now < _next_tick:
		return
	_next_tick = now + 250
	var account := 0
	if _steam != null and NetworkManager.steam_ready and _steam.loggedOn():
		account = int(_steam.getSteamID())
	if account != _account:
		_account = account
		_handles.clear()
		_reported.clear()
		_rows.clear()
		_errors.clear()
		_pending_names.clear()
		_retry_find.clear()
		_retry_upload.clear()
		_operation = ""
		_read = _watched
		_next_sample = 0
		changed.emit()
	if now >= _next_sample and (_account != 0 or not _watched.is_empty()):
		_sample()
	if _account == 0:
		return
	if not _operation.is_empty():
		if now >= _deadline:
			_fail()
		return
	# GodotSteam uses one outstanding callback per operation type. Serialize
	# requests, and service the open journal page before background uploads.
	if not _read.is_empty() and _step(_read, now):
		return
	for key: String in BOARDS:
		if key != _read and _step(key, now):
			return


func _step(key: String, now: int) -> bool:
	while not _upload_times.is_empty() and now - _upload_times[0] >= UPLOAD_WINDOW_MS:
		_upload_times.pop_front()
	var score := int(_desired.get(key, 0))
	var upload := score != int(_reported.get(key, -1)) and now >= int(_retry_upload.get(key, 0)) and _upload_times.size() < 10
	if not upload and key != _read:
		return false
	_board = key
	_deadline = now + 15_000
	var handle := int(_handles.get(key, 0))
	if handle == 0:
		if now < int(_retry_find.get(key, 0)):
			return false
		_operation = "find"
		_steam.findLeaderboard(key)
	elif upload:
		_operation = "upload"
		_sent = score
		_upload_times.append(now)
		_steam.uploadLeaderboardScore(score, false, PackedInt32Array(), handle)
	else:
		_operation = "download"
		_steam.downloadLeaderboardEntries(1, TOP_COUNT, 0, handle)
	return true


func _on_found(handle: int, found: int) -> void:
	if _operation != "find":
		return
	if found == 0 or handle == 0:
		_fail("LB_UNAVAILABLE")
	elif str(_steam.getLeaderboardName(handle)) == _board:
		_handles[_board] = handle
		_operation = ""


func _on_uploaded(success: bool, handle: int, result: Dictionary) -> void:
	if _operation != "upload" or (handle != 0 and handle != int(_handles[_board])):
		return
	if not success or handle == 0:
		_fail()
		return
	_reported[_board] = int(result.get("score", _sent))
	if _board == _watched and _read.is_empty():
		_read = _board
	_operation = ""


func _on_downloaded(message: String, handle: int, entries: Array) -> void:
	if _operation != "download" or (handle != 0 and handle != int(_handles[_board])):
		return
	if handle == 0 or "fail" in message.to_lower() or "error" in message.to_lower():
		_fail()
		return
	var rows: Array[Dictionary] = []
	for entry: Dictionary in entries:
		var id := int(entry.get("steam_id", 0))
		if id <= 0 or int(entry.get("global_rank", 0)) <= 0 or not entry.has("score"):
			continue
		rows.append(entry.duplicate())
		if _steam.requestUserInformation(id, true):
			_pending_names[id] = true
	rows.sort_custom(func(a: Dictionary, b: Dictionary): return int(a.global_rank) < int(b.global_rank))
	_rows[_board] = rows.slice(0, TOP_COUNT)
	_errors.erase(_board)
	if _read == _board:
		_read = ""
	_operation = ""
	changed.emit()


func _on_persona_changed(id: int, _flags: int) -> void:
	if _pending_names.erase(id):
		changed.emit()


func _fail(message: String = "LB_FAILED") -> void:
	var retry := Time.get_ticks_msec() + RETRY_MS
	if _operation == "upload":
		_retry_upload[_board] = retry
	else:
		if _operation == "find":
			_retry_find[_board] = retry
		_errors[_board] = message
		if _read == _board:
			_read = ""
	_operation = ""
	changed.emit()
