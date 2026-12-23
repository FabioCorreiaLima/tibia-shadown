#!/usr/bin/env python3
"""Writes the spells, phases and BossData resources for the wild-stage bosses.

Run from the repository root:  python3 tools/sprites/build_wild_boss_data.py
"""
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from build_boss_data import boss, phase, spell  # noqa: E402

# Abyssal Behemoth — lich inferno
a = spell("abyssal_claw", "Garra Abissal", "TARGET", "PHYSICAL", 16, 1.6, 0.3, 58)
b = spell("hell_ember", "Brasa Infernal", "PROJECTILE", "FIRE", 14, 1.8, 1.2, 14, 340)
c = spell("blood_burst", "Explosão de Sangue", "AREA", "DEATH", 24, 5.5, 0.7, 140)
d = spell("abyss_roar", "Rugido do Abismo", "WAVE", "FIRE", 22, 8.0, 1.0, 230)
ph = [phase("abyssal_behemoth", 1, "Devorador de Almas", 1.0, 1.0, 1.0, [a, b]),
      phase("abyssal_behemoth", 2, "Sangue fervente", 0.6, 1.2, 1.2, [a, b, c]),
      phase("abyssal_behemoth", 3, "Fúria do abismo", 0.3, 1.45, 1.35, [a, b, c, d])]
boss("abyssal_behemoth", "Behemoth Abissal", "Devorador de Almas do Inferno de Lich",
     "O lich abriu o chão do salão para buscar mais fogo e acordou o que dormia embaixo. As placas dele racham em brasa quando se irrita, e o sangue que espirra delas queima.",
     "lich_inferno", 2800.0, 34.0, 5.0, 200.0, 1.3, 1800.0, [], 1.0, ph)

# Dune Scarab — dune oasis
a = spell("horn_charge", "Chifrada", "TARGET", "PHYSICAL", 20, 1.6, 0.3, 44)
b = spell("sand_spray", "Jato de Areia", "PROJECTILE", "EARTH", 14, 1.9, 1.2, 14, 340)
c = spell("dune_quake", "Tremor das Dunas", "AREA", "EARTH", 26, 5.5, 0.5, 120)
ph = [phase("dune_scarab", 1, "Senhor do Oásis", 1.0, 1.0, 1.0, [a]),
      phase("dune_scarab", 2, "Casco aberto", 0.6, 1.2, 1.25, [a, b]),
      phase("dune_scarab", 3, "Tempestade de areia", 0.3, 1.45, 1.35, [a, b, c])]
boss("dune_scarab", "Escaravelho das Dunas", "Senhor do Oásis das Dunas",
     "Um besouro do tamanho de uma carroça que dorme enterrado perto da água. Abre o casco para investir com o chifre e levanta areia quando se irrita.",
     "oasis_das_dunas", 2400.0, 34.0, 8.0, 190.0, 1.3, 1500.0, [], 1.2, ph)

# Armored Crab — sunken port
a = spell("claw_crush", "Pinça Esmagadora", "TARGET", "PHYSICAL", 40, 1.5, 0.3, 48)
b = spell("bubble_volley", "Rajada de Bolhas", "PROJECTILE", "ICE", 26, 1.6, 1.3, 14, 320)
c = spell("tide_slam", "Golpe da Maré", "WAVE", "ICE", 42, 7.0, 1.0, 240)
d = spell("barnacle_shell", "Casca de Cracas", "BUFF", "PHYSICAL", 0, 13.0, 4.0, 48, 300, 0, 16)
ph = [phase("armored_crab", 1, "Terror do Cais", 1.0, 1.0, 1.0, [a]),
      phase("armored_crab", 2, "Casca fechada", 0.6, 1.2, 1.1, [a, b, d]),
      phase("armored_crab", 3, "Maré alta", 0.3, 1.6, 1.3, [a, b, c, d])]
boss("armored_crab", "Caranguejo Couraçado", "Terror do Porto Naufragado",
     "Cresceu comendo o que os navios afundados deixaram. A casca coberta de cracas aguenta quase tudo, e a pinça grande parte madeira ao meio.",
     "porto_naufragado", 5200.0, 28.0, 14.0, 180.0, 1.3, 3700.0, ["ICE"], 1.3, ph)

