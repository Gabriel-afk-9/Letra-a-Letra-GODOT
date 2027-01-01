extends Label

func show_error(message: String) -> void:
	self.text = message
	self.modulate.a = 0.0
	
	var tween = create_tween()
	tween.tween_property(self, "modulate:a", 1.0, 0.3).set_trans(Tween.TRANS_SINE)
	# 12s visível: mensagem de erro de login (ex.: token rejeitado) precisa
	# ser lida depois que a folha de contas fecha e o foco volta à tela —
	# 3s sumia antes de o usuário notar que algo falhou.
	tween.tween_interval(12.0)

	tween.tween_property(self, "modulate:a", 0.0, 0.5).set_trans(Tween.TRANS_SINE)
	
	tween.tween_callback(func(): self.text = "")
