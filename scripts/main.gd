extends Control

## Entrada principal canónica de Nexo de Runas.
## El menú y la batalla usan una composición móvil vertical; la Presentation no
## decide reglas de juego y sólo conecta navegación con las pantallas existentes.

const ExpeditionViewScript = preload("res://scripts/presentation/campaign/canonical_expedition_view.gd")
const ExpeditionSessionScript = preload("res://scripts/application/campaign/canonical_expedition_session.gd")
const CanonicalBattleViewScript = preload("res://scripts/presentation/battle/vertical_battle_view_faithful.gd")
const MenuBackdropScript = preload("res://scripts/ui/canonical_main_menu_backdrop.gd")
const CollectionViewScript = preload("res://scripts/presentation/collection/forest_collection_view.gd")
const DeckbuilderViewScript = preload("res://scripts/presentation/decks/forest_deckbuilder_view.gd")
const DeckEditorScript = preload("res://scripts/application/decks/forest_deck_editor.gd")
const SaveRepositoryScript = preload("res://scripts/infrastructure/persistence/json_save_repository.gd")

const INK := Color("eadca8")
const MUTED := Color("a9a17b")
const GOLD := Color("d8a84c")
const GOLD_BRIGHT := Color("f0c56a")
const WOOD_LIGHT := Color("2d1c0e")
const BLOOD := Color("743126")

var menu_screen: Control
var campaign_screen
var battle_screen: Control
var collection_screen: Control
var deckbuilder_screen: Control
var deck_repository: SaveRepositoryPort
var deck_editor: DeckEditorScript
var menu_status: Label
var status_tween: Tween
var expedition_session
var _expedition_active := false

func _ready() -> void:
	get_tree().quit_on_go_back = false
	if deck_repository == null:
		deck_repository = SaveRepositoryScript.new()
	deck_editor = DeckEditorScript.new(deck_repository)
	expedition_session = ExpeditionSessionScript.new(deck_repository)
	DisplayServer.screen_set_orientation(DisplayServer.SCREEN_PORTRAIT)
	_build_background()
	_build_menu()
	_build_campaign()
	_build_canonical_battle()
	_build_collection()
	_build_deckbuilder()
	_refresh_play_label()
	_show(menu_screen)

func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST:
		return
	if is_instance_valid(battle_screen) and battle_screen.visible:
		battle_screen.handle_back()
	elif is_instance_valid(collection_screen) and collection_screen.visible:
		collection_screen.handle_back()
	elif is_instance_valid(deckbuilder_screen) and deckbuilder_screen.visible:
		deckbuilder_screen.handle_back()
	elif is_instance_valid(campaign_screen) and campaign_screen.visible:
		_return_to_menu()
	else:
		get_tree().quit()

func _build_background() -> void:
	var background := ColorRect.new()
	background.color = Color("050704")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

func _build_campaign() -> void:
	campaign_screen = ExpeditionViewScript.new()
	campaign_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	campaign_screen.exit_requested.connect(_return_to_menu)
	campaign_screen.begin_run_requested.connect(_begin_expedition_run)
	campaign_screen.route_selected.connect(_choose_expedition_route)
	campaign_screen.reward_selected.connect(_claim_expedition_reward)
	campaign_screen.resume_requested.connect(_resume_expedition_battle)
	add_child(campaign_screen)
	# Resolve fullscreen anchors only after attaching to the live Main Control.
	campaign_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _build_canonical_battle() -> void:
	battle_screen = CanonicalBattleViewScript.new()
	battle_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	battle_screen.connect("exit_requested", _on_battle_exit)
	add_child(battle_screen)

func _build_collection() -> void:
	collection_screen = CollectionViewScript.new()
	collection_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	collection_screen.connect("exit_requested", _return_to_menu)
	add_child(collection_screen)

func _build_deckbuilder() -> void:
	deckbuilder_screen = DeckbuilderViewScript.new()
	deckbuilder_screen.editor = deck_editor
	deckbuilder_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	deckbuilder_screen.connect("exit_requested", _return_to_menu)
	deckbuilder_screen.connect("deck_saved", _refresh_play_label)
	deckbuilder_screen.connect("battle_requested", _start_canonical_battle)
	add_child(deckbuilder_screen)

