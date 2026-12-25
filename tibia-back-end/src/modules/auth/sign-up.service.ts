import { NotFoundError } from "../../shared/errors.js";
import type { PlayerService } from "../players/player.service.js";
import type { Player } from "../players/player.types.js";
import type { VocationRepository } from "../vocations/vocation.repository.js";
import type { WorldService } from "../world/world.service.js";
import type { AuthService, SignUpOrigin } from "./auth.service.js";
import type { SignedIn } from "./session.js";

/** The first character, with its vocation by id or by name (Knight, Paladin, Sorcerer, Druid). */
interface FirstCharacter {
  name: string;
  vocationId?: number;
  vocation?: string;
  serverId?: number;
}

interface NewAccount {
  email: string;
  password: string;
  name?: string;
  character?: FirstCharacter;
}

/** The sign-up screen: an account and, with it, its first character. */
export class SignUpService {
  constructor(
    private readonly auth: AuthService,
    private readonly players: PlayerService,
    private readonly vocations: VocationRepository,
    private readonly world: WorldService,
  ) {}

  async signUp({ email, password, name, character: wanted }: NewAccount, origin: SignUpOrigin): Promise<SignedIn & { player?: Player }> {
    const login = { email, password, name: name ?? wanted?.name ?? email.split("@")[0]! };
    if (!wanted) return this.auth.register(login, origin);
    const character = {
      name: wanted.name,
      vocationId: wanted.vocationId ?? (await this.vocationNamed(wanted.vocation ?? "")),
      serverId: await this.serverOf(wanted.serverId),
    };
    // Name and vocation are checked before the account exists, so a taken
    // name doesn't leave an account with no character behind.
    await this.players.checkNew(character);
    const { extra: playerId, ...signedIn } = await this.auth.register(login, origin, (accountId) => this.players.insert(accountId, character));
    return { ...signedIn, player: await this.players.load(playerId!) };
  }

  private async vocationNamed(name: string): Promise<number> {
    const found = (await this.vocations.list()).find((v) => v.name.toLowerCase() === name.toLowerCase());
    if (!found) throw new NotFoundError("Vocation");
    return found.id;
  }

  private async serverOf(serverId?: number): Promise<number | null> {
    if (serverId === undefined) return null;
    if (!(await this.world.servers()).some((s) => s.id === serverId)) throw new NotFoundError("World");
    return serverId;
  }
}
