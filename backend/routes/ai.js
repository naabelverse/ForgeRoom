const express = require('express');
const Anthropic = require('@anthropic-ai/sdk');

const router = express.Router();

// Server-side proxy for the paid AI / catalogue APIs, so their keys live only
// in backend/.env and never ship in the client bundle (on web, every Flutter
// asset — including the app's .env — is publicly downloadable).
// authRequired and the larger JSON parser are mounted in server.js. Models and
// output caps are pinned here so a logged-in client can't pick a pricier model.

// Claude does both the photo analysis and the design plan, so one
// ANTHROPIC_API_KEY drives the whole pipeline. OpenAI is only the optional
// room render.
// Effort is left at the model default (high): accuracy of the photo survey
// and plan matters more than a few seconds of latency. max_tokens covers
// adaptive thinking plus the reply.
const CLAUDE_MODEL = 'claude-sonnet-5-5';
const MAX_TOKENS = 16000;
const IMAGE_MODEL = 'gpt-image-1';

// Built lazily so a key added to the env is picked up without code changes;
// null means "not configured" and the client falls back to demo data.
function claude() {
  return process.env.ANTHROPIC_API_KEY ? new Anthropic() : null;
}

// Claude needs the real media type; sniff it from the base64 magic bytes
// (web uploads can be PNG/WebP even though the picker asks for JPEG).
function mediaType(b64) {
  if (b64.startsWith('iVBOR')) return 'image/png';
  if (b64.startsWith('R0lGOD')) return 'image/gif';
  if (b64.startsWith('UklGR')) return 'image/webp';
  return 'image/jpeg';
}

// Sends one Claude request and replies with the Message JSON
// ({ content: [{ type: 'text', text }] , ... }), or the upstream error status.
async function askClaude(res, messages) {
  const client = claude();
  if (!client) return res.status(503).json({ error: 'AI provider not configured' });
  try {
    // Server-side fallback re-runs a safety decline on another model inside
    // the same call, so a false-positive refusal doesn't fail the design.
    const msg = await client.beta.messages.create({
      model: CLAUDE_MODEL,
      max_tokens: MAX_TOKENS,
      messages,
      betas: ['server-side-fallback-2026-07-01'],
      fallbacks: 'default',
    });
    if (msg.stop_reason === 'refusal') {
      return res.status(422).json({ error: 'The AI declined this request. Try a different photo or description.' });
    }
    res.json(msg);
  } catch (err) {
    if (err instanceof Anthropic.APIError) {
      return res.status(err.status || 502).json({ error: err.message });
    }
    throw err;
  }
}

// Relays the upstream status + JSON body verbatim. 503 when the key isn't
// configured, which the client treats as "use mock data".
async function relay(res, key, url, { headers, body }) {
  if (!key) return res.status(503).json({ error: 'AI provider not configured' });
  const upstream = await fetch(url, {
    method: body ? 'POST' : 'GET',
    headers: { ...(body && { 'Content-Type': 'application/json' }), ...headers },
    body: body && JSON.stringify(body),
  });
  res.status(upstream.status).type('application/json').send(await upstream.text());
}

// POST /api/ai/vlm  { prompt, image (base64) } -> Claude vision (room photo analysis)
router.post('/vlm', (req, res, next) => {
  const { prompt, image } = req.body;
  if (typeof prompt !== 'string' || typeof image !== 'string' || !image) {
    return res.status(400).json({ error: 'prompt and image are required' });
  }
  askClaude(res, [{
    role: 'user',
    content: [
      { type: 'image', source: { type: 'base64', media_type: mediaType(image), data: image } },
      { type: 'text', text: prompt },
    ],
  }]).catch(next);
});

// POST /api/ai/llm  { messages } -> Claude (design draft)
router.post('/llm', (req, res, next) => {
  askClaude(res, req.body.messages).catch(next);
});

// POST /api/ai/image  { prompt } -> OpenAI image generation (room render)
router.post('/image', (req, res, next) => {
  const key = process.env.OPENAI_API_KEY;
  relay(res, key, 'https://api.openai.com/v1/images/generations', {
    headers: { Authorization: `Bearer ${key}` },
    body: { model: IMAGE_MODEL, prompt: req.body.prompt, size: '1024x1024', n: 1 },
  }).catch(next);
});

// GET /api/ai/ikea?keyword=... -> Zyla IKEA product search (Malaysia)
router.get('/ikea', (req, res, next) => {
  const key = process.env.ZYLA_API_KEY;
  const keyword = encodeURIComponent(String(req.query.keyword || ''));
  relay(
    res,
    key,
    `https://zylalabs.com/api/2543/ikea+product+details+api/2557/search?keyword=${keyword}&country=my`,
    { headers: { Authorization: `Bearer ${key}` } }
  ).catch(next);
});

module.exports = router;
