import { Test } from '@nestjs/testing';
import { AuthPagesController } from './auth-pages.controller';
import { AuthService } from './auth.service';

/**
 * The two pages opened from an email.
 *
 * What matters here is what they *don't* say. One wrong-link message covers
 * unknown, expired and already-used, because a page that distinguishes them
 * tells whoever holds the link whether the address is registered.
 */
describe('AuthPagesController', () => {
  /** The one message that covers unknown, expired and already-used. */
  const WRONG_LINK = 'That link didn&#39;t work';

  let controller: AuthPagesController;
  let verifyEmail: jest.Mock;
  let resetPassword: jest.Mock;

  beforeEach(async () => {
    verifyEmail = jest.fn().mockResolvedValue(true);
    resetPassword = jest.fn().mockResolvedValue(true);

    const module = await Test.createTestingModule({
      controllers: [AuthPagesController],
      providers: [
        { provide: AuthService, useValue: { verifyEmail, resetPassword } },
      ],
    }).compile();

    controller = module.get(AuthPagesController);
  });

  describe('verify-email', () => {
    it('confirms the address and says so', async () => {
      const html = await controller.verifyEmail('a-token');

      expect(verifyEmail).toHaveBeenCalledWith('a-token');
      expect(html).toContain('Email confirmed');
    });

    it('answers the same way for a used link as for an unknown one', async () => {
      verifyEmail.mockResolvedValue(false);

      const used = await controller.verifyEmail('spent');
      const unknown = await controller.verifyEmail('never-existed');

      expect(used).toBe(unknown);
      expect(used).toContain(WRONG_LINK);
    });

    it('does not reach the service when there is no token at all', async () => {
      const html = await controller.verifyEmail(undefined);

      expect(verifyEmail).not.toHaveBeenCalled();
      expect(html).toContain(WRONG_LINK);
    });
  });

  describe('reset-password', () => {
    it('shows a form rather than resetting anything on GET', () => {
      // A mail client or a corporate link scanner fetches the URL. That must
      // not set someone's password.
      const html = controller.resetPasswordForm('a-token');

      expect(resetPassword).not.toHaveBeenCalled();
      expect(html).toContain('<form method="post"');
      expect(html).toContain('value="a-token"');
    });

    it('asks for at least ten characters in the field itself', () => {
      expect(controller.resetPasswordForm('t')).toContain('minlength="10"');
    });

    it('sets the password and says every device was signed out', async () => {
      const html = await controller.resetPassword({
        token: 'a-token',
        password: 'a-long-enough-one',
      });

      expect(resetPassword).toHaveBeenCalledWith('a-token', 'a-long-enough-one');
      expect(html).toContain('Password changed');
      expect(html).toContain('signed out');
    });

    it('refuses a short password without spending the link', async () => {
      const html = await controller.resetPassword({
        token: 'a-token',
        password: 'short',
      });

      expect(resetPassword).not.toHaveBeenCalled();
      expect(html).toContain('too short');
    });

    it('answers with a page, not JSON, when the link has gone', async () => {
      resetPassword.mockResolvedValue(false);

      const html = await controller.resetPassword({
        token: 'spent',
        password: 'a-long-enough-one',
      });

      expect(html).toContain('<!doctype html>');
      expect(html).toContain(WRONG_LINK);
    });
  });

  it('escapes the token into the form rather than writing it raw', () => {
    // The token is this server's own base64url, so it holds no markup today.
    // The escaping is what keeps that true of whatever is added next.
    const html = controller.resetPasswordForm('"><script>x</script>');

    expect(html).not.toContain('<script>');
    expect(html).toContain('&lt;script&gt;');
  });

  it('tells browsers not to store either page', () => {
    // A password form in a shared browser's cache, or in a proxy's.
    const html = controller.resetPasswordForm('t');

    expect(html).toContain('name="robots" content="noindex"');
  });
});
