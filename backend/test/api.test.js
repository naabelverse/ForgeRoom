// Route tests against the real app wiring, with no database and no AI key.
// Run: npm test
const { test, before, after } = require('node:test');
const assert = require('node:assert/strict');

// Set before server.js loads dotenv (dotenv never overrides existing vars),
// so a real key in backend/.env can't make these tests call a paid API.
process.env.ANTHROPIC_API_KEY = '';
process.env.RAPID_API_KEY = '';
process.env.JWT_SECRET = 'test-secret';

const app = require('../server');
const { signToken } = require('../middleware/auth');
const Feedback = require('../models/Feedback');
const IkeaCache = require('../models/IkeaCache');
const User = require('../models/User');
const ApiUsage = require('../models/ApiUsage');
const Generation = require('../models/Generation');
const Design = require('../models/Design');
const AppSettings = require('../models/AppSettings');
const AppEvent = require('../models/AppEvent');
const { installGenerationStub } = require('./helpers/generationStub');
const { parseImageId } = require('../utils/admin');

let base;
let server;
const saved = [];
const userUpdates = [];
const events = []; // what the stubbed AppEvent.create received
const USER_ID = '64b000000000000000000001';
const auth = { Authorization: `Bearer ${signToken(USER_ID)}` };
const tickets = installGenerationStub(Generation);
// Headers with a fresh ticket; `counted` is the state ikea and image need.
const withTicket = (fields) => ({ ...auth, 'X-Generation-Id': tickets.add(fields) });
const activeUser = async (id) => (id === USER_ID ? { _id: id, role: 'user', status: 'active' } : null);

before(async () => {
  Feedback.create = async (doc) => saved.push(doc); // no Mongo in tests
  User.findById = activeUser; // authRequired loads the user on every request
  ApiUsage.create = async () => ({});
  User.updateOne = async (...a) => { userUpdates.push(a); return {}; };
  AppEvent.create = async (e) => (events.push(e), {});
  AppEvent.insertMany = async () => [];
  AppEvent.deleteMany = async () => ({});
  AppSettings.current = async () => ({ ...AppSettings.DEFAULTS });
  server = app.listen(0);
  await new Promise((r) => server.once('listening', r));
  base = `http://localhost:${server.address().port}`;
});

after(() => server.close());

const post = (path, body, headers = auth) =>
  fetch(base + path, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', ...headers },
    body: JSON.stringify(body),
  });

test('health is public', async () => {
  const res = await fetch(base + '/health');
  assert.equal(res.status, 200);
});

test('AI and feedback routes require a valid token', async () => {
  for (const path of ['/api/ai/vlm', '/api/ai/llm', '/api/feedback', '/api/support']) {
    assert.equal((await post(path, {}, {})).status, 401, `${path} without token`);
    assert.equal(
      (await post(path, {}, { Authorization: 'Bearer not-a-jwt' })).status,
      401,
      `${path} with bad token`
    );
  }
});

test('/api/ai/vlm validates the body before calling the AI', async () => {
  assert.equal((await post('/api/ai/vlm', { prompt: 'x' }, withTicket())).status, 400);
  assert.equal((await post('/api/ai/vlm', { image: '/9j/' }, withTicket())).status, 400);
});

test('/api/ai returns 503 (client demo fallback) when no key is configured', async () => {
  assert.equal((await post('/api/ai/vlm', { prompt: 'x', image: '/9j/' }, withTicket())).status, 503);
  assert.equal(
    (await post('/api/ai/llm', { messages: [{ role: 'user', content: 'hi' }] }, withTicket())).status,
    503
  );
  process.env.OPENAI_API_KEY = '';
  assert.equal(
    (await post('/api/ai/image', { prompt: 'x', image: '/9j/', refs: ['https://evil.test/a.jpg'] }, withTicket({ status: 'counted' }))).status,
    503
  );
});

test('/api/feedback saves a valid rating with a trimmed comment', async () => {
  saved.length = 0;
  const res = await post('/api/feedback', { rating: 5, comment: '  great app  ' });
  assert.equal(res.status, 201);
  assert.deepEqual(saved, [
    { userId: '64b000000000000000000001', rating: 5, comment: 'great app' },
  ]);
});

test('/api/feedback rejects bad ratings and long comments', async () => {
  saved.length = 0;
  for (const body of [
    {},
    { rating: 0 },
    { rating: 6 },
    { rating: 3.5 },
    { rating: '5' },
    { rating: 4, comment: 'x'.repeat(1001) },
  ]) {
    assert.equal((await post('/api/feedback', body)).status, 400, JSON.stringify(body).slice(0, 40));
  }
  assert.equal(saved.length, 0);
});

