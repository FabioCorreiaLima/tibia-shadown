/** How much an account's characters can hold and how fast it comes back. */
export interface StaminaPlan {
  max: number;
  secondsPerPoint: number;
}

export const STAMINA_RULES = {
  /** What each adventure takes. */
  costs: { stage: 5, training: 10, raidBoss: 10 },
  free: { max: 30, secondsPerPoint: 600 } satisfies StaminaPlan as StaminaPlan,
  vip: { max: 60, secondsPerPoint: 300 } satisfies StaminaPlan as StaminaPlan,
  /** What the alchemist's potion gives back; each character drinks one a day. */
  potion: { item: "potion_stamina", points: 10 },
} as const;

export type StaminaUse = keyof typeof STAMINA_RULES.costs;
