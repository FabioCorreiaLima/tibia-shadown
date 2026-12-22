import { z } from "zod";

/** Reads and validates the environment once, so the rest of the code gets typed config. */
// An empty line in .env (KEY=) counts as not set.
const optionalText = z.preprocess((v) => (v === "" ? undefined : v), z.string().min(1).optional());

const schema = z.object({
  DATABASE_URL: z.string().min(1, "DATABASE_URL is required"),
  PORT: z.coerce.number().int().positive().default(3333),
  HOST: z.string().default("0.0.0.0"),
  JWT_SECRET: z.string().min(16, "JWT_SECRET must have at least 16 characters"),
  CORS_ORIGIN: z.string().default("*"),
  NODE_ENV: z.enum(["development", "test", "production"]).default("development"),
  // Set to true only when the API runs behind a proxy (Render, Railway, Nginx),
  // so rate limits see the player's real address.
  TRUST_PROXY: z.stringbool().default(false),
  // Attempts allowed per address in 15 minutes on login and sign-up.
  AUTH_RATE_LIMIT: z.coerce.number().int().positive().default(10),
  // E-mail for "Esqueci a senha" (resend.com). Without both, production
  // answers that the reset is not set up; development prints the code to the console.
  RESEND_API_KEY: optionalText,
  MAIL_FROM: optionalText,
  // E-mails of the accounts that test the game as GM, separated by commas.
  GM_EMAILS: z.string().default("").transform((v) => v.split(",").map((e) => e.trim()).filter(Boolean)),
}).superRefine((env, ctx) => {
  if (env.NODE_ENV === "production" && env.JWT_SECRET.length < 32) {
    ctx.addIssue({ code: "custom", path: ["JWT_SECRET"], message: "use at least 32 characters in production" });
  }
  if (env.NODE_ENV === "production" && !/sslmode=(require|verify-full|verify-ca)/.test(env.DATABASE_URL)) {
    ctx.addIssue({ code: "custom", path: ["DATABASE_URL"], message: "production needs an encrypted connection (sslmode=require)" });
  }
});

export type Env = z.infer<typeof schema>;

export function loadEnv(source: NodeJS.ProcessEnv = process.env): Env {
  const parsed = schema.safeParse(source);
  if (!parsed.success) {
    const issues = parsed.error.issues.map((i) => `${i.path.join(".")}: ${i.message}`).join("; ");
    throw new Error(`Invalid environment: ${issues}`);
  }
  return parsed.data;
}
