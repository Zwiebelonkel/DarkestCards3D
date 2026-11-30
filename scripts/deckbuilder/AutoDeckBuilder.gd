extends RefCounted

## Exact top-k selection for independent attack + defense scores. Recursively
## merge the best cards from each half, keeping only k at every level; this
## finds the maximum sum without enumerating every possible twenty-card deck.
static func best_cards(pool: Array[Dictionary], limit: int, begin: int = 0, end: int = -1) -> Array[Dictionary]:
	if end < 0:
		end = pool.size()
	if limit <= 0 or begin >= end:
		return []
	if end - begin == 1:
		return [pool[begin]]
	var middle := begin + (end - begin) / 2
	var left := best_cards(pool, limit, begin, middle)
	var right := best_cards(pool, limit, middle, end)
	var result: Array[Dictionary] = []
	var a := 0
	var b := 0
	while result.size() < limit and (a < left.size() or b < right.size()):
		if b >= right.size() or (a < left.size() and _better(left[a], right[b])):
			result.append(left[a])
			a += 1
		else:
			result.append(right[b])
			b += 1
	return result


static func _better(a: Dictionary, b: Dictionary) -> bool:
	var score_a := int(a.get("attack", 0)) + int(a.get("defense", 0))
	var score_b := int(b.get("attack", 0)) + int(b.get("defense", 0))
	if score_a != score_b:
		return score_a > score_b
	if CardData.is_holo(a) != CardData.is_holo(b):
		return CardData.is_holo(a)
	return str(a.get("instance_id", "")) < str(b.get("instance_id", ""))
