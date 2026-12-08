const express = require('express');
const Anthropic = require('@anthropic-ai/sdk');
const IkeaCache = require('../models/IkeaCache');
const ApiUsage = require('../models/ApiUsage');
const Generation = require('../models/Generation');
const AppSettings = require('../models/AppSettings');
const { estimateCost, klMonth } = require('../utils/admin');
const { getBilling } = require('../utils/plan');
const { withUserLock } = require('../utils/userLock');
const { STEP_LIMITS, TICKET_MS } = require('../utils/billing');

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
const IMAGE_MODEL = 'gpt-image-2'; // gpt-image-1 was retired

// Built lazily so a key added to the env is picked up without code changes;
// null means "not configured" and the client falls back to demo data.
function claude() {
  return testClient || (process.env.ANTHROPIC_API_KEY ? new Anthropic() : null);
}

// Test-only seam: replaces the Anthropic client with a fake exposing
// beta.messages.create(). Never called in production code.
let testClient = null;
router.__setClient = (fake) => { testClient = fake; };

// A paid call needs a live Generation ticket (X-Generation-Id) issued by
// POST /generations. One atomic update checks owner, age, step order and the
// per-step limit, and bumps the step counter, so concurrent calls can't
// exceed the limit.
const STEP_ORDER = {
  vlm: { status: 'reserved', 'steps.llm': 0, kind: { $ne: 'rerender' } },
  llm: { status: 'reserved', kind: { $ne: 'rerender' } },
  ikea: { status: 'counted', kind: { $ne: 'rerender' } },
  // A rerender ticket is reserved until its one image call settles it. A design
  // ticket gets one image call, plus one retry if that call failed (run 24, AE).
  image: { $or: [
    { status: 'counted', 'steps.image': 0, kind: { $ne: 'rerender' } },
    { status: 'released', 'steps.image': { $gt: 0 }, kind: { $ne: 'rerender' } },
    { status: 'reserved', kind: 'rerender' },
  ] },
};
const VLM_ONLY = { 'steps.llm': 0 };
const TICKET_ERROR = {
  error: 'This design session expired. Please close and reopen the app.',
  code: 'generation_invalid',
};

function ticket(kind) {
  return async (req, res, next) => {
    const id = req.get('X-Generation-Id');
    if (!/^[0-9a-f]{24}$/i.test(id || '')) return res.status(403).json(TICKET_ERROR);
    try {
      req.generation = await Generation.findOneAndUpdate(
        {
          _id: id,
          userId: req.userId,
          createdAt: { $gt: new Date(Date.now() - TICKET_MS) },
          [`steps.${kind}`]: { $lt: STEP_LIMITS[kind] },
          ...STEP_ORDER[kind],
        },
        { $inc: { [`steps.${kind}`]: 1 } },
        { new: true }
      );
    } catch (e) {
      return next(e);
    }
    if (!req.generation) return res.status(403).json(TICKET_ERROR);
    next();
  };
}

// Writes the ticket outcome. A failed write is logged and never fails the
// request: the upstream call already happened (and was paid for). Only a
// still-reserved ticket changes, so a late vlm outcome can't undo a counted one;
// `extra` narrows it further (vlm outcomes must not land once llm has started).
async function setTicket(req, fields, extra) {
  try {
    await Generation.updateOne({ _id: req.generation._id, status: 'reserved', ...extra }, fields);
  } catch (e) {
    console.error('[ticket] update failed:', e.message);
  }
}

// A design's picture failing gives the design back; a retry that works counts
// it again. Logged, never fatal, like setTicket.
// ponytail: the re-count skips the quota check, so a user who spent the freed
// slot meanwhile ends one over; check the quota here if that is ever abused.
async function settleDesignRender(req, ok) {
  try {
    await Generation.updateOne(
      { _id: req.generation._id, status: ok ? 'released' : 'counted' },
      { status: ok ? 'counted' : 'released' });
  } catch (e) {
    console.error('[ticket] update failed:', e.message);
  }
}

