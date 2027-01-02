extends RefCounted
## Falas da fase 9. Para mudar, edite so os textos entre aspas.
## Cada linha e [quem fala, texto]. Quem fala: "jack", "mastim", "shih" ou "galinha".
## "inicio" toca no comeco da fase. Para outra conversa, crie outro nome aqui e
## arraste scenes/pecas/gatilho_dialogo.tscn para a fase com o mesmo nome em "Conversa".
## Uma conversa vazia, [], simplesmente nao toca.

const FALAS := {
	"inicio": [
		["galinha", "Có! Este quintal eu conheço! A minha dona mora por aqui... ou morava."],
		["jack", "Olha quanto brinquedo! Só uma bolinha, vai, rapidinho!"],
		["mastim", "Foco, pequeno. Vamos entrar na casa e procurar pistas."],
		["shih", "Sinto cheiro de memórias lá dentro. Vamos!"],
	],
}
