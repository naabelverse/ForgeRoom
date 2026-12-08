// Generation tickets and /api/billing/me, with models stubbed (no Mongo).
const { test, before, after, beforeEach } = require('node:test');
const assert = require('node:assert/strict');

process.env.ANTHROPIC_API_KEY = '';
process.env.RAPID_API_KEY = '';
process.env.JWT_SECRET = 'test-secret';

const app = require('../server');
const { signToken } = require('../middleware/auth');
const User = require('../models/User');
const Generation = require('../models/Generation');
const Payment = require('../models/Payment');
const AppSettings = require('../models/AppSettings');

let base;
let server;
let role = 'user';
let count = 0;
let created;
let settings = {};
const USER_ID = '64b000000000000000000001';
const auth = { Authorization: `Bearer ${signToken(USER_ID)}` };

before(async () => {
  User.findById = async (id) => (id === USER_ID ? { _id: id, role, status: 'active' } : null);
  Payment.findOne = async () => null;
  AppSettings.current = async () => ({ ...AppSettings.DEFAULTS, ...settings });
  Generation.countDocuments = async () => count;
  Generation.create = async (doc) => {
    created.push(doc);
    count++;
    return { _id: 'g' + created.length, ...doc };
  };
  server = app.listen(0);
  await new Promise((r) => server.once('listening', r));
  base = `http://localhost:${server.address().port}`;
});

after(() => server.close());

beforeEach(() => {
  role = 'user';
  count = 0;
  created = [];
  settings = {};
});

const gen = (headers = auth) =>
  fetch(base + '/api/ai/generations', { method: 'POST', headers: { 'Content-Type': 'application/json', ...headers }, body: '{}' });

test('generations returns 201 with an id while designs are left', async () => {
  count = 1;
  const res = await gen();
  const body = await res.json();
  assert.equal(res.status, 201);
  assert.ok(body.generationId);
  assert.equal(body.billing.remaining, 0);
});

test('generations returns 402 quota_exceeded at 0', async () => {
  count = 2;
  const res = await gen();
  const body = await res.json();
  assert.equal(res.status, 402);
  assert.equal(body.code, 'quota_exceeded');
  assert.equal(body.billing.remaining, 0);
  assert.equal(created.length, 0);
});

test('admin always gets 201 and a plan admin row', async () => {
  role = 'admin';
  count = 99;
  assert.equal((await gen()).status, 201);
  assert.equal(created[0].plan, 'admin');
});

test('two parallel generations with one slot left: exactly one 201', async () => {
  count = 1;
  const statuses = (await Promise.all([gen(), gen()])).map((r) => r.status).sort();
  assert.deepEqual(statuses, [201, 402]);
});

test('billing/me returns the billing object and up to 5 payments', async () => {
  const rows = [{ orderNumber: 'AD1', amount: 10, status: 'paid', source: 'admin' }];
  let args;
  Payment.find = async (...a) => ((args = a), rows);
  const res = await fetch(base + '/api/billing/me', { headers: auth });
  const body = await res.json();
  assert.equal(res.status, 200);
  assert.equal(body.plan, 'free');
  assert.equal(body.quota, 2);
  assert.deepEqual(body.payments, rows);
  assert.equal(args[2].limit, 5);
});

test('billing/me requires a token', async () => {
  assert.equal((await fetch(base + '/api/billing/me')).status, 401);
});

// ---- ticket check on the AI routes ----
const aiRouter = require('../routes/ai');
const ApiUsage = require('../models/ApiUsage');
const { installGenerationStub } = require('./helpers/generationStub');
const stub = installGenerationStub(Generation);
ApiUsage.create = async () => ({});