func _build_menu() -> void:
	menu_screen = Control.new()
	menu_screen.name = "MainMenuPortrait"
	menu_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(menu_screen)

	var backdrop := MenuBackdropScript.new()
	backdrop.name = "MainMenuBackdrop"
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_screen.add_child(backdrop)

	var safe := MarginContainer.new()
	safe.name = "MainMenuSafeArea"
	safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	safe.add_theme_constant_override("margin_left", 24)
	safe.add_theme_constant_override("margin_right", 24)
	safe.add_theme_constant_override("margin_top", 20)
	safe.add_theme_constant_override("margin_bottom", 18)
	menu_screen.add_child(safe)

	var root := VBoxContainer.new()
	root.name = "MainMenuContent"
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 8)
	safe.add_child(root)

	var top_bar := HBoxContainer.new()
	top_bar.name = "MainMenuTopBar"
	top_bar.custom_minimum_size = Vector2(0, 78)
	top_bar.add_theme_constant_override("separation", 8)
	root.add_child(top_bar)

	var logo := VBoxContainer.new()
	logo.name = "MainMenuLogo"
	logo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	logo.add_theme_constant_override("separation", -7)
	top_bar.add_child(logo)

	var title := _label("✦  NEXO DE RUNAS  ✦", 32, GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
	title.add_theme_constant_override("shadow_offset_x", 2)
	title.add_theme_constant_override("shadow_offset_y", 3)
	logo.add_child(title)
	var logo_rule := _label("━━━ ◇ ━━━━━━━━━", 12, Color("9b642c"), HORIZONTAL_ALIGNMENT_LEFT)
	logo.add_child(logo_rule)

	var settings := Button.new()
	settings.name = "MainSettingsButton"
	settings.text = "⚙"
	settings.tooltip_text = "Ajustes"
	settings.focus_mode = Control.FOCUS_NONE
	settings.custom_minimum_size = Vector2(68, 68)
	settings.add_theme_font_size_override("font_size", 29)
	settings.add_theme_color_override("font_color", GOLD_BRIGHT)
	settings.add_theme_color_override("font_hover_color", Color.WHITE)
	settings.add_theme_stylebox_override("normal", _panel_style(Color(0.05, 0.035, 0.02, 0.50), Color(0.55, 0.38, 0.18, 0.72), 1, 30, 6))
	settings.add_theme_stylebox_override("hover", _panel_style(Color(0.09, 0.065, 0.03, 0.76), GOLD, 2, 30, 6))
	settings.add_theme_stylebox_override("pressed", _panel_style(Color(0.14, 0.08, 0.025, 0.90), GOLD_BRIGHT, 2, 30, 6))
	settings.pressed.connect(func(): _notice("Ajustes se conectará después de cerrar la Presentation de batalla."))
	top_bar.add_child(settings)

	# La zona heroica reserva espacio limpio para el Guardián completo. Sigue sin
	# expandir: desplaza el CTA bajo el cráneo sin recrear un hueco elástico.
	var hero := VBoxContainer.new()
	hero.name = "MainMenuHero"
	hero.custom_minimum_size = Vector2(0, 610)
	hero.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	hero.add_theme_constant_override("separation", 1)
	root.add_child(hero)

	var hero_spacer := Control.new()
	hero_spacer.name = "MainMenuHeroSpacer"
	hero_spacer.custom_minimum_size = Vector2(0, 525)
	hero.add_child(hero_spacer)

	var hero_title := _label("EL NEXO DESPIERTA", 23, INK, HORIZONTAL_ALIGNMENT_CENTER)
	hero_title.name = "MainMenuHeroTitle"
	hero_title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.92))
	hero_title.add_theme_constant_override("shadow_offset_x", 2)
	hero_title.add_theme_constant_override("shadow_offset_y", 2)
	hero.add_child(hero_title)
	var hero_copy := _label("El Guardián custodia el umbral.", 13, Color("c9c09a"), HORIZONTAL_ALIGNMENT_CENTER)
	hero_copy.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	hero.add_child(hero_copy)

	var play := _menu_button("JUGAR", "Entrar al Nexo", true)
	play.name = "MainPlayButton"
	play.custom_minimum_size = Vector2(0, 108)
	play.pressed.connect(_start_canonical_battle)
	root.add_child(play)

	var pilot := _menu_button("PILOTO BOSQUE", "Brote · Lobo · Avatar · Oso")
	pilot.name = "MainVisualPilotButton"
	pilot.custom_minimum_size = Vector2(0, 72)
	pilot.pressed.connect(_start_visual_pilot_battle)
	root.add_child(pilot)

	var expedition := _menu_button("EXPEDICIÓN", "Mapa · Recompensas · Progreso")
	expedition.name = "MainExpeditionButton"
	expedition.custom_minimum_size = Vector2(0, 72)
	expedition.pressed.connect(_open_expedition)
	root.add_child(expedition)

	var grid := GridContainer.new()
	grid.name = "MainMenuGrid"
	grid.columns = 2
	grid.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	root.add_child(grid)

	var deckbuilder := _menu_button("◇  CONSTRUCTOR", "Mazos")
	deckbuilder.name = "MainDeckbuilderButton"
	deckbuilder.custom_minimum_size = Vector2(0, 72)
	deckbuilder.pressed.connect(_open_deckbuilder)
	grid.add_child(deckbuilder)

	var collection := _menu_button("◇  COLECCIÓN", "Cartas")
	collection.name = "MainCollectionButton"
	collection.custom_minimum_size = Vector2(0, 72)
	collection.pressed.connect(_open_collection)
	grid.add_child(collection)

	var profile := _menu_button("◇  PERFIL", "Viajero")
	profile.name = "MainProfileButton"
	profile.custom_minimum_size = Vector2(0, 72)
	profile.pressed.connect(func(): _notice("Perfil está reservado para el progreso del viajero."))
	grid.add_child(profile)

	var achievements := _menu_button("◇  LOGROS", "Marcas")
	achievements.name = "MainAchievementsButton"
	achievements.custom_minimum_size = Vector2(0, 72)
	achievements.pressed.connect(func(): _notice("Logros está reservado; todavía no modifica tu progreso."))
	grid.add_child(achievements)

	menu_status = _label("", 12, INK, HORIZONTAL_ALIGNMENT_CENTER)
	menu_status.name = "MainStatusToast"
	menu_status.custom_minimum_size = Vector2(0, 26)
	menu_status.modulate.a = 0.0
	menu_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(menu_status)

	# El espacio flexible queda DESPUÉS de la navegación y ahora es menor en la
	# práctica: el santuario sube desde el fondo para enlazar raíces con el grid.
	var lower_scene_space := Control.new()
	lower_scene_space.name = "MainMenuLowerSceneSpace"
	lower_scene_space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(lower_scene_space)

