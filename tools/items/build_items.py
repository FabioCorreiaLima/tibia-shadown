#!/usr/bin/env python3
"""Builds the item list (data/items/items.json) and every item icon.

Classic MMORPG style progression: equipment by slot and vocation, in tiers
by level, with original names and art.  To add an item, add a row below and
run:

    python3 tools/items/build_items.py

Row: id, name, type, rarity, level, vocations, stats, price, icon recipe, desc.
  type: sword axe club distance ammo wand rod shield spellbook head body legs
        boots amulet ring backpack consumable tool
  vocations: "" (all) or letters K P S D
  stats: dict with attack, defense, armor, range, damage, element, bonus,
         effect, stack, hands
"""
import json
import os
import sys

HERE = os.path.dirname(__file__)
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools", "ui_art"))
import generate_item_icons as art  # noqa: E402

P = art.PALETTES
VOC = {"K": "knight", "P": "paladin", "S": "sorcerer", "D": "druid"}
SLOT = {
    "sword": "weapon", "axe": "weapon", "club": "weapon", "distance": "weapon",
    "wand": "weapon", "rod": "weapon", "ammo": "ammo", "shield": "shield",
    "spellbook": "shield", "head": "head", "body": "body", "legs": "legs",
    "boots": "boots", "amulet": "amulet", "ring": "ring", "backpack": "backpack",
    "consumable": "", "tool": "",
}

R = "common"; U = "uncommon"; RA = "rare"; E = "epic"; L = "legendary"

