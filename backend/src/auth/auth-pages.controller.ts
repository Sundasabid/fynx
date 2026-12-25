import {
  Body,
  Controller,
  Get,
  Header,
  HttpCode,
  HttpStatus,
  Post,
  Query,
  VERSION_NEUTRAL,
} from '@nestjs/common';
import { Throttle } from '@nestjs/throttler';
import { Public } from '../common/decorators/public.decorator';
import { RawResponse } from '../common/decorators/raw-response.decorator';
import { AuthService } from './auth.service';
import { MIN_PASSWORD_LENGTH, ResetPasswordFormDto } from './dto/auth.dto';
import { page } from './auth-pages.html';

/**
 * The two pages a link in an email opens.
 *
 * These exist because the app sends people to their inbox and nothing more:
 * the forgot-password screen says "check your inbox", so the link has to do
 * the work on its own. A mobile app with no deep-link handler and no web
 * front end would otherwise be sending out links that lead nowhere.
 *
 * HTML rather than JSON, and outside the `/api/v1` prefix, because the
 * audience is a person in a mail client, not the app. They are the only
 * routes in this server that answer with a page, which is why they are a
 * controller of their own rather than four more methods on the API.
 *
 * Nothing here reports whether a token was unknown, expired or already used:
 * one message covers all three, so a link cannot be used to find out whether
 * an address is registered.
 */
@Controller({ path: '', version: VERSION_NEUTRAL })
@Public()
// Tighter than the API's default. These are unauthenticated, they do argon2
// work on POST, and nobody opens a reset link twenty times a minute.
@Throttle({ default: { limit: 10, ttl: 60_000 } })
export class AuthPagesController {
  constructor(private readonly auth: AuthService) {}

  @Get('verify-email')
  @RawResponse()
  @Header('content-type', 'text/html; charset=utf-8')
  // Mail clients and corporate link scanners prefetch URLs, and this one is
  // a state change on GET as a result. The alternative — a page with a
  // "confirm" button — is a worse experience for everyone to defend against
  // a prefetch that only ever verifies the address the mail went to anyway.
  @Header('cache-control', 'no-store')
  async verifyEmail(@Query('token') token?: string): Promise<string> {
    const verified = Boolean(token) && (await this.auth.verifyEmail(token!));

    return verified
      ? page({
          heading: 'Email confirmed',
          body: 'Your address is confirmed. Open Fynx and sign in.',
        })
      : page({
          heading: "That link didn't work",
          body:
            'It may have already been used, or it may have expired. Ask for ' +
            'a new one from the sign-in screen.',
        });
  }

  @Get('reset-password')
  @RawResponse()
  @Header('content-type', 'text/html; charset=utf-8')
  @Header('cache-control', 'no-store')
  // A form, not the reset itself: a link scanner that fetches this URL must
  // not set someone's password, and a GET that changes a password would let
  // it.
  resetPasswordForm(@Query('token') token?: string): string {
    if (!token) {
      return page({
        heading: "That link didn't work",
        body: 'Ask for a new one from the sign-in screen.',
      });
    }

    return page({
      heading: 'Set a new password',
      body: 'Choose a password you have not used anywhere else.',
      form: token,
    });
  }

  @Post('reset-password')
  @RawResponse()
  @HttpCode(HttpStatus.OK)
  @Header('content-type', 'text/html; charset=utf-8')
  @Header('cache-control', 'no-store')
  async resetPassword(@Body() dto: ResetPasswordFormDto): Promise<string> {
    // Checked here rather than on the DTO so the answer is a page. The form
    // asks for the same minimum, so this only fires for a browser that
    // ignored it or a hand-made POST — but the rule is the server's, not the
    // form's. Checked before the token is redeemed, so the link still works
    // for a second attempt.
    if (dto.password.length < MIN_PASSWORD_LENGTH) {
      return page({
        heading: 'That password is too short',
        body:
          `Use at least ${MIN_PASSWORD_LENGTH} characters. Open your link ` +
          'again and try once more.',
      });
    }

    const done = await this.auth.resetPassword(dto.token, dto.password);

    return done
      ? page({
          heading: 'Password changed',
          body:
            'Open Fynx and sign in with your new password. Every device ' +
            'that was signed in has been signed out.',
        })
      : page({
          heading: "That link didn't work",
          body:
            'It may have already been used, or it may have expired. Ask for ' +
            'a new one from the sign-in screen.',
        });
  }
}
