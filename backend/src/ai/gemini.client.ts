import { Injectable, Logger, ServiceUnavailableException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';

/**
 * The only place the Gemini key is used.
 *
 * Replaces the `generate-gemini-content` Supabase Edge Function. The key has
 * always been server-side — that function existed for the same reason — but
 * the prompt building, the model fallback and the JSON cleaning were still in
 * the app, and those are the parts worth moving (audit H4, H12).
 *
 * The fallback chain is the app's, unchanged: try each model in turn, wait
 * briefly on a "busy" answer, give up with a 503 when none of them answer.
 */
@Injectable()
export class GeminiClient {
  private readonly logger = new Logger(GeminiClient.name);

  /** Tried in order. */
  private static readonly MODELS = [
    'gemini-flash-latest',
    'gemini-2.0-flash',
  ];

  private static readonly ENDPOINT =
    'https://generativelanguage.googleapis.com/v1beta/models';

  private static readonly TIMEOUT_MS = 60_000;

  constructor(private readonly config: ConfigService) {}

  get isConfigured(): boolean {
    return Boolean(this.config.get<string>('GEMINI_API_KEY'));
  }

  /**
   * Sends one request, walking the model chain until something answers.
   *
   * Returns the first candidate's concatenated text. Throws 503 when every
   * model fails, which the app shows as "the assistant is busy, try again".
   */
  async generateText(request: GeminiRequest): Promise<string> {
    const apiKey = this.config.get<string>('GEMINI_API_KEY');
    if (!apiKey) {
      throw new ServiceUnavailableException('The assistant is not available');
    }

    let lastStatus: number | null = null;

    for (const model of GeminiClient.MODELS) {
      for (let attempt = 0; attempt < 2; attempt++) {
        const result = await this.callOnce(model, apiKey, request);

        if (result.kind === 'text') return result.text;

        lastStatus = result.status;

        // 429 and 503 mean "ask again"; anything else means this model will
        // not answer this request however many times it is asked.
        if (result.status !== 429 && result.status !== 503) break;

        await sleep(300 * (attempt + 1));
      }
    }

    this.logger.error(
      `Every Gemini model failed; last upstream status ${lastStatus ?? 'none'}`,
    );
    // The upstream status, the provider's name and any quota detail stay in
    // the log. A caller gets "unavailable" and nothing to act on that it
    // could not have guessed (audit H2).
    throw new ServiceUnavailableException('The assistant is busy right now');
  }

  private async callOnce(
    model: string,
    apiKey: string,
    request: GeminiRequest,
  ): Promise<{ kind: 'text'; text: string } | { kind: 'error'; status: number }> {
    const controller = new AbortController();
    const timer = setTimeout(
      () => controller.abort(),
      GeminiClient.TIMEOUT_MS,
    );

    try {
      const response = await fetch(
        `${GeminiClient.ENDPOINT}/${model}:generateContent`,
        {
          method: 'POST',
          headers: {
            'content-type': 'application/json',
            // Header rather than a query parameter, so the key cannot end up
            // in an access log or a proxy's URL history.
            'x-goog-api-key': apiKey,
          },
          body: JSON.stringify({
            contents: request.contents,
            ...(request.systemInstruction && {
              systemInstruction: {
                parts: [{ text: request.systemInstruction }],
              },
            }),
            generationConfig: {
              temperature: request.temperature ?? 0.4,
              maxOutputTokens: request.maxOutputTokens ?? 1024,
              ...(request.jsonOnly && {
                responseMimeType: 'application/json',
              }),
            },
          }),
          signal: controller.signal,
        },
      );

      if (!response.ok) {
        this.logger.warn(`${model} answered ${response.status}`);
        return { kind: 'error', status: response.status };
      }

      const text = extractText(await response.json());
      if (!text) {
        this.logger.warn(`${model} answered with no usable text`);
        return { kind: 'error', status: 502 };
      }

      return { kind: 'text', text };
    } catch (error) {
      // A timeout or a transport failure. The message is logged, never
      // returned: it can name hosts and ports.
      this.logger.warn(
        `${model} call failed: ${error instanceof Error ? error.name : 'unknown'}`,
      );
      return { kind: 'error', status: 503 };
    } finally {
      clearTimeout(timer);
    }
  }
}

export interface GeminiRequest {
  contents: Array<{
    role: 'user' | 'model';
    parts: Array<{ text?: string; inlineData?: { mimeType: string; data: string } }>;
  }>;
  systemInstruction?: string;
  temperature?: number;
  maxOutputTokens?: number;
  /** Asks the model for JSON, so the response does not need unfencing. */
  jsonOnly?: boolean;
}

function extractText(payload: unknown): string | null {
  const candidates = (payload as { candidates?: unknown }).candidates;
  if (!Array.isArray(candidates) || candidates.length === 0) return null;

  const parts = (candidates[0] as { content?: { parts?: unknown } }).content
    ?.parts;
  if (!Array.isArray(parts)) return null;

  const text = parts
    .map((part) => (part as { text?: unknown }).text)
    .filter((value): value is string => typeof value === 'string')
    .join('');

  return text.trim() || null;
}

/**
 * Strips the ```json fence some models add even when asked for JSON only.
 *
 * Returns null rather than throwing: a model that cannot produce JSON is an
 * ordinary outcome the caller reports, not an exception.
 */
export function parseJsonAnswer(text: string): Record<string, unknown> | null {
  const cleaned = text
    .replace(/^```(?:json)?/i, '')
    .replace(/```$/, '')
    .trim();

  try {
    const parsed: unknown = JSON.parse(cleaned);
    return typeof parsed === 'object' && parsed !== null && !Array.isArray(parsed)
      ? (parsed as Record<string, unknown>)
      : null;
  } catch {
    return null;
  }
}

function sleep(ms: number): Promise<void> {
  return new Promise((resolve) => setTimeout(resolve, ms));
}