test('/api/support validates, emails + saves, fails only when both fail, and rate-limits', async () => {
  const mailer = require('../utils/mailer');
  const SupportMessage = require('../models/SupportMessage');
  const [realSend, realCreate] = [mailer.sendSupportEmail, SupportMessage.create];
  const sent = [];
  const rows = [];
  const ok = (m) => sent.push(m);
  const boom = (what) => async () => { throw new Error(`${what} down`); };
  User.findById = async (id) => ({ _id: id, name: 'Aina', email: 'aina@example.com', role: 'user', status: 'active' });
  try {
    mailer.sendSupportEmail = async (m) => ok(m);
    SupportMessage.create = async (doc) => rows.push(doc);
    for (const body of [{}, { topic: 'bug' }, { topic: 'nope', message: 'hi' }, { topic: 'toString', message: 'hi' },
      { topic: 'bug', message: '   ' }, { topic: 'bug', message: 'x'.repeat(2001) }]) {
      assert.equal((await post('/api/support', body)).status, 400, JSON.stringify(body).slice(0, 40));
    }
    assert.equal(sent.length + rows.length, 0);

    assert.equal((await post('/api/support', { topic: 'bug', message: '  Render failed  ' })).status, 201);
    assert.equal(sent[0].topic, 'Bug');
    assert.equal(sent[0].message, 'Render failed');
    assert.equal(sent[0].user.email, 'aina@example.com');
    assert.deepEqual(rows[0], { userId: USER_ID, topic: 'bug', message: 'Render failed', emailed: true });
    assert.equal((await post('/api/support', { topic: 'payment', message: 'Refund FR1' })).status, 201);
    assert.equal(rows.at(-1).topic, 'payment');
    rows.pop();

    // Email down: still saved (emailed: false), so the user sees success.
    mailer.sendSupportEmail = boom('Resend');
    assert.equal((await post('/api/support', { topic: 'idea', message: 'hi' })).status, 201);
    assert.equal(rows[1].emailed, false);

    // Database down but email sent: success. Both down: 502 naming the address.
    mailer.sendSupportEmail = async (m) => ok(m);
    SupportMessage.create = boom('db');
    assert.equal((await post('/api/support', { topic: 'idea', message: 'hi' })).status, 201);
    mailer.sendSupportEmail = boom('Resend');
    const failed = await post('/api/support', { topic: 'idea', message: 'hi' });
    assert.equal(failed.status, 502);
    assert.match((await failed.json()).error, /support@naabel\.com/);

    // 5 per hour: four 201s above, the 400s and the 502 didn't count.
    mailer.sendSupportEmail = async (m) => ok(m);
    SupportMessage.create = async (doc) => rows.push(doc);
    assert.equal((await post('/api/support', { topic: 'design', message: 'hi' })).status, 201);
    assert.equal((await post('/api/support', { topic: 'design', message: 'hi' })).status, 429);
  } finally {
    mailer.sendSupportEmail = realSend;
    SupportMessage.create = realCreate;
    User.findById = activeUser;
  }
});

test('/api/ai/ikea requires auth and returns 503 without a RapidAPI key', async () => {
  assert.equal((await fetch(base + '/api/ai/ikea?keyword=sofa')).status, 401);
  assert.equal((await fetch(base + '/api/ai/ikea?keyword=sofa', { headers: withTicket({ status: 'counted' }) })).status, 503);
});

test('/api/ai/ikea serves a Mongo cache hit without calling RapidAPI', async () => {
  const products = [{ name: 'KIVIK sofa', image: null, price: 'RM449', url: null }];
  const queried = [];
  IkeaCache.findOne = (q) => (queried.push(q), { lean: async () => ({ products }) });
  process.env.RAPID_API_KEY = 'unused'; // a real fetch with this key would fail the test
  try {
    const res = await fetch(base + '/api/ai/ikea?keyword=%20Sofa%20', { headers: withTicket({ status: 'counted' }) });
    assert.equal(res.status, 200);
    assert.deepEqual(await res.json(), { products });
    assert.deepEqual(queried, [{ keyword: 'sofa' }]);
  } finally {
    process.env.RAPID_API_KEY = '';
  }
});

test('a suspended user is rejected on authed routes', async () => {
  User.findById = async (id) => ({ _id: id, role: 'user', status: 'suspended' });
  try {
    const res = await post('/api/feedback', { rating: 5 });
    assert.equal(res.status, 403);
    assert.deepEqual(await res.json(), { error: 'Account suspended' });
  } finally {
    User.findById = activeUser;
  }
});

test('a token for a deleted user is rejected', async () => {
  User.findById = async () => null;
  try {
    assert.equal((await post('/api/feedback', { rating: 5 })).status, 401);
  } finally {
    User.findById = activeUser;
  }
});

test('login refuses a suspended account', async () => {
  const findOne = User.findOne;
  User.findOne = async () => ({ _id: USER_ID, status: 'suspended', verifyPassword: async () => true });
  try {
    const res = await post('/api/auth/login', { email: 'a@b.co', password: 'password1' }, {});
    assert.equal(res.status, 403);
    assert.deepEqual(await res.json(), { error: 'Account suspended' });
  } finally {
    User.findOne = findOne;
  }
});

