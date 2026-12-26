class_name ErrorText
extends RefCounted
## What to tell the player for each error code of the server, whether it came
## from the API or from the online world. The server's own messages are in
## English and only for the logs.

const NO_ANSWER := "Não foi possível falar com o servidor. Confira sua internet e tente de novo."
const GENERIC := "Não deu agora. Tente de novo em instantes."

const BY_CODE := {
	# Account and session
	"UNAUTHORIZED": "Entre de novo com sua conta para continuar.",
	"FORBIDDEN": "Essa conta não pode fazer isso agora.",
	"BANNED": "Essa conta foi banida do jogo.",
	"TOO_MANY_ACCOUNTS": "Esta internet já tem 2 contas. Entre com uma delas.",
	"ADDRESS_BANNED": "O acesso ao jogo por esta internet foi bloqueado.",
	"INVALID_CODE": "Código errado ou vencido. Peça outro e tente de novo.",
	"MAIL_NOT_CONFIGURED": "O envio de e-mail está fora do ar. Tente mais tarde.",
	"LIMIT_REACHED": "Você já tem o máximo de personagens nesta conta.",
	"REPLACED": "Seu personagem entrou no jogo em outro aparelho.",
	"SERVER_FULL": "O mundo está cheio agora. Tente de novo daqui a pouco.",
	"VALIDATION": "Confira os dados e tente de novo.",
	# Money
	"NOT_ENOUGH_GEMS": "Você não tem gemas suficientes.",
	"NOT_ENOUGH_GOLD": "Você não tem ouro suficiente.",
	"NOT_ENOUGH_IN_BANK": "Você não tem tanto ouro guardado no banco.",
	"NO_KEY": "Falta a chave desse baú. Ela cai dos chefes das fases.",
	"NO_SPINS_LEFT": "Você já usou os giros de hoje. Volte amanhã.",
	"WHEEL_NOT_FOUND": "Essa roleta não existe mais. Feche e abra de novo.",
	"DAILY_CLAIMED": "Você já pegou a recompensa de hoje.",
	"VIP_PLAN_NOT_FOUND": "Esse VIP não está mais à venda. Feche e abra de novo.",
	"VIP_PAID": "Esse VIP já foi pago.",
	# Bag, gear and merchants
	"BAG_FULL": "A bolsa está cheia.",
	"ITEM_NOT_IN_BAG": "Esse item não está mais na bolsa.",
	"ITEM_NOT_FOUND": "Esse item não existe mais.",
	"ITEM_LOCKED": "Esse item está travado. Destrave na mochila antes.",
	"CANNOT_WEAR": "Seu personagem não pode usar esse item.",
	"NOT_WEARABLE": "Esse item não pode ser equipado.",
	"NOT_USABLE": "Esse item não pode ser usado.",
	"NOTHING_WORN": "Nada equipado aqui.",
	"NOT_SOLD_HERE": "Este mercador não vende isso.",
	"NOT_BOUGHT": "Os mercadores não compram isso.",
	"INVALID_QUANTITY": "Essa quantidade não vale.",
	# Market
	"LISTING_GONE": "Essa oferta já saiu do mercado.",
	"OWN_LISTING": "Essa oferta é sua.",
	"TOO_MANY_LISTINGS": "Você já tem o máximo de ofertas. Retire uma antes de vender outra.",
	# Forge, enchantments and outfits
	"NOT_ENOUGH_DUST": "Falta pó. Desmanche itens na mochila para conseguir mais.",
	"NO_DUST": "Esse item não vira pó.",
	"MAX_TIER": "Esse item já está no nível máximo.",
	"MAX_RARITY": "Esse item já é lendário.",
	"TIER_TOO_LOW": "Leve o item ao nível máximo da forja antes de subir a raridade.",
	"NOT_FORGEABLE": "Só armas e armaduras podem ser forjadas.",
	"ITEM_NOT_WORN": "Vista o item antes de forjar.",
	"FORGE_CONFLICT": "O item mudou durante a forja. Tente de novo; o ouro e o pó voltaram.",
	"NO_ITEM_IN_SLOT": "Vista a arma ou a armadura que vai receber o encantamento.",
	"MISSING_MATERIALS": "Faltam materiais. Eles caem nas caçadas de cada fase.",
	"ENCHANTMENT_FULL": "Esse encantamento ainda está com todos os usos.",
	"ITEM_BROKEN": "Esse item está com 0 usos. Conserte na Ferreira Tália.",
	"NOTHING_TO_REPAIR": "Não há nada para consertar.",
	"NAME_TAKEN": "Esse nome de personagem já está em uso.",
	"EMAIL_TAKEN": "Esse e-mail já tem uma conta. Entre com ele ou use outro.",
	"CONFLICT": "Isso já existe. Escolha outro nome ou e-mail.",
	"OUTFIT_OWNED": "Esse traje já é seu.",
	"OUTFIT_NOT_OWNED": "Compre esse traje antes de vestir.",
	# Guilds
	"NO_GUILD": "Você ainda não está numa guilda.",
	"GUILD_NOT_FOUND": "Essa guilda não existe mais.",
	"GUILD_NAME_INVALID": "O nome precisa ter de 3 a 20 letras, números ou espaços.",
	"GUILD_NAME_TAKEN": "Já existe uma guilda com esse nome.",
	"GUILD_FULL": "Essa guilda está cheia.",
	"ALREADY_IN_GUILD": "Esse personagem já está numa guilda.",
	"NOT_GUILD_LEADER": "Só o líder da guilda pode fazer isso.",
	"MEMBER_NOT_FOUND": "Esse membro já saiu da guilda.",
	"REQUEST_EXISTS": "Você já pediu para entrar numa guilda. Cancele o pedido antes de pedir outra.",
	"REQUEST_NOT_FOUND": "Esse pedido não está mais aberto.",
	# Stages, tasks and training
	"LEVEL_TOO_LOW": "Seu nível ainda não basta para essa fase.",
	"STAGE_LOCKED": "Essa fase ainda não abriu.",
	"DANGER_LOCKED": "Vença antes o perigo anterior desta fase.",
	"DANGER_CLOSED": "Vença esta fase mais vezes para abrir o perigo.",
	"DANGER_INVALID": "Esse nível de perigo não existe.",
	"IN_STAGE": "Você já está numa fase.",
	"NOT_IN_STAGE": "Você não está numa fase.",
	"RUN_NOT_OPEN": "Essa partida já terminou no servidor.",
	"REVIVE_USED": "Você já reviveu nesta fase.",
	"TRAINING_ACTIVE": "Seu personagem está treinando ou caçando offline. Volte para a cidade antes.",
	"TRAINING_NOT_ACTIVE": "Seu personagem já voltou para a cidade.",
	"NOT_ENOUGH_STAMINA": "Falta stamina. Ela volta sozinha com o tempo: veja no alto da cidade quando chega o próximo ponto.",
	"STAMINA_POTION_USED": "Você já bebeu a poção de stamina de hoje. Amanhã pode outra.",
	"STAMINA_FULL": "Sua stamina já está cheia.",
	"BESTIARY_NOTHING": "Não há prêmio deste monstro para pegar agora.",
	"OFFLINE_HUNT_LEVEL": "Seu nível ainda não basta para caçar offline.",
	"MARKET_LEVEL": "Seu nível ainda não basta para usar o mercado.",
	"GUILD_LEVEL": "Seu nível ainda não basta para guildas.",
	"DUEL_LEVEL": "Seu nível ainda não basta para duelar.",
	"TASK_NOT_DONE": "Essa tarefa ainda não terminou.",
	"TASK_NOT_TODAY": "Essa tarefa não é de hoje.",
	"TASK_CLAIMED": "Você já recebeu por essa tarefa.",
	"FEEDBACK_LIMIT": "Você já mandou bastante coisa hoje. Obrigado! Amanhã pode mandar mais.",
	# Bans, for a GM
	"CHARACTER_NOT_FOUND": "Não existe personagem com esse nome.",
	"GM_NOT_BANNABLE": "Uma conta de GM não pode ser banida.",
	"ADDRESS_UNKNOWN": "O IP dessa conta ainda não é conhecido. Ela precisa entrar no jogo uma vez, ou bana só a conta.",
	"ADDRESS_IS_YOURS": "Essa conta joga pelo mesmo IP que você. Bana só a conta, ou você também ficaria de fora.",
	"BAN_NOT_FOUND": "Essa conta já não está banida.",
	# Town
	"ENTER_TOO_FAST": "Calma, espere um pouco para entrar na fase de novo.",
	"TOO_MANY_ATTEMPTS": "Muitas tentativas. Espere alguns minutos e tente de novo.",
	"CHAT_TOO_FAST": "Calma, espere um pouco para mandar mais mensagens.",
	"RAID_PORTAL_CLOSED": "O portal da invasão já fechou.",
	"RAID_PORTAL_FAR": "Chegue mais perto do portal da invasão.",
	"RAID_NOT_FREE": "Termine o que está fazendo antes de entrar no portal.",
	"DUEL_EXPIRED": "Esse convite de duelo não está mais aberto.",
	"DUEL_NOT_FREE": "Você só pode duelar na cidade, fora do portal e de outra luta.",
	"DUEL_SELF": "Você não pode duelar consigo mesmo.",
	"DUEL_LEVEL_RANGE": "O duelo vale só entre personagens da mesma faixa de nível.",
	"DUEL_DAILY_LIMIT": "Seus duelos de hoje acabaram.",
	"DUEL_OPPONENT_LIMIT": "Os duelos de hoje do outro personagem acabaram.",
	"DUEL_PAIR_LIMIT": "Vocês já duelaram o bastante hoje.",
	"DUELS_CLOSED": "Os duelos estão fechados agora.",
}

const BY_STATUS := {
	0: NO_ANSWER,
	401: BY_CODE.UNAUTHORIZED,
	429: "Muitas tentativas. Espere alguns minutos e tente de novo.",
}


static func of(code: String, status: int = -1) -> String:
	return str(BY_CODE.get(code, BY_STATUS.get(status, GENERIC)))