# Magma Smith — volcanic forge
a = spell("forge_hammer", "Martelo da Forja", "TARGET", "FIRE", 56, 1.6, 0.3, 50)
b = spell("ember_shower", "Chuva de Brasas", "PROJECTILE", "FIRE", 34, 1.3, 1.2, 14, 360)
c = spell("molten_ring", "Anel de Magma", "AREA", "FIRE", 62, 5.0, 0.6, 160)
d = spell("slag_wave", "Onda de Escória", "WAVE", "FIRE", 58, 7.5, 1.1, 270)
e = spell("quench", "Têmpera", "BUFF", "FIRE", 0, 14.0, 4.0, 48, 300, 0, 14)
ph = [phase("magma_smith", 1, "Mestre da Forja Vulcânica", 1.0, 1.0, 1.0, [a, b]),
      phase("magma_smith", 2, "Fornalha acesa", 0.6, 1.3, 1.15, [a, b, c, e]),
      phase("magma_smith", 3, "Metal derretido", 0.3, 1.75, 1.35, [a, b, c, d, e])]
boss("magma_smith", "Ferreiro de Magma", "Mestre da Forja Vulcânica",
     "Um ferreiro feito de pedra esfriada, com fogo correndo pelas rachaduras. O fogo não o machuca, e cada martelada solta brasas pela forja.",
     "forja_vulcanica", 6400.0, 26.0, 12.0, 200.0, 1.2, 5600.0, ["FIRE"], 1.3, ph)

# Forest Elder (id spore_queen) — mushroom grove
a = spell("spore_bolt", "Esporo Venenoso", "PROJECTILE", "EARTH", 40, 1.1, 1.3, 14, 360)
b = spell("spore_cloud", "Nuvem de Esporos", "AREA", "EARTH", 60, 4.5, 0.7, 170)
c = spell("mycelium_wave", "Onda de Micélio", "WAVE", "EARTH", 64, 7.0, 1.1, 280)
d = spell("regrow_cap", "Seiva Renovada", "BUFF", "EARTH", 0, 15.0, 0.5, 48, 300, 480)
ph = [phase("spore_queen", 1, "Guardião do Bosque", 1.0, 1.0, 1.0, [a]),
      phase("spore_queen", 2, "Esporos no ar", 0.6, 1.3, 1.15, [a, b, d]),
      phase("spore_queen", 3, "Floração", 0.3, 1.8, 1.4, [a, b, c, d])]
boss("spore_queen", "Ancião do Bosque", "Guardião do Bosque dos Cogumelos",
     "Os cogumelos cresceram em volta dele enquanto dormia, e agora ele cuida de cada um. Solta esporos que envenenam e fecha as próprias feridas com seiva.",
     "bosque_dos_cogumelos", 9400.0, 30.0, 10.0, 270.0, 1.0, 6900.0, ["EARTH"], 1.3, ph)

# Storm Lord (id storm_griffin) — sky citadel
a = spell("talon_dive", "Lanças de Raio", "TARGET", "PHYSICAL", 66, 1.4, 0.3, 50)
b = spell("lightning_feather", "Orbe de Raio", "PROJECTILE", "ENERGY", 46, 1.0, 1.1, 14, 440)
c = spell("thunder_clap", "Trovão", "AREA", "ENERGY", 70, 4.5, 0.6, 170)
d = spell("gale_wave", "Rajada do Vendaval", "WAVE", "ENERGY", 72, 7.0, 1.0, 300)
e = spell("storm_wings", "Manto da Tempestade", "BUFF", "ENERGY", 0, 14.0, 4.0, 48, 300, 0, 14)
ph = [phase("storm_griffin", 1, "Guardião da Cidadela Celeste", 1.0, 1.0, 1.0, [a, b]),
      phase("storm_griffin", 2, "Nuvens carregadas", 0.6, 1.3, 1.25, [a, b, c, e]),
      phase("storm_griffin", 3, "Olho da tempestade", 0.3, 1.85, 1.45, [a, b, c, d, e])]
boss("storm_griffin", "Senhor da Tempestade", "Guardião da Cidadela Celeste",
     "Quatro braços, nenhum pé no chão. Nasceu da primeira nuvem que bateu na cidadela, e os raios não o ferem porque são parte dele.",
     "cidadela_celeste", 10400.0, 44.0, 11.0, 280.0, 0.9, 8300.0, ["ENERGY"], 1.3, ph)

# Ore Golem — abandoned mine
a = spell("pickaxe_strike", "Golpe de Picareta", "TARGET", "PHYSICAL", 72, 1.5, 0.3, 52)
b = spell("ore_shards", "Lascas de Minério", "PROJECTILE", "EARTH", 50, 1.2, 1.2, 14, 360)
c = spell("cave_in", "Desabamento", "AREA", "EARTH", 80, 5.0, 0.7, 180)
d = spell("gold_crust", "Crosta de Ouro", "BUFF", "EARTH", 0, 14.0, 4.0, 48, 300, 0, 18)
ph = [phase("ore_golem", 1, "Guardião da Mina", 1.0, 1.0, 1.0, [a, b]),
      phase("ore_golem", 2, "Lanterna acesa", 0.6, 1.3, 1.1, [a, b, d]),
      phase("ore_golem", 3, "Galeria desabando", 0.3, 1.8, 1.3, [a, b, c, d])]
