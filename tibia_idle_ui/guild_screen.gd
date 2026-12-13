class_name GuildScreen
extends OverlayPanel
## Clã: se o jogador não tem guilda, pode criar ou entrar em uma.
## Se já tem, vê os membros e pode sair (com confirmação).


func _build_content() -> void:
	title_label.text = "Clã"
	make_list(0.0)
	refresh()


func refresh() -> void:
	clear_list()
	var my_guild: String = GameState.current()["guild"]

	if my_guild != "":
		var g: Dictionary = GameState.guilds[my_guild]
		add_header("Guilda: " + my_guild)
		add_text("Líder: %s" % g["leader"])
		add_header("Membros (%d)" % g["members"].size())
		for m in g["members"]:
			add_text("• " + m)
		var leave_row := add_row()
		row_button(leave_row, "Sair", _on_leave)
		return

	add_header("Criar guilda")
	var create_row := add_row()
	var edit := LineEdit.new()
	edit.placeholder_text = "Nome da guilda"
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.add_theme_font_size_override("font_size", 36)
	create_row.add_child(edit)
	row_button(create_row, "Criar", _on_create.bind(edit))

	add_header("Guildas")
	if GameState.guilds.is_empty():
		add_text("Nenhuma guilda ainda.")
	for gname in GameState.guilds.keys():
		var gg: Dictionary = GameState.guilds[gname]
		var row := add_row()
		row_label(row, "%s  (%d membros)" % [gname, gg["members"].size()])
		row_button(row, "Entrar", _on_join.bind(gname))


func _on_create(edit: LineEdit) -> void:
	report(GameState.create_guild(edit.text), "Guilda criada!")
	refresh()


func _on_join(gname: String) -> void:
	report(GameState.join_guild(gname), "Você entrou na guilda.")
	refresh()


func _on_leave() -> void:
	ask("Sair da guilda? Se você for o líder, a liderança passa a outro membro.", _do_leave)


func _do_leave() -> void:
	report(GameState.leave_guild(), "Você saiu da guilda.")
	refresh()