const CALLS = {
  vlm: () => ({ path: '/api/ai/vlm', method: 'POST', body: { prompt: 'x', image: '/9j/' } }),
  llm: () => ({ path: '/api/ai/llm', method: 'POST', body: { messages: [{ role: 'user', content: 'hi' }] } }),
  image: () => ({ path: '/api/ai/image', method: 'POST', body: { prompt: 'x' } }),
  ikea: () => ({ path: '/api/ai/ikea?keyword=sofa', method: 'GET' }),
};
const call = (kind, id, headers = auth) => {
  const { path, method, body } = CALLS[kind]();
  return fetch(base + path, {
    method,
    headers: { 'Content-Type': 'application/json', ...headers, ...(id && { 'X-Generation-Id': id }) },
    body: body && JSON.stringify(body),
  });
};
const okReply = (text) => ({ stop_reason: 'end_turn', content: [{ type: 'text', text }], usage: {} });
const withClient = async (reply, fn) => {
  aiRouter.__setClient({ beta: { messages: { create: async () => reply } } });
  try { return await fn(); } finally { aiRouter.__setClient(null); }
};

test('AI routes without a ticket or with a malformed id return 403 generation_invalid', async () => {
  for (const kind of Object.keys(CALLS)) {
    for (const id of [undefined, 'nope']) {
      const res = await call(kind, id);
      assert.equal(res.status, 403, `${kind} ${id}`);
      assert.equal((await res.json()).code, 'generation_invalid');
    }
  }
});

test("another user's ticket is rejected", async () => {
  const id = stub.add({ userId: '64b0000000000000000000ff' });
  assert.equal((await call('llm', id)).status, 403);
});

test('a ticket older than 15 minutes is rejected', async () => {
  const id = stub.add({ createdAt: new Date(Date.now() - 16 * 60000) });
  assert.equal((await call('llm', id)).status, 403);
});

test('ikea and image before llm is counted are rejected', async () => {
  const id = stub.add();
  assert.equal((await call('ikea', id)).status, 403);
  assert.equal((await call('image', id)).status, 403);
});

test('llm 503 releases the ticket; vlm 503 leaves it reserved so llm still runs', async () => {
  const a = stub.add();
  assert.equal((await call('vlm', a)).status, 503);
  assert.equal(stub.rows.get(a).status, 'reserved');
  assert.equal((await call('llm', a)).status, 503);
  assert.equal(stub.rows.get(a).status, 'released');
});

test('llm success with a parseable plan counts the ticket; a second llm is rejected', async () => {
  const id = stub.add();
  await withClient(okReply('{"title":"t"}'), async () => {
    assert.equal((await call('llm', id)).status, 200);
    assert.equal(stub.rows.get(id).status, 'counted');
    assert.equal((await call('llm', id)).status, 403);
  });
});

test('llm counts any 2xx non-refusal reply, even unparseable or max_tokens', async () => {
  for (const reply of [okReply('not json'), { ...okReply('{"title"'), stop_reason: 'max_tokens' }]) {
    const id = stub.add();
    await withClient(reply, async () => {
      assert.equal((await call('llm', id)).status, 200);
      assert.equal(stub.rows.get(id).status, 'counted');
    });
  }
});

test('llm refusal (422) releases the ticket', async () => {
  const id = stub.add();
  await withClient({ stop_reason: 'refusal', usage: {} }, async () => {
    assert.equal((await call('llm', id)).status, 422);
    assert.equal(stub.rows.get(id).status, 'released');
  });
});

test('a vlm failure finishing while llm is in flight does not release the ticket', async () => {
  const id = stub.add();
  let releaseVlm, releaseLlm;
  const vlmGate = new Promise((r) => (releaseVlm = r));
  const llmGate = new Promise((r) => (releaseLlm = r));
  aiRouter.__setClient({ beta: { messages: { create: async ({ messages }) => {
    if (Array.isArray(messages[0].content)) { await vlmGate; return { stop_reason: 'refusal', usage: {} }; }
    await llmGate;
    return okReply('{"title":"t"}');
  } } } });
  try {
    const vlm = call('vlm', id);
    await new Promise((r) => setTimeout(r, 50));
    const llm = call('llm', id);
    await new Promise((r) => setTimeout(r, 50));
    releaseVlm();
    assert.equal((await vlm).status, 422);
    assert.equal(stub.rows.get(id).status, 'reserved');
    releaseLlm();
    assert.equal((await llm).status, 200);
    assert.equal(stub.rows.get(id).status, 'counted');
  } finally {
    aiRouter.__setClient(null);
  }
});

