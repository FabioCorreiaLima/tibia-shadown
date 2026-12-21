#!/usr/bin/env python3
"""Writes the spells, phases and BossData resources for the four new bosses.

Run from the repository root:  python3 tools/sprites/build_boss_data.py
"""
import os
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SPELLS=os.path.join(ROOT,"abilities/spells/bosses"); os.makedirs(SPELLS,exist_ok=True)
PH=os.path.join(ROOT,"entities/bosses/data/phases"); os.makedirs(PH,exist_ok=True)
CT={"TARGET":0,"AREA":1,"WAVE":2,"PROJECTILE":3,"BUFF":4}
EL={"PHYSICAL":0,"FIRE":1,"ENERGY":2,"ICE":3,"EARTH":4,"HOLY":5,"DEATH":6}
def spell(sid,name,ct,el,dmg,cd,dur=0.4,radius=48,speed=300,heal=0,defense=0):
    lines=[f'spell_name = "{sid}"',f'display_name = "{name}"','mana_cost = 0.0',f'cooldown = {cd}',f'damage = {dmg}']
    if heal: lines.append(f'heal_amount = {heal}')
    lines+= [f'cast_type = {CT[ct]}',f'element = {EL[el]}','effect_scene = ExtResource("2_effect")',f'duration = {dur}',f'area_radius = {radius}',f'projectile_speed = {speed}']
    if defense: lines.append(f'defense_buff = {defense}')
    open(os.path.join(SPELLS,sid+".tres"),"w").write(
'[gd_resource type="Resource" script_class="SpellData" load_steps=3 format=3]\n\n[ext_resource type="Script" path="res://abilities/base/spell_data.gd" id="1_script"]\n[ext_resource type="PackedScene" path="res://abilities/base/spell_effect.tscn" id="2_effect"]\n\n[resource]\nscript = ExtResource("1_script")\n'+"\n".join(lines)+"\n")
    return sid
def phase(boss,n,name,frac,dmg,move,spells):
    ext="".join(f'[ext_resource type="Resource" path="res://abilities/spells/bosses/{s}.tres" id="s{i}"]\n' for i,s in enumerate(spells))
    arr=", ".join(f'ExtResource("s{i}")' for i in range(len(spells)))
    p=f"{boss}_{n}.tres"
    open(os.path.join(PH,p),"w").write(
f'[gd_resource type="Resource" script_class="BossPhaseData" load_steps={3+len(spells)} format=3]\n\n[ext_resource type="Script" path="res://entities/bosses/base/boss_phase_data.gd" id="1_script"]\n[ext_resource type="Script" path="res://abilities/base/spell_data.gd" id="2_spell_script"]\n{ext}\n[resource]\nscript = ExtResource("1_script")\nphase_name = "{name}"\nminimum_health_fraction = {frac}\ndamage_multiplier = {dmg}\nmovement_multiplier = {move}\nspells = Array[ExtResource("2_spell_script")]([{arr}])\n')
    return p
def boss(bid,name,title,lore,stage,hp,speed,defense,rng,interval,xp,immune,scale,phases):
    ext="".join(f'[ext_resource type="Resource" path="res://entities/bosses/data/phases/{p}" id="p{i}"]\n' for i,p in enumerate(phases))
    arr=", ".join(f'ExtResource("p{i}")' for i in range(len(phases)))
    first=open(os.path.join(PH,phases[0])).read()
    imm=f'immune_elements = PackedInt32Array({", ".join(str(EL[e]) for e in immune)})\n' if immune else ""
    lore=lore.replace('"','\\"')
    open(os.path.join(ROOT,"entities/bosses/data",bid+".tres"),"w").write(
f'''[gd_resource type="Resource" script_class="BossData" load_steps={6+len(phases)} format=3]

[ext_resource type="Script" path="res://entities/bosses/base/boss_data.gd" id="1_script"]
[ext_resource type="Script" path="res://entities/bosses/base/boss_phase_data.gd" id="2_phase_script"]
[ext_resource type="Script" path="res://abilities/base/spell_data.gd" id="3_spell_script"]
[ext_resource type="SpriteFrames" path="res://entities/bosses/animations/{bid}.tres" id="4_frames"]
[ext_resource type="Texture2D" path="res://entities/bosses/portraits/{bid}.png" id="5_portrait"]
{ext}
[resource]
script = ExtResource("1_script")
title = "{title}"
lore = "{lore}"
stage_id = "{stage}"
sprite_scale = {scale}
portrait = ExtResource("5_portrait")
phases = Array[ExtResource("2_phase_script")]([{arr}])
enemy_id = "{bid}"
display_name = "{name}"
sprite_frames = ExtResource("4_frames")
max_health = {hp}
max_mana = 100.0
mana_regeneration = 1.0
movement_speed = {speed}
defense = {defense}
aggro_range = 3000.0
attack_range = {rng}
attack_interval = {interval}
experience_reward = {xp}
target_group = &"player"
{imm}''')