func _start_canonical_battle() -> void:
	_expedition_active = false
	DisplayServer.screen_set_orientation(DisplayServer.SCREEN_PORTRAIT)
	battle_screen.start_battle("forest", deck_editor.deck_for_battle())
	_show(battle_screen)

func _start_visual_pilot_battle() -> void:
	_expedition_active = false
	DisplayServer.screen_set_orientation(DisplayServer.SCREEN_PORTRAIT)
	battle_screen.start_visual_pilot_battle()
	_show(battle_screen)

func _open_expedition() -> void:
	_expedition_active = false
	_refresh_expedition(expedition_session.load_notice)
	_show(campaign_screen)

func _refresh_expedition(notice: String = "") -> void:
	campaign_screen.show_state(expedition_session.snapshot(), expedition_session.routes(), expedition_session.reward_info(), notice)

func _begin_expedition_run(domain: String) -> void:
	var deck: Array[String] = deck_editor.deck_for_battle() if domain == "forest" else []
	var result: Dictionary = expedition_session.new_run(domain, deck)
	_refresh_expedition(str(result.get("message", "")))

func _choose_expedition_route(route_id: String) -> void:
	var result: Dictionary = expedition_session.begin_battle(route_id)
	if bool(result.get("ok", false)):
		_launch_expedition_battle()
	else:
		_refresh_expedition(str(result.get("message", "")))

func _resume_expedition_battle() -> void:
	var result: Dictionary = expedition_session.resume_pending_battle()
	if bool(result.get("ok", false)):
		_launch_expedition_battle()
	else:
		_refresh_expedition(str(result.get("message", "")))

func _launch_expedition_battle() -> void:
	var state: Dictionary = expedition_session.snapshot()
	if str(state.get("phase", "")) != ExpeditionSessionScript.PHASE_BATTLE:
		return
	DisplayServer.screen_set_orientation(DisplayServer.SCREEN_PORTRAIT)
	_expedition_active = true
	battle_screen.start_expedition_battle(str(state.get("domain", "forest")), expedition_session.battle_deck(), str(state.get("enemy_domain", "forest")))
	_show(battle_screen)

