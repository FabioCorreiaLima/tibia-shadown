#!/usr/bin/env python3
"""Writes the spells, phases and BossData resources for the five church bosses.

Run from the repository root:  python3 tools/sprites/build_church_boss_data.py
"""
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from build_boss_data import boss, phase, spell  # noqa: E402

# Bell Gargoyle — chapel square
a = spell("stone_dive", "Mergulho de Pedra", "TARGET", "PHYSICAL", 22, 1.6, 0.3, 44)
b = spell("bell_toll", "Badalada do Sino", "AREA", "ENERGY", 30, 5.5, 0.5, 130)
c = spell("gravel_storm", "Chuva de Cascalho", "PROJECTILE", "PHYSICAL", 18, 2.2, 1.2, 14, 360)
ph = [phase("bell_gargoyle", 1, "Vigia do Campanário", 1.0, 1.0, 1.0, [a]),
      phase("bell_gargoyle", 2, "Asas abertas", 0.6, 1.2, 1.25, [a, c]),
      phase("bell_gargoyle", 3, "O sino não para", 0.3, 1.45, 1.35, [a, b, c])]
boss("bell_gargoyle", "Gárgula do Campanário", "Vigia da Praça da Capela",
     "Passou séculos parada no alto da torre olhando a praça. Agora desce voando quando o sino toca, e cada badalada sacode o chão.",
     "praca_da_capela", 3000.0, 36.0, 6.0, 200.0, 1.2, 1900.0, [], 1.25, ph)

# Stained Glass Knight — cathedral nave
a = spell("prism_slash", "Corte Prismático", "TARGET", "HOLY", 30, 1.3, 0.25, 44)
b = spell("shard_burst", "Estilhaços de Vitral", "PROJECTILE", "HOLY", 22, 1.8, 1.1, 14, 380)
c = spell("radiant_wave", "Onda Radiante", "WAVE", "HOLY", 36, 7.5, 1.0, 230)
d = spell("glass_shield", "Escudo de Vitral", "BUFF", "HOLY", 0, 14.0, 4.0, 48, 300, 0, 10)
ph = [phase("stained_glass_knight", 1, "Guardião da Nave", 1.0, 1.0, 1.0, [a, b]),
      phase("stained_glass_knight", 2, "Vitral trincado", 0.6, 1.2, 1.15, [a, b, d]),
      phase("stained_glass_knight", 3, "Luz partida", 0.3, 1.55, 1.3, [a, b, c, d])]
boss("stained_glass_knight", "Cavaleiro do Vitral", "Guardião da Nave da Catedral",
     "Um cavaleiro feito dos vitrais quebrados da catedral. A luz sagrada não o fere, e cada pedaço que cai vira uma lâmina.",
     "nave_da_catedral", 3900.0, 32.0, 9.0, 180.0, 1.2, 2500.0, ["HOLY"], 1.25, ph)

# Spectral Abbess — monks' cloister
a = spell("cold_lantern", "Lanterna Fria", "PROJECTILE", "ICE", 26, 1.4, 1.3, 14, 320)
b = spell("silent_prayer", "Oração do Silêncio", "AREA", "DEATH", 36, 5.0, 0.6, 140)
c = spell("bell_of_souls", "Sino das Almas", "WAVE", "DEATH", 40, 8.0, 1.1, 250)
d = spell("vigil_light", "Vigília", "BUFF", "HOLY", 0, 15.0, 0.5, 48, 300, 260)
ph = [phase("spectral_abbess", 1, "Senhora do Claustro", 1.0, 1.0, 1.0, [a]),
      phase("spectral_abbess", 2, "Véu rasgado", 0.6, 1.25, 1.2, [a, b, d]),
      phase("spectral_abbess", 3, "Última vigília", 0.3, 1.6, 1.4, [a, b, c, d])]
boss("spectral_abbess", "Abadessa Espectral", "Senhora do Claustro dos Monges",
     "A antiga abadessa nunca deixou o claustro. Flutua entre as colunas com uma lanterna de luz fria e cura a si mesma rezando.",
     "claustro_dos_monges", 5100.0, 40.0, 5.0, 260.0, 1.1, 3400.0, ["DEATH"], 1.2, ph)

# Awakened Statue — hall of statues
a = spell("stone_cleave", "Golpe de Pedra", "TARGET", "PHYSICAL", 44, 1.6, 0.3, 50)
b = spell("plinth_quake", "Tremor do Pedestal", "AREA", "EARTH", 52, 5.0, 0.6, 160)
c = spell("statue_charge", "Investida de Mármore", "WAVE", "PHYSICAL", 48, 7.0, 1.0, 260)
d = spell("marble_skin", "Pele de Mármore", "BUFF", "EARTH", 0, 13.0, 4.0, 48, 300, 0, 16)
ph = [phase("awakened_statue", 1, "Guardião de Pedra", 1.0, 1.0, 1.0, [a]),
      phase("awakened_statue", 2, "Rachaduras azuis", 0.65, 1.25, 1.1, [a, b, d]),
      phase("awakened_statue", 3, "Coração de pedra exposto", 0.3, 1.7, 1.35, [a, b, c, d])]
boss("awakened_statue", "Estátua Desperta", "Guardião do Salão das Estátuas",
     "A maior estátua do salão acordou e desceu do pedestal. É lenta, mas cada golpe racha o chão, e só a magia corta a pedra com facilidade.",
     "salao_das_estatuas", 6000.0, 24.0, 14.0, 170.0, 1.4, 4800.0, ["EARTH"], 1.35, ph)

# Profane Archbishop — profaned cathedral
a = spell("green_hellfire", "Fogo Profano", "PROJECTILE", "FIRE", 40, 1.1, 1.2, 14, 400)
b = spell("cursed_sermon", "Sermão Maldito", "AREA", "DEATH", 58, 4.5, 0.6, 160)
c = spell("black_mass_wave", "Onda da Missa Negra", "WAVE", "DEATH", 62, 7.0, 1.1, 290)
d = spell("crozier_strike", "Golpe do Báculo", "TARGET", "PHYSICAL", 60, 2.6, 0.25, 50)
e = spell("unholy_communion", "Comunhão Profana", "BUFF", "DEATH", 0, 15.0, 0.5, 48, 300, 420)
ph = [phase("profane_archbishop", 1, "Senhor da Catedral Profanada", 1.0, 1.0, 1.0, [a, d]),
      phase("profane_archbishop", 2, "Altar corrompido", 0.6, 1.3, 1.15, [a, b, d, e]),
      phase("profane_archbishop", 3, "Missa negra", 0.3, 1.8, 1.4, [a, b, c, d, e])]
boss("profane_archbishop", "Arcebispo Profano", "Senhor da Catedral Profanada",
     "O arcebispo trocou a fé por fogo verde e tomou a catedral para si. A morte não o atinge, e ele se cura com o que sobra das velas apagadas.",
     "catedral_profanada", 6900.0, 30.0, 10.0, 270.0, 1.0, 6500.0, ["DEATH"], 1.3, ph)

print("church boss data written")
