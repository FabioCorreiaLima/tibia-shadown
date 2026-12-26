interface VipPlan {
  title: string;
  days: number;
  /** Price in gems. */
  gems: number;
}

/**
 * What the VIP costs and gives. It saves time and never makes a character hit
 * harder. A character that hunts every day earns some 90 gems a day, so a month
 * is within reach of who only plays.
 */
export const VIP_RULES = {
  plans: {
    week: { title: "VIP de 7 dias", days: 7, gems: 300 },
    month: { title: "VIP de 30 dias", days: 30, gems: 1_000 },
  } satisfies Record<string, VipPlan> as Record<string, VipPlan>,
  /** Extra experience in the stages. */
  experiencePercent: 10,
  /** Offers at a time in the players' market (MARKET_RULES.maxListings for the others). */
  marketListings: 20,
} as const;
