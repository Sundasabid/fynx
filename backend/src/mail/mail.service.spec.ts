import { Logger } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { ConfigService } from '@nestjs/config';
import { MailService, smtpOptionsFromUrl } from './mail.service';
import { passwordResetMail, verificationMail } from './mail.templates';

describe('MailService', () => {
  const build = async (
    env: Record<string, string | undefined>,
  ): Promise<MailService> => {
    const module = await Test.createTestingModule({
      providers: [
        MailService,
        {
          provide: ConfigService,
          useValue: { get: (key: string) => env[key] },
        },
      ],
    }).compile();

    return module.get(MailService);
  };

  const message = verificationMail('someone@example.com', 'https://x.test/v?t=1');

  describe('with no SMTP configured', () => {
    it('prints the link in development, so the flow can be walked', async () => {
      const log = jest.spyOn(Logger.prototype, 'log').mockImplementation();
      const service = await build({ NODE_ENV: 'development' });

      await expect(service.send(message)).resolves.toBe(true);
      expect(log).toHaveBeenCalledWith(
        expect.stringContaining('https://x.test/v?t=1'),
      );

      log.mockRestore();
    });

    it('refuses to print the link in production and reports failure', async () => {
      // A verification link in a log file is a way into an account for
      // anyone who can read logs.
      const service = await build({ NODE_ENV: 'production' });
      // Spied after the module is built: Nest logs its own startup line
      // through the same Logger, and that is not what this is about.
      const error = jest.spyOn(Logger.prototype, 'error').mockImplementation();
      const log = jest.spyOn(Logger.prototype, 'log').mockImplementation();

      await expect(service.send(message)).resolves.toBe(false);
      expect(error).toHaveBeenCalledWith(expect.stringContaining('SMTP_URL'));

      const everythingLogged = [...log.mock.calls, ...error.mock.calls]
        .flat()
        .join(' ');
      expect(everythingLogged).not.toContain(message.link);

      error.mockRestore();
      log.mockRestore();
    });
  });

  describe('smtpOptionsFromUrl', () => {
    it('uses STARTTLS on 587', () => {
      const options = smtpOptionsFromUrl('smtp://user:pw@mail.test:587');

      expect(options).toMatchObject({
        host: 'mail.test',
        port: 587,
        secure: false,
        auth: { user: 'user', pass: 'pw' },
      });
    });

    it('uses implicit TLS for smtps and for port 465', () => {
      expect(smtpOptionsFromUrl('smtps://u:p@mail.test')).toMatchObject({
        secure: true,
      });
      expect(smtpOptionsFromUrl('smtp://u:p@mail.test:465')).toMatchObject({
        secure: true,
      });
    });

    it('decodes a password with URL-escaped characters', () => {
      // Provider-generated passwords contain '@' and '/' often enough that
      // leaving them encoded would look like a wrong password.
      const options = smtpOptionsFromUrl('smtp://user:p%40ss%2Fword@mail.test');

      expect(options.auth).toMatchObject({ pass: 'p@ss/word' });
    });

    it('sets timeouts, so a silent provider cannot hold a sign-up open', () => {
      const options = smtpOptionsFromUrl('smtp://mail.test');

      expect(options.connectionTimeout).toBeGreaterThan(0);
      expect(options.greetingTimeout).toBeGreaterThan(0);
      expect(options.socketTimeout).toBeGreaterThan(0);
    });

    it('never disables certificate checking', () => {
      const options = smtpOptionsFromUrl('smtps://u:p@mail.test');

      expect(options.tls).toBeUndefined();
      expect(options.ignoreTLS).toBeUndefined();
    });
  });

  describe('templates', () => {
    const link = 'https://fynx.test/reset-password?token=abc123';

    it('put the link in both the text and the HTML part', () => {
      for (const mail of [
        verificationMail('a@b.test', link),
        passwordResetMail('a@b.test', link),
      ]) {
        expect(mail.text).toContain(link);
        expect(mail.html).toContain(link);
      }
    });

    it('say nothing about the account but the link', () => {
      const mail = passwordResetMail('a@b.test', link);

      // Not the address, not a name, not a balance: a forwarded copy of this
      // message should give away nothing.
      expect(mail.text).not.toContain('a@b.test');
      expect(mail.html).not.toContain('a@b.test');
    });

    it('tell the reader the link is single-use and expires', () => {
      for (const mail of [
        verificationMail('a@b.test', link),
        passwordResetMail('a@b.test', link),
      ]) {
        expect(mail.text).toContain('once');
        expect(mail.text).toContain('24 hours');
      }
    });

    it('escape a link rather than interpolating it raw', () => {
      const mail = verificationMail('a@b.test', 'https://x.test/?a=1&b="2"');

      expect(mail.html).toContain('&amp;');
      expect(mail.html).not.toContain('b="2"');
    });
  });
});