test('wrong password and unknown email log a masked login_failed', async () => {
  const { findOne } = User;
  events.length = 0;
  User.findOne = async ({ email }) => (email === 'aisyah@gmail.com'
    ? { _id: USER_ID, status: 'active', verifyPassword: async () => false } : null);
  try {
    await post('/api/auth/login', { email: 'Aisyah@Gmail.com', password: 'bad' }, {});
    await post('/api/auth/login', { email: 'ghost@x.co', password: 'bad' }, {});
    assert.deepEqual(events.map((e) => [e.type, String(e.userId), e.label]),
      [['login_failed', USER_ID, 'a***@gmail.com'], ['login_failed', 'null', 'g***@x.co']]);
    assert.ok(!JSON.stringify(events).includes('aisyah@gmail.com'));
    events.length = 0;
    await post('/api/auth/login', { email: ' Aisyah@x.com', password: 'bad' }, {});
    assert.equal(events[0].label, 'a***@x.com');
  } finally { User.findOne = findOne; }
});

test('request-otp logs password_reset_request only after the email is sent', async () => {
  const Otp = require('../models/Otp');
  const orig = [User.findOne, Otp.deleteMany, Otp.hashCode, Otp.create, global.fetch];
  const env = [process.env.RESEND_API_KEY, process.env.MAIL_FROM];
  User.findOne = async () => ({ _id: USER_ID });
  Otp.deleteMany = async () => ({});
  Otp.hashCode = async () => 'h';
  Otp.create = async () => ({});
  const realFetch = global.fetch;
  global.fetch = (url, init) => (String(url) === 'https://api.resend.com/emails'
    ? Promise.resolve(new Response('{}', { status: 200 })) : realFetch(url, init));
  events.length = 0;
  try {
    process.env.RESEND_API_KEY = '';
    assert.equal((await post('/api/auth/forgot-password/request-otp', { email: 'Aisyah@gmail.com' }, {})).status, 500);
    assert.equal(events.length, 0);
    process.env.RESEND_API_KEY = 're_test';
    process.env.MAIL_FROM = 'ForgeRoom <no-reply@example.com>';
    assert.equal((await post('/api/auth/forgot-password/request-otp', { email: 'Aisyah@gmail.com' }, {})).status, 200);
    assert.deepEqual(events.map((e) => [e.type, e.label]), [['password_reset_request', 'a***@gmail.com']]);
  } finally {
    [User.findOne, Otp.deleteMany, Otp.hashCode, Otp.create, global.fetch] = orig;
    ['RESEND_API_KEY', 'MAIL_FROM'].forEach((k, i) => {
      if (env[i] === undefined) delete process.env[k]; else process.env[k] = env[i];
    });
  }
});

test('DELETE /api/auth/me needs the password, refuses admins, then wipes the account', async () => {
  const Design = require('../models/Design');
  const Image = require('../models/Image');
  const Otp = require('../models/Otp');
  const SupportMessage = require('../models/SupportMessage');
  const Generation = require('../models/Generation');
  const Payment = require('../models/Payment');
  const models = [Design, Image, Feedback, Otp, SupportMessage, Generation, AppEvent];
  const orig = models.map((m) => m.deleteMany);
  const origDeleteOne = User.deleteOne;
  const wiped = [];
  models.forEach((m) => (m.deleteMany = async () => (wiped.push(m.modelName), { deletedCount: 0 })));
  User.deleteOne = async () => wiped.push('User');
  const origUnlink = ApiUsage.updateMany;
  const unlinked = [];
  ApiUsage.updateMany = async (filter, update) => unlinked.push([filter, update]);
  const origPay = Payment.updateMany;
  const payUnlinked = [];
  Payment.updateMany = async (filter, update) => payUnlinked.push([filter, update]);
  let role = 'user';
  let passwordHash = 'h';
  User.findById = async (id) => ({
    _id: id, email: 'a@b.co', role, status: 'active', passwordHash,
    verifyPassword: async (p) => p === 'right',
  });
  const del = (body) => fetch(base + '/api/auth/me', {
    method: 'DELETE',
    headers: { 'Content-Type': 'application/json', ...auth },
    body: JSON.stringify(body),
  });
  try {
    assert.equal((await del({})).status, 400);
    assert.equal((await del({ password: 'wrong' })).status, 401);
    role = 'admin';
    assert.equal((await del({ password: 'right' })).status, 403);
    assert.deepEqual(wiped, []);
    role = 'user';
    events.length = 0;
    assert.equal((await del({ password: 'right' })).status, 200);
    assert.deepEqual(events.at(-1), { type: 'account_deleted', meta: { by: 'self', designs: 0 }, platform: 'unknown', appVersion: '' });
    assert.deepEqual(wiped.sort(), ['AppEvent', 'Design', 'Feedback', 'Generation', 'Image', 'Otp', 'SupportMessage', 'User']);
    // Payments stay for revenue but lose the link too.
    assert.equal(payUnlinked.length, 1);
    assert.deepEqual(payUnlinked[0][1], { $unset: { userId: 1 } });
    // Usage rows stay for cost totals but lose the link to the deleted user.
    assert.equal(unlinked.length, 1);
    assert.deepEqual(unlinked[0][1], { $unset: { userId: 1 } });
    passwordHash = undefined; // Google-only account: no password to re-enter
    assert.equal((await del({})).status, 200);
    // A failed tracking write after the user is gone must not turn the delete into a 500.
    const create = AppEvent.create;
    AppEvent.create = async () => { throw new Error('x'); };
    try { assert.equal((await del({ password: 'right' })).status, 200); } finally { AppEvent.create = create; }
  } finally {
    models.forEach((m, i) => (m.deleteMany = orig[i]));
    User.deleteOne = origDeleteOne;
    ApiUsage.updateMany = origUnlink;
    Payment.updateMany = origPay;
    User.findById = activeUser;
  }
});