// Records one upstream call for the admin usage page. Fire-and-forget: a
// failed write never fails or delays the user's request.
function logUsage(fields) {
  Promise.resolve()
    .then(() => ApiUsage.create(fields))
    .catch((e) => console.error('[usage] write failed:', e.message));
}

const is2xx = (status) => status >= 200 && status < 300;

// Claude needs the real media type; sniff it from the base64 magic bytes
// (web uploads can be PNG/WebP even though the picker asks for JPEG).
function mediaType(b64) {
  if (b64.startsWith('iVBOR')) return 'image/png';
  if (b64.startsWith('R0lGOD')) return 'image/gif';
  if (b64.startsWith('UklGR')) return 'image/webp';
  return 'image/jpeg';
}

// Sends one Claude request and returns { status, body }: the Message JSON
// ({ content: [{ type: 'text', text }] , ... }) or the upstream error. The
// caller updates the ticket, then sends the response.
async function askClaude(req, kind, messages) {
  const client = claude();
  if (!client) return { status: 503, body: { error: 'AI provider not configured' } };
  const t0 = Date.now();
  const log = (ok, status, usage) => logUsage({
    kind,
    userId: req.userId,
    ok,
    status,
    ms: Date.now() - t0,
    inputTokens: usage?.input_tokens,
    outputTokens: usage?.output_tokens,
  });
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
    // ok = upstream answered 2xx; a refusal is still a paid, successful call.
    log(true, msg.stop_reason === 'refusal' ? 422 : 200, msg.usage);
    if (msg.stop_reason === 'refusal') {
      return { status: 422, body: { error: 'The AI declined this request. Try a different photo or description.' } };
    }
    return { status: 200, body: msg };
  } catch (err) {
    log(false, err instanceof Anthropic.APIError ? err.status || 502 : 500);
    if (err instanceof Anthropic.APIError) {
      return { status: err.status || 502, body: { error: err.message } };
    }
    throw err;
  }
}

// askClaude, then the ticket outcome (awaited), then the reply.
// llm: counted on any 2xx non-refusal reply (even one the app can't parse, so a
// direct caller can't get free Claude calls), else released. vlm: vlmOk on success,
// untouched on 503 (no key), else released.
async function runClaude(req, res, next, kind, messages) {
  let out;
  try {
    out = await askClaude(req, kind, messages);
  } catch (err) {
    await setTicket(req, { status: 'released' }, kind === 'vlm' ? VLM_ONLY : undefined);
    return next(err);
  }
  const { status, body } = out;
  const fields = kind === 'llm'
    ? { status: status === 200 ? 'counted' : 'released' }
    : status === 200 ? { vlmOk: true } : status === 503 ? null : { status: 'released' };
  if (fields) await setTicket(req, fields, kind === 'vlm' ? VLM_ONLY : undefined);
  res.status(status).json(body);
}

// Relays the upstream status + JSON body verbatim and returns { status, text }.
// 503 (and null) when the key isn't configured, which the client treats as
// "use mock data".
// `settle(status)` is awaited before the reply is sent.
async function relay(res, key, url, { headers, body }, settle) {
  if (!key) {
    await settle?.(503);
    res.status(503).json({ error: 'AI provider not configured' });
    return null;
  }
  const upstream = await fetch(url, {
    method: body ? 'POST' : 'GET',
    headers: { ...(body && { 'Content-Type': 'application/json' }), ...headers },
    body: body && JSON.stringify(body),
  });
  const text = await upstream.text();
  await settle?.(upstream.status);
  res.status(upstream.status).type('application/json').send(text);
  return { status: upstream.status, text };
}

// OpenAI's "no credits left" answers, so the admin alert can say so.
const creditsOut = (status, text) =>
  !is2xx(status) && /insufficient_quota|billing_hard_limit_reached/.test(text || '');

// POST /api/ai/vlm  { prompt, image (base64) } -> Claude vision (room photo analysis)
router.post('/vlm', (req, res, next) => {
  const { prompt, image } = req.body;
  if (typeof prompt !== 'string' || typeof image !== 'string' || !image) {
    return res.status(400).json({ error: 'prompt and image are required' });
  }
  next();
}, ticket('vlm'), (req, res, next) => {
  const { prompt, image } = req.body;
  runClaude(req, res, next, 'vlm', [{
    role: 'user',
    content: [
      { type: 'image', source: { type: 'base64', media_type: mediaType(image), data: image } },
      { type: 'text', text: prompt },
    ],
  }]);
});