func _claim_expedition_reward(card_id: String) -> void:
	var result: Dictionary = expedition_session.claim_reward(card_id)
	_refresh_expedition(str(result.get("message", "")))

func _on_battle_exit() -> void:
	if not _expedition_active:
		_return_to_menu()
		return
	_expedition_active = false
	var state: Dictionary = battle_screen.current_snapshot()
	var result_name := str(state.get("result", "ongoing"))
	var message := "Encuentro pendiente. Puedes reiniciarlo desde el mapa."
	if ["victory", "defeat"].has(result_name):
		var result: Dictionary = expedition_session.finish_battle(result_name)
		message = str(result.get("message", ""))
	_refresh_expedition(message)
	_show(campaign_screen)

func _return_to_menu() -> void:
	DisplayServer.screen_set_orientation(DisplayServer.SCREEN_PORTRAIT)
	_show(menu_screen)

func _open_collection() -> void:
	collection_screen.open_collection()
	_show(collection_screen)

func _open_deckbuilder() -> void:
	deckbuilder_screen.open_editor()
	_show(deckbuilder_screen)

func _refresh_play_label() -> void:
	var active_name := deck_editor.active_name()
	find_child("MainPlayButton", true, false).text = "JUGAR\n%s" % (active_name if not active_name.is_empty() else "Entrar al Nexo")

func _notice(text_value: String) -> void:
	if menu_status == null:
		return
	if status_tween != null and status_tween.is_valid():
		status_tween.kill()
	menu_status.text = text_value
	menu_status.modulate.a = 1.0
	status_tween = create_tween()
	status_tween.tween_interval(2.6)
	status_tween.tween_property(menu_status, "modulate:a", 0.0, 0.45)

func _show(target: Control) -> void:
	menu_screen.visible = target == menu_screen
	campaign_screen.visible = target == campaign_screen
	battle_screen.visible = target == battle_screen
	collection_screen.visible = target == collection_screen
	deckbuilder_screen.visible = target == deckbuilder_screen

func _menu_button(title_text: String, subtitle_text: String, primary: bool = false) -> Button:
	var button := Button.new()
	button.text = "%s\n%s" % [title_text, subtitle_text]
	button.focus_mode = Control.FOCUS_NONE
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 20 if primary else 13)
	button.add_theme_color_override("font_color", Color("f2e2ad"))
	button.add_theme_color_override("font_hover_color", Color("fff0ba"))
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	var normal := Color(0.07, 0.25, 0.10, 0.96) if primary else Color(0.045, 0.035, 0.022, 0.68)
	var edge := Color("e0ad46") if primary else Color(0.42, 0.30, 0.14, 0.64)
	var radius := 14 if primary else 5
	button.add_theme_stylebox_override("normal", _panel_style(normal, edge, 4 if primary else 1, radius, 13 if primary else 8))
	button.add_theme_stylebox_override("hover", _panel_style(Color("24702d") if primary else WOOD_LIGHT, GOLD_BRIGHT, 4 if primary else 2, radius, 13 if primary else 8))
	button.add_theme_stylebox_override("pressed", _panel_style(Color("103f18") if primary else Color("34160e"), BLOOD if not primary else Color("f0c85f"), 4 if primary else 2, radius, 13 if primary else 8))
	return button

func _label(text_value: String, size_value: int, color: Color, align: HorizontalAlignment) -> Label:
	var label := Label.new()
	label.text = text_value
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size_value)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _panel_style(color: Color, border_color: Color, width: int, radius: int, padding: int = 12) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border_color
	style.border_width_left = width
	style.border_width_top = width
	style.border_width_right = width
	style.border_width_bottom = width
	style.corner_radius_top_left = radius
	style.corner_radius_top_right = radius
	style.corner_radius_bottom_left = radius
	style.corner_radius_bottom_right = radius
	style.content_margin_left = padding
	style.content_margin_right = padding
	style.content_margin_top = padding
	style.content_margin_bottom = padding
	style.shadow_color = Color(0, 0, 0, 0.36)
	style.shadow_size = 4
	style.shadow_offset = Vector2(0, 2)
	return style
