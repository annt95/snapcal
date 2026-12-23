import type { Config } from './config.js';
import type { Locale } from './prompt.js';
import { buildPrompt } from './prompt.js';
import { MODEL_RESPONSE_SCHEMA } from './schema.js';

export interface Usage {
  promptTokens?: number;
  outputTokens?: number;
  thoughtsTokens?: number;
}

export type GeminiResult =
  | { ok: true; json: unknown; usage: Usage }
  | {
      ok: false;
      code: 'upstream_timeout' | 'upstream_busy' | 'upstream_error' | 'unrecognised' | 'bad_model_output';
      usage: Usage;
      /** false: Google will not charge for this call. Absent means it may. */
      billed?: false;
    };

export interface GeminiDeps {
  fetch: typeof fetch;
}

const BLOCKED_FINISH = new Set([
  'SAFETY',
  'PROHIBITED_CONTENT',
  'BLOCKLIST',
  'SPII',
  'IMAGE_SAFETY',
  'IMAGE_PROHIBITED_CONTENT',
]);

/** Thinking counts against this too; quota.ts prices its reservation from it. */
export const MAX_OUTPUT_TOKENS = 4096;

export function geminiUrl(model: string): string {
  return `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent`;
}

// The request shape lives in this one function: Google also documents a newer
// generationConfig.responseFormat form, so a switch is a one-file change.
export function buildGeminiRequest(image: Uint8Array, locale: Locale): object {
  return {
    contents: [
      {
        role: 'user',
        parts: [
          { text: buildPrompt(locale) },
          { inlineData: { mimeType: 'image/jpeg', data: Buffer.from(image).toString('base64') } },
        ],
      },
    ],
    generationConfig: {
      responseMimeType: 'application/json',
      responseJsonSchema: MODEL_RESPONSE_SCHEMA,
      thinkingConfig: { thinkingLevel: 'LOW' },
      maxOutputTokens: MAX_OUTPUT_TOKENS,
    },
  };
}

function num(x: unknown): number | undefined {
  return typeof x === 'number' && Number.isFinite(x) ? x : undefined;
}

export async function callGemini(
  deps: GeminiDeps,
  cfg: Config,
  image: Uint8Array,
  locale: Locale,
): Promise<GeminiResult> {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), cfg.timeoutMs);
  let usage: Usage = {};
  try {
    const res = await deps.fetch(geminiUrl(cfg.model), {
      method: 'POST',
      headers: { 'x-goog-api-key': cfg.apiKey, 'content-type': 'application/json' },
      body: JSON.stringify(buildGeminiRequest(image, locale)),
      signal: controller.signal,
    });
    if (!res.ok) {
      const code = res.status === 429 ? 'upstream_busy' : 'upstream_error';
      // HTTP 4xx and 5xx are not billed: https://ai.google.dev/gemini-api/docs/billing
      return res.status >= 400 ? { ok: false, code, usage, billed: false } : { ok: false, code, usage };
    }

    const body: unknown = await res.json();
    if (typeof body !== 'object' || body === null) {
      return { ok: false, code: 'upstream_error', usage };
    }
    const b = body as Record<string, any>;
    const um = b['usageMetadata'];
    usage = {
      promptTokens: num(um?.promptTokenCount),
      outputTokens: num(um?.candidatesTokenCount),
      thoughtsTokens: num(um?.thoughtsTokenCount),
    };
    if (b['promptFeedback']?.blockReason) return { ok: false, code: 'unrecognised', usage };
    const cand = b['candidates']?.[0];
    const finish: unknown = cand?.finishReason;
    if (typeof finish === 'string' && BLOCKED_FINISH.has(finish)) {
      return { ok: false, code: 'unrecognised', usage };
    }
    if (finish !== 'STOP') return { ok: false, code: 'bad_model_output', usage };
    const parts: unknown = cand?.content?.parts;
    if (!Array.isArray(parts)) return { ok: false, code: 'bad_model_output', usage };
    const text = parts
      .filter((p) => p && p.thought !== true && typeof p.text === 'string')
      .map((p) => p.text as string)
      .join('');
    try {
      return { ok: true, json: JSON.parse(text), usage };
    } catch {
      return { ok: false, code: 'bad_model_output', usage };
    }
  } catch (e) {
    // Only the kind of failure is kept; the error text may echo request data.
    const aborted = controller.signal.aborted || (e instanceof Error && e.name === 'AbortError');
    return { ok: false, code: aborted ? 'upstream_timeout' : 'upstream_error', usage };
  } finally {
    clearTimeout(timer);
  }
}
