class_name TownWindows
extends RefCounted
## Every window of the town, one of each. To add one: create
## world/town/<name>_window/<name>_window.gd extending TownWindow, then a line
## here and one in _init().

var npc: NpcWindow
var bank: BankWindow
var bans: BansWindow
var bestiary: BestiaryWindow
var chat: ChatWindow
var chests: ChestsWindow
var duel_invites: DuelInvites
var duels: DuelsWindow
var enchantments: EnchantmentsWindow
var forge: ForgeWindow
var friend_chat: FriendChatWindow
var friends: FriendsWindow
var gem_exchange: GemExchangeWindow
var gem_shop: GemShopWindow
var guild: GuildWindow
var items: ItemCatalogWindow
var market: MarketWindow
var menu: MenuWindow
var outfits: OutfitsWindow
var portal: PortalWindow
var quests: QuestsWindow
var ranking: RankingWindow
var repair: RepairWindow
var roulette: RouletteWindow
var skills: SkillsWindow
var stage_info: StageInfoWindow
var updates: UpdatesWindow
var vip: VipWindow


func _init(hub: HubWorld) -> void:
	npc = NpcWindow.new(hub)
	bank = BankWindow.new(hub)
	bans = BansWindow.new(hub)
	bestiary = BestiaryWindow.new(hub)
	chat = ChatWindow.new(hub)
	chests = ChestsWindow.new(hub)
	duel_invites = DuelInvites.new(hub)
	duels = DuelsWindow.new(hub)
	enchantments = EnchantmentsWindow.new(hub)
	forge = ForgeWindow.new(hub)
	friend_chat = FriendChatWindow.new(hub)
	friends = FriendsWindow.new(hub)
	gem_exchange = GemExchangeWindow.new(hub)
	gem_shop = GemShopWindow.new(hub)
	guild = GuildWindow.new(hub)
	items = ItemCatalogWindow.new(hub)
	market = MarketWindow.new(hub)
	menu = MenuWindow.new(hub)
	outfits = OutfitsWindow.new(hub)
	portal = PortalWindow.new(hub)
	quests = QuestsWindow.new(hub)
	ranking = RankingWindow.new(hub)
	repair = RepairWindow.new(hub)
	roulette = RouletteWindow.new(hub)
	skills = SkillsWindow.new(hub)
	stage_info = StageInfoWindow.new(hub)
	updates = UpdatesWindow.new(hub)
	vip = VipWindow.new(hub)
