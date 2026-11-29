class_name CanonicalExpeditionView
extends Control

## Portrait navigation for the canonical expedition; no battle rules here.
signal begin_run_requested(domain: String)
signal route_selected(route_id: String)
signal reward_selected(card_id: String)
signal resume_requested
signal exit_requested

const Backdrop = preload("res://scripts/presentation/battle/vertical_battle_backdrop.gd")
const INK := Color("ead7a3")
const GOLD := Color("d8a84c")
const DOMAIN_NAMES := {
	"forest": "BOSQUE SALVAJE",
	"crypt": "CRIPTA DE HUESO",
	"tower": "TORRE ARCANA",
	"forge": "FUNDICIÓN ANTIGUA"
}
var _content: VBoxContainer
var _state: Dictionary = {}
var _routes: Array[Dictionary] = []
var _reward_info: Dictionary = {}
var _notice := ""

func _ready() -> void:
	name = "CanonicalExpedition"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var backdrop = Backdrop.new()
	backdrop.show_guardian = false
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var shade := ColorRect.new()
	shade.color = Color(0.015, 0.025, 0.012, 0.78)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var safe := MarginContainer.new()
	safe.name = "ExpeditionSafeArea"
	safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		safe.add_theme_constant_override("margin_" + side, 34)
	for side in ["top", "bottom"]:
		safe.add_theme_constant_override("margin_" + side, 24)
	add_child(safe)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 12)
	safe.add_child(column)
	column.add_child(_label("✦ NEXO DE RUNAS ✦", 27, GOLD))
	column.add_child(_label("EXPEDICIÓN", 42, INK))
	var scroll := ScrollContainer.new()
	scroll.name = "ExpeditionScroll"
	scroll.custom_minimum_size.y = 660
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_content = VBoxContainer.new()
	_content.name = "ExpeditionContent"
	_content.custom_minimum_size.x = 700
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 18)
	scroll.add_child(_content)
	var back := _button("VOLVER AL MENÚ")
	back.name = "ExpeditionExit"
	back.pressed.connect(func(): exit_requested.emit())
	column.add_child(back)
	_render()

func show_state(state: Dictionary, route_options: Array[Dictionary] = [], reward_info: Dictionary = {}, notice: String = "") -> void:
	_state = state.duplicate(true)
	_routes = route_options.duplicate(true)
	_reward_info = reward_info.duplicate(true)
	_notice = notice
	if is_node_ready():
		_render()

func _render() -> void:
	if _content == null:
		return
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	if not _notice.is_empty():
		_content.add_child(_label(_notice, 21, Color("e6b669")))
	if _state.is_empty():
		_content.add_child(_label("Elige un dominio para iniciar una expedición con dos encuentros.", 25, INK))
		_content.add_child(_label("DOMINIO PRINCIPAL", 29, GOLD))
		for domain in DOMAIN_NAMES:
			var choice := _button(DOMAIN_NAMES[domain])
			choice.pressed.connect(_request_new_run.bind(domain))
			_content.add_child(choice)
		return
	var domain := str(_state.get("domain", "forest"))
	_content.add_child(_label(DOMAIN_NAMES.get(domain, "DOMINIO"), 27, Color("a9d58c")))
	_content.add_child(_label("VICTORIAS %d / 2  ·  MAZO 20 CARTAS" % int(_state.get("victories", 0)), 22, INK))
	match str(_state.get("phase", "")):
		"map":
			_content.add_child(_label("TRAMO %d DE 2" % (int(_state.get("stage", 0)) + 1), 32, GOLD))
			_content.add_child(_label("Elige el siguiente sendero. Cada ruta propone un rival distinto.", 23, INK))
			for route in _routes:
				var enemy_name: String = str(DOMAIN_NAMES.get(str(route.get("enemy_domain", "")), "RIVAL"))
				var choice := _button("%s\nRIVAL: %s" % [route.get("label", "SENDERO"), enemy_name])
				choice.pressed.connect(_request_route.bind(str(route.get("id", ""))))
				_content.add_child(choice)
		"battle":
			_content.add_child(_label("ENCUENTRO INTERRUMPIDO", 32, GOLD))
			_content.add_child(_label("El combate puede reiniciarse sin otorgar recompensas por abandono.", 23, INK))
			var resume := _button("REINICIAR ENCUENTRO")
			resume.pressed.connect(func(): resume_requested.emit())
			_content.add_child(resume)
		"reward":
			_content.add_child(_label("RECOMPENSA DEL NEXO", 32, GOLD))
			_content.add_child(_label("Elige una carta para reemplazar a %s. Tu mazo seguirá teniendo 20 cartas." % str(_reward_info.get("replacement_name", "UNA CARTA")), 23, INK))
			for data in Array(_reward_info.get("choices", [])):
				var reward := _button("%s\nCOSTE %d · ATQ %d · SAL %d" % [data.get("name", ""), data.get("cost", 0), data.get("attack", 0), data.get("health", 0)])
				reward.pressed.connect(_request_reward.bind(str(data.get("id", ""))))
				_content.add_child(reward)
		"defeat":
			_content.add_child(_label("EL NEXO HA CAÍDO", 33, Color("d67857")))
			_content.add_child(_label("Esta expedición terminó. Puedes iniciar otra.", 23, INK))
			var retry := _button("NUEVA EXPEDICIÓN")
			retry.pressed.connect(_request_new_run.bind(domain))
			_content.add_child(retry)
		"complete":
			_content.add_child(_label("EXPEDICIÓN COMPLETADA", 34, Color("a9da78")))
			_content.add_child(_label("Superaste los dos encuentros y conservaste el mazo modificado.", 23, INK))
			var again := _button("NUEVA EXPEDICIÓN")
			again.pressed.connect(_request_new_run.bind(domain))
			_content.add_child(again)

func _request_new_run(domain: String) -> void:
	begin_run_requested.emit(domain)

func _request_route(route_id: String) -> void:
	route_selected.emit(route_id)

func _request_reward(card_id: String) -> void:
	reward_selected.emit(card_id)

func _label(value: String, font_size: int, color: Color) -> Label:
	var node := Label.new()
	node.text = value
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", color)
	return node

func _button(value: String) -> Button:
	var node := Button.new()
	node.text = value
	node.custom_minimum_size.y = 88
	node.focus_mode = Control.FOCUS_NONE
	node.add_theme_font_size_override("font_size", 22)
	node.add_theme_color_override("font_color", INK)
	node.add_theme_color_override("font_hover_color", Color.WHITE)
	node.add_theme_stylebox_override("normal", _panel(Color("20180e"), GOLD, 2))
	node.add_theme_stylebox_override("hover", _panel(Color("254522"), Color("eac36e"), 2))
	node.add_theme_stylebox_override("pressed", _panel(Color("17391b"), Color("eac36e"), 3))
	return node

func _panel(background: Color, edge: Color, width: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = background
	box.border_color = edge
	box.set_border_width_all(width)
	box.set_corner_radius_all(12)
	box.set_content_margin_all(14)
	return box
