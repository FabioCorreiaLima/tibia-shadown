interface GemPack {
  title: string;
  gems: number;
  /** Price in cents of real. */
  cents: number;
}

/**
 * Gems for real money. The first two packs are the price of the two VIP plans
 * (VIP_RULES); the bigger the pack, the cheaper each gem.
 */
export const GEM_SHOP_RULES = {
  packs: {
    small: { title: "300 gemas", gems: 300, cents: 990 },
    medium: { title: "1.000 gemas", gems: 1_000, cents: 2_990 },
    large: { title: "3.500 gemas", gems: 3_500, cents: 8_990 },
  } satisfies Record<string, GemPack> as Record<string, GemPack>,
  /** How long a Pix code can be paid. Mercado Pago takes no less than 30 minutes. */
  minutesToPay: 30,
  /** Orders one character may open in a day. */
  ordersPerDay: 10,
} as const;
