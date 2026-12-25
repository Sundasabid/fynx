import { Logger, VersioningType } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { NestFactory } from '@nestjs/core';
import helmet from 'helmet';
import { AppModule } from './app.module';
import { buildValidationPipe } from './common/pipes/validation.pipe';

async function bootstrap(): Promise<void> {
  const app = await NestFactory.create(AppModule, {
    // The app never shows a server message to a user, but a log is still the
    // place for detail, not a response body.
    logger: ['error', 'warn', 'log'],
  });

  const config = app.get(ConfigService);
  const isProduction = config.get<string>('NODE_ENV') === 'production';

  app.use(helmet());
  app.setGlobalPrefix('api');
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
  await app.listen(port);

  new Logger('Bootstrap').log(
    `Fynx API listening on :${port} (${isProduction ? 'production' : 'development'})`,
  );
}

void bootstrap();
