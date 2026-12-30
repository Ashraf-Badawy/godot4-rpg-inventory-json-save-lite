extends Node
class_name PixelForgeRPGSystems
# PixelForgeFX - Complete 2D RPG Inventory, Shop, Branching Dialogue & JSON Save System (Godot 4)

signal inventory_changed(slots: Array)
signal gold_changed(new_gold: int)
signal dialogue_node_changed(node: Dictionary)
signal dialogue_finished

@export var max_slots: int = 24
@export var gold: int = 150

var slots: Array[Dictionary] = []
var item_db: Dictionary = {}
var story_flags: Dictionary = {}
var _active_graph: Dictionary = {}
var _current_node_id: String = ""

func _ready() -> void:
	if slots.is_empty():
		for i in range(max_slots):
			slots.append({"item_id": "", "qty": 0})

func register_item(item_id: String, display_name: String, buy_price: int, sell_price: int, max_stack: int = 99) -> void:
	item_db[item_id] = {"id": item_id, "name": display_name, "buy": buy_price, "sell": sell_price, "max_stack": max_stack}

func add_item(item_id: String, amount: int = 1) -> bool:
	var max_stack: int = item_db.get(item_id, {}).get("max_stack", 99)
	var rem := amount
	for s in slots:
		if s["item_id"] == item_id and s["qty"] < max_stack:
			var add := mini(rem, max_stack - s["qty"])
			s["qty"] += add
			rem -= add
			if rem <= 0: break
	for s in slots:
		if rem <= 0: break
		if s["item_id"] == "" or s["qty"] <= 0:
			var add := mini(rem, max_stack)
			s["item_id"] = item_id
			s["qty"] = add
			rem -= add
	inventory_changed.emit(slots)
	return rem == 0

func remove_item(item_id: String, amount: int = 1) -> bool:
	var total := 0
	for s in slots:
		if s["item_id"] == item_id: total += s["qty"]
	if total < amount: return false
	var rem := amount
	for i in range(slots.size() - 1, -1, -1):
		if rem <= 0: break
		if slots[i]["item_id"] == item_id:
			var take := mini(rem, slots[i]["qty"])
			slots[i]["qty"] -= take
			rem -= take
			if slots[i]["qty"] <= 0:
				slots[i] = {"item_id": "", "qty": 0}
	inventory_changed.emit(slots)
	return true

func buy_item(item_id: String, qty: int = 1) -> bool:
	if not item_db.has(item_id): return false
	var cost: int = item_db[item_id]["buy"] * qty
	if gold < cost: return false
	gold -= cost
	if not add_item(item_id, qty):
		gold += cost
		return false
	gold_changed.emit(gold)
	return true

func sell_item(item_id: String, qty: int = 1) -> bool:
	if not item_db.has(item_id): return false
	if not remove_item(item_id, qty): return false
	gold += item_db[item_id]["sell"] * qty
	gold_changed.emit(gold)
	return true

func start_dialogue(graph: Dictionary) -> void:
	_active_graph = graph
	_enter_node(graph.get("start_node", ""))

func select_choice(index: int) -> void:
	var node: Dictionary = _active_graph.get("nodes", {}).get(_current_node_id, {})
	var choices: Array = node.get("choices", [])
	if index < 0 or index >= choices.size():
		dialogue_finished.emit()
		return
	var c: Dictionary = choices[index]
	if c.has("set_flag") and c["set_flag"] != "":
		story_flags[c["set_flag"]] = true
	var nxt: String = c.get("next", "")
	if nxt == "": dialogue_finished.emit()
	else: _enter_node(nxt)

func _enter_node(node_id: String) -> void:
	var nodes: Dictionary = _active_graph.get("nodes", {})
	if not nodes.has(node_id):
		dialogue_finished.emit()
		return
	_current_node_id = node_id
	dialogue_node_changed.emit(nodes[node_id])

func save_to_slot(slot_idx: int = 0) -> bool:
	var f := FileAccess.open("user://pixelforge_rpg_save_%d.json" % slot_idx, FileAccess.WRITE)
	if f == null: return false
	f.store_string(JSON.stringify({"gold": gold, "slots": slots, "flags": story_flags}, "  "))
	return true

func load_from_slot(slot_idx: int = 0) -> bool:
	var path := "user://pixelforge_rpg_save_%d.json" % slot_idx
	if not FileAccess.file_exists(path): return false
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY: return false
	gold = int(data.get("gold", 150))
	story_flags = data.get("flags", {})
	slots.clear()
	for s in data.get("slots", []): slots.append(s)
	gold_changed.emit(gold)
	inventory_changed.emit(slots)
	return true
