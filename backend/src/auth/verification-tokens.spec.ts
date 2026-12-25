import { Test } from '@nestjs/testing';
import { ConfigService } from '@nestjs/config';
import { createHash } from 'node:crypto';
import { AuthService } from './auth.service';
import { TokensService } from './tokens.service';
import { MailService } from '../mail/mail.service';
import { PrismaService } from '../prisma/prisma.service';

/**
 * Redeeming a link.
 *
 * The property worth pinning is single use: mail clients and corporate link
 * scanners fetch a URL more than once as a matter of course, so "find it,
 * then mark it used" would let two fetches both succeed. The claim is made
 * in one conditional update, and these tests check that the `where` carries
 * every condition rather than leaving one to be applied afterwards.
 */
describe('verification tokens', () => {
  let service: AuthService;
  let updateMany: jest.Mock;
  let findFirst: jest.Mock;
  let userUpdate: jest.Mock;
  let revokeAll: jest.Mock;

  beforeEach(async () => {
    updateMany = jest.fn().mockResolvedValue({ count: 1 });
    findFirst = jest.fn().mockResolvedValue({ userId: 'user-1' });
    userUpdate = jest.fn().mockResolvedValue({});
    revokeAll = jest.fn().mockResolvedValue(undefined);

    const module = await Test.createTestingModule({
      providers: [
        AuthService,
        {
          provide: PrismaService,
          useValue: {
            verificationToken: { updateMany, findFirst },
            user: { update: userUpdate },
          },
        },
        { provide: TokensService, useValue: { revokeAll } },
        { provide: MailService, useValue: { send: jest.fn() } },
        { provide: ConfigService, useValue: { get: () => undefined } },
      ],
    }).compile();

    service = module.get(AuthService);
  });

  describe('verifyEmail', () => {
    it('marks the address verified', async () => {
      await expect(service.verifyEmail('a-token')).resolves.toBe(true);

      expect(userUpdate).toHaveBeenCalledWith({
        where: { id: 'user-1' },
        data: { emailVerified: true },
      });
    });

    it('looks the token up by its hash, never by the token itself', async () => {
      // Only the hash is stored, so reading the database cannot mint a link.
      await service.verifyEmail('a-token');

      const { where } = updateMany.mock.calls[0][0] as {
        where: Record<string, unknown>;
      };
      expect(where.tokenHash).toBe(
        createHash('sha256').update('a-token').digest('hex'),
      );
      expect(JSON.stringify(where)).not.toContain('a-token');
    });

    it('claims the token in the same statement that finds it', async () => {
      await service.verifyEmail('a-token');

      const call = updateMany.mock.calls[0][0] as {
        where: Record<string, unknown>;
        data: Record<string, unknown>;
      };
      expect(call.where).toMatchObject({
        purpose: 'email_verification',
        usedAt: null,
      });
      expect(call.where.expiresAt).toEqual({ gt: expect.any(Date) });
      expect(call.data.usedAt).toEqual(expect.any(Date));
    });

    it('does nothing when the token was already claimed', async () => {
      updateMany.mockResolvedValue({ count: 0 });

      await expect(service.verifyEmail('spent')).resolves.toBe(false);
      expect(userUpdate).not.toHaveBeenCalled();
    });

    it('will not accept a reset token to verify an address', async () => {
      // The purpose is part of the claim, so a token minted for one flow
      // cannot be spent in the other.
      await service.verifyEmail('a-token');

      expect(updateMany.mock.calls[0][0].where.purpose).toBe(
        'email_verification',
      );
    });
  });

  describe('resetPassword', () => {
    it('stores a new hash and signs every device out', async () => {
      await expect(
        service.resetPassword('a-token', 'a-long-enough-one'),
      ).resolves.toBe(true);

      const { where, data } = userUpdate.mock.calls[0][0] as {
        where: { id: string };
        data: { passwordHash: string };
      };
      expect(where.id).toBe('user-1');
      // argon2id, and not the password itself.
      expect(data.passwordHash).toMatch(/^\$argon2id\$/);
      expect(data.passwordHash).not.toContain('a-long-enough-one');

      // Someone resetting a password often does it because another person
      // has the old one; leaving that person signed in makes it cosmetic.
      expect(revokeAll).toHaveBeenCalledWith('user-1');
    });

    it('asks for a password_reset token specifically', async () => {
      await service.resetPassword('a-token', 'a-long-enough-one');

      expect(updateMany.mock.calls[0][0].where.purpose).toBe('password_reset');
    });

    it('changes nothing when the token has gone', async () => {
      updateMany.mockResolvedValue({ count: 0 });

      await expect(
        service.resetPassword('spent', 'a-long-enough-one'),
      ).resolves.toBe(false);
      expect(userUpdate).not.toHaveBeenCalled();
      expect(revokeAll).not.toHaveBeenCalled();
    });
  });
});