test('POST /api/auth/change-password checks input and the current password, then saves a new hash', async () => {
  let passwordHash = await User.hashPassword('Old#Pass1');
  let tokenVersion = 0;
  let saves = 0;
  User.findById = async (id) => {
    const user = new User({ _id: id, name: 'A', email: 'a@b.co', role: 'user', status: 'active', passwordHash, tokenVersion });
    user.save = async () => (saves++, (passwordHash = user.passwordHash), (tokenVersion = user.tokenVersion));
    return user;
  };
  const change = (currentPassword, newPassword) =>
    post('/api/auth/change-password', { currentPassword, newPassword });
  try {
    assert.equal((await change('', 'New#Pass1')).status, 400); // missing field
    assert.equal((await change('Old#Pass1', 'short')).status, 400); // under 8 chars
    assert.equal((await change('Wrong#Pass1', 'New#Pass1')).status, 401);
    assert.equal((await change('Old#Pass1', 'Old#Pass1')).status, 400); // same as current
    assert.equal(saves, 0);

    const ok = await change('Old#Pass1', 'New#Pass1');
    assert.equal(ok.status, 200);
    assert.equal(saves, 1);
    // Other devices' tokens stop working; this device gets a fresh one.
    const { token } = await ok.json();
    const me = (headers) => fetch(base + '/api/auth/me', { headers });
    assert.equal((await me(auth)).status, 401);
    const fresh = { Authorization: `Bearer ${token}` };
    assert.equal((await me(fresh)).status, 200);
    const saved = new User({ passwordHash });
    assert.equal(await saved.verifyPassword('New#Pass1'), true);
    assert.equal(await saved.verifyPassword('Old#Pass1'), false);

    passwordHash = null; // Google-only account
    assert.equal((await post('/api/auth/change-password', { currentPassword: 'anything', newPassword: 'New#Pass2' }, fresh)).status, 400);
    assert.equal(saves, 1);
  } finally {
    User.findById = activeUser;
  }
});

test('PATCH /api/auth/me validates the name and avatar, trims and saves', async () => {
  let stored = { name: 'Old Name', avatarUrl: 'https://x/old.png' };
  let saves = 0;
  User.findById = async (id) => {
    const user = new User({ _id: id, email: 'a@b.co', role: 'user', status: 'active', ...stored });
    user.save = async () => (saves++, (stored = { name: user.name, avatarUrl: user.avatarUrl }));
    return user;
  };
  const patch = (body) =>
    fetch(base + '/api/auth/me', {
      method: 'PATCH',
      headers: { 'Content-Type': 'application/json', ...auth },
      body: JSON.stringify(body),
    });
  try {
    assert.equal((await patch({})).status, 400); // no name
    assert.equal((await patch({ name: '   ' })).status, 400);
    assert.equal((await patch({ name: 'A'.repeat(81) })).status, 400);
    assert.equal((await patch({ name: 'Aina Zahra', avatarUrl: 42 })).status, 400);
    for (const bad of ['javascript:alert(1)', 'not a url', 'data:image/png;base64,AA', 'https://x/' + 'a'.repeat(2048)]) {
      assert.equal((await patch({ name: 'Aina Zahra', avatarUrl: bad })).status, 400, bad);
    }
    assert.equal(saves, 0);

    const res = await patch({ name: '  Aina Zahra  ' }); // no avatarUrl: photo kept
    assert.equal(res.status, 200);
    const { user } = await res.json();
    assert.equal(user.name, 'Aina Zahra');
    assert.equal(user.passwordHash, undefined); // never sent to the client
    assert.deepEqual(stored, { name: 'Aina Zahra', avatarUrl: 'https://x/old.png' });

    assert.equal((await patch({ name: 'Aina Zahra', avatarUrl: ' https://x/new.png ' })).status, 200);
    assert.equal(stored.avatarUrl, 'https://x/new.png');
    assert.equal((await patch({ name: 'Aina Zahra', avatarUrl: null })).status, 200);
    assert.equal(stored.avatarUrl, null); // photo removed
  } finally {
    User.findById = activeUser;
  }
});

