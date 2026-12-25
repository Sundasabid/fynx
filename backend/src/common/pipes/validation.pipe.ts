import {
  BadRequestException,
  ValidationError,
  ValidationPipe,
  ValidationPipeOptions,
} from '@nestjs/common';

/**
 * The app's validation pipe.
 *
 * `whitelist` and `forbidNonWhitelisted` matter beyond tidiness: without them
 * a client can post `onyxPoints` or `isCompleted` alongside the fields a DTO
 * declares, and an `update({ data: body })` would write them. Stripping
 * unknown properties is what makes the server-owned columns in the schema
 * actually server-owned (audit H9).
 *
 * The error shape is the envelope's `errors` map — field name to messages —
 * so the app can show each message under the right input (CLAUDE.md
 * section 5).
 */
export function buildValidationPipe(
  options: ValidationPipeOptions = {},
): ValidationPipe {
  return new ValidationPipe({
    whitelist: true,
    forbidNonWhitelisted: true,
    transform: true,
    transformOptions: { enableImplicitConversion: false },
    stopAtFirstError: false,
    exceptionFactory: (errors) =>
      new BadRequestException({
        message: 'Validation failed',
        errors: flatten(errors),
      }),
    ...options,
  });
}

function flatten(
  errors: ValidationError[],
  prefix = '',
): Record<string, string[]> {
  const out: Record<string, string[]> = {};

  for (const error of errors) {
    const path = prefix ? `${prefix}.${error.property}` : error.property;

    if (error.constraints) {
      out[path] = Object.values(error.constraints);
    }
    if (error.children?.length) {
      Object.assign(out, flatten(error.children, path));
    }
  }

  return out;
}
