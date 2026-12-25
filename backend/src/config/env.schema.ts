import * as Joi from 'joi';

/**
 * Every environment variable the API reads, and what counts as a valid
 * value for each.
 *
 * It lives in its own file so it can be tested. A schema inline in
 * app.module.ts can only be exercised by booting the whole application,
 * which needs a reachable database — so in practice it never was.
 */
export const envSchema = Joi.object({
  DATABASE_URL: Joi.string()
    .uri({ scheme: ['postgresql', 'postgres'] })
    .required(),

  // Read by the Prisma CLI, not by Nest: the unpooled endpoint that
  // migrations run against. Required, and never empty — Prisma
  // rejects an empty directUrl outright rather than falling back to
  // DATABASE_URL, so on a plain Postgres this is set to the same
  // value. Validated here so a typo is caught at boot rather than at
  // the next deploy.
  DIRECT_URL: Joi.string()
    .uri({ scheme: ['postgresql', 'postgres'] })
    .required(),

  // Written by `neon init`, and only on Neon. Nothing reads it; it is
  // declared so the check below can compare it with DIRECT_URL.
  DATABASE_URL_UNPOOLED: Joi.string()
    .uri({ scheme: ['postgresql', 'postgres'] })
    .allow('')
    .default(''),
  JWT_ACCESS_SECRET: Joi.string().min(32).required(),
  JWT_REFRESH_SECRET: Joi.string().min(32).required(),
  JWT_ACCESS_TTL: Joi.string().default('15m'),
  JWT_REFRESH_TTL: Joi.string().default('30d'),
  GEMINI_API_KEY: Joi.string().allow('').default(''),

  // Empty is allowed, and means "print the link to the console": a
  // developer can walk sign-up and password reset end to end without
  // an SMTP account. MailService refuses that transport in production.
  SMTP_URL: Joi.string().allow('').default(''),
  MAIL_FROM: Joi.string().email().default('no-reply@fynx.app'),
  PUBLIC_APP_URL: Joi.string()
    .uri({ scheme: ['http', 'https'] })
    .default('http://localhost:3000'),

  // Where receipt photos are written. A volume in a container; a
  // relative folder on a laptop.
  STORAGE_DIR: Joi.string().default('./storage'),
  PORT: Joi.number().default(3000),
  NODE_ENV: Joi.string()
    .valid('development', 'test', 'production')
    .default('development'),
})
  // The Neon CLI rewrites DATABASE_URL_UNPOOLED on every `neon init`,
  // while DIRECT_URL is ours. If the project's endpoint ever changes,
  // the CLI updates its own variable and leaves ours pointing at an
  // endpoint that no longer exists — and the failure would surface at
  // the next migration, not here. So they are compared at boot.
  .custom((env: Record<string, string>, helpers) => {
    const unpooled = env.DATABASE_URL_UNPOOLED;
    if (!unpooled) return env;

    const host = (url: string) => {
      try {
        return new URL(url).host;
      } catch {
        return url;
      }
    };
    if (host(unpooled) !== host(env.DIRECT_URL)) {
      return helpers.message({
        custom:
          'DIRECT_URL and DATABASE_URL_UNPOOLED point at different ' +
          'hosts. The Neon CLI rewrote one of them; set DIRECT_URL to ' +
          'the same endpoint.',
      });
    }
    return env;
  });
