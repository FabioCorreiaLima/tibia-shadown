import { createHash, randomInt, randomUUID, timingSafeEqual } from "node:crypto";
import type { UnitOfWork } from "../../database/unit-of-work.js";
import type { PasswordHasher } from "../../shared/security/django-password.js";
import { consoleLog, type Log } from "../../shared/log.js";
import type { Mailer } from "../../shared/mail/mailer.js";
import { AppError } from "../../shared/errors.js";
import type { PasswordResetRepository } from "./password-reset.repository.js";
import type { UserRepository } from "./user.repository.js";

export const RESET_CODE_MINUTES = 30;
export const RESET_MAX_ATTEMPTS = 5;

/** "Esqueci a senha": a 6-digit code sent by e-mail, then a new password. */
export class PasswordResetService {
  /** Told when a password changed, so older logins of that user end. */
  onPasswordChanged: (userId: number, accountId: number | null) => void = () => {};

  constructor(
    private readonly users: UserRepository,
    private readonly codes: PasswordResetRepository,
    private readonly hasher: PasswordHasher,
    private readonly mailer: Mailer,
    private readonly uow: UnitOfWork,
    private readonly now: () => number = Date.now,
    private readonly log: Log = consoleLog,
  ) {}

  /**
   * Sends a code when the address has an active account. The answer is the
   * same either way and doesn't wait for the e-mail, so neither the answer nor
   * its time tells who has an account.
   */
  async request(email: string): Promise<void> {
    if (!this.mailer.configured) {
      throw new AppError("Password reset is not set up on this server", 503, "MAIL_NOT_CONFIGURED");
    }
    void this.sendCode(email).catch((err) => this.log.error({ err }, "password reset e-mail not sent"));
  }

  private async sendCode(email: string): Promise<void> {
    const user = await this.users.findByEmail(email);
    if (!user || !user.isActive) return;
    const code = String(randomInt(0, 1_000_000)).padStart(6, "0");
    await this.codes.replace({
      id: randomUUID(),
      userId: user.id,
      codeHash: hashCode(user.id, code),
      expiresAt: new Date(this.now() + RESET_CODE_MINUTES * 60_000),
    });
    await this.mailer.send({
      to: user.email,
      subject: "Seu código para trocar a senha",
      text:
        `Seu código é ${code}.\n\n` +
        `Digite esse código no jogo, na tela "Esqueci a senha", para criar uma senha nova. ` +
        `Ele vale por ${RESET_CODE_MINUTES} minutos.\n\n` +
        `Se você não pediu a troca, ignore este e-mail. Sua senha continua a mesma.`,
    });
  }

  async reset(email: string, code: string, newPassword: string): Promise<void> {
    const invalid = new AppError("Invalid or expired code", 400, "INVALID_CODE");
    const user = await this.users.findByEmail(email);
    // The try is counted before the code is looked at.
    const open = user ? await this.codes.takeAttempt(user.id, new Date(this.now()), RESET_MAX_ATTEMPTS) : null;
    if (!user || !open || !sameHash(open.codeHash, hashCode(user.id, code))) throw invalid;
    const passwordHash = await this.hasher.hash(newPassword);
    await this.uow.run(async () => {
      if (!(await this.codes.markUsed(open.id))) throw invalid;
      await this.users.updatePassword(user.id, passwordHash);
    });
    this.onPasswordChanged(user.id, user.accountId);
  }
}

function hashCode(userId: number, code: string): string {
  return createHash("sha256").update(`${userId}:${code}`).digest("hex");
}

function sameHash(a: string, b: string): boolean {
  const x = Buffer.from(a), y = Buffer.from(b);
  return x.length === y.length && timingSafeEqual(x, y);
}