test('PATCH rating validates, checks the owner and saves', async () => {
  const Design = require('../models/Design');
  const realFindOne = Design.findOne;
  const ID = '64b0000000000000000000d2';
  let saved;
  Design.findOne = async (q) => {
    if (q._id === 'not-an-id') throw Object.assign(new Error('cast'), { name: 'CastError' });
    if (q._id !== ID || q.userId !== USER_ID) return null;
    const d = new Design({ _id: ID, userId: USER_ID, ...(saved ? { rating: saved } : {}) });
    d.save = async () => { saved = d.rating.toObject(); return d; };
    return d;
  };
  const patch = (id, body) =>
    fetch(`${base}/api/designs/${id}/rating`, {
      method: 'PATCH', headers: { 'Content-Type': 'application/json', ...auth }, body: JSON.stringify(body),
    });
  try {
    assert.equal((await patch(ID, { value: 'meh' })).status, 400);
    assert.equal((await patch('64b0000000000000000000ff', { value: 'up' })).status, 404);
    assert.equal((await patch('not-an-id', { value: 'up' })).status, 404);
    let res = await patch(ID, { value: 'down', reasons: ['over_budget'], comment: 'x' });
    assert.equal(res.status, 200);
    let { design } = await res.json();
    assert.equal(design.rating.value, 'down');
    assert.deepEqual(design.rating.reasons, ['over_budget']);
    res = await patch(ID, { value: 'up' });
    ({ design } = await res.json());
    assert.equal(design.rating.value, 'up');
    assert.deepEqual(design.rating.reasons, []);
  } finally {
    Design.findOne = realFindOne;
  }
});

test('PATCH /api/designs/:id/furniture/:index/bought validates, checks the owner and saves', async () => {
  const Design = require('../models/Design');
  const realFindOne = Design.findOne;
  const ID = '64b0000000000000000000d1';
  let saves = 0;
  let lastQuery;
  Design.findOne = async (q) => {
    lastQuery = q;
    if (q._id === 'not-an-id') throw Object.assign(new Error('cast'), { name: 'CastError' });
    if (q._id !== ID || q.userId !== USER_ID) return null;
    const d = new Design({ _id: ID, userId: USER_ID, furniture: [{ name: 'Sofa' }, { name: 'Rug' }] });
    d.save = async () => { saves++; return d; };
    return d;
  };
  const patch = (id, index, body) =>
    fetch(`${base}/api/designs/${id}/furniture/${index}/bought`, {
      method: 'PATCH', headers: { 'Content-Type': 'application/json', ...auth }, body: JSON.stringify(body),
    });
  try {
    for (const bad of ['-1', '1.5', 'abc', '2']) assert.equal((await patch(ID, bad, { bought: true })).status, 400, bad);
    assert.equal((await patch(ID, 0, { bought: 'yes' })).status, 400);
    assert.equal((await patch(ID, 0, {})).status, 400);
    assert.equal(saves, 0);
    assert.equal((await patch('64b0000000000000000000ff', 0, { bought: true })).status, 404);
    assert.equal((await patch('not-an-id', 0, { bought: true })).status, 404);
    assert.equal(lastQuery.userId, USER_ID); // owner scoped
    const res = await patch(ID, 1, { bought: true });
    assert.equal(res.status, 200);
    const { design } = await res.json();
    assert.equal(design.furniture[1].bought, true);
    assert.equal(design.furniture[0].bought, false);
    assert.equal(saves, 1);
  } finally {
    Design.findOne = realFindOne;
  }
});

const fakeDesignFindOne = (Design, ID, make) => {
  const state = { saves: 0, lastQuery: null, design: null };
  Design.findOne = async (q) => {
    state.lastQuery = q;
    if (q._id === 'not-an-id') throw Object.assign(new Error('cast'), { name: 'CastError' });
    if (q._id !== ID || q.userId !== USER_ID) return null;
    state.design ||= make();
    state.design.save = async () => { state.saves++; return state.design; };
    return state.design;
  };
  return state;
};

test('PATCH swap validates, checks the owner, swaps and swaps back', async () => {
  const Design = require('../models/Design');
  const realFindOne = Design.findOne;
  const ID = '64b0000000000000000000d2';
  const A = { name: 'A', imageUrl: 'a.png', price: 'RM1', retailerLink: 'https://a', retailer: 'IKEA' };
  const B = { name: 'B', imageUrl: 'b.png', price: 'RM2', retailerLink: 'https://b', retailer: 'IKEA' };
  const C = { name: 'C', imageUrl: 'c.png', price: 'RM3', retailerLink: 'https://c', retailer: 'IKEA' };
  const st = fakeDesignFindOne(Design, ID, () => new Design({
    _id: ID, userId: USER_ID, furniture: [{ ...A, bought: true, alternatives: [B, C] }, { name: 'Rug' }],
  }));
  const patch = (id, index, body) =>
    fetch(`${base}/api/designs/${id}/furniture/${index}/swap`, {
      method: 'PATCH', headers: { 'Content-Type': 'application/json', ...auth }, body: JSON.stringify(body),
    });
  try {
    for (const bad of ['-1', '1.5', 'abc', '2']) assert.equal((await patch(ID, bad, { alternative: 0 })).status, 400, `index ${bad}`);
    for (const bad of [-1, 1.5, '0', 2, null, true, undefined]) assert.equal((await patch(ID, 0, { alternative: bad })).status, 400, `alt ${bad}`);
    assert.equal((await patch(ID, 0, {})).status, 400);
    assert.equal((await patch(ID, 1, { alternative: 0 })).status, 400); // Rug has no alternatives
    assert.equal(st.saves, 0);
    assert.equal((await patch('64b0000000000000000000ff', 0, { alternative: 0 })).status, 404);
    assert.equal((await patch('not-an-id', 0, { alternative: 0 })).status, 404);
    assert.equal(st.lastQuery.userId, USER_ID); // owner scoped

    let res = await patch(ID, 0, { alternative: 0 }); // A -> B
    assert.equal(res.status, 200);
    let { design } = await res.json();
    let piece = design.furniture[0];
    assert.equal(piece.name, 'B');
    assert.equal(piece.price, 'RM2');
    assert.equal(piece.bought, false);
    assert.equal(piece.alternatives.length, 2);
    assert.equal(piece.alternatives[0].name, 'A');
    assert.equal(piece.alternatives[0].retailerLink, 'https://a');
    assert.equal(piece.alternatives[1].name, 'C');
    assert.equal(st.saves, 1);

    res = await patch(ID, 0, { alternative: 0 }); // B -> A
    assert.equal(res.status, 200);
    ({ design } = await res.json());
    piece = design.furniture[0];
    assert.equal(piece.name, 'A');
    assert.equal(piece.imageUrl, 'a.png');
    assert.equal(piece.alternatives.length, 2);
    assert.equal(piece.alternatives[0].name, 'B');
    assert.equal(piece.alternatives[1].name, 'C');
    assert.equal(st.saves, 2);
  } finally {
    Design.findOne = realFindOne;
  }
});

