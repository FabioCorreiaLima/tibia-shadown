/**
 * Enchantments from the mage Selene. Each one goes on the item the character
 * wears in one slot (the weapon, or the body armor), costs gold and materials,
 * and lasts some uses: each finished hunt or invasion with the item worn is one
 * (WearService). Its bonus only counts while that item is worn. An item holds
 * one enchantment. Its uses are counted apart from the item's: on a broken item
 * it waits, and works again once the item is repaired.
 */
export const ENCHANTMENT_RULES = {
  /** Renewing puts it back to this many. */
  uses: 40,
  /** Slots that can hold an enchantment: only weapons and body armor, for now. */
  slots: ["weapon", "body"],
  /**
   * damagePercent, defense and maxHealth count everywhere, duels included.
   * stageBonus only helps in a stage; its names are the ones of the talents'
   * bonuses (data/talents/talent_tree.json).
   */
  kinds: {
    lamina_ardente: {
      title: "Lâmina ardente", slot: "weapon", cost: 400, damagePercent: 10,
      materials: { cristal_flamejante: 5, marfim_afiado: 3 },
    },
    pele_de_pedra: {
      title: "Pele de pedra", slot: "body", cost: 400, defense: 3,
      materials: { cerne_petreo: 5, quitina_refrataria: 3 },
    },
    sangue_forte: {
      title: "Sangue forte", slot: "body", cost: 400, maxHealth: 40,
      materials: { seiva_apodrecida: 5, calice_abencoado: 3 },
    },
    furia_elemental: {
      title: "Fúria elemental", slot: "weapon", cost: 1500, damagePercent: 20,
      materials: { glandula_ignea: 3, glandula_eletrica: 3, lamina_glacial: 3, bobina_runica: 3 },
    },
    mente_veloz: {
      title: "Mente veloz", slot: "weapon", cost: 1000, stageBonus: { cooldown: 0.1 },
      materials: { olho_do_vidente: 3, fragmento_profano: 3, grimorio_necrotico: 3, amuleto_runico: 3 },
    },
    golpe_amplo: {
      title: "Golpe amplo", slot: "weapon", cost: 700, stageBonus: { spell_area: 0.15 },
      materials: { flecha_certeira: 3, adaga_afiada: 3, espora_de_guerra: 3 },
    },
    couraca_runica: {
      title: "Couraça rúnica", slot: "body", cost: 1500, defense: 8,
      materials: { placa_rustica: 3, escama_resiliente: 3, couro_terroso: 3, membrana_isolante: 3, punho_telurico: 3 },
    },
    bencao_vital: {
      title: "Bênção vital", slot: "body", cost: 1000, stageBonus: { health_regen: 1 },
      materials: { orvalho_glacial: 3, totem_de_lama: 3, incenso_consagrado: 3, bandagem_putrefata: 3 },
    },
    passo_leve: {
      title: "Passo leve", slot: "body", cost: 700, stageBonus: { move_speed: 0.1 },
      materials: { pena_eterea: 3, membrana_saltadora: 3, tendao_frenetico: 3 },
    },
  },
} as const;

export type EnchantmentKind = keyof typeof ENCHANTMENT_RULES.kinds;