boss("ore_golem", "Golem de Minério", "Guardião da Mina Abandonada",
     "Os mineiros foram embora, mas a mina continuou de pé. As pedras com veios de ouro se juntaram em volta de uma lanterna esquecida e passaram a vigiar as galerias.",
     "mina_abandonada", 11400.0, 24.0, 16.0, 200.0, 1.2, 9600.0, ["EARTH"], 1.35, ph)

# Crystal Spider — crystal cave
a = spell("crystal_bite", "Picada de Cristal", "TARGET", "PHYSICAL", 70, 1.3, 0.3, 48)
b = spell("prism_shard", "Estilhaço Prismático", "PROJECTILE", "ENERGY", 54, 1.0, 1.2, 14, 420)
c = spell("resonance", "Ressonância", "AREA", "ENERGY", 84, 4.5, 0.6, 170)
d = spell("crystal_web", "Teia Cristalina", "WAVE", "ICE", 78, 7.0, 1.1, 280)
e = spell("refraction", "Refração", "BUFF", "ENERGY", 0, 15.0, 4.0, 48, 300, 0, 14)
ph = [phase("crystal_spider", 1, "Senhora da Caverna", 1.0, 1.0, 1.0, [a, b]),
      phase("crystal_spider", 2, "Cristais vibrando", 0.6, 1.3, 1.25, [a, b, c, e]),
      phase("crystal_spider", 3, "Teia de luz", 0.3, 1.85, 1.4, [a, b, c, d, e])]
boss("crystal_spider", "Aranha de Cristal", "Senhora da Caverna de Cristal",
     "Os cristais cresceram nas costas dela durante séculos de sono. Quando acorda, eles vibram e soltam estilhaços de luz por toda a caverna.",
     "caverna_de_cristal", 12500.0, 40.0, 13.0, 260.0, 1.0, 11000.0, ["ENERGY"], 1.3, ph)

# Titan of Fire and Ice (id ash_phoenix) — ash fields
a = spell("ember_talon", "Punho em Brasa", "TARGET", "FIRE", 78, 1.3, 0.3, 50)
b = spell("cinder_feather", "Lança de Gelo", "PROJECTILE", "ICE", 58, 0.9, 1.1, 14, 440)
c = spell("ash_storm", "Tempestade de Cinzas", "AREA", "FIRE", 90, 4.5, 0.7, 180)
d = spell("rebirth_flame", "Chama do Renascer", "BUFF", "FIRE", 0, 18.0, 0.5, 48, 300, 900)
e = spell("firewall_wave", "Muralha de Fogo", "WAVE", "FIRE", 86, 7.0, 1.1, 300)
ph = [phase("ash_phoenix", 1, "Duas metades", 1.0, 1.0, 1.0, [a, b]),
      phase("ash_phoenix", 2, "Brasas acesas", 0.6, 1.35, 1.25, [a, b, c, d]),
      phase("ash_phoenix", 3, "Fogo e gelo soltos", 0.3, 1.9, 1.45, [a, b, c, d, e])]
boss("ash_phoenix", "Titã de Fogo e Gelo", "Senhor do Campo de Cinzas",
     "Metade dele queimou o campo e a outra metade tentou apagar. As duas ainda discutem de quem é a culpa, e o fogo sempre volta a acender e cura as feridas.",
     "campo_de_cinzas", 13800.0, 46.0, 12.0, 280.0, 0.9, 12800.0, ["FIRE"], 1.35, ph)

# Crimson Archmage — forest of ruins
a = spell("crimson_bolt", "Chama Rubra", "PROJECTILE", "FIRE", 26, 1.4, 1.2, 14, 340)
b = spell("blood_pyre", "Pira de Sangue", "AREA", "FIRE", 36, 5.5, 0.5, 130)
c = spell("ruin_wave", "Onda das Ruínas", "WAVE", "DEATH", 34, 7.5, 1.0, 230)
ph = [phase("crimson_archmage", 1, "Senhor do Bosque das Ruínas", 1.0, 1.0, 1.0, [a]),
      phase("crimson_archmage", 2, "Cajado em chamas", 0.6, 1.2, 1.15, [a, b]),
      phase("crimson_archmage", 3, "Ira rubra", 0.3, 1.5, 1.3, [a, b, c])]