def main():
    # Thorn Matriarch — dark forest
    a=spell("thorn_volley","Rajada de Espinhos","PROJECTILE","EARTH",18,1.6,1.2,14,340)
    b=spell("root_slam","Golpe de Raízes","AREA","EARTH",30,5.0,0.45,120)
    c=spell("bramble_wave","Onda de Espinheiros","WAVE","EARTH",26,7.0,0.9,200)
    ph=[phase("thorn_matriarch",1,"Guardiã da Floresta Sombria",1.0,1.0,1.0,[a]),
        phase("thorn_matriarch",2,"Raízes despertas",0.6,1.2,1.15,[a,b]),
        phase("thorn_matriarch",3,"Fúria da floresta",0.3,1.5,1.3,[a,b,c])]
    boss("thorn_matriarch","Matriarca dos Espinhos","Guardiã da Floresta Sombria",
     "A árvore mais velha da floresta acordou com raiva. Seus espinhos voam longe e suas raízes rachando o chão avisam o golpe.",
     "dark_forest",2600.0,30.0,4.0,220.0,1.2,1600.0,[],1.25,ph)

    # Glacial Colossus — ice caverns
    a=spell("frost_fist","Punho Congelado","TARGET","ICE",28,1.4,0.25,40)
    b=spell("glacier_slam","Queda da Geleira","AREA","ICE",40,5.5,0.5,130)
    c=spell("blizzard_wave","Onda de Nevasca","WAVE","ICE",34,8.0,1.0,230)
    d=spell("ice_armor","Armadura de Gelo","BUFF","ICE",0,14.0,4.0,48,300,0,12)
    ph=[phase("glacial_colossus",1,"Senhor das Cavernas Geladas",1.0,1.0,1.0,[a]),
        phase("glacial_colossus",2,"Gelo rachado",0.65,1.2,1.1,[a,b,d]),
        phase("glacial_colossus",3,"Coração exposto",0.3,1.6,1.35,[a,b,c,d])]
    boss("glacial_colossus","Colosso Glacial","Senhor das Cavernas Geladas",
     "Um gigante de blocos de gelo com um coração azul que brilha mais forte quando ele se irrita. O frio não o machuca.",
     "ice_caverns",3600.0,22.0,8.0,170.0,1.4,2200.0,["ICE"],1.3,ph)

    # Ossuary King — forgotten crypt
    a=spell("soul_bolt","Raio de Alma","PROJECTILE","DEATH",26,1.3,1.2,14,380)
    b=spell("bone_storm","Tempestade de Ossos","AREA","DEATH",38,5.0,0.5,140)
    c=spell("grave_wave","Onda da Sepultura","WAVE","DEATH",44,8.0,1.0,260)
    d=spell("royal_ward","Proteção Real","BUFF","DEATH",0,12.0,4.0,48,300,0,10)
    ph=[phase("ossuary_king",1,"Soberano da Cripta Esquecida",1.0,1.0,1.0,[a]),
        phase("ossuary_king",2,"Coroa amaldiçoada",0.6,1.25,1.2,[a,b,d]),
        phase("ossuary_king",3,"Último decreto",0.25,1.7,1.4,[a,b,c,d])]
    boss("ossuary_king","Rei Ossário","Soberano da Cripta Esquecida",
     "O último rei enterrado na cripta ainda governa os mortos. A magia da morte não o fere, e seu cetro dispara almas perdidas.",
     "forgotten_crypt",4800.0,34.0,6.0,260.0,1.1,3200.0,["DEATH"],1.25,ph)

    # Mire Hydra — poison swamp
    a=spell("venom_spit","Cuspe de Veneno","PROJECTILE","EARTH",30,1.1,1.2,14,360)
    b=spell("toxic_pool","Poça Tóxica","AREA","EARTH",46,4.5,0.6,150)
    c=spell("triple_bite","Mordida Tripla","TARGET","PHYSICAL",52,3.0,0.25,50)
    e=spell("miasma_wave","Onda de Miasma","WAVE","EARTH",50,7.5,1.1,280)
    f=spell("hydra_regrowth","Cabeças Renascem","BUFF","EARTH",0,16.0,0.5,48,300,280)
    ph=[phase("mire_hydra",1,"Rainha do Pântano Venenoso",1.0,1.0,1.0,[a,c]),
        phase("mire_hydra",2,"Cabeças furiosas",0.6,1.25,1.15,[a,b,c,f]),
        phase("mire_hydra",3,"Lodo fervente",0.3,1.7,1.4,[a,b,c,e,f])]
    boss("mire_hydra","Hidra do Lodo","Rainha do Pântano Venenoso",
     "Três cabeças, um só corpo afundado no lodo. Cospe veneno de longe, morde de perto e faz crescer de novo o que você cortou.",
     "poison_swamp",5500.0,26.0,7.0,240.0,1.0,4200.0,["EARTH"],1.35,ph)
    print("ok")


if __name__ == "__main__":
    main()
