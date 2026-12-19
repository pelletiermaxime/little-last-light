extends RefCounted

# Aggregate only when the player opens the report, after the last impact.
static func totals(entries: Array) -> Dictionary:
	var groups := {}
	for entry in entries:
		if not groups.has(entry.kind):
			groups[entry.kind] = {"count": 0, "hits": 0, "damage": 0.0}
		var row: Dictionary = groups[entry.kind]
		row.count += 1
		row.hits += entry.hits
		row.damage += entry.damage
		if entry.has("boost_seconds"):
			row.boost_seconds = row.get("boost_seconds", 0.0) + entry.boost_seconds
	return groups
