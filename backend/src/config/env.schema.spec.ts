import { envSchema } from './env.schema';

const POOLED =
  'postgresql://u:p@ep-abc-pooler.c-2.ap-southeast-1.aws.neon.tech/db?sslmode=require';
const DIRECT =
  'postgresql://u:p@ep-abc.c-2.ap-southeast-1.aws.neon.tech/db?sslmode=require';
const SECRET = 'x'.repeat(48);

/** A valid environment, which each test then breaks in one way. */
function env(overrides: Record<string, string> = {}) {
  return {
    DATABASE_URL: POOLED,
    DIRECT_URL: DIRECT,
    JWT_ACCESS_SECRET: SECRET,
    JWT_REFRESH_SECRET: SECRET,
    ...overrides,
  };
}

function check(overrides: Record<string, string> = {}) {
  return envSchema.validate(env(overrides), { allowUnknown: true });
}

describe('the environment schema', () => {
  it('accepts a complete environment', () => {
    expect(check().error).toBeUndefined();
  });

  it('fills in the values a laptop can do without', () => {
    const { value } = check();

    expect(value.NODE_ENV).toBe('development');
    expect(value.PORT).toBe(3000);
    expect(value.JWT_ACCESS_TTL).toBe('15m');
    // Empty on purpose: it means "print the link to the console", which is
    // how sign-up and password reset are walked without a mail account.
    expect(value.SMTP_URL).toBe('');
    expect(value.GEMINI_API_KEY).toBe('');
  });

  describe('the two database URLs', () => {
    it('refuses a missing DATABASE_URL', () => {
      const { error } = envSchema.validate(
        { ...env(), DATABASE_URL: undefined },
        { allowUnknown: true },
      );

      expect(error?.message).toContain('DATABASE_URL');
    });

    it('refuses an empty DIRECT_URL', () => {
      // Prisma rejects an empty directUrl rather than falling back to
      // DATABASE_URL, so an empty one would only fail later, at migrate
      // time, with a message about the schema rather than the environment.
      expect(check({ DIRECT_URL: '' }).error?.message).toContain('DIRECT_URL');
    });

    it('refuses a DIRECT_URL that is not a Postgres URL', () => {
      expect(
        check({ DIRECT_URL: 'https://example.com/db' }).error?.message,
      ).toContain('DIRECT_URL');
    });

    it('accepts both pointing at the same plain Postgres', () => {
      const local = 'postgresql://fynx:pw@localhost:5433/fynx?schema=public';

      expect(
        check({ DATABASE_URL: local, DIRECT_URL: local }).error,
      ).toBeUndefined();
    });
  });

  describe("the guard against the Neon CLI's variable drifting", () => {
    it('accepts DATABASE_URL_UNPOOLED when it matches DIRECT_URL', () => {
      expect(check({ DATABASE_URL_UNPOOLED: DIRECT }).error).toBeUndefined();
    });

    it('accepts a query string that differs, since only the host matters', () => {
      expect(
        check({ DATABASE_URL_UNPOOLED: `${DIRECT}&channel_binding=require` })
          .error,
      ).toBeUndefined();
    });

    it('refuses a DIRECT_URL left on the old endpoint', () => {
      // What `neon init` does on a project whose endpoint changed: it
      // rewrites its own variable and leaves ours behind. Without this the
      // next migration would run against a host that no longer exists.
      const { error } = check({
        DATABASE_URL_UNPOOLED:
          'postgresql://u:p@ep-new.c-2.ap-southeast-1.aws.neon.tech/db',
      });

      expect(error?.message).toContain('different');
      expect(error?.message).toContain('DIRECT_URL');
    });

    it('refuses a DIRECT_URL that is still the pooled endpoint', () => {
      expect(
        check({ DIRECT_URL: POOLED, DATABASE_URL_UNPOOLED: DIRECT }).error
          ?.message,
      ).toContain('different');
    });

    it('says nothing when the CLI variable is absent', () => {
      // A plain Postgres never has it, and that is not a problem.
      expect(check().error).toBeUndefined();
      expect(check({ DATABASE_URL_UNPOOLED: '' }).error).toBeUndefined();
    });
  });

  describe('the secrets', () => {
    it('refuses a short JWT secret', () => {
      expect(check({ JWT_ACCESS_SECRET: 'short' }).error?.message).toContain(
        'JWT_ACCESS_SECRET',
      );
    });

    it('refuses a MAIL_FROM that is not an address', () => {
      expect(check({ MAIL_FROM: 'not an address' }).error?.message).toContain(
        'MAIL_FROM',
      );
    });

    it('refuses a PUBLIC_APP_URL that is not http or https', () => {
      expect(
        check({ PUBLIC_APP_URL: 'ftp://example.com' }).error?.message,
      ).toContain('PUBLIC_APP_URL');
    });

    it('refuses an unknown NODE_ENV', () => {
      expect(check({ NODE_ENV: 'staging' }).error?.message).toContain(
        'NODE_ENV',
      );
    });
  });
});