test('PATCH render validates and saves', async () => {
  const Design = require('../models/Design');
  const realFindOne = Design.findOne;
  const ID = '64b0000000000000000000d3';
  const st = fakeDesignFindOne(Design, ID, () => new Design({ _id: ID, userId: USER_ID }));
  const patch = (id, body) =>
    fetch(`${base}/api/designs/${id}/render`, {
      method: 'PATCH', headers: { 'Content-Type': 'application/json', ...auth }, body: JSON.stringify(body),
    });
  try {
    for (const bad of ['http://x', 'https://' + 'a'.repeat(493), 5, null, undefined]) {
      assert.equal((await patch(ID, { generatedImageUrl: bad })).status, 400, String(bad).slice(0, 20));
    }
    assert.equal((await patch(ID, {})).status, 400);
    assert.equal(st.saves, 0);
    assert.equal((await patch('64b0000000000000000000ff', { generatedImageUrl: 'https://x/r.png' })).status, 404);
    assert.equal(st.lastQuery.userId, USER_ID); // owner scoped
    const res = await patch(ID, { generatedImageUrl: 'https://x/r.png' });
    assert.equal(res.status, 200);
    assert.equal((await res.json()).design.generatedImageUrl, 'https://x/r.png');
    assert.equal(st.design.generatedImageUrl, 'https://x/r.png');
    assert.equal(st.saves, 1);
  } finally {
    Design.findOne = realFindOne;
  }
});

// A cache hit served by /api/ai/ikea without touching RapidAPI.
async function ikeaCacheHit() {
  const products = [{ name: 'KIVIK sofa', image: null, price: 'RM449', url: null }];
  IkeaCache.findOne = () => ({ lean: async () => ({ products }) });
  process.env.RAPID_API_KEY = 'unused';
  try {
    const res = await fetch(base + '/api/ai/ikea?keyword=sofa', { headers: withTicket({ status: 'counted' }) });
    return { res, products };
  } finally {
    process.env.RAPID_API_KEY = '';
  }
}

test('ikea cache hits are logged as cached usage', async () => {
  const rows = [];
  ApiUsage.create = async (doc) => rows.push(doc);
  try {
    const { res } = await ikeaCacheHit();
    assert.equal(res.status, 200);
    assert.equal(rows.length, 1);
    assert.equal(rows[0].kind, 'ikea');
    assert.equal(rows[0].ok, true);
    assert.equal(rows[0].cached, true);
    assert.equal(String(rows[0].userId), USER_ID);
  } finally {
    ApiUsage.create = async () => ({});
  }
});

test('a failing usage write does not break the AI route', async () => {
  let calls = 0;
  ApiUsage.create = async () => {
    calls++;
    throw new Error('db down');
  };
  try {
    const { res, products } = await ikeaCacheHit();
    assert.equal(res.status, 200);
    assert.deepEqual(await res.json(), { products });
    assert.equal(calls, 1);
  } finally {
    ApiUsage.create = async () => ({});
  }
});

test('parseImageId reads stored image urls only', () => {
  assert.equal(
    parseImageId('https://api.forgeroom.naabel.com/api/images/64b0000000000000000000aa'),
    '64b0000000000000000000aa'
  );
  assert.equal(parseImageId('https://example.com/x.png'), null);
  assert.equal(parseImageId(null), null);
});

test('unknown routes return 404', async () => {
  assert.equal((await fetch(base + '/api/nope')).status, 404);
});