// POST /api/ai/llm  { messages } -> Claude (design draft)
router.post('/llm', ticket('llm'), (req, res, next) => {
  runClaude(req, res, next, 'llm', req.body.messages);
});

// Product photos the render may use as references. Only IKEA's site, so a
// client can't make the server fetch arbitrary URLs.
const REF_URL = /^https:\/\/www\.ikea\.com\//;
const MAX_REFS = 4;

// POST /api/ai/image  { prompt, image?: base64 room photo, refs?: [product image urls] }
// With a photo or refs: OpenAI image edit, so the render keeps the user's room
// and shows the actual suggested products. Without: plain text-to-image.
router.post('/image', ticket('image'), async (req, res, next) => {
  const key = process.env.OPENAI_API_KEY;
  const { prompt, image } = req.body;
  const refs = (Array.isArray(req.body.refs) ? req.body.refs : [])
    .filter((u) => typeof u === 'string' && REF_URL.test(u))
    .slice(0, MAX_REFS);
  // quality pinned: the default "auto" often picks high, roughly 4x the cost. low vs medium
  // (2026-12-07, forgeroom-testers image-model-compare): ~9x fewer output tokens, half the time, room kept as well.
  // size auto: the render follows the photo's aspect, so the view isn't cropped or extended.
  // The admin Settings page can switch it to medium.
  const { imageQuality } = await AppSettings.current();
  const opts = { model: IMAGE_MODEL, prompt, size: 'auto', quality: imageQuality, n: 1 };
  let t0 = Date.now();
  const log = (status, text) => logUsage({
    kind: 'image', userId: req.userId, ok: is2xx(status), status, ms: Date.now() - t0,
    ...(creditsOut(status, text) && { errorCode: 'openai_credits' }),
  });
  // Rerender tickets are counted only on a 200 and released otherwise; design tickets likewise (settleDesignRender).
  const settle = (status) => req.generation.kind === 'rerender'
    ? setTicket(req, { status: status === 200 ? 'counted' : 'released' })
    : settleDesignRender(req, status === 200);
  try {
    if (!key || (typeof image !== 'string' && !refs.length)) {
      const out = await relay(res, key, 'https://api.openai.com/v1/images/generations', {
        headers: { Authorization: `Bearer ${key}` },
        body: opts,
      }, settle);
      if (out) log(out.status, out.text);
      return;
    }
    const form = new FormData();
    for (const [k, v] of Object.entries(opts)) form.append(k, String(v));
    if (typeof image === 'string' && image) {
      const type = mediaType(image);
      form.append('image[]', new Blob([Buffer.from(image, 'base64')], { type }), `room.${type.split('/')[1]}`);
    }
    // A product photo that fails to download is skipped, not fatal.
    const photos = await Promise.all(refs.map((u) =>
      fetch(u, { signal: AbortSignal.timeout(10000) })
        .then(async (r) => (r.ok ? new Blob([await r.arrayBuffer()], { type: 'image/jpeg' }) : null))
        .catch(() => null)));
    photos.forEach((b, i) => b && form.append('image[]', b, `product${i}.jpg`));
    t0 = Date.now(); // latency of the OpenAI call only, not the reference downloads
    const upstream = await fetch('https://api.openai.com/v1/images/edits', {
      method: 'POST',
      headers: { Authorization: `Bearer ${key}` },
      body: form,
    });
    const text = await upstream.text();
    log(upstream.status, text);
    await settle(upstream.status);
    res.status(upstream.status).type('application/json').send(text);
  } catch (err) {
    if (key) log(500);
    await settle(500);
    next(err);
  }
});

// IKEA Malaysia search via RapidAPI ("IKEA" by RapidAPI-Org). The Basic plan
// is 250 requests/month, so results are cached per keyword in Mongo for 24h.
// A cache read or write failure only costs a quota hit, never the search.
const IKEA_HOST = 'ikea10.p.rapidapi.com';

