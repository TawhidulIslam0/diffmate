import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import {
  explanationRequestSchema,
  generateAiExplanation,
  type ExplanationRequest,
} from './gemini_explanation';

const request: ExplanationRequest = {
  changes: [
    { type: 'replacement', original: 'old wording', revised: 'new wording' },
    { type: 'addition', revised: 'added clause' },
  ],
  omittedChangeCount: 0,
};

function providerResponse(result: unknown): Response {
  return new Response(JSON.stringify({
    candidates: [{
      content: { parts: [{ text: JSON.stringify(result) }] },
    }],
  }), { status: 200 });
}

describe('Gemini change explanations', () => {
  beforeEach(() => {
    vi.stubEnv('GEMINI_API_KEY', 'test-key');
    vi.stubEnv('GEMINI_API_DATA_TIER', 'paid');
    vi.stubEnv('NODE_ENV', 'test');
  });

  afterEach(() => vi.unstubAllEnvs());

  it('validates bounded change snippets', () => {
    expect(explanationRequestSchema.safeParse(request).success).toBe(true);
    expect(explanationRequestSchema.safeParse({
      ...request,
      changes: Array.from({ length: 21 }, () => request.changes[0]),
    }).success).toBe(false);
    expect(explanationRequestSchema.safeParse({
      changes: [{ type: 'removal', original: 'x'.repeat(401) }],
      omittedChangeCount: 0,
    }).success).toBe(false);
    expect(explanationRequestSchema.safeParse({
      changes: [{ type: 'removal', original: '😀'.repeat(400) }],
      omittedChangeCount: 0,
    }).success).toBe(true);
    expect(explanationRequestSchema.safeParse({
      changes: [{ type: 'removal', original: '😀'.repeat(401) }],
      omittedChangeCount: 0,
    }).success).toBe(false);
  });

  it('sends only supplied changed snippets and validates model output', async () => {
    const fetcher: typeof fetch = async (_url, init) => {
      expect(new Headers(init?.headers).get('x-goog-api-key')).toBe('test-key');
      const body = JSON.parse(String(init?.body));
      expect(body.contents[0].parts[0].text).toContain('old wording');
      expect(body.contents[0].parts[0].text).not.toContain('unchanged secret');
      expect(body.generationConfig.maxOutputTokens).toBe(300);
      return providerResponse({
        summary: 'A phrase was updated and a clause was added.',
        details: ['“old wording” was replaced with “new wording”.'],
      });
    };

    await expect(generateAiExplanation(request, fetcher)).resolves.toEqual({
      summary: 'A phrase was updated and a clause was added.',
      details: ['“old wording” was replaced with “new wording”.'],
    });
  });

  it('refuses free-tier requests in production', async () => {
    vi.stubEnv('GEMINI_API_DATA_TIER', 'free-dev');
    vi.stubEnv('NODE_ENV', 'production');
    const fetcher: typeof fetch = async () => {
      throw new Error('must not call the provider');
    };

    await expect(generateAiExplanation(request, fetcher)).rejects.toMatchObject({
      statusCode: 503,
    });
  });

  it('requires audience eligibility confirmation in production', async () => {
    vi.stubEnv('GEMINI_API_DATA_TIER', 'paid');
    vi.stubEnv('NODE_ENV', 'production');
    const fetcher: typeof fetch = async () => {
      throw new Error('must not call the provider');
    };

    await expect(generateAiExplanation(request, fetcher)).rejects.toMatchObject({
      statusCode: 503,
    });
  });

  it('rejects invalid provider output instead of returning a fallback', async () => {
    const fetcher: typeof fetch = async () => providerResponse({
      summary: '',
      details: [],
    });

    await expect(generateAiExplanation(request, fetcher)).rejects.toMatchObject({
      statusCode: 502,
    });
  });
});