test('image upload accepts raster images only and reads never run script', async () => {
  const Image = require('../models/Image');
  const { create, findById } = Image;
  const rows = [];
  Image.create = async (doc) => (rows.push(doc), { _id: '64b0000000000000000000ab' });
  Image.findById = () => ({ lean: async () => ({ data: Buffer.from('<svg/>'), contentType: 'image/svg+xml' }) });
  const upload = (type) =>
    fetch(base + '/api/images', { method: 'POST', headers: { 'Content-Type': type, ...auth }, body: 'bytes' });
  try {
    assert.equal((await upload('image/svg+xml')).status, 415);
    assert.equal((await upload('application/octet-stream')).status, 415);
    assert.equal(rows.length, 0);
    assert.equal((await upload('image/jpeg')).status, 201);
    assert.equal((await upload('image/PNG')).status, 201);
    assert.deepEqual(rows.map((r) => r.contentType), ['image/jpeg', 'image/png']);

    const res = await fetch(base + '/api/images/64b0000000000000000000ab'); // an old stored SVG
    assert.equal(res.headers.get('x-content-type-options'), 'nosniff');
    assert.match(res.headers.get('content-security-policy'), /sandbox/);
  } finally {
    Image.create = create;
    Image.findById = findById;
  }
});

test('password routes lock an IP out after 10 failed attempts', async () => {
  const { findOne } = User;
  User.findOne = async () => null; // every login fails
  try {
    // Earlier tests already spent some of this IP's tries, so stop at the first 429.
    let locked;
    for (let i = 0; i < 11; i++) {
      locked = await post('/api/auth/login', { email: 'x@y.co', password: 'nope' }, {});
      if (locked.status !== 401) break;
    }
    assert.equal(locked.status, 429);
    assert.match((await locked.json()).error, /Too many attempts/);
  } finally {
    User.findOne = findOne;
  }
});

test('Design keeps budgetRm and rejects a negative one', () => {
  const Design = require('../models/Design');
  const ok = new Design({ userId: USER_ID, budgetRm: 2000 });
  assert.equal(ok.budgetRm, 2000);
  assert.equal(ok.validateSync(), undefined);
  assert.ok(new Design({ userId: USER_ID, budgetRm: -5 }).validateSync().errors.budgetRm);
  assert.equal(new Design({ userId: USER_ID }).budgetRm, undefined);
});

test('private images: upload flag, public 404, owner-only /own', async () => {
  const Image = require('../models/Image');
  const real = { create: Image.create, findById: Image.findById };
  const PRIV = '64b0000000000000000000a1';
  const PUB = '64b0000000000000000000a2';
  const bytes = Buffer.alloc(4, 7); // unpooled, like Mongo's .buffer
  const store = {
    [PRIV]: { _id: PRIV, userId: USER_ID, data: bytes, contentType: 'image/png', private: true },
    [PUB]: { _id: PUB, userId: USER_ID, data: bytes, contentType: 'image/png', private: false },
  };
  const created = [];
  Image.create = async (doc) => { created.push(doc); return { _id: PRIV }; };
  Image.findById = (id) => ({ lean: async () => store[id] || null });
  const upload = (qs) =>
    fetch(`${base}/api/images${qs}`, { method: 'POST', headers: { 'Content-Type': 'image/png', ...auth }, body: bytes });
  const OTHER_ID = '64b000000000000000000002';
  const other = { Authorization: `Bearer ${signToken(OTHER_ID)}` };
  User.findById = async (id) => ({ _id: id, role: 'user', status: 'active' });
  try {
    const res = await upload('?private=1');
    assert.equal(res.status, 201);
    assert.equal((await res.json()).url.endsWith(`/api/images/${PRIV}`), true);
    assert.equal(created[0].private, true);
    await upload('');
    assert.equal(created[1].private, false);

    assert.equal((await fetch(`${base}/api/images/${PRIV}`)).status, 404);
    assert.equal((await fetch(`${base}/api/images/${PUB}`)).status, 200);
    assert.equal((await fetch(`${base}/api/images/${PRIV}/own`)).status, 401);
    assert.equal((await fetch(`${base}/api/images/${PRIV}/own`, { headers: other })).status, 404);
    const own = await fetch(`${base}/api/images/${PRIV}/own`, { headers: auth });
    assert.equal(own.status, 200);
    assert.deepEqual(Buffer.from(await own.arrayBuffer()), bytes);
    assert.match(own.headers.get('cache-control'), /private/);
    assert.equal((await fetch(`${base}/api/images/${PUB}/own`, { headers: auth })).status, 200);
  } finally {
    Image.create = real.create;
    Image.findById = real.findById;
    User.findById = activeUser;
  }
});

test('DELETE /api/images/:id is owner-only', async () => {
  const Image = require('../models/Image');
  const real = Image.deleteOne;
  const IMG = '64b0000000000000000000c1';
  const calls = [];
  Image.deleteOne = async (q) => {
    calls.push(q);
    return { deletedCount: q._id === IMG && q.userId === USER_ID ? 1 : 0 };
  };
  const OTHER_ID = '64b000000000000000000002';
  const del = (headers) => fetch(`${base}/api/images/${IMG}`, { method: 'DELETE', headers });
  User.findById = async (id) => ({ _id: id, role: 'user', status: 'active' });
  try {
    assert.equal((await del({})).status, 401);
    assert.equal(calls.length, 0);
    assert.equal((await del({ Authorization: `Bearer ${signToken(OTHER_ID)}` })).status, 404);
    assert.equal((await del(auth)).status, 200);
    assert.deepEqual(calls.at(-1), { _id: IMG, userId: USER_ID });
  } finally {
    Image.deleteOne = real;
    User.findById = activeUser;
  }
});

