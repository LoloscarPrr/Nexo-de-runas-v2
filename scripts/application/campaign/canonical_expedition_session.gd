class_name CanonicalExpeditionSession
extends RefCounted

## Vertical slice PvE. This application service owns expedition transitions.
## Combat rules remain in CanonicalBattleSession; persistence is an injected port.
const Catalog = preload("res://scripts/domain/canonical_card_catalog.gd")
const Port = preload("res://scripts/application/ports/save_repository_port.gd")

const SAVE_SLOT := "canonical_expedition_v1"
const FORMAT_VERSION := 1
const PHASE_MAP := "map"
const PHASE_BATTLE := "battle"
const PHASE_REWARD := "reward"
const PHASE_DEFEAT := "defeat"
const PHASE_COMPLETE := "complete"
const ROUTES := [
	[
		{"id": "clear", "label": "CLARO DE LAS RAÍCES", "enemy_domain": "forest"},
		{"id": "ossuary", "label": "UMBRAL DEL OSARIO", "enemy_domain": "crypt"}
	],
	[
		{"id": "spire", "label": "ESCALINATA ARCANA", "enemy_domain": "tower"},
		{"id": "forge", "label": "PUERTA DE LA FUNDICIÓN", "enemy_domain": "forge"}
	]
]
const DOMAINS := ["forest", "crypt", "tower", "forge"]

var _repository: Port
var _state: Dictionary = {}
var load_notice := ""

func _init(repository: Port) -> void:
	_repository = repository
	_load()

func has_run() -> bool:
	return not _state.is_empty()

func snapshot() -> Dictionary:
	return _state.duplicate(true)

func routes() -> Array[Dictionary]:
	var options: Array[Dictionary] = []
	if not has_run() or str(_state.get("phase", "")) != PHASE_MAP:
		return options
	var stage := int(_state.get("stage", -1))
	if stage < 0 or stage >= ROUTES.size():
		return options
	for option in ROUTES[stage]:
		options.append(option.duplicate(true))
	return options

## Read-only presentation DTO. The view never imports Domain definitions.
func reward_info() -> Dictionary:
	if not has_run() or str(_state.get("phase", "")) != PHASE_REWARD:
		return {}
	var replacement: Dictionary = Catalog.find_by_id(str(_state.get("replacement_id", "")))
	var options: Array[Dictionary] = []
	for card_id in Array(_state.get("reward_ids", [])):
		var card: Dictionary = Catalog.find_by_id(str(card_id))
		if card.is_empty():
			continue
		options.append({
			"id": str(card.get("id", "")),
			"name": str(card.get("name", "")),
			"cost": int(card.get("cost", 0)),
			"attack": int(card.get("attack", 0)),
			"health": int(card.get("health", 0))
		})
	return {"replacement_name": str(replacement.get("name", "")), "choices": options}

func new_run(domain: String, requested_deck: Array[String] = []) -> Dictionary:
	if not DOMAINS.has(domain):
		return _error("Dominio desconocido.")
	var deck: Array[String] = requested_deck.duplicate() if not requested_deck.is_empty() else Catalog.starter_deck(domain)
	if not Catalog.validate_deck(deck, domain).is_empty():
		return _error("El mazo no cumple las reglas del dominio.")
	var next := {
		"format_version": FORMAT_VERSION,
		"domain": domain, "deck": deck,
		"phase": PHASE_MAP, "stage": 0, "victories": 0,
		"route_id": "", "enemy_domain": "",
		"reward_ids": [], "replacement_id": ""
	}
	return _commit(next, "Expedición iniciada.")

func begin_battle(route_id: String) -> Dictionary:
	if not has_run() or str(_state.get("phase", "")) != PHASE_MAP:
		return _error("No hay una ruta disponible.")
	var found := {}
	for option in routes():
		if str(option.get("id", "")) == route_id:
			found = option
			break
	if found.is_empty():
		return _error("La ruta no corresponde a este tramo.")
	var next := snapshot()
	next["phase"] = PHASE_BATTLE
	next["route_id"] = route_id
	next["enemy_domain"] = str(found.get("enemy_domain", ""))
	return _commit(next, "Combate preparado.")

func resume_pending_battle() -> Dictionary:
	if not has_run() or str(_state.get("phase", "")) != PHASE_BATTLE:
		return _error("No existe combate pendiente.")
	return _success("Se reanudará el encuentro desde el comienzo.")

func battle_deck() -> Array[String]:
	var result: Array[String] = []
	if not has_run():
		return result
	for value in Array(_state.get("deck", [])):
		result.append(str(value))
	return result

