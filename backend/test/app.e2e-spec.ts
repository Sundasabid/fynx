import 'reflect-metadata';
import { INestApplication, VersioningType } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import request from 'supertest';
import { randomUUID } from 'node:crypto';
import { AppModule } from '../src/app.module';
import { PrismaService } from '../src/prisma/prisma.service';
import { buildValidationPipe } from '../src/common/pipes/validation.pipe';

/**
 * The guarantees that only hold if the database is real.
 *
 * Needs Postgres: `npm run db:up && npm run prisma:deploy` first. These are
 * deliberately few — the pure logic is covered by the unit tests next to it,
 * and what is left here is what a mock cannot tell you: that two writes land
 * in one transaction, and that a column the server owns stays owned.
 */
describe('Fynx API (e2e)', () => {
  let app: INestApplication;
  let prisma: PrismaService;

  const email = `e2e+${randomUUID()}@fynx.test`;
  const password = 'a-long-enough-test-password';
  const userId = randomUUID();

  let token: string;

  beforeAll(async () => {
    const moduleRef = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();

    app = moduleRef.createNestApplication();
    app.setGlobalPrefix('api');
    app.enableVersioning({ type: VersioningType.URI, defaultVersion: '1' });
    app.useGlobalPipes(buildValidationPipe());
    await app.init();

    prisma = app.get(PrismaService);

    await request(app.getHttpServer())
      .post('/api/v1/auth/signup')
      .send({ id: userId, email, password, fullName: 'E2E User' })
      .expect(201);

    // No mailer yet, so the address is confirmed directly.
    await prisma.user.update({
      where: { id: userId },
      data: { emailVerified: true },
    });

    const login = await request(app.getHttpServer())
      .post('/api/v1/auth/login')
      .send({ email, password })
      .expect(200);

    token = login.body.data.accessToken;
  });

  afterAll(async () => {
    // Everything cascades from the user row.
    await prisma.user.delete({ where: { id: userId } }).catch(() => undefined);
    await app.close();
  });

  const auth = () => `Bearer ${token}`;

  describe('a transaction and its budget move together (audit C5)', () => {
    const budgetId = randomUUID();
    const transactionId = randomUUID();
    const amountMinor = 123_456;

    it('starts from a budget with nothing spent', async () => {
      const response = await request(app.getHttpServer())
        .put(`/api/v1/budgets/${budgetId}`)
        .set('authorization', auth())
        .send({
          id: budgetId,
          category: 'Dining',
          limitMinor: 5_000_000,
          period: 'Monthly',
        })
        .expect(200);

      expect(response.body.data.spentMinor).toBe(0);
    });

    it('adds the transaction and the spend in one go', async () => {
      await request(app.getHttpServer())
        .post('/api/v1/transactions')
        .set('authorization', auth())
        .send({
          id: transactionId,
          merchant: 'Corner Store',
          category: 'Dining',
          amountMinor,
          dateTime: '2026-12-20T10:00:00.000Z',
          paymentMethod: 'Cash',
          source: 'manual',
          isIncome: false,
        })
        .expect(201);

      const budget = await prisma.budget.findUnique({
        where: { id: budgetId },
      });
      expect(budget?.spentMinor).toBe(BigInt(amountMinor));
    });

    it('gives the spend back when the transaction goes', async () => {
      await request(app.getHttpServer())
        .delete(`/api/v1/transactions/${transactionId}`)
        .set('authorization', auth())
        .expect(200);

      const budget = await prisma.budget.findUnique({
        where: { id: budgetId },
      });
      expect(budget?.spentMinor).toBe(0n);
    });

    it('leaves the budget alone for income', async () => {
      const incomeId = randomUUID();

      await request(app.getHttpServer())
        .post('/api/v1/transactions')
        .set('authorization', auth())
        .send({
          id: incomeId,
          merchant: 'Employer',
          category: 'Salary',
          amountMinor: 50_000_00,
          dateTime: '2026-12-20T10:00:00.000Z',
          paymentMethod: 'Bank',
          source: 'manual',
          isIncome: true,
        })
        .expect(201);

      const budget = await prisma.budget.findUnique({
        where: { id: budgetId },
      });
      expect(budget?.spentMinor).toBe(0n);
    });

    it('writes nothing at all when the category is unknown', async () => {
      const before = await prisma.transaction.count({ where: { userId } });

      await request(app.getHttpServer())
        .post('/api/v1/transactions')
        .set('authorization', auth())
        .send({
          id: randomUUID(),
          merchant: 'X',
          category: 'Not A Category',
          amountMinor: 100,
          dateTime: '2026-12-20T10:00:00.000Z',
          paymentMethod: 'Cash',
          source: 'manual',
          isIncome: false,
        })
        .expect(422);

      expect(await prisma.transaction.count({ where: { userId } })).toBe(before);
    });
  });

  describe('a client cannot grant itself points (audit H9)', () => {
    const challengeId = randomUUID();

    it('refuses a challenge that arrives already completed', async () => {
      await request(app.getHttpServer())
        .post('/api/v1/challenges')
        .set('authorization', auth())
        .send({
          id: challengeId,
          title: 'No spend',
          description: 'Cook at home',
          weekStart: '2026-12-21T00:00:00.000Z',
          isCompleted: true,
        })
        .expect(400);
    });

    it('creates it unaccepted', async () => {
      const response = await request(app.getHttpServer())
        .post('/api/v1/challenges')
        .set('authorization', auth())
        .send({
          id: challengeId,
          title: 'No spend',
          description: 'Cook at home',
          weekStart: '2026-12-21T00:00:00.000Z',
        })
        .expect(200);

      expect(response.body.data.isAccepted).toBe(false);
      expect(response.body.data.isCompleted).toBe(false);
    });

    it('refuses to complete one that was never accepted', async () => {
      await request(app.getHttpServer())
        .post('/api/v1/me/onyx-points')
        .set('authorization', auth())
        .send({ reason: 'challenge_completed', challengeId })
        .expect(409);
    });

    it('awards an amount the server decides', async () => {
      const response = await request(app.getHttpServer())
        .post('/api/v1/me/onyx-points')
        .set('authorization', auth())
        .send({ reason: 'challenge_accepted', challengeId })
        .expect(200);

      expect(response.body.data.onyxPoints).toBe(10);

      const challenge = await prisma.challenge.findUnique({
        where: { id: challengeId },
      });
      expect(challenge?.isAccepted).toBe(true);
    });

    it('refuses the same award twice, however often it is retried', async () => {
      await request(app.getHttpServer())
        .post('/api/v1/me/onyx-points')
        .set('authorization', auth())
        .send({ reason: 'challenge_accepted', challengeId })
        .expect(409);

      const user = await prisma.user.findUnique({ where: { id: userId } });
      expect(user?.onyxPoints).toBe(10);
    });
  });

  describe('a page ends exactly once', () => {
    beforeAll(async () => {
      await prisma.transaction.createMany({
        data: Array.from({ length: 25 }, (_, index) => ({
          id: randomUUID(),
          userId,
          merchant: `Shop ${index}`,
          category: 'Dining',
          amountMinor: BigInt(1000 + index),
          dateTime: new Date('2026-12-01T10:00:00.000Z'),
          paymentMethod: 'Cash',
          source: 'manual' as const,
          isIncome: false,
        })),
      });
    });

    it('walks every row without repeating or skipping one', async () => {
      const seen = new Set<string>();
      let cursor: string | null = null;
      let pages = 0;

      do {
        const response: request.Response = await request(app.getHttpServer())
          .get('/api/v1/transactions')
          .query({ limit: 10, ...(cursor ? { cursor } : {}) })
          .set('authorization', auth())
          .expect(200);

        for (const row of response.body.data.items) seen.add(row.id);
        cursor = response.body.data.nextCursor;
        pages++;
      } while (cursor && pages < 20);

      // 25 from this block plus the income row left behind earlier. Rows
      // sharing a timestamp are the case a cursor without a tie-breaker
      // would drop.
      const total = await prisma.transaction.count({ where: { userId } });
      expect(seen.size).toBe(total);
      expect(cursor).toBeNull();
    });
  });

  describe("one user cannot see another's rows", () => {
    it('answers 404 for a transaction belonging to someone else', async () => {
      const otherId = randomUUID();
      const otherEmail = `e2e+${randomUUID()}@fynx.test`;

      await request(app.getHttpServer())
        .post('/api/v1/auth/signup')
        .send({
          id: otherId,
          email: otherEmail,
          password,
          fullName: 'Someone Else',
        })
        .expect(201);

      const theirTransaction = randomUUID();
      await prisma.transaction.create({
        data: {
          id: theirTransaction,
          userId: otherId,
          merchant: 'Theirs',
          category: 'Dining',
          amountMinor: 100n,
          dateTime: new Date('2026-12-20T10:00:00.000Z'),
          paymentMethod: 'Cash',
          source: 'manual',
          isIncome: false,
        },
      });

      // A real id, a real row, the wrong owner. The id being hard to guess is
      // not what protects it — the userId scope is.
      await request(app.getHttpServer())
        .delete(`/api/v1/transactions/${theirTransaction}`)
        .set('authorization', auth())
        .expect(404);

      expect(
        await prisma.transaction.findUnique({ where: { id: theirTransaction } }),
      ).not.toBeNull();

      await prisma.user.delete({ where: { id: otherId } });
    });
  });
});
