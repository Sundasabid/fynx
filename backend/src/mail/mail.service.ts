import { Injectable, Logger, OnModuleDestroy } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { createTransport, Transporter } from 'nodemailer';
import type SMTPTransport from 'nodemailer/lib/smtp-transport';

/**
 * The only place an email is sent from.
 *
 * Two transports, chosen by whether `SMTP_URL` is set:
 *
 * - **SMTP**, for staging and production.
 * - **The log**, for a developer who has no mail account yet. The link is
 *   written to the console so sign-up and password reset can be walked
 *   end to end on a laptop with nothing configured. This is the reason the
 *   service exists in this shape: a feature that only works once somebody
 *   buys an SMTP plan is a feature nobody tests.
 *
 * The log transport refuses to run in production, where a verification link
 * in a log file is a way into an account for anyone who can read logs.
 *
 * Sending never fails a request. A person whose account was created but whose
 * email did not go out can ask for another one; a 500 on sign-up, after the
 * account already exists, leaves them unable to do either.
 */
@Injectable()
export class MailService implements OnModuleDestroy {
  private readonly logger = new Logger(MailService.name);
  private transporter: Transporter | null = null;

  constructor(private readonly config: ConfigService) {}

  private get isProduction(): boolean {
    return this.config.get<string>('NODE_ENV') === 'production';
  }

  private get from(): string {
    return this.config.get<string>('MAIL_FROM') ?? 'no-reply@fynx.app';
  }

  /** Built once, on first use: nothing connects at startup. */
  private get smtp(): Transporter | null {
    const url = this.config.get<string>('SMTP_URL');
    if (!url) return null;

    this.transporter ??= createTransport(smtpOptionsFromUrl(url));
    return this.transporter;
  }

  async onModuleDestroy(): Promise<void> {
    this.transporter?.close();
  }

  /**
   * Sends one message, reporting whether it went.
   *
   * The caller uses the answer to decide what to log, never what to return:
   * telling a caller that mail to an address failed tells them the address
   * exists, which is what the silent password-reset endpoint is for.
   */
  async send(message: MailMessage): Promise<boolean> {
    const transport = this.smtp;

    if (!transport) {
      if (this.isProduction) {
        // Not a warning. A production server with no mail configured cannot
        // verify an address or reset a password, which is an outage.
        this.logger.error(
          'SMTP_URL is not set: no verification or reset mail can be sent',
        );
        return false;
      }

      // Development only. The link is the whole point of the message, so it
      // is the whole of what is printed.
      this.logger.log(
        `[dev mail] to ${message.to}\n  ${message.subject}\n  ${message.link}`,
      );
      return true;
    }

    try {
      await transport.sendMail({
        from: this.from,
        to: message.to,
        subject: message.subject,
        text: message.text,
        html: message.html,
      });
      return true;
    } catch (error) {
      // The address is not logged: which addresses are registered here is not
      // something a log reader needs to know (audit L9).
      this.logger.error(
        `Sending "${message.subject}" failed: ${
          error instanceof Error ? error.name : 'unknown error'
        }`,
      );
      return false;
    }
  }
}

/**
 * Turns `SMTP_URL` into transport options.
 *
 * Parsed here rather than handed to nodemailer as a string so the timeouts
 * can be set: without them a provider that accepts the connection and then
 * goes quiet holds a request open until the client gives up, and sign-up is
 * one of those requests.
 *
 * `smtps://` or port 465 means TLS from the first byte; `smtp://` on 587
 * means STARTTLS, which nodemailer negotiates. Certificate checking is never
 * turned off: an SMTP session carries a password and a verification link.
 */
export function smtpOptionsFromUrl(url: string): SMTPTransport.Options {
  const parsed = new URL(url);
  const port = parsed.port ? Number(parsed.port) : 587;

  return {
    host: parsed.hostname,
    port,
    secure: parsed.protocol === 'smtps:' || port === 465,
    ...(parsed.username && {
      auth: {
        user: decodeURIComponent(parsed.username),
        pass: decodeURIComponent(parsed.password),
      },
    }),
    connectionTimeout: 10_000,
    greetingTimeout: 10_000,
    socketTimeout: 20_000,
  };
}

export interface MailMessage {
  to: string;
  subject: string;
  text: string;
  html: string;
  /** The link the message is about, for the development transport to print. */
  link: string;
}