func finish_battle(result: String) -> Dictionary:
	if not has_run() or str(_state.get("phase", "")) != PHASE_BATTLE:
		return _error("Esta batalla ya fue procesada.")
	if not ["victory", "defeat"].has(result):
		return _error("No se puede cerrar un combate en curso.")
	var next := snapshot()
	if result == "defeat":
		next["phase"] = PHASE_DEFEAT
		return _commit(next, "La expedición terminó en derrota.")
	next["victories"] = int(next.get("victories", 0)) + 1
	if int(next.get("stage", 0)) >= ROUTES.size() - 1:
		next["phase"] = PHASE_COMPLETE
		next["route_id"] = ""
		next["enemy_domain"] = ""
		return _commit(next, "Expedición completada.")
	var replacement_id := _replacement_id(battle_deck())
	if replacement_id.is_empty():
		return _error("No existe una sustitución válida para la recompensa.")
	var available := _possible_rewards(battle_deck(), str(_state.get("domain", "")), replacement_id)
	if available.size() < 2:
		return _error("No se pudieron preparar dos recompensas válidas.")
	next["phase"] = PHASE_REWARD
	next["reward_ids"] = available
	next["replacement_id"] = replacement_id
	return _commit(next, "Elige una recompensa para tu mazo.")

func claim_reward(card_id: String) -> Dictionary:
	if not has_run() or str(_state.get("phase", "")) != PHASE_REWARD:
		return _error("No hay recompensa pendiente.")
	if not Array(_state.get("reward_ids", [])).has(card_id):
		return _error("Esta recompensa no está disponible.")
	var deck := battle_deck()
	var replace_id := str(_state.get("replacement_id", ""))
	var index := deck.find(replace_id)
	if index < 0:
		return _error("No se encontró la carta que debe reemplazarse.")
	deck[index] = card_id
	if not Catalog.validate_deck(deck, str(_state.get("domain", ""))).is_empty():
		return _error("El mazo resultante no sería válido.")
	var next := snapshot()
	next["deck"] = deck
	next["stage"] = int(next.get("stage", 0)) + 1
	next["phase"] = PHASE_MAP
	next["route_id"] = ""
	next["enemy_domain"] = ""
	next["reward_ids"] = []
	next["replacement_id"] = ""
	return _commit(next, "Recompensa incorporada. El mazo sigue teniendo 20 cartas.")

func _replacement_id(deck: Array[String]) -> String:
	for card_id in deck:
		var card: Dictionary = Catalog.find_by_id(card_id)
		if int(card.get("cost", 99)) <= 2 and not bool(card.get("unique", false)):
			return card_id
	return ""

func _possible_rewards(deck: Array[String], domain: String, replacement_id: String) -> Array[String]:
	var rewards: Array[String] = []
	var index := deck.find(replacement_id)
	if index < 0:
		return rewards
	for card in Catalog.cards_for_domain(domain):
		var card_id := str(card.get("id", ""))
		if card_id == replacement_id or deck.count(card_id) >= Catalog.copy_limit(card_id):
			continue
		var candidate := deck.duplicate()
		candidate[index] = card_id
		if Catalog.validate_deck(candidate, domain).is_empty():
			rewards.append(card_id)
		if rewards.size() == 2:
			break
	return rewards

func _commit(next: Dictionary, message: String) -> Dictionary:
	var err := _repository.save(SAVE_SLOT, next)
	if err != OK:
		return _error("No se pudo guardar el progreso. Intenta otra vez.")
	_state = next.duplicate(true)
	load_notice = ""
	return _success(message)

func _load() -> void:
	_state = {}
	if not _repository.exists(SAVE_SLOT):
		return
	var saved := _repository.load(SAVE_SLOT)
	if not _valid_state(saved):
		load_notice = "Hay un guardado incompatible o dañado. No se modificó."
		return
	_state = saved.duplicate(true)

func _valid_state(saved: Dictionary) -> bool:
	if int(saved.get("format_version", -1)) != FORMAT_VERSION:
		return false
	var domain := str(saved.get("domain", ""))
	var phase := str(saved.get("phase", ""))
	var stage := int(saved.get("stage", -1))
	var victories := int(saved.get("victories", -1))
	if not DOMAINS.has(domain) or not [PHASE_MAP, PHASE_BATTLE, PHASE_REWARD, PHASE_DEFEAT, PHASE_COMPLETE].has(phase):
		return false
	if stage < 0 or stage >= ROUTES.size() or victories < 0 or victories > ROUTES.size():
		return false
	if typeof(saved.get("deck")) != TYPE_ARRAY:
		return false
	var deck: Array[String] = []
	for card_id in saved["deck"]:
		if typeof(card_id) != TYPE_STRING:
			return false
		deck.append(card_id)
	if not Catalog.validate_deck(deck, domain).is_empty():
		return false
	if phase == PHASE_BATTLE:
		var valid_route := false
		for route in ROUTES[stage]:
			if route["id"] == saved.get("route_id") and route["enemy_domain"] == saved.get("enemy_domain"):
				valid_route = true
		if not valid_route:
			return false
	if phase == PHASE_REWARD:
		if stage >= ROUTES.size() - 1 or typeof(saved.get("reward_ids")) != TYPE_ARRAY:
			return false
		var replacement := str(saved.get("replacement_id", ""))
		if not deck.has(replacement):
			return false
		var allowed := _possible_rewards(deck, domain, replacement)
		if Array(saved.get("reward_ids", [])) != allowed:
			return false
	return true

func _success(message: String) -> Dictionary:
	return {"ok": true, "message": message, "snapshot": snapshot()}

func _error(message: String) -> Dictionary:
	return {"ok": false, "message": message, "snapshot": snapshot()}