// GET /api/ai/ikea?keyword=... -> { products: [{ name, image, price, url }] } (top 3)
router.get('/ikea', (req, res, next) => {
  req.keyword = String(req.query.keyword || '').trim().toLowerCase().slice(0, 100);
  if (!req.keyword) return res.status(400).json({ error: 'keyword is required' });
  next();
}, ticket('ikea'), async (req, res, next) => {
  const key = process.env.RAPID_API_KEY;
  if (!key) return res.status(503).json({ error: 'Furniture search not configured' });
  const { keyword } = req;

  const hit = await IkeaCache.findOne({ keyword }).lean().catch(() => null);
  if (hit) {
    logUsage({ kind: 'ikea', userId: req.userId, ok: true, status: 200, ms: 0, cached: true });
    return res.json({ products: hit.products });
  }

  const t0 = Date.now();
  const log = (status) => logUsage({ kind: 'ikea', userId: req.userId, ok: is2xx(status), status, ms: Date.now() - t0 });
  try {
    const qs = new URLSearchParams({ country: 'my', language: 'en', query: keyword, page: '1', sort: 'relevance' });
    const upstream = await fetch(`https://${IKEA_HOST}/api/ikea/v1/search?${qs}`, {
      headers: { 'x-rapidapi-key': key, 'x-rapidapi-host': IKEA_HOST },
      signal: AbortSignal.timeout(15000),
    });
    log(upstream.status);
    if (!upstream.ok) return res.status(upstream.status).json({ error: 'Furniture search failed' });
    const body = await upstream.json();
    const products = (body.products || []).slice(0, 8).map((p) => ({
      name: [p.name, p.type_name].filter(Boolean).join(' '),
      image: p.image || null,
      price: p.price?.formatted || null,
      url: p.url || null,
    }));
    IkeaCache.updateOne({ keyword }, { products, cachedAt: new Date() }, { upsert: true })
      .catch((e) => console.error('IKEA cache write failed:', e.message));
    res.json({ products });
  } catch (err) {
    log(err.name === 'TimeoutError' ? 504 : 500);
    if (err.name === 'TimeoutError') return res.status(504).json({ error: 'Furniture search timed out' });
    next(err);
  }
});

const PAUSED_MESSAGE = 'New designs are paused for a short while. Please try again later.';

// Reserves one design for the caller; the lock makes check-and-create atomic.
// While an admin has paused AI designs (Settings page), no new ticket starts;
// designs already running finish.
router.post('/generations', async (req, res) => {
  try {
    const settings = await AppSettings.current();
    if (settings.aiPaused) {
      return res.status(503).json({ error: settings.pauseMessage || PAUSED_MESSAGE, code: 'ai_paused' });
    }
    // ponytail: not atomic; designs already running can pass the budget by a few cents.
    let spent = 0;
    if (settings.aiBudget != null) {
      try { spent = estimateCost(await ApiUsage.monthCalls(klMonth())); } catch (e) {
        console.error('[generations] budget check skipped:', e.message); // a failed read never blocks designs
      }
    }
    if (settings.aiBudget != null && spent >= settings.aiBudget) {
      return res.status(503).json({ error: settings.pauseMessage || PAUSED_MESSAGE, code: 'ai_budget' });
    }
    const out = await withUserLock(req.userId, async () => {
      const billing = await getBilling(req.user);
      if (billing.plan !== 'admin' && billing.remaining <= 0) return { status: 402, billing };
      const gen = await Generation.create({
        userId: req.userId,
        plan: billing.plan,
        ...(req.body?.rerender === true && { kind: 'rerender' }),
      });
      return { status: 201, generationId: gen._id, billing: await getBilling(req.user) };
    });
    if (out.status === 402) {
      return res.status(402).json({ error: 'No designs left', code: 'quota_exceeded', billing: out.billing });
    }
    res.status(201).json({ generationId: out.generationId, billing: out.billing });
  } catch (e) {
    console.error('[generations] failed:', e.message);
    res.status(500).json({ error: 'Could not start a generation' });
  }
});

module.exports = router;