ITEMS = [
    # ---------------------------------------------------------- swords (K)
    ("sword_rusty", "Lâmina Enferrujada", "sword", R, 1, "K", {"attack": 7, "defense": 5}, 25, lambda: art.sword(P["iron"], P["iron"], P["leather"]), "Já viu dias melhores, mas ainda corta."),
    ("sword_short", "Espada Curta", "sword", R, 1, "KP", {"attack": 10, "defense": 8}, 60, lambda: art.sword(P["iron"], P["bronze"], P["leather"]), "Lâmina simples de ferro, boa para quem está começando."),
    ("sword_steel", "Espada de Aço", "sword", U, 8, "K", {"attack": 16, "defense": 12}, 420, lambda: art.sword(P["steel"], P["gold"], P["leather"]), "Forjada nas oficinas da cidade, equilibrada e resistente."),
    ("sword_crimson", "Sabre Rubro", "sword", U, 20, "K", {"attack": 24, "defense": 16}, 1500, lambda: art.sword(P["cloth_red"], P["gold"], P["black"]), "Curvo e rápido, pintado com o sangue de batalhas antigas."),
    ("sword_dusk", "Espada do Crepúsculo", "sword", RA, 35, "K", {"attack": 32, "defense": 20, "bonus": "+1 espada"}, 4200, lambda: art.sword(P["purple"], P["silver"], P["black"], True), "Brilha fraco quando o sol se põe."),
    ("sword_fire", "Lâmina Flamejante", "sword", E, 45, "K", {"attack": 38, "defense": 22, "element": "Fogo +8"}, 9000, lambda: art.sword(P["red"], P["gold"], P["leather"], True), "O metal nunca esfria. Queima quem estiver no caminho."),
    ("sword_runic", "Montante Rúnico", "sword", E, 60, "K", {"attack": 44, "defense": 26, "hands": 2}, 16000, lambda: art.sword(P["teal"], P["steel"], P["black"], True), "Runas antigas correm pela lâmina de duas mãos."),
    ("sword_celestial", "Espada Celestial", "sword", L, 80, "K", {"attack": 50, "defense": 32, "bonus": "+3 espada"}, 40000, lambda: art.sword(P["silver"], P["gold"], P["blue"], True), "Dizem que caiu do céu numa noite sem lua."),
    # ---------------------------------------------------------- axes (K)
    ("axe_hatchet", "Machadinha", "axe", R, 1, "K", {"attack": 9, "defense": 5}, 40, lambda: art.axe(), "Corta lenha e, às vezes, goblins."),
    ("axe", "Machado de Batalha", "axe", U, 12, "K", {"attack": 20, "defense": 10}, 640, lambda: art.big_axe(P["steel"], P["wood"]), "Pesado, mas abre caminho entre escudos."),
    ("axe_executioner", "Machado do Carrasco", "axe", RA, 25, "K", {"attack": 28, "defense": 12, "hands": 2}, 2400, lambda: art.big_axe(P["black"], P["black"]), "Ninguém gosta de ver esse machado de perto."),
    ("axe_frost", "Machado Glacial", "axe", RA, 40, "K", {"attack": 34, "defense": 16, "element": "Gelo +6"}, 6200, lambda: art.big_axe(P["ice"], P["iron"]), "Deixa uma trilha de gelo a cada golpe."),
    ("axe_dwarven", "Ceifador Anão", "axe", L, 70, "K", {"attack": 47, "defense": 24, "bonus": "+3 machado"}, 32000, lambda: art.big_axe(P["gold"], P["bronze"]), "Obra-prima das forjas sob a montanha."),
    # ---------------------------------------------------------- clubs (K)
    ("club_wood", "Clava de Madeira", "club", R, 1, "K", {"attack": 8, "defense": 6}, 30, lambda: art.club(P["wood"], P["wood"]), "Um galho grosso e muita vontade."),
    ("mace", "Maça Cravejada", "club", U, 15, "K", {"attack": 22, "defense": 14}, 1100, lambda: art.mace(), "Cravos de aço que amassam qualquer armadura."),
    ("hammer_war", "Martelo de Guerra", "club", RA, 30, "K", {"attack": 30, "defense": 18, "hands": 2}, 3600, lambda: art.hammer(P["steel"], P["wood"]), "Faz tremer o chão a cada golpe."),
    ("hammer_thunder", "Martelo Trovejante", "club", E, 50, "K", {"attack": 40, "defense": 22, "element": "Energia +8"}, 12000, lambda: art.hammer(P["blue"], P["black"]), "Faíscas saltam da cabeça do martelo."),
    ("club_titan", "Clava do Titã", "club", L, 75, "K", {"attack": 48, "defense": 28, "bonus": "+3 clava"}, 36000, lambda: art.club(P["gold"], P["black"]), "Só os mais fortes conseguem erguê-la."),
    # ---------------------------------------------------------- distance (P)
    ("spear", "Lança", "distance", R, 1, "P", {"attack": 12, "range": 4}, 20, lambda: art.spear(P["iron"], P["wood"]), "Pode ser arremessada e recolhida depois."),
    ("bow", "Arco de Caça", "distance", R, 5, "P", {"attack": 14, "range": 6, "hands": 2}, 300, lambda: art.bow(), "Madeira flexível e corda trançada. Usa flechas."),
    ("crossbow_light", "Besta Leve", "distance", U, 15, "P", {"attack": 18, "range": 6, "hands": 2}, 900, lambda: art.crossbow(P["wood"], P["iron"]), "Dispara virotes com força e precisão."),
    ("spear_royal", "Lança Real", "distance", U, 25, "P", {"attack": 30, "range": 4}, 1800, lambda: art.spear(P["gold"], P["black"]), "A lança da guarda do rei."),
    ("bow_elven", "Arco Élfico", "distance", RA, 30, "P", {"attack": 24, "range": 7, "hands": 2, "bonus": "+2 distância"}, 5200, lambda: art.bow(), "Leve como uma pena, preciso como um falcão."),
    ("crossbow_heavy", "Besta Pesada", "distance", RA, 45, "P", {"attack": 30, "range": 6, "hands": 2}, 9800, lambda: art.crossbow(P["black"], P["steel"]), "Atravessa armaduras de placas."),
    ("bow_solar", "Arco Solar", "distance", L, 70, "P", {"attack": 38, "range": 7, "hands": 2, "element": "Sagrado +8"}, 34000, lambda: art.crossbow(P["gold"], P["orange"]), "Feito para caçar criaturas das trevas."),
    # ---------------------------------------------------------- ammo (P)
    ("arrow", "Flecha", "ammo", R, 1, "P", {"attack": 25, "stack": 100}, 3, lambda: art.arrows(P["iron"], P["red"]), "Ponta de ferro e penas vermelhas."),
    ("arrow_sharp", "Flecha Afiada", "ammo", U, 20, "P", {"attack": 35, "stack": 100}, 8, lambda: art.arrows(P["steel"], P["blue"]), "Ponta afiada que fura escudos de couro."),
    ("arrow_fire", "Flecha Flamejante", "ammo", RA, 40, "P", {"attack": 30, "stack": 100, "element": "Fogo +12"}, 14, lambda: art.arrows(P["orange"], P["red"]), "Acende ao sair do arco."),
    ("bolt", "Virote", "ammo", R, 15, "P", {"attack": 30, "stack": 100}, 4, lambda: art.arrows(P["iron"], P["iron"], True), "Curto e pesado, feito para bestas."),
    ("bolt_piercing", "Virote Perfurante", "ammo", RA, 40, "P", {"attack": 42, "stack": 100}, 12, lambda: art.arrows(P["steel"], P["black"], True), "Atravessa até armadura de dragão."),
    # ---------------------------------------------------------- wands (S)
    ("wand_spark", "Varinha de Faíscas", "wand", R, 1, "S", {"damage": "8-18", "element": "Energia", "range": 3}, 200, lambda: art.wand(P["blue"], P["black"]), "Solta pequenas faíscas azuis."),
    ("wand_vortex", "Varinha do Vórtice", "wand", U, 13, "S", {"damage": "13-25", "element": "Energia", "range": 3}, 900, lambda: art.wand(P["teal"], P["black"]), "Gira o ar em pequenos redemoinhos."),
    ("wand_ember", "Varinha das Brasas", "wand", U, 19, "S", {"damage": "18-34", "element": "Fogo", "range": 3}, 1900, lambda: art.wand(P["red"], P["bronze"]), "A ponta brilha como carvão aceso."),
    ("wand_storm", "Varinha da Tempestade", "wand", RA, 26, "S", {"damage": "24-42", "element": "Energia", "range": 3}, 4200, lambda: art.wand(P["purple"], P["silver"]), "Raios presos em cristal violeta."),
    ("wand_inferno", "Varinha do Inferno", "wand", RA, 33, "S", {"damage": "30-50", "element": "Fogo", "range": 3}, 7200, lambda: art.wand(P["orange"], P["black"]), "Quente demais para segurar sem luvas."),
    ("staff_arcane", "Cajado Arcano", "wand", E, 45, "S", {"damage": "38-62", "element": "Morte", "range": 3, "hands": 2}, 15000, lambda: art.staff(P["purple"]), "Concentra energia arcana em um cristal violeta."),
    ("wand_abyss", "Varinha Abissal", "wand", L, 65, "S", {"damage": "48-78", "element": "Morte", "range": 4}, 38000, lambda: art.wand(P["black"], P["purple"]), "Sussurra em línguas esquecidas."),
    # ---------------------------------------------------------- rods (D)
    ("rod_moss", "Bastão de Musgo", "rod", R, 1, "D", {"damage": "8-18", "element": "Terra", "range": 3}, 200, lambda: art.rod(P["green"], P["wood"]), "Ainda cresce musgo nele."),
    ("rod_frost", "Bastão Gélido", "rod", U, 13, "D", {"damage": "13-25", "element": "Gelo", "range": 3}, 900, lambda: art.rod(P["ice"], P["silver"]), "Frio ao toque, mesmo no verão."),
    ("rod_roots", "Bastão das Raízes", "rod", U, 19, "D", {"damage": "18-34", "element": "Terra", "range": 3}, 1900, lambda: art.rod(P["dragon"], P["wood"]), "Raízes se enrolam no cabo."),
    ("staff_wood", "Cajado da Floresta", "rod", RA, 26, "D", {"damage": "24-42", "element": "Terra", "range": 3, "bonus": "+8% cura"}, 4200, lambda: art.staff(P["green"]), "Uma esmeralda viva pulsa no topo do cajado."),
    ("rod_glacier", "Bastão Glacial", "rod", RA, 33, "D", {"damage": "30-50", "element": "Gelo", "range": 3}, 7200, lambda: art.rod(P["blue"], P["ice"]), "Congela o ar ao redor do alvo."),
    ("rod_ancient", "Bastão Ancestral", "rod", L, 65, "D", {"damage": "48-78", "element": "Terra", "range": 4}, 38000, lambda: art.rod(P["gold"], P["black"]), "Passado de druida em druida por mil anos."),
    # ---------------------------------------------------------- shields
    ("shield_wood", "Escudo de Madeira", "shield", R, 1, "KP", {"defense": 10}, 40, lambda: art.shield(P["wood"], P["iron"], P["iron"]), "Tábuas reforçadas com um disco de ferro."),
    ("shield_bronze", "Escudo de Bronze", "shield", R, 5, "KP", {"defense": 14}, 180, lambda: art.round_shield(P["bronze"], P["iron"], P["gold"]), "Redondo e brilhante."),
    ("shield_iron", "Escudo de Ferro", "shield", U, 10, "KP", {"defense": 18}, 520, lambda: art.shield(P["iron"], P["steel"], P["steel"]), "Chapa grossa que segura golpes pesados."),
    ("shield_guardian", "Escudo do Guardião", "shield", U, 20, "KP", {"defense": 23}, 1600, lambda: art.shield(P["blue"], P["silver"], None, P["silver"]), "Usado pelos guardas dos portões."),
    ("shield_tower", "Escudo de Torre", "shield", RA, 30, "K", {"defense": 28}, 4200, lambda: art.tower_shield(P["iron"], P["steel"], P["red"]), "Grande como uma porta."),
    ("shield_dragon", "Escudo do Dragão", "shield", E, 45, "KP", {"defense": 33, "bonus": "+5% resistência a fogo"}, 11000, lambda: art.tower_shield(P["dragon"], P["gold"], P["red"]), "Feito com escamas de um dragão verde."),
    ("shield_royal", "Escudo Real", "shield", L, 70, "KP", {"defense": 38, "bonus": "+5% resistência a tudo"}, 32000, lambda: art.shield(P["blue"], P["gold"], None, P["gold"]), "Carrega o brasão da antiga guarda do reino."),
    ("spellbook", "Grimório", "spellbook", R, 1, "SD", {"defense": 8, "bonus": "+5 mana"}, 150, lambda: art.spellbook(P["blue"], P["gold"]), "Feitiços básicos anotados à mão."),
    ("spellbook_tides", "Grimório das Marés", "spellbook", RA, 30, "SD", {"defense": 16, "bonus": "+3 nível mágico"}, 6000, lambda: art.spellbook(P["teal"], P["silver"]), "As páginas nunca secam."),
    ("spellbook_shadow", "Tomo das Sombras", "spellbook", E, 55, "SD", {"defense": 20, "bonus": "+5 nível mágico"}, 18000, lambda: art.spellbook(P["black"], P["purple"]), "Escrito com tinta que não reflete luz."),
    # ---------------------------------------------------------- helmets
    ("helmet_leather", "Capacete de Couro", "head", R, 1, "", {"armor": 1}, 25, lambda: art.helmet(P["leather"], None, False), "Couro curtido que protege de arranhões."),
    ("helmet_bronze", "Capacete de Bronze", "head", R, 5, "KP", {"armor": 3}, 160, lambda: art.helmet(P["bronze"], None, False), "Simples, mas segura uma pancada."),
    ("helmet_steel", "Elmo de Aço", "head", U, 15, "KP", {"armor": 6}, 1100, lambda: art.helmet(P["steel"], P["red"], True), "Elmo com viseira e uma pluma vermelha."),
    ("helmet_warrior", "Elmo do Guerreiro", "head", RA, 30, "K", {"armor": 8, "bonus": "+1 espada, machado e clava"}, 5000, lambda: art.horned_helmet(P["iron"]), "Chifres de touro sobre aço escurecido."),
    ("helmet_winged", "Elmo Alado", "head", RA, 35, "P", {"armor": 7, "bonus": "+2 distância"}, 6200, lambda: art.winged_helmet(P["silver"]), "Asas prateadas que cortam o vento."),
    ("helmet_dragon", "Elmo do Dragão", "head", E, 50, "KP", {"armor": 10}, 14000, lambda: art.horned_helmet(P["dragon"], art.c("#F0E8C8")), "Moldado no crânio de um dragão jovem."),
    ("hood_mage", "Capuz Místico", "head", R, 8, "SD", {"armor": 2, "bonus": "+5 mana"}, 380, lambda: art.hood(P["purple"]), "Tecido encantado que guarda energia mágica."),
    ("hat_wizard", "Chapéu do Mago", "head", U, 15, "SD", {"armor": 2, "bonus": "+1 nível mágico"}, 1400, lambda: art.wizard_hat(P["blue"]), "Pontudo e cheio de estrelas bordadas."),
    ("crown_royal", "Coroa Real", "head", L, 60, "", {"armor": 8, "bonus": "+10% vida"}, 30000, lambda: art.crown(), "Já repousou sobre a cabeça de três reis."),
    # ---------------------------------------------------------- armors
    ("armor_leather", "Armadura de Couro", "body", R, 1, "", {"armor": 4}, 70, lambda: art.armor(P["leather"], P["wood"]), "Leve e confortável para longas caçadas."),
    ("armor_chain", "Cota de Malha", "body", R, 5, "KP", {"armor": 6}, 300, lambda: art.chain_armor(P["iron"], P["leather"]), "Milhares de anéis de ferro entrelaçados."),
    ("armor_bronze", "Armadura de Bronze", "body", U, 12, "KP", {"armor": 8}, 900, lambda: art.armor(P["bronze"], P["gold"]), "Brilha ao sol e assusta lobos."),
    ("armor_plate", "Armadura de Placas", "body", U, 20, "K", {"armor": 10}, 2200, lambda: art.armor(P["steel"], P["gold"]), "Placas de aço sobrepostas. Pesada e muito segura."),
    ("armor_elven", "Armadura Élfica", "body", RA, 25, "P", {"armor": 9, "bonus": "+1 distância"}, 3600, lambda: art.armor(P["green"], P["silver"]), "Folhas de prata costuradas em couro fino."),
    ("armor_knight", "Armadura do Cavaleiro", "body", RA, 35, "K", {"armor": 12, "bonus": "+1 espada"}, 7200, lambda: art.armor(P["silver"], P["blue"]), "Usada pela ordem dos cavaleiros do norte."),
    ("armor_dragon_scale", "Armadura de Escamas", "body", E, 50, "KP", {"armor": 14}, 16000, lambda: art.scale_armor(P["dragon"], P["gold"]), "Escamas verdes que resistem ao fogo."),
    ("armor_dragon", "Armadura do Dragão", "body", L, 70, "K", {"armor": 16, "bonus": "+5% resistência a tudo"}, 40000, lambda: art.scale_armor(P["red"], P["gold"]), "Forjada no fôlego de um dragão ancião."),
    ("robe_mage", "Manto Azul", "body", U, 10, "SD", {"armor": 5, "bonus": "+10 mana"}, 640, lambda: art.robe(P["blue"], P["gold"]), "Bordado com fios de ouro e runas de proteção."),
    ("robe_arcanist", "Túnica do Arcanista", "body", RA, 30, "SD", {"armor": 8, "bonus": "+2 nível mágico"}, 6400, lambda: art.robe(P["purple"], P["silver"]), "Tecida com fios de luz da lua."),
    ("robe_ember", "Manto das Brasas", "body", E, 50, "S", {"armor": 10, "bonus": "+8% dano de fogo"}, 15000, lambda: art.robe(P["cloth_red"], P["gold"]), "Está sempre morno ao toque."),
    ("robe_grove", "Manto do Bosque", "body", E, 50, "D", {"armor": 10, "bonus": "+8% cura"}, 15000, lambda: art.robe(P["dragon"], P["gold"]), "Pequenas flores nascem na barra."),
    # ---------------------------------------------------------- legs
    ("legs_leather", "Calça de Couro", "legs", R, 1, "", {"armor": 1}, 30, lambda: art.legs(P["leather"], P["wood"]), "Proteção básica para as pernas."),
    ("legs_chain", "Calça de Malha", "legs", R, 5, "KP", {"armor": 3}, 220, lambda: art.legs(P["iron"], P["leather"]), "Anéis de ferro do joelho para baixo."),
    ("legs_bronze", "Calça de Bronze", "legs", U, 12, "KP", {"armor": 5}, 700, lambda: art.legs(P["bronze"], P["gold"]), "Combina com a armadura de bronze."),
    ("legs_plate", "Calça de Placas", "legs", U, 20, "K", {"armor": 7}, 1600, lambda: art.legs(P["steel"], P["gold"]), "Combina com a armadura de placas."),
    ("legs_knight", "Calça do Cavaleiro", "legs", RA, 35, "K", {"armor": 8}, 5200, lambda: art.legs(P["silver"], P["blue"]), "Parte do traje da ordem do norte."),
    ("legs_rune", "Calça Rúnica", "legs", RA, 30, "SD", {"armor": 6, "bonus": "+1 nível mágico"}, 5000, lambda: art.legs(P["purple"], P["gold"]), "Runas que brilham ao andar."),
    ("legs_dragon", "Calça do Dragão", "legs", L, 70, "KP", {"armor": 10}, 34000, lambda: art.legs(P["dragon"], P["gold"]), "Escamas que nunca arranham."),
    # ---------------------------------------------------------- boots
    ("boots_leather", "Botas de Couro", "boots", R, 1, "", {"armor": 1}, 20, lambda: art.boots(P["leather"], P["wood"]), "Solado firme para andar longe."),
    ("boots_steel", "Botas de Aço", "boots", U, 12, "KP", {"armor": 3}, 700, lambda: art.boots(P["steel"], P["iron"]), "Biqueira de aço e passos firmes."),
    ("boots_mage", "Botas do Mago", "boots", U, 15, "SD", {"armor": 2, "bonus": "Regenera 2 mana/s"}, 1200, lambda: art.boots(P["blue"], P["gold"]), "Macias e encantadas."),
    ("boots_hare", "Botas da Lebre", "boots", RA, 30, "", {"armor": 1, "bonus": "+20 velocidade"}, 6000, lambda: art.boots(P["silver"], P["leather"]), "Quem usa nunca chega atrasado."),
    ("boots_winged", "Botas Aladas", "boots", L, 60, "", {"armor": 3, "bonus": "+30 velocidade"}, 28000, lambda: art.winged_boots(P["gold"]), "Parecem flutuar acima do chão."),
    # ---------------------------------------------------------- amulets
    ("necklace_silver", "Colar de Prata", "amulet", R, 1, "", {"armor": 1}, 120, lambda: art.necklace(P["silver"], P["blue"]), "Um presente de alguém que ficou para trás."),
    ("amulet_ruby", "Amuleto de Rubi", "amulet", U, 15, "", {"armor": 1, "bonus": "+20 vida"}, 1300, lambda: art.amulet(P["red"]), "A pedra aquece quando o perigo se aproxima."),
    ("amulet_guard", "Amuleto da Proteção", "amulet", RA, 25, "", {"armor": 2, "bonus": "-5% dano físico"}, 4000, lambda: art.amulet(P["green"]), "Absorve parte de cada golpe."),
    ("amulet_sapphire", "Amuleto de Safira", "amulet", RA, 25, "SD", {"armor": 2, "bonus": "+40 mana"}, 3600, lambda: art.amulet(P["blue"]), "Guarda o brilho de um lago congelado."),
    ("amulet_star", "Amuleto Estelar", "amulet", L, 60, "", {"armor": 3, "bonus": "-8% dano de todos os tipos"}, 30000, lambda: art.star_amulet(P["gold"], P["purple"]), "Uma estrela presa em ouro."),
    # ---------------------------------------------------------- rings
    ("ring_silver", "Anel de Prata", "ring", R, 1, "", {"bonus": "+5 vida"}, 80, lambda: art.ring(P["silver"]), "Simples e bonito."),
    ("ring_life", "Anel da Vida", "ring", U, 5, "", {"bonus": "Regenera 2 vida/s"}, 450, lambda: art.ring(P["green"]), "Uma pequena esmeralda que acelera a cura."),
    ("ring_energy", "Anel de Energia", "ring", U, 10, "SD", {"bonus": "Regenera 3 mana/s"}, 900, lambda: art.ring(P["blue"]), "Formiga na ponta dos dedos."),
    ("ring_sword", "Anel da Espada", "ring", U, 15, "K", {"bonus": "+4 espada"}, 1500, lambda: art.ring(P["steel"]), "Gravado com uma lâmina minúscula."),
    ("ring_axe", "Anel do Machado", "ring", U, 15, "K", {"bonus": "+4 machado"}, 1500, lambda: art.ring(P["orange"]), "Gravado com um machado minúsculo."),
    ("ring_club", "Anel da Clava", "ring", U, 15, "K", {"bonus": "+4 clava"}, 1500, lambda: art.ring(P["bronze"]), "Gravado com uma clava minúscula."),
    ("ring_power", "Anel do Poder", "ring", L, 50, "", {"bonus": "+8% dano"}, 24000, lambda: art.ring(P["purple"]), "Dizem que pertenceu a um rei esquecido."),
    # ---------------------------------------------------------- misc
    ("backpack", "Mochila de Couro", "backpack", R, 1, "", {"bonus": "20 espaços"}, 20, lambda: art.backpack(), "Guarda tudo o que você encontra pelo caminho."),
    ("potion_health", "Poção de Vida", "consumable", R, 1, "", {"effect": "Recupera 150 de vida", "stack": 100}, 45, lambda: art.potion(P["red"]), "Líquido vermelho de gosto amargo."),
    ("potion_mana", "Poção de Mana", "consumable", R, 1, "", {"effect": "Recupera 80 de mana", "stack": 100}, 50, lambda: art.potion(P["blue"]), "Brilha em azul mesmo no escuro."),
    ("potion_strong_health", "Poção Forte de Vida", "consumable", U, 50, "KP", {"effect": "Recupera 400 de vida", "stack": 100}, 115, lambda: art.potion(P["orange"]), "Para quem enfrenta o que não deveria."),
    ("potion_strong_mana", "Poção Forte de Mana", "consumable", U, 50, "SD", {"effect": "Recupera 200 de mana", "stack": 100}, 95, lambda: art.potion(P["purple"]), "Concentrada e muito forte."),
    ("potion_antidote", "Antídoto", "consumable", R, 1, "", {"effect": "Cura envenenamento", "stack": 100}, 30, lambda: art.potion(P["green"]), "Feito com ervas do pântano."),
    ("scroll_xp", "Pergaminho da Sabedoria", "consumable", RA, 1, "", {"effect": "+25% de experiência na próxima caçada", "stack": 20}, 150, lambda: art.scroll(), "Palavras antigas que aguçam a mente."),
    ("rope", "Corda", "tool", R, 1, "", {"effect": "Sobe por buracos"}, 50, lambda: art.rope(), "Útil para escapar de armadilhas."),
    ("torch", "Tocha", "tool", R, 1, "", {"effect": "Ilumina por 60s", "stack": 20}, 4, lambda: art.torch(), "Ilumina áreas escuras."),
]

