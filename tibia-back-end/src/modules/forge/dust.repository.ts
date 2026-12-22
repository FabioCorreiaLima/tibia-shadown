import type { Ledger } from "../wallet/ledger.js";

export type DustReason = "dismantle" | "forge";

/** A character's dust, what dismantled items leave for the forge (home_player.dust, home_gold_ledger). */
export type DustRepository = Ledger<DustReason>;