boss("crimson_archmage", "Arquimago Rubro", "Senhor do Bosque das Ruínas",
     "Achou um livro proibido debaixo das ruínas e nunca mais saiu do bosque. O fogo vermelho do cajado não se apaga, e quem chega perto vira lenha para ele.",
     "bosque_das_ruinas", 3400.0, 34.0, 7.0, 230.0, 1.2, 2300.0, [], 1.9, ph)

# Temple Prophet — ruined temple
a = spell("zeal_bolt", "Centelha do Zelo", "PROJECTILE", "HOLY", 42, 1.2, 1.2, 14, 360)
b = spell("sacrifice", "Sacrifício", "AREA", "DEATH", 62, 5.0, 0.6, 160)
c = spell("chant_of_ruin", "Cântico da Ruína", "WAVE", "HOLY", 60, 7.0, 1.1, 270)
d = spell("gargoyle_blessing", "Bênção da Gárgula", "BUFF", "HOLY", 0, 14.0, 4.0, 48, 300, 0, 14)
ph = [phase("temple_prophet", 1, "Voz do Templo em Ruínas", 1.0, 1.0, 1.0, [a]),
      phase("temple_prophet", 2, "O culto responde", 0.6, 1.3, 1.15, [a, b, d]),
      phase("temple_prophet", 3, "Última oração", 0.3, 1.75, 1.35, [a, b, c, d])]
boss("temple_prophet", "Profeta do Templo", "Voz do Templo em Ruínas",
     "Ouviu a gárgula de pedra falar e juntou um culto em volta dela. Enquanto o fogo do altar arde, ele acredita que não pode morrer.",
     "templo_em_ruinas", 9900.0, 34.0, 10.0, 260.0, 1.0, 7600.0, ["HOLY"], 2.4, ph)

# Vampire Lord — land of the dead
a = spell("blood_scythe", "Foice de Sangue", "TARGET", "PHYSICAL", 84, 1.3, 0.3, 52)
b = spell("blood_orb", "Orbe de Sangue", "PROJECTILE", "DEATH", 62, 0.9, 1.1, 14, 420)
c = spell("night_burst", "Explosão da Noite", "AREA", "DEATH", 94, 4.5, 0.7, 180)
d = spell("blood_feast", "Banquete de Sangue", "BUFF", "DEATH", 0, 18.0, 0.5, 48, 300, 1000)
e = spell("bat_wave", "Revoada", "WAVE", "DEATH", 90, 7.0, 1.1, 300)
ph = [phase("vampire_lord", 1, "Senhor da Terra dos Mortos", 1.0, 1.0, 1.0, [a, b]),
      phase("vampire_lord", 2, "Sede de sangue", 0.6, 1.35, 1.25, [a, b, c, d]),
      phase("vampire_lord", 3, "Noite sem fim", 0.3, 1.9, 1.45, [a, b, c, d, e])]
boss("vampire_lord", "Lorde Vampiro", "Senhor da Terra dos Mortos",
     "Quando o rei gigante caiu, ele tomou o trono de ossos. Bebe o sangue de quem invade o vale e fecha as próprias feridas com ele.",
     "terra_dos_mortos", 15100.0, 46.0, 13.0, 270.0, 0.9, 14800.0, ["DEATH"], 2.1, ph)

# Flesh Warlock — cursed land
a = spell("void_flame", "Chama do Vazio", "PROJECTILE", "DEATH", 68, 0.9, 1.1, 14, 440)
b = spell("spectre_strike", "Golpe do Espectro", "TARGET", "DEATH", 96, 1.6, 0.3, 90)
c = spell("flesh_bloom", "Florada de Carne", "AREA", "EARTH", 104, 4.5, 0.7, 190)
d = spell("void_shell", "Casca do Vazio", "BUFF", "DEATH", 0, 15.0, 4.0, 48, 300, 0, 18)
e = spell("curse_wave", "Onda da Maldição", "WAVE", "ENERGY", 100, 7.0, 1.1, 310)
ph = [phase("flesh_warlock", 1, "Criador da Terra Amaldiçoada", 1.0, 1.0, 1.0, [a, b]),
      phase("flesh_warlock", 2, "A terra acorda", 0.6, 1.35, 1.2, [a, b, c, d]),
      phase("flesh_warlock", 3, "O olho se abre", 0.3, 1.95, 1.4, [a, b, c, d, e])]
boss("flesh_warlock", "Feiticeiro da Carne", "Criador da Terra Amaldiçoada",
     "Plantou carne no lugar de sementes e a terra respondeu. O espectro preso no cajado dele come tudo o que o olho gigante enxerga.",
     "terra_amaldicoada", 17900.0, 40.0, 14.0, 290.0, 0.9, 19000.0, ["DEATH"], 1.3, ph)