# Which NPC sells what.  Order is the order shown in the market.
MERCHANTS = {
    "general": {
        "name": "Mercado",
        "types": ["consumable", "tool", "backpack", "amulet", "ring"],
        "max_level": 30,
    },
    "smith": {
        "name": "Ferreiro",
        "types": ["sword", "axe", "club", "distance", "ammo", "shield", "head", "body", "legs", "boots"],
        "max_level": 40,
    },
    "magic": {
        "name": "Loja de Magia",
        "types": ["wand", "rod", "spellbook", "amulet", "ring", "consumable"],
        "max_level": 40,
        "vocations": ["sorcerer", "druid", ""],
    },
    "alchemy": {
        "name": "Laboratório da Alquimista",
        "types": ["consumable", "tool"],
        "max_level": 60,
    },
}


# Durability of a new copy of worn gear, by rarity. Rings, amulets, ammo,
# backpacks and consumables never wear, so they get none.
WEARS = ("weapon", "shield", "head", "body", "legs", "boots")
DURABILITY = {"common": 100, "uncommon": 150, "rare": 200, "epic": 300, "legendary": 400}


def sell_price(price):
    return max(1, round(price * 0.25))


def icon_folder(slot):
    """Weapons and ammo go to items/weapons, other worn things to items/equipment."""
    if slot in ("weapon", "ammo"):
        return "weapons"
    return "equipment" if slot else "consumables"