test('vlm success marks vlmOk; a second vlm and a vlm after llm are rejected', async () => {
  const a = stub.add();
  await withClient(okReply('{}'), async () => {
    assert.equal((await call('vlm', a)).status, 200);
    assert.equal(stub.rows.get(a).vlmOk, true);
    assert.equal((await call('vlm', a)).status, 403);
    const b = stub.add({ steps: { vlm: 0, llm: 1, ikea: 0, image: 0 } });
    assert.equal((await call('vlm', b)).status, 403);
  });
});

test('ikea right after llm succeeds is allowed; a fifth ikea call is rejected', async () => {
  const id = stub.add();
  await withClient(okReply('{"title":"t"}'), async () => {
    assert.equal((await call('llm', id)).status, 200);
  });
  for (let i = 0; i < 4; i++) assert.equal((await call('ikea', id)).status, 503, `ikea ${i}`); // no key: past the ticket
  assert.equal((await call('ikea', id)).status, 403);
});

test('a 400 does not burn a step', async () => {
  const id = stub.add();
  const res = await fetch(base + '/api/ai/vlm', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', ...auth, 'X-Generation-Id': id },
    body: JSON.stringify({ prompt: 'x' }),
  });
  assert.equal(res.status, 400);
  assert.equal(stub.rows.get(id).steps.vlm, 0);
});

test('a failed ticket write still returns the upstream response', async () => {
  const id = stub.add();
  const real = Generation.updateOne;
  Generation.updateOne = async () => { throw new Error('db down'); };
  try {
    await withClient(okReply('{"title":"t"}'), async () => assert.equal((await call('llm', id)).status, 200));
  } finally {
    Generation.updateOne = real;
  }
});

test('a late vlm failure does not overwrite a counted ticket', async () => {
  const id = stub.add();
  let release;
  const gate = new Promise((r) => (release = r));
  aiRouter.__setClient({ beta: { messages: { create: async ({ messages }) => {
    if (Array.isArray(messages[0].content)) { await gate; return { stop_reason: 'refusal', usage: {} }; } // vlm
    return okReply('{"title":"t"}');
  } } } });
  try {
    const vlm = call('vlm', id); // in flight, blocked on the gate
    await new Promise((r) => setTimeout(r, 50));
    assert.equal((await call('llm', id)).status, 200);
    assert.equal(stub.rows.get(id).status, 'counted');
    release();
    assert.equal((await vlm).status, 422);
    assert.equal(stub.rows.get(id).status, 'counted');
  } finally {
    aiRouter.__setClient(null);
  }
});

// ---- rerender tickets: unlock one image call and nothing else ----
// Runs fn with OPENAI_API_KEY set (and api.openai.com faked with `status`) or unset,
// so no test ever reaches the real OpenAI.
const withOpenAI = async (status, fn) => {
  const realFetch = global.fetch;
  const realKey = process.env.OPENAI_API_KEY;
  if (status) {
    process.env.OPENAI_API_KEY = 'test';
    global.fetch = (url, opts) => String(url).startsWith('https://api.openai.com/')
      ? Promise.resolve(new Response(JSON.stringify({ data: [{ b64_json: 'x' }] }), { status }))
      : realFetch(url, opts);
  } else {
    delete process.env.OPENAI_API_KEY;
  }
  try { return await fn(); } finally {
    global.fetch = realFetch;
    if (realKey === undefined) delete process.env.OPENAI_API_KEY; else process.env.OPENAI_API_KEY = realKey;
  }
};