# Dwarf King — dwarf fortress
a = spell("kings_hammer", "Martelo do Rei", "TARGET", "FIRE", 90, 1.4, 0.3, 56)
b = spell("burning_rune", "Runa em Brasa", "PROJECTILE", "FIRE", 65, 0.9, 1.1, 14, 420)
c = spell("anvil_strike", "Golpe na Bigorna", "AREA", "PHYSICAL", 99, 4.5, 0.7, 185)
d = spell("rune_armour", "Armadura de Runas", "BUFF", "PHYSICAL", 0, 15.0, 4.0, 48, 300, 0, 18)
e = spell("river_of_lava", "Rio de Lava", "WAVE", "FIRE", 95, 7.0, 1.1, 305)
ph = [phase("dwarf_king", 1, "Rei da Fortaleza", 1.0, 1.0, 1.0, [a, b]),
      phase("dwarf_king", 2, "As runas acendem", 0.6, 1.35, 1.15, [a, b, c, d]),
      phase("dwarf_king", 3, "A montanha treme", 0.3, 1.9, 1.35, [a, b, c, d, e])]
boss("dwarf_king", "Rei Durgan", "Senhor da Fortaleza dos Anões",
     "Mandou fundir todo o ouro do tesouro para fazer a própria armadura. Desde então ninguém entra no salão sem que ele pense que é ladrão.",
     "fortaleza_dos_anoes", 16500.0, 34.0, 15.0, 240.0, 1.0, 16800.0, ["FIRE"], 1.2, ph)

# Orc Chief — orc camp
a = spell("war_axe", "Machado de Guerra", "TARGET", "PHYSICAL", 34, 1.5, 0.3, 50)
b = spell("flying_axe", "Machado Voador", "PROJECTILE", "PHYSICAL", 23, 1.7, 1.2, 14, 330)
c = spell("ground_stomp", "Pisada do Chefe", "AREA", "EARTH", 40, 5.5, 0.6, 140)
d = spell("war_cry", "Grito de Guerra", "BUFF", "PHYSICAL", 0, 14.0, 4.0, 48, 300, 0, 10)
e = spell("horde_charge", "Investida da Horda", "WAVE", "PHYSICAL", 40, 7.5, 1.0, 240)
ph = [phase("orc_chief", 1, "Chefe da Horda", 1.0, 1.0, 1.0, [a, b]),
      phase("orc_chief", 2, "Tambores de guerra", 0.6, 1.25, 1.15, [a, b, c, d]),
      phase("orc_chief", 3, "Fúria vermelha", 0.3, 1.6, 1.35, [a, b, c, d, e])]
boss("orc_chief", "Chefe Urzok", "Senhor do Acampamento Orc",
     "Ganhou o trono no grito e nunca mais baixou a voz. Pinta a armadura de vermelho a cada batalha para ninguém saber qual sangue é dele.",
     "acampamento_orc", 5200.0, 36.0, 9.0, 200.0, 1.2, 3600.0, [], 1.2, ph)

print("wild boss data written")

# Drowned King — sunken temple
a = spell("royal_trident", "Tridente Real", "TARGET", "PHYSICAL", 90, 1.5, 0.3, 64)
b = spell("cold_current", "Corrente Gelada", "PROJECTILE", "ICE", 58, 0.9, 1.1, 14, 440)
c = spell("whirlpool", "Redemoinho", "AREA", "ICE", 88, 4.5, 0.7, 190)
d = spell("crown_of_coral", "Coroa de Coral", "BUFF", "ICE", 0, 15.0, 4.0, 48, 300, 0, 18)
e = spell("drowned_tide", "Maré dos Afogados", "WAVE", "ICE", 86, 7.0, 1.1, 310)
ph = [phase("drowned_king", 1, "Rei do Templo Submerso", 1.0, 1.0, 1.0, [a, b]),
      phase("drowned_king", 2, "A água sobe", 0.6, 1.35, 1.2, [a, b, c, d]),
      phase("drowned_king", 3, "Sem fôlego", 0.3, 1.95, 1.4, [a, b, c, d, e])]
boss("drowned_king", "Rei Afogado", "Rei do Templo Submerso",
     "Mandou o mar recuar e o mar não obedeceu. Continua no trono, esperando as águas pedirem desculpa.",
     "templo_submerso", 19400.0, 38.0, 15.0, 260.0, 1.0, 21200.0, ["ICE"], 1.3, ph)
