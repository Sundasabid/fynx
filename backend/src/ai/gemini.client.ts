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
   * Sends one request and returns text.
   *
   * For every caller that declares no tools. A model with no tools cannot
   * answer with a call, so this signature is honest rather than lossy.
   */
  async generateText(request: GeminiRequest): Promise<string> {
    const answer = await this.generate(request);

    if (answer.kind !== 'text') {
      // Only reachable if a caller declares tools and then asks for text.
      this.logger.error('A tool call came back where text was expected');
      throw new ServiceUnavailableException('The assistant is busy right now');
    }

    return answer.text;
  }

  /**
   * Sends one request, walking the model chain until something answers.
   *
   * Returns the first candidate's text, or the function call it made. Throws
   * 503 when every model fails, which the app shows as "the assistant is
   * busy, try again".
   */
  async generate(request: GeminiRequest): Promise<GeminiAnswer> {
    const apiKey = this.config.get<string>('GEMINI_API_KEY');
    if (!apiKey) {
      throw new ServiceUnavailableException('The assistant is not available');
    }

    let lastStatus: number | null = null;

    for (const model of GeminiClient.MODELS) {
      for (let attempt = 0; attempt < 2; attempt++) {
        const result = await this.callOnce(model, apiKey, request);

        if (result.kind !== 'error') return result;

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
  ): Promise<GeminiAnswer | { kind: 'error'; status: number }> {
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
            ...(request.tools && {
              tools: [{ functionDeclarations: request.tools }],
              // The model decides whether to call one. Forcing a call would
              // make it invent a change out of a question, which is the
              // failure mode a confirmation sheet exists to catch — better
              // not to create it in the first place.
              toolConfig: { functionCallingConfig: { mode: 'AUTO' } },
            }),
            generationConfig: {
              temperature: request.temperature ?? 0.4,
              maxOutputTokens: request.maxOutputTokens ?? 1024,
              // Not with tools: the two are mutually exclusive upstream, and
              // a declared tool already constrains the shape of an answer.
              ...(request.jsonOnly &&
                !request.tools && {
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

      const payload: unknown = await response.json();

      // A call is read first: a model that asks for one often adds a line of
      // text beside it, and the call is the part that matters.
      const call = extractCall(payload);
      if (call) return call;

      const text = extractText(payload);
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
  /**
   * Function declarations the model may call. Declaring these lets it answer
   * with a call instead of text; what happens to that call is the caller's
   * business, and in this server it becomes a proposal, never an action
   * (see `chat-tools.ts`).
   */
  tools?: readonly unknown[];
}

export type GeminiAnswer =
  | { kind: 'text'; text: string }
  | { kind: 'call'; name: string; args: Record<string, unknown> };

/**
 * Reads a function call out of the first candidate, if it made one.
 *
 * The arguments are returned exactly as they arrived, as `unknown` values in
 * a plain object: they are a model's claim about what the user wants, and
 * `chat-tools.ts` is where that claim is checked.
 */
function extractCall(
  payload: unknown,
): { kind: 'call'; name: string; args: Record<string, unknown> } | null {
  const parts = firstParts(payload);
  if (!parts) return null;

  for (const part of parts) {
    const call = (part as { functionCall?: unknown }).functionCall;
    if (!call || typeof call !== 'object') continue;

    const { name, args } = call as { name?: unknown; args?: unknown };
    if (typeof name !== 'string' || !name) continue;

    return {
      kind: 'call',
      name,
      args:
        typeof args === 'object' && args !== null && !Array.isArray(args)
          ? (args as Record<string, unknown>)
          : {},
    };
  }

  return null;
}

function firstParts(payload: unknown): unknown[] | null {
  const candidates = (payload as { candidates?: unknown }).candidates;
  if (!Array.isArray(candidates) || candidates.length === 0) return null;

  const parts = (candidates[0] as { content?: { parts?: unknown } }).content
    ?.parts;
  return Array.isArray(parts) ? parts : null;
}

function extractText(payload: unknown): string | null {
  const parts = firstParts(payload);
  if (!parts) return null;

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