test('generations with rerender: true creates a rerender ticket', async () => {
  const post = (body) => fetch(base + '/api/ai/generations', { method: 'POST', headers: { 'Content-Type': 'application/json', ...auth }, body: JSON.stringify(body) });
  assert.equal((await post({ rerender: true })).status, 201);
  assert.equal(created[0].kind, 'rerender');
  assert.equal((await post({})).status, 201);
  assert.ok([undefined, 'design'].includes(created[1].kind));
});

test('a rerender ticket may call image while reserved, and nothing else', () => withOpenAI(null, async () => {
  const id = stub.add({ kind: 'rerender' });
  for (const kind of ['vlm', 'llm', 'ikea']) assert.equal((await call(kind, id)).status, 403, kind);
  assert.equal((await call('image', id)).status, 503); // no key: past the ticket
  assert.equal(stub.rows.get(id).status, 'released');
}));

const rerenderImage = (id) => fetch(base + '/api/ai/image', {
  method: 'POST',
  headers: { 'Content-Type': 'application/json', ...auth, 'X-Generation-Id': id },
  body: JSON.stringify({ prompt: 'x', image: '/9j/', refs: [] }),
});

test('a rerender image 200 counts the ticket', () => withOpenAI(200, async () => {
  const id = stub.add({ kind: 'rerender' });
  assert.equal((await rerenderImage(id)).status, 200);
  assert.equal(stub.rows.get(id).status, 'counted');
}));

test("a counted rerender ticket can't call image again", () => withOpenAI(null, async () => {
  const id = stub.add({ kind: 'rerender', status: 'counted' });
  assert.equal((await call('image', id)).status, 403);
}));

test('a rerender image upstream failure releases the ticket', () => withOpenAI(500, async () => {
  const id = stub.add({ kind: 'rerender' });
  assert.equal((await rerenderImage(id)).status, 500);
  assert.equal(stub.rows.get(id).status, 'released');
}));

// ---- design tickets: a failed picture gives the design back, one retry (run 24, AE) ----
test('a design picture failure releases the ticket; a retry that works counts it again', () => withOpenAI(500, async () => {
  const id = stub.add({ status: 'counted', steps: { vlm: 1, llm: 1, ikea: 1, image: 0 } });
  assert.equal((await rerenderImage(id)).status, 500);
  assert.equal(stub.rows.get(id).status, 'released');
  await withOpenAI(200, async () => {
    assert.equal((await rerenderImage(id)).status, 200);
    assert.equal(stub.rows.get(id).status, 'counted');
    assert.equal((await rerenderImage(id)).status, 403); // two image calls at most
  });
}));

test('a design picture that works first time allows no second picture', () => withOpenAI(200, async () => {
  const id = stub.add({ status: 'counted', steps: { vlm: 1, llm: 1, ikea: 1, image: 0 } });
  assert.equal((await rerenderImage(id)).status, 200);
  assert.equal(stub.rows.get(id).status, 'counted');
  assert.equal((await rerenderImage(id)).status, 403);
}));

test('a design released before any picture (vlm or llm failed) cannot call image', () => withOpenAI(200, async () => {
  const id = stub.add({ status: 'released', steps: { vlm: 1, llm: 0, ikea: 0, image: 0 } });
  assert.equal((await rerenderImage(id)).status, 403);
}));

// ---- admin Settings: AI pause and render quality ----
test('while AI designs are paused, generations returns 503 ai_paused and starts nothing', async () => {
  settings = { aiPaused: true, pauseMessage: 'Back at 9 pm.' };
  let res = await gen();
  assert.equal(res.status, 503);
  assert.deepEqual(await res.json(), { error: 'Back at 9 pm.', code: 'ai_paused' });
  settings = { aiPaused: true, pauseMessage: '' };
  res = await gen();
  assert.match((await res.json()).error, /paused for a short while/);
  assert.equal(created.length, 0);
  settings = {};
  assert.equal((await gen()).status, 201);
});

