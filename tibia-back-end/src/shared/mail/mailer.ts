/** Sends e-mail. The password reset is the only sender today. */
export interface MailMessage {
  to: string;
  subject: string;
  text: string;
}

export interface Mailer {
  /** False when no e-mail service is set up, so callers can say so instead of failing silently. */
  readonly configured: boolean;
  send(message: MailMessage): Promise<void>;
}

/** Sends through Resend (resend.com) with its HTTP API. */
export class ResendMailer implements Mailer {
  readonly configured = true;
  constructor(
    private readonly apiKey: string,
    private readonly from: string,
    private readonly http: typeof fetch = fetch,
  ) {}

  async send(message: MailMessage): Promise<void> {
    const res = await this.http("https://api.resend.com/emails", {
      method: "POST",
      headers: { Authorization: `Bearer ${this.apiKey}`, "Content-Type": "application/json" },
      body: JSON.stringify({ from: this.from, to: [message.to], subject: message.subject, text: message.text }),
      signal: AbortSignal.timeout(10_000),
    });
    // The response body is not logged: it can echo the address.
    if (!res.ok) throw new Error(`E-mail service answered ${res.status}`);
  }
}

/** Used when no e-mail service is set up in production. */
export class DisabledMailer implements Mailer {
  readonly configured = false;
  async send(): Promise<void> {
    throw new Error("E-mail is not configured");
  }
}

/**
 * Development only: prints the message to the server's own console so the
 * reset can be tried locally. Never used when NODE_ENV is production.
 */
export class ConsoleMailer implements Mailer {
  readonly configured = true;
  async send(message: MailMessage): Promise<void> {
    console.info(`[dev mail] to=${message.to} subject=${message.subject}\n${message.text}`);
  }
}

/** Keeps messages in memory for tests. */
export class MemoryMailer implements Mailer {
  readonly configured = true;
  readonly sent: MailMessage[] = [];
  async send(message: MailMessage): Promise<void> {
    this.sent.push(message);
  }
}

export function mailerFromEnv(env: { NODE_ENV: string; RESEND_API_KEY?: string; MAIL_FROM?: string }): Mailer {
  if (env.RESEND_API_KEY && env.MAIL_FROM) return new ResendMailer(env.RESEND_API_KEY, env.MAIL_FROM);
  return env.NODE_ENV === "production" ? new DisabledMailer() : new ConsoleMailer();
}
