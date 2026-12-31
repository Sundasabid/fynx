import { Logger, VersioningType } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { NestFactory } from '@nestjs/core';
import { json, urlencoded } from 'express';
import helmet from 'helmet';
import { AppModule } from './app.module';
import { buildValidationPipe } from './common/pipes/validation.pipe';
import { MAX_VOICE_BODY_BYTES } from './ai/voice-audio';

async function bootstrap(): Promise<void> {
  const app = await NestFactory.create(AppModule, {
    // The app never shows a server message to a user, but a log is still the
    // place for detail, not a response body.
    logger: ['error', 'warn', 'log'],
  });

  const config = app.get(ConfigService);
  const isProduction = config.get<string>('NODE_ENV') === 'production';

  app.use(helmet());

  // Body ceilings. Every route but one carries a small JSON object, so the
  // default stays tight: a 6 MB allowance everywhere would let any caller
  // make the server parse 6 MB per request, which costs nothing to send and
  // real memory to read.
  //
  // The voice route is the exception — it carries a base64 recording — so it
  // gets its own, larger ceiling, mounted first because the body parser only
  // reads a request once and the first matching mount wins.
  app.use(
    '/api/v1/ai/voice/extract',
    json({ limit: MAX_VOICE_BODY_BYTES }),
  );
  app.use(json({ limit: '256kb' }));
  // The reset form is the only form-encoded body in the server, and it holds
  // two short strings.
  app.use(urlencoded({ extended: false, limit: '8kb' }));

  // The two pages opened from an email sit outside the prefix and outside
  // versioning, so the link in the message reads `/verify-email` rather than
  // `/api/v1/auth/verify-email`. A link a person is asked to trust should
  // look like one.
  app.setGlobalPrefix('api', {
    exclude: ['verify-email', 'reset-password'],
  });
  app.enableVersioning({ type: VersioningType.URI, defaultVersion: '1' });
  app.useGlobalPipes(buildValidationPipe());

  // No CORS allowance: the only client is a mobile app, which is not subject
  // to CORS at all. Adding an origin here would only be for a web client that
  // does not exist yet.
  app.enableCors({ origin: false });

  // Lets the process finish in-flight requests and close the database pool
  // when the container is told to stop.
  app.enableShutdownHooks();

  const port = config.get<number>('PORT') ?? 3000;
  // 0.0.0.0 explicitly: inside a container, a server bound to localhost is
  // unreachable from the platform's own health check and from the internet.
  await app.listen(port, '0.0.0.0');

  new Logger('Bootstrap').log(
    `Fynx API listening on :${port} (${isProduction ? 'production' : 'development'})`,
  );
}

void bootstrap();