def main():
    items = {}
    for folder in ("weapons", "equipment", "consumables"):
        os.makedirs(os.path.join(ROOT, "items", folder), exist_ok=True)
    for row in ITEMS:
        item_id, name, kind, rarity, level, vocs, stats, price, recipe, desc = row
        entry = {
            "name": name,
            "type": kind,
            "slot": SLOT[kind],
            "rarity": rarity,
            "level": level,
            "vocations": [VOC[v] for v in vocs],
            "price": price,
            "sell": sell_price(price),
            "desc": desc,
        }
        entry.update(stats)
        if entry["slot"] in WEARS and kind != "ammo":
            entry["durability"] = DURABILITY[rarity]
        items[item_id] = entry
        recipe().save(os.path.join(ROOT, "items", icon_folder(entry["slot"]), f"{item_id}.png"))

    stock = {}
    for key, rule in MERCHANTS.items():
        ids = []
        for item_id, entry in items.items():
            if entry["type"] not in rule["types"] or entry["level"] > rule["max_level"]:
                continue
            if entry["rarity"] in ("epic", "legendary"):
                continue
            allowed = rule.get("vocations")
            if allowed is not None and entry["vocations"] and not any(v in allowed for v in entry["vocations"]):
                continue
            ids.append(item_id)
        stock[key] = {"name": rule["name"], "items": ids}

    with open(os.path.join(ROOT, "items", "data", "items.json"), "w", encoding="utf-8") as fh:
        json.dump({"items": items, "merchants": stock}, fh, ensure_ascii=False, indent=1)
    art.slot().save(os.path.join(ROOT, "ui", "art", "fantasy", "item_slot.png"))
    print(len(items), "items,", {k: len(v["items"]) for k, v in stock.items()})


if __name__ == "__main__":
    main()