test('the render uses the quality set on the Settings page', () => withOpenAI(200, async () => {
  const seen = [];
  const fake = global.fetch;
  global.fetch = (url, opts) => (String(url).startsWith('https://api.openai.com/') && seen.push(opts.body.get('quality')), fake(url, opts));
  try {
    await rerenderImage(stub.add({ kind: 'rerender' }));
    settings = { imageQuality: 'medium' };
    await rerenderImage(stub.add({ kind: 'rerender' }));
  } finally {
    global.fetch = fake;
  }
  assert.deepEqual(seen, ['low', 'medium']);
}));

test('an OpenAI "no credits" answer is logged with errorCode openai_credits', async () => {
  const realFetch = global.fetch;
  const rows = [];
  const answer = { status: 429, body: { error: { code: 'insufficient_quota', message: 'You exceeded your current quota' } } };
  ApiUsage.create = async (doc) => rows.push(doc);
  process.env.OPENAI_API_KEY = 'test';
  global.fetch = (url, opts) => String(url).startsWith('https://api.openai.com/')
    ? Promise.resolve(new Response(JSON.stringify(answer.body), { status: answer.status }))
    : realFetch(url, opts);
  try {
    assert.equal((await rerenderImage(stub.add({ kind: 'rerender' }))).status, 429);
    answer.status = 500;
    answer.body = { error: { message: 'server error' } };
    assert.equal((await rerenderImage(stub.add({ kind: 'rerender' }))).status, 500);
    await new Promise((r) => setImmediate(r)); // logUsage is fire-and-forget
  } finally {
    global.fetch = realFetch;
    delete process.env.OPENAI_API_KEY;
    ApiUsage.create = async () => ({});
  }
  assert.deepEqual(rows.map((r) => [r.kind, r.ok, r.errorCode]), [['image', false, 'openai_credits'], ['image', false, undefined]]);
});

// ---- admin Settings: monthly AI budget ----
const withSpend = async (fn) => {
  const orig = ApiUsage.aggregate;
  let calls = 0;
  ApiUsage.aggregate = async () => (calls++, [{ _id: 'image', n: 100 }]); // $4.50
  try { await fn(() => calls); } finally { ApiUsage.aggregate = orig; }
};

test('generations is blocked with ai_budget once the budget is reached', () => withSpend(async () => {
  settings = { aiBudget: 4.5 };
  const res = await gen();
  const text = await res.text();
  assert.equal(res.status, 503);
  assert.equal(JSON.parse(text).code, 'ai_budget');
  assert.ok(!text.includes('4.5'));
  assert.equal(created.length, 0);
}));

test('generations runs under the budget', () => withSpend(async () => {
  settings = { aiBudget: 4.51 };
  assert.equal((await gen()).status, 201);
}));

test('generations ignores a budget that is off', () => withSpend(async (calls) => {
  settings = { aiBudget: null };
  assert.equal((await gen()).status, 201);
  assert.equal(calls(), 0);
}));

test('admins are blocked by the budget too', () => withSpend(async () => {
  role = 'admin';
  settings = { aiBudget: 1 };
  assert.equal((await gen()).status, 503);
}));

test('a failed spend read never blocks designs', async () => {
  const orig = ApiUsage.aggregate;
  ApiUsage.aggregate = async () => { throw new Error('db down'); };
  const err = console.error;
  console.error = () => {};
  try {
    settings = { aiBudget: 1 };
    assert.equal((await gen()).status, 201);
  } finally { ApiUsage.aggregate = orig; console.error = err; }
});

test('the budget block shows the admin pause message', () => withSpend(async () => {
  settings = { aiBudget: 1, pauseMessage: 'Back soon' };
  const res = await gen();
  assert.equal(res.status, 503);
  assert.equal((await res.json()).error, 'Back soon');
}));
