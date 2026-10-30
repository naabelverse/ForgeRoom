const express = require('express');

const router = express.Router();

// Server-side proxy for the paid AI / catalogue APIs, so their keys live only
// in backend/.env and never ship in the client bundle (on web, every Flutter
// asset — including the app's .env — is publicly downloadable).
// authRequired and the larger JSON parser are mounted in server.js. Models and
// output caps are pinned here so a logged-in client can't pick a pricier model.

const VLM_MODEL = 'gpt-4o';
const LLM_MODEL = 'claude-sonnet-4-6';
const IMAGE_MODEL = 'gpt-image-1';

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

// POST /api/ai/vlm  { messages } -> OpenAI chat completions (room photo analysis)
router.post('/vlm', (req, res, next) => {
  const key = process.env.OPENAI_API_KEY;
  relay(res, key, 'https://api.openai.com/v1/chat/completions', {
    headers: { Authorization: `Bearer ${key}` },
    body: { model: VLM_MODEL, max_tokens: 600, messages: req.body.messages },
  }).catch(next);
});

// POST /api/ai/llm  { messages } -> Anthropic messages (design draft)
router.post('/llm', (req, res, next) => {
  const key = process.env.ANTHROPIC_API_KEY;
  relay(res, key, 'https://api.anthropic.com/v1/messages', {
    headers: { 'x-api-key': key, 'anthropic-version': '2023-06-01' },
    body: { model: LLM_MODEL, max_tokens: 1500, messages: req.body.messages },
  }).catch(next);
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