test('DELETE design removes its render and room photo images', async () => {
  const Design = require('../models/Design');
  const Image = require('../models/Image');
  const real = { del: Design.findOneAndDelete, many: Image.deleteMany };
  const D1 = '64b0000000000000000000d2';
  const D2 = '64b0000000000000000000d3';
  const R = '64b0000000000000000000b1';
  const P = '64b0000000000000000000b2';
  const designs = {
    [D1]: { generatedImageUrl: `https://api.x/api/images/${R}`, roomPhotoUrl: `https://api.x/api/images/${P}` },
    [D2]: { generatedImageUrl: 'https://example.com/x.png', roomPhotoUrl: null },
  };
  const calls = [];
  Design.findOneAndDelete = async (q) => (q.userId === USER_ID ? designs[q._id] || null : null);
  Image.deleteMany = async (q) => { calls.push(q); return {}; };
  const del = (id) => fetch(`${base}/api/designs/${id}`, { method: 'DELETE', headers: auth });
  try {
    assert.equal((await del(D1)).status, 200);
    assert.deepEqual(calls[0], { _id: { $in: [R, P] }, userId: USER_ID });
    assert.equal((await del(D2)).status, 200);
    assert.equal(calls.length, 1);
    assert.equal((await del('64b0000000000000000000ff')).status, 404);
    assert.equal(calls.length, 1);
  } finally {
    Design.findOneAndDelete = real.del;
    Image.deleteMany = real.many;
  }
});

test('POST /api/designs ignores a client-supplied rating', async () => {
  const Design = require('../models/Design');
  const real = Design.create;
  let payload;
  Design.create = async (p) => ((payload = p), { ...p, _id: 'd1' });
  events.length = 0;
  try {
    const res = await fetch(`${base}/api/designs`, {
      method: 'POST', headers: { 'Content-Type': 'application/json', ...auth },
      body: JSON.stringify({ title: 'T', rating: { value: 'up' } }),
    });
    assert.equal(res.status, 201);
    assert.equal(payload.rating, undefined);
    assert.equal(payload.userId, USER_ID);
    assert.deepEqual(events.map((e) => [e.type, e.label]), [['design_saved', 'T']]);
  } finally {
    Design.create = real;
  }
});

// Runs 13, 15 (AP): Love it fills the History heart; Not quite leaves it alone.
test('PATCH /api/designs/:id/rating: up sets the favourite, down keeps it', async () => {
  const findOne = Design.findOne;
  const doc = { isFavourite: false, save: async () => {}, toObject() { return { isFavourite: this.isFavourite, rating: this.rating }; } };
  Design.findOne = async () => doc;
  try {
    const patch = (body) => fetch(base + '/api/designs/64b0000000000000000000aa/rating', {
      method: 'PATCH', headers: { 'Content-Type': 'application/json', ...auth }, body: JSON.stringify(body),
    });
    let res = await patch({ value: 'down', reasons: ['other'] });
    assert.equal(res.status, 200);
    assert.equal((await res.json()).design.isFavourite, false);
    res = await patch({ value: 'up' });
    assert.equal((await res.json()).design.isFavourite, true);
    doc.isFavourite = false; // the user un-hearts it, then sends Not quite
    res = await patch({ value: 'down', reasons: ['other'] });
    assert.equal((await res.json()).design.isFavourite, false);
  } finally {
    Design.findOne = findOne;
  }
});

test('styles route is public and empty by default', async () => {
  const res = await fetch(base + '/api/styles');
  assert.equal(res.status, 200);
  assert.equal(res.headers.get('cache-control'), 'no-cache');
  assert.deepEqual(await res.json(), { hidden: [] });
});

test('styles route keeps known names in catalogue order', async () => {
  const orig = AppSettings.current;
  AppSettings.current = async () => ({ ...AppSettings.DEFAULTS, hiddenStyles: ['Tropical', 'Nope', 'Japandi'] });
  try {
    const res = await fetch(base + '/api/styles');
    assert.equal(res.status, 200);
    assert.deepEqual(await res.json(), { hidden: ['Japandi', 'Tropical'] });
  } finally {
    AppSettings.current = orig;
  }
});

test('authRequired stamps last active only for app requests', async () => {
  userUpdates.length = 0;
  await post('/api/feedback', { rating: 5 }, { ...auth, 'X-App-Platform': 'android' });
  await new Promise((r) => setTimeout(r, 20)); // touchActive is not awaited
  assert.equal(userUpdates.length, 1);
  await post('/api/feedback', { rating: 5 });
  await new Promise((r) => setTimeout(r, 20));
  assert.equal(userUpdates.length, 1);
});
