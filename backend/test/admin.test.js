// Admin route tests against the real app wiring, with every model stubbed
// (no Mongo). Run: npm test
const { test, before, after } = require('node:test');
const assert = require('node:assert/strict');

process.env.ANTHROPIC_API_KEY = '';
process.env.RAPID_API_KEY = '';
process.env.JWT_SECRET = 'test-secret';

const app = require('../server');
const { signToken } = require('../middleware/auth');
const User = require('../models/User');
const AuditLog = require('../models/AuditLog');
const Announcement = require('../models/Announcement');
const Design = require('../models/Design');
const Image = require('../models/Image');
const Feedback = require('../models/Feedback');
const AppEvent = require('../models/AppEvent');
const { pageParams, klDates, klMidnight } = require('../utils/admin');

const ADMIN_ID = '64b0000000000000000000a1';
const OTHER_ID = '64b0000000000000000000b2';
const adminAuth = { Authorization: `Bearer ${signToken(ADMIN_ID)}` };

// The signed-in admin; a test can swap it with as().
let me = { _id: ADMIN_ID, role: 'admin', status: 'active' };
const as = (fields) => (me = { _id: ADMIN_ID, role: 'admin', status: 'active', ...fields });
const audits = [];
// Other users findById can see, by id.
const users = {};

let base;
let server;

before(async () => {
  User.findById = async (id) => (String(id) === ADMIN_ID ? me : users[String(id)] || null);
  AuditLog.create = async (doc) => audits.push(doc);
  // No Mongo: settings read as the defaults unless a test swaps them.
  const AppSettings = require('../models/AppSettings');
  AppSettings.current = async () => ({ ...AppSettings.DEFAULTS });
  server = app.listen(0);
  await new Promise((r) => server.once('listening', r));
  base = `http://localhost:${server.address().port}`;
});

after(() => server.close());

const call = (method, path, body, headers = adminAuth) =>
  fetch(base + path, {
    method,
    headers: { 'Content-Type': 'application/json', ...headers },
    body: body && JSON.stringify(body),
  });

test('admin routes reject a missing token', async () => {
  assert.equal((await call('GET', '/api/admin/system', undefined, {})).status, 401);
});

test('admin routes reject a non-admin user', async () => {
  as({ role: 'user' });
  try {
    const res = await call('GET', '/api/admin/system');
    assert.equal(res.status, 403);
    assert.deepEqual(await res.json(), { error: 'Admin only' });
  } finally {
    as({});
  }
});

test('admin routes reject a suspended admin', async () => {
  as({ status: 'suspended' });
  try {
    assert.equal((await call('GET', '/api/admin/system')).status, 403);
  } finally {
    as({});
  }
});

test('pageParams clamps page and limit', () => {
  assert.deepEqual(pageParams({ page: '-3', limit: '9999' }), { page: 1, limit: 100, skip: 0 });
  assert.deepEqual(pageParams({}), { page: 1, limit: 20, skip: 0 });
  assert.deepEqual(pageParams({ page: '3', limit: '10' }), { page: 3, limit: 10, skip: 20 });
});

test('an admin cannot change their own account', async () => {
  const res = await call('PATCH', `/api/admin/users/${ADMIN_ID}`, { status: 'suspended' });
  assert.equal(res.status, 400);
  assert.deepEqual(await res.json(), { error: 'You cannot change your own account' });
  assert.equal((await call('DELETE', `/api/admin/users/${ADMIN_ID}`)).status, 400);
});

test('the last active admin cannot be demoted', async () => {
  users[OTHER_ID] = { _id: OTHER_ID, role: 'admin', status: 'active' };
  const count = User.countDocuments;
  const update = User.findByIdAndUpdate;
  let updated = false;
  User.countDocuments = async () => 1;
  User.findByIdAndUpdate = () => {
    updated = true;
    return { select: async () => ({}) };
  };
  try {
    const res = await call('PATCH', `/api/admin/users/${OTHER_ID}`, { role: 'user' });
    assert.equal(res.status, 400);
    assert.deepEqual(await res.json(), { error: 'At least one active admin is required' });
    assert.equal(updated, false);
  } finally {
    User.countDocuments = count;
    User.findByIdAndUpdate = update;
    delete users[OTHER_ID];
  }
});

test('a Google-only account (no password) cannot be promoted', async () => {
  const update = User.findByIdAndUpdate;
  const updates = [];
  User.findByIdAndUpdate = (id, doc) => {
    updates.push(doc);
    return { select: async () => ({}) };
  };
  try {
    users[OTHER_ID] = { _id: OTHER_ID, role: 'user', status: 'active', googleId: 'g1', passwordHash: null };
    const res = await call('PATCH', `/api/admin/users/${OTHER_ID}`, { role: 'admin' });
    assert.equal(res.status, 400);
    assert.match((await res.json()).error, /Google sign-in/);
    assert.equal(updates.length, 0);

    // Google account that also set a password can sign in, so it's allowed.
    users[OTHER_ID].passwordHash = 'hash';
    assert.equal((await call('PATCH', `/api/admin/users/${OTHER_ID}`, { role: 'admin' })).status, 200);
    assert.deepEqual(updates, [{ role: 'admin' }]);
  } finally {
    User.findByIdAndUpdate = update;
    delete users[OTHER_ID];
  }
});

test('a malformed user id returns 404', async () => {
  for (const method of ['GET', 'PATCH', 'DELETE']) {
    const res = await call(method, '/api/admin/users/not-an-id', method === 'PATCH' ? { status: 'active' } : undefined);
    assert.equal(res.status, 404, method);
    assert.deepEqual(await res.json(), { error: 'User not found' }, method);
  }
});

test('PATCH rejects unknown status values', async () => {
  users[OTHER_ID] = { _id: OTHER_ID, role: 'user', status: 'active' };
  try {
    for (const body of [{ status: 'banned' }, { role: 'owner' }, {}]) {
      const res = await call('PATCH', `/api/admin/users/${OTHER_ID}`, body);
      assert.equal(res.status, 400, JSON.stringify(body));
    }
  } finally {
    delete users[OTHER_ID];
  }
});

test('announcement create validates type and title', async () => {
  const created = [];
  Announcement.create = async (doc) => (created.push(doc), { _id: '64b0000000000000000000c3', ...doc });
  audits.length = 0;
  for (const body of [
    { type: 'promo', title: 'Hi', body: 'There' },
    { type: 'app_update', title: '', body: 'There' },
    { type: 'app_update', title: 'x'.repeat(121), body: 'There' },
    { type: 'app_update', title: 'Hi', body: '' },
  ]) {
    assert.equal((await call('POST', '/api/admin/announcements', body)).status, 400, JSON.stringify(body).slice(0, 50));
  }
  assert.equal(created.length, 0);

  const res = await call('POST', '/api/admin/announcements', { type: 'app_update', title: ' New look ', body: 'Fresh report layout.' });
  assert.equal(res.status, 201);
  assert.equal(created.length, 1);
  assert.equal(created[0].title, 'New look');
  assert.equal(audits.length, 1);
  assert.equal(audits[0].action, 'announcement.create');
});

test('deleting a design removes its stored images', async () => {
  const id = '64b0000000000000000000d4';
  const render = '64b0000000000000000000e5';
  const photo = '64b0000000000000000000f6';
  let imageFilter = null;
  let deleted = null;
  Design.findById = () => ({
    lean: async () => ({
      _id: id,
      title: 'Living room',
      userId: 'u-owner',
      generatedImageUrl: `https://api.forgeroom.naabel.com/api/images/${render}`,
      roomPhotoUrl: `https://api.forgeroom.naabel.com/api/images/${photo}`,
    }),
  });
  Design.deleteOne = async (q) => (deleted = q);
  Image.deleteMany = async (q) => (imageFilter = q);
  const res = await call('DELETE', `/api/admin/designs/${id}`);
  assert.equal(res.status, 200);
  assert.deepEqual(imageFilter, { _id: { $in: [render, photo] }, userId: 'u-owner' });
  assert.deepEqual(deleted, { _id: id });
});

test('reviewing feedback sets reviewedAt', async () => {
  const id = '64b0000000000000000000a7';
  let update = null;
  Feedback.findByIdAndUpdate = (_id, u) => ((update = u), { lean: async () => ({ _id, rating: 1, ...u }) });
  const res = await call('PATCH', `/api/admin/feedback/${id}`, { reviewed: true });
  assert.equal(res.status, 200);
  assert.ok(update.reviewedAt instanceof Date);
  assert.ok((await res.json()).feedback.reviewedAt);
});

test('support list filters by topic and status; resolving sets resolvedAt', async () => {
  const SupportMessage = require('../models/SupportMessage');
  let filter = null;
  const chain = { sort: () => chain, skip: () => chain, limit: () => chain, populate: () => chain, lean: async () => [] };
  SupportMessage.find = (f) => ((filter = f), chain);
  SupportMessage.countDocuments = async () => 0;
  assert.equal((await call('GET', '/api/admin/support?topic=bug&resolved=false')).status, 200);
  assert.deepEqual(filter, { topic: 'bug', resolvedAt: null });
  await call('GET', '/api/admin/support?topic=$where&resolved=true');
  assert.deepEqual(filter, { resolvedAt: { $ne: null } });

  const id = '64b0000000000000000000a8';
  let update = null;
  SupportMessage.findByIdAndUpdate = (_id, u) => ((update = u), { lean: async () => ({ _id, topic: 'bug', ...u }) });
  assert.equal((await call('PATCH', `/api/admin/support/${id}`, { resolved: 'yes' })).status, 400);
  const res = await call('PATCH', `/api/admin/support/${id}`, { resolved: true });
  assert.equal(res.status, 200);
  assert.ok(update.resolvedAt instanceof Date);
  assert.equal(audits.at(-1).action, 'support.resolve');
});

test('/system never returns key values', async () => {
  process.env.OPENAI_API_KEY = 'sk-secret';
  try {
    const res = await call('GET', '/api/admin/system');
    assert.equal(res.status, 200);
    const text = await res.text();
    assert.ok(!text.includes('sk-secret'));
    const body = JSON.parse(text);
    assert.equal(body.keys.openai, true);
    assert.equal(body.keys.anthropic, false);
    assert.equal(body.keyExpires, '2027-01-31');
  } finally {
    process.env.OPENAI_API_KEY = '';
  }
});

test('export rejects unknown kinds', async () => {
  const res = await call('GET', '/api/admin/export/passwords');
  assert.equal(res.status, 404);
  assert.deepEqual(await res.json(), { error: 'Unknown export kind' });
});

test('CSV export starts with a UTF-8 byte order mark for Excel', async () => {
  const find = Feedback.find;
  const rows = [{ rating: 5, comment: 'Cantik ★', userId: { name: 'Aina', email: 'a@x.co' }, createdAt: new Date('2026-11-01') }];
  Feedback.find = () => ({ populate: () => ({ sort: () => ({ lean: async () => rows }) }) });
  try {
    const res = await call('GET', '/api/admin/export/feedback');
    assert.equal(res.status, 200);
    const bytes = new Uint8Array(await res.arrayBuffer());
    assert.deepEqual([...bytes.slice(0, 3)], [0xef, 0xbb, 0xbf]);
    assert.match(new TextDecoder().decode(bytes), /Cantik ★/);
  } finally {
    Feedback.find = find;
  }
});

// ---- Pro grants, payments, bayarcash ----

const Payment = require('../models/Payment');
const Generation = require('../models/Generation');
const TARGET_ID = '64b0000000000000000000b3';

test('grant pro creates an admin pass and audits it', async () => {
  users[TARGET_ID] = { _id: TARGET_ID, role: 'user', status: 'active', email: 'u@x.co' };
  const orig = [Payment.findOne, Payment.create, User.updateOne, Generation.countDocuments];
  let created = null;
  let proUntil = null;
  Payment.findOne = async () => null;
  Payment.create = async (doc) => ((created = doc), doc);
  User.updateOne = async (_f, u) => ((proUntil = u.proUntil), {});
  Generation.countDocuments = async () => 0;
  audits.length = 0;
  try {
    const res = await call('POST', `/api/admin/users/${TARGET_ID}/pro`);
    assert.equal(res.status, 201);
    const body = await res.json();
    assert.equal(created.source, 'admin');
    assert.equal(created.amount, '0.00');
    assert.equal(String(created.grantedBy), ADMIN_ID);
    assert.ok(proUntil instanceof Date);
    assert.equal(body.payment.source, 'admin');
    assert.ok(body.billing);
    assert.equal(audits.length, 1);
    assert.equal(audits[0].action, 'user.grant_pro');
    assert.equal(audits[0].targetType, 'user');
    assert.equal(audits[0].summary, 'Granted 30 days Pro to u@x.co');
  } finally {
    [Payment.findOne, Payment.create, User.updateOne, Generation.countDocuments] = orig;
    delete users[TARGET_ID];
  }
});

test('grant pro refuses an admin target', async () => {
  users[TARGET_ID] = { _id: TARGET_ID, role: 'admin', status: 'active', email: 'a@x.co' };
  const create = Payment.create;
  let made = false;
  Payment.create = async () => ((made = true), {});
  try {
    const res = await call('POST', `/api/admin/users/${TARGET_ID}/pro`);
    assert.equal(res.status, 400);
    assert.equal(made, false);
  } finally {
    Payment.create = create;
    delete users[TARGET_ID];
  }
});

test('end pro cuts passes to now and audits it', async () => {
  users[TARGET_ID] = { _id: TARGET_ID, role: 'user', status: 'active', email: 'u@x.co' };
  const orig = [Payment.updateMany, Payment.findOne, User.updateOne, Generation.countDocuments];
  let cut = null;
  let ended = null;
  Payment.updateMany = async (f, u) => ((cut = [f, u]), {});
  Payment.findOne = async () => null;
  User.updateOne = async (_f, u) => ((ended = u), {});
  Generation.countDocuments = async () => 0;
  audits.length = 0;
  try {
    const res = await call('DELETE', `/api/admin/users/${TARGET_ID}/pro`);
    assert.equal(res.status, 200);
    assert.equal((await res.json()).billing.plan, 'free');
    assert.equal(String(cut[0].userId), TARGET_ID);
    assert.ok(cut[1].periodEnd instanceof Date);
    assert.ok(ended.proUntil instanceof Date);
    assert.equal(audits[0].action, 'user.end_pro');
    assert.equal(audits[0].targetType, 'user');
  } finally {
    [Payment.updateMany, Payment.findOne, User.updateOne, Generation.countDocuments] = orig;
    delete users[TARGET_ID];
  }
});

test("payments lists with abandoned flag and this month's revenue", async () => {
  const now = Date.now();
  const rows = [
    { _id: 'p1', status: 'pending', createdAt: new Date(now - 2 * 3600000) },
    { _id: 'p2', status: 'pending', createdAt: new Date(now - 60000) },
    { _id: 'p3', status: 'paid', createdAt: new Date(now - 2 * 3600000) },
  ];
  const chain = { sort: () => chain, skip: () => chain, limit: () => chain, populate: () => chain, select: () => chain, lean: async () => rows };
  const origFind = Payment.find;
  const origCount = Payment.countDocuments;
  let revenueFilter = null;
  Payment.find = (f, proj) => {
    if (proj === 'amount') {
      revenueFilter = f;
      return Promise.resolve([{ amount: '9.90' }, { amount: '9.90' }, { amount: 'junk' }]);
    }
    return chain;
  };
  Payment.countDocuments = async () => 3;
  try {
    const res = await call('GET', '/api/admin/payments?status=pending');
    assert.equal(res.status, 200);
    const body = await res.json();
    assert.deepEqual(body.items.map((p) => p.abandoned), [true, false, false]);
    assert.equal(body.total, 3);
    assert.equal(body.revenueThisMonth, '19.80');
    assert.equal(revenueFilter.status, 'paid');
    assert.equal(revenueFilter.source, 'fpx');
    assert.ok(revenueFilter.createdAt.$gte instanceof Date);
  } finally {
    Payment.find = origFind;
    Payment.countDocuments = origCount;
  }
});

test('users list items carry proUntil', async () => {
  const until = new Date('2027-01-01');
  const chain = { select: () => chain, sort: () => chain, skip: () => chain, limit: () => chain, lean: async () => [{ _id: TARGET_ID, proUntil: until }] };
  const [find, count, agg] = [User.find, User.countDocuments, Design.aggregate];
  User.find = () => chain;
  User.countDocuments = async () => 1;
  Design.aggregate = async () => [];
  try {
    const body = await (await call('GET', '/api/admin/users')).json();
    assert.equal(body.items[0].proUntil, until.toISOString());
  } finally {
    [User.find, User.countDocuments, Design.aggregate] = [find, count, agg];
  }
});

test('users list filters by plan', async () => {
  const seen = [];
  const chain = { select: () => chain, sort: () => chain, skip: () => chain, limit: () => chain, lean: async () => [] };
  const [find, count] = [User.find, User.countDocuments];
  User.find = (f) => (seen.push(f), chain);
  User.countDocuments = async () => 0;
  try {
    for (const plan of ['pro', 'free', 'admin', '']) await call('GET', `/api/admin/users?plan=${plan}`);
    const [pro, free, admin, all] = seen;
    assert.deepEqual(pro.role, { $ne: 'admin' });
    assert.ok(pro.proUntil.$gt instanceof Date);
    assert.deepEqual(free.role, { $ne: 'admin' });
    assert.ok(free.proUntil.$not.$gt instanceof Date);
    assert.equal(admin.role, 'admin');
    assert.equal(all.proUntil, undefined);
    assert.equal(all.role, undefined);
  } finally {
    [User.find, User.countDocuments] = [find, count];
  }
});

test('users CSV export has a plan column', async () => {
  const rows = [
    { name: 'Aina', email: 'a@x.co', role: 'user', proUntil: new Date(Date.now() + 864e5 * 10), createdAt: new Date() },
    { name: 'Siti', email: 's@x.co', role: 'user', proUntil: new Date(Date.now() - 864e5), createdAt: new Date() },
    { name: 'Root', email: 'r@x.co', role: 'admin', createdAt: new Date() },
  ];
  const find = User.find;
  User.find = () => ({ select: () => ({ sort: () => ({ lean: async () => rows }) }) });
  try {
    const text = new TextDecoder().decode(await (await call('GET', '/api/admin/export/users')).arrayBuffer());
    const lines = text.replace(/^﻿/, '').trim().split(/\r?\n/);
    assert.match(lines[0], /^name,email,signIn,role,plan,status,joined$/);
    assert.match(lines[1], /,Pro until \d{4}-\d{2}-\d{2},/);
    assert.match(lines[2], /,Free,/);
    assert.match(lines[3], /,Admin,/);
  } finally {
    User.find = find;
  }
});

async function csvLines(kind) {
  const text = new TextDecoder().decode(await (await call('GET', `/api/admin/export/${kind}`)).arrayBuffer());
  return text.replace(/^﻿/, '').trim().split(/\r?\n/);
}

test('payments export lists every payment with Paid via', async () => {
  const d = new Date('2026-12-01T08:00:00Z');
  const rows = [
    { orderNumber: 'FR1', amount: '9.90', status: 'paid', source: 'fpx', payerBankName: 'Maybank', userId: { name: 'Aina', email: 'a@x.co' }, periodStart: d, periodEnd: d, carryOver: 2, createdAt: d },
    { orderNumber: 'AD1', amount: '0.00', status: 'paid', source: 'admin', payerBankName: '', userId: null, periodStart: d, periodEnd: d, carryOver: 0, createdAt: d },
  ];
  const find = Payment.find;
  Payment.find = () => ({ populate: () => ({ sort: () => ({ lean: async () => rows }) }) });
  try {
    const lines = await csvLines('payments');
    assert.equal(lines[0], 'order,user,email,amount,status,paidVia,periodStart,periodEnd,carryOver,created');
    assert.match(lines[1], /,Maybank,/);
    assert.match(lines[2], /^AD1,,,/);
    assert.match(lines[2], /,Admin grant,/);
  } finally {
    Payment.find = find;
  }
});

test('support export lists topic labels, status and replies', async () => {
  const SupportMessage = require('../models/SupportMessage');
  const d = new Date('2026-12-01T08:00:00Z');
  const rows = [
    { topic: 'bug', message: 'Crash', resolvedAt: null, emailed: true, replies: [], userId: { name: 'Aina', email: 'a@x.co' }, createdAt: d },
    { topic: 'idea', message: 'More', resolvedAt: d, emailed: false, replies: [{ text: 'ok', sentAt: d }], userId: null, createdAt: d },
  ];
  const find = SupportMessage.find;
  SupportMessage.find = () => ({ select: () => ({ populate: () => ({ sort: () => ({ lean: async () => rows }) }) }) });
  try {
    const lines = await csvLines('support');
    assert.equal(lines[0], 'topic,message,user,email,status,replies,lastReply,emailed,created');
    assert.match(lines[1], /^Bug,Crash,.*,open,0,,yes,/);
    assert.match(lines[2], new RegExp(`^Suggestion,.*,resolved,1,${d.toISOString()},no,`));
  } finally {
    SupportMessage.find = find;
  }
});

test('system reports bayarcash not configured with no env', async () => {
  const names = ['BAYARCASH_API_TOKEN', 'BAYARCASH_SECRET_KEY', 'BAYARCASH_PORTAL_KEY', 'BAYARCASH_ENV'];
  const saved = names.map((n) => process.env[n]);
  names.forEach((n) => delete process.env[n]);
  try {
    assert.equal((await (await call('GET', '/api/admin/system')).json()).bayarcash, 'not configured');
    process.env.BAYARCASH_API_TOKEN = 'tok-secret';
    process.env.BAYARCASH_SECRET_KEY = 's';
    process.env.BAYARCASH_PORTAL_KEY = 'p';
    const text = await (await call('GET', '/api/admin/system')).text();
    assert.equal(JSON.parse(text).bayarcash, 'sandbox');
    assert.ok(!text.includes('tok-secret'));
    process.env.BAYARCASH_ENV = 'production';
    assert.equal((await (await call('GET', '/api/admin/system')).json()).bayarcash, 'production');
  } finally {
    names.forEach((n, i) => (saved[i] === undefined ? delete process.env[n] : (process.env[n] = saved[i])));
  }
});

const RATED = [
  { style: 'Modern', rating: { value: 'up', reasons: [] } },
  { style: 'Modern', rating: { value: 'down', reasons: ['wrong_style'] } },
];
const chainOf = (rows) => {
  const chain = { sort: () => chain, skip: () => chain, limit: () => chain, populate: () => chain, select: () => chain, lean: async () => rows };
  return chain;
};

test('overview includes designRatings with every reason key', async () => {
  const SupportMessage = require('../models/SupportMessage');
  const ApiUsage = require('../models/ApiUsage');
  const saved = [User.countDocuments, User.aggregate, Design.countDocuments, Design.aggregate, Design.find,
    Feedback.aggregate, Feedback.find, SupportMessage.find, ApiUsage.aggregate, ApiUsage.countDocuments, Announcement.countDocuments, ApiUsage.findOne];
  ApiUsage.findOne = () => ({ lean: async () => ({ errorCode: 'openai_credits' }) });
  const AppSettings = require('../models/AppSettings');
  const realCurrent = AppSettings.current;
  AppSettings.current = async () => ({ ...AppSettings.DEFAULTS, aiPaused: true, pauseMessage: 'Back at 9pm' });
  User.countDocuments = Design.countDocuments = ApiUsage.countDocuments = Announcement.countDocuments = async () => 0;
  User.aggregate = Design.aggregate = Feedback.aggregate = ApiUsage.aggregate = async () => [];
  Design.find = (f) => chainOf(f['rating.value'] ? RATED : []);
  Feedback.find = SupportMessage.find = () => chainOf([]);
  try {
    const res = await call('GET', '/api/admin/stats');
    assert.equal(res.status, 200);
    const { designRatings, attention } = await res.json();
    assert.equal(attention.find((i) => i.key === 'openai').title, 'OpenAI credits ran out');
    assert.match(attention.find((i) => i.key === 'paused').body, /Back at 9pm/);
    assert.equal(designRatings.up, 1);
    assert.equal(designRatings.down, 1);
    assert.deepEqual(Object.keys(designRatings.reasons),
      ['render_mismatch', 'furniture_fit', 'wrong_style', 'over_budget', 'other']);
  } finally {
    [User.countDocuments, User.aggregate, Design.countDocuments, Design.aggregate, Design.find,
      Feedback.aggregate, Feedback.find, SupportMessage.find, ApiUsage.aggregate, ApiUsage.countDocuments, Announcement.countDocuments,
      ApiUsage.findOne] = saved;
    AppSettings.current = realCurrent;
  }
});

test('design-ratings list filters by value and returns stats', async () => {
  assert.equal((await call('GET', '/api/admin/design-ratings', undefined, {})).status, 401);
  const find = Design.find;
  const count = Design.countDocuments;
  const filters = [];
  Design.find = (f) => (filters.push(f), chainOf(f['rating.value'] === 'down' || !f['rating.value'] || f['rating.value'].$exists ? RATED : []));
  Design.countDocuments = async () => 1;
  try {
    const res = await call('GET', '/api/admin/design-ratings?value=down');
    assert.equal(res.status, 200);
    const body = await res.json();
    assert.deepEqual(filters[0], { 'rating.value': 'down' });
    assert.equal(body.total, 1);
    assert.equal(body.stats.up, 1);
    assert.equal(body.stats.down, 1);
    assert.equal(body.stats.byStyle[0].style, 'Modern');
    filters.length = 0;
    await call('GET', '/api/admin/design-ratings?value=bogus');
    assert.deepEqual(filters[0], { 'rating.value': { $exists: true } });
  } finally {
    Design.find = find;
    Design.countDocuments = count;
  }
});

// ---- Round 2: give a design, support replies, generations, settings ----

test('give 1 design: needs a reason, adds to an active bonus, ends with the window, audits', async () => {
  const BONUS_ID = '64b0000000000000000000b9';
  const until = new Date(Date.now() + 86400000);
  users[BONUS_ID] = { _id: BONUS_ID, role: 'user', status: 'active', email: 'b@x.co', bonusDesigns: 1, bonusUntil: until };
  const orig = [Payment.findOne, User.updateOne, Generation.countDocuments];
  let update = null;
  Payment.findOne = async () => null;
  User.updateOne = async (_f, u) => ((update = u), {});
  Generation.countDocuments = async () => 2;
  audits.length = 0;
  try {
    assert.equal((await call('POST', `/api/admin/users/${BONUS_ID}/bonus`, {})).status, 400);
    const res = await call('POST', `/api/admin/users/${BONUS_ID}/bonus`, { reason: 'Bad render result' });
    assert.equal(res.status, 201);
    const { billing } = await res.json();
    assert.equal(update.bonusDesigns, 2); // 1 active + 1
    assert.equal(update.bonusUntil.toISOString(), billing.resetsAt); // the free month's end
    assert.deepEqual([billing.quota, billing.bonus, billing.remaining], [4, 2, 2]);
    assert.equal(audits.at(-1).action, 'user.bonus');
    assert.equal(audits.at(-1).summary, 'Gave 1 extra design to b@x.co (Bad render result)');

    users[BONUS_ID].bonusUntil = new Date(Date.now() - 1); // expired: starts again at 1
    await call('POST', `/api/admin/users/${BONUS_ID}/bonus`, { reason: 'Testing' });
    assert.equal(update.bonusDesigns, 1);

    users[BONUS_ID].role = 'admin';
    assert.equal((await call('POST', `/api/admin/users/${BONUS_ID}/bonus`, { reason: 'Testing' })).status, 400);
  } finally {
    [Payment.findOne, User.updateOne, Generation.countDocuments] = orig;
    delete users[BONUS_ID];
  }
});

test('support reply emails the user, then saves the reply; a failed email saves nothing', async () => {
  const SupportMessage = require('../models/SupportMessage');
  const mailer = require('../utils/mailer');
  const id = '64b0000000000000000000a9';
  const orig = [SupportMessage.findById, SupportMessage.findByIdAndUpdate, mailer.sendSupportReply];
  const lean = (v) => ({ populate: () => ({ lean: async () => v }) });
  let owner = { name: 'Aina', email: 'aina@example.com' };
  SupportMessage.findById = () => lean({ _id: id, topic: 'bug', message: 'It broke', userId: owner });
  let update = null;
  SupportMessage.findByIdAndUpdate = (_id, u) => ((update = u), lean({ _id, replies: [u.$push.replies] }));
  const sent = [];
  mailer.sendSupportReply = async (m) => sent.push(m);
  audits.length = 0;
  try {
    assert.equal((await call('POST', `/api/admin/support/${id}/reply`, { text: '  ' })).status, 400);
    let res = await call('POST', `/api/admin/support/${id}/reply`, { text: 'Fixed now.', resolve: true });
    assert.equal(res.status, 201);
    assert.deepEqual(sent[0], { to: 'aina@example.com', topic: 'Bug', original: 'It broke', text: 'Fixed now.' });
    assert.equal(update.$push.replies.text, 'Fixed now.');
    assert.equal(String(update.$push.replies.adminId), ADMIN_ID);
    assert.ok(update.$set.resolvedAt instanceof Date);
    assert.equal(audits.at(-1).action, 'support.reply');

    await call('POST', `/api/admin/support/${id}/reply`, { text: 'Still open.' });
    assert.equal(update.$set, undefined); // resolve not asked

    update = null;
    mailer.sendSupportReply = async () => { throw new Error('Resend 500'); };
    res = await call('POST', `/api/admin/support/${id}/reply`, { text: 'Again' });
    assert.equal(res.status, 502);
    assert.equal(update, null);

    owner = null; // deleted user
    res = await call('POST', `/api/admin/support/${id}/reply`, { text: 'Hello' });
    assert.equal(res.status, 400);
  } finally {
    [SupportMessage.findById, SupportMessage.findByIdAndUpdate, mailer.sendSupportReply] = orig;
  }
});

test('generations list filters by show= and describes each row', async () => {
  let filter = null;
  const row = { _id: 'g1', status: 'released', vlmOk: true, steps: { vlm: 1, llm: 1, ikea: 2, image: 2 }, createdAt: new Date(0) };
  const chain = { sort: () => chain, skip: () => chain, limit: () => chain, populate: () => chain, lean: async () => [row] };
  const orig = [Generation.find, Generation.countDocuments];
  Generation.find = (f) => ((filter = f), chain);
  Generation.countDocuments = async () => 1;
  try {
    const res = await call('GET', '/api/admin/generations?show=failed');
    assert.deepEqual(filter, { status: 'released' });
    const body = await res.json();
    assert.equal(body.items[0].result, 'given_back');
    assert.deepEqual(body.items[0].steps.render, { n: 2, state: 'fail' });
    await call('GET', '/api/admin/generations?show=__proto__');
    assert.deepEqual(filter, {});
  } finally {
    [Generation.find, Generation.countDocuments] = orig;
  }
});

test('app activity feed: groups, days, platform and user filters; never active', async () => {
  let filter = null;
  const chain = { sort: () => chain, skip: () => chain, limit: () => chain, populate: () => chain, lean: async () => [] };
  const orig = [AppEvent.find, AppEvent.countDocuments];
  AppEvent.find = (f) => ((filter = f), chain);
  AppEvent.countDocuments = async () => 0;
  try {
    await call('GET', '/api/admin/app-activity');
    assert.deepEqual(filter.type, { $ne: 'active' });
    assert.ok(Math.abs(Date.now() - 7 * 864e5 - filter.createdAt.$gte) < 5000);
    await call('GET', '/api/admin/app-activity?group=error&days=30&platform=android&userId=' + OTHER_ID);
    assert.deepEqual(filter.type, { $in: ['app_error'] });
    assert.ok(Math.abs(Date.now() - 30 * 864e5 - filter.createdAt.$gte) < 5000);
    assert.equal(filter.platform, 'android');
    assert.equal(String(filter.userId), OTHER_ID);
    await call('GET', '/api/admin/app-activity?group=__proto__&days=5&platform=mac&userId=nope');
    assert.deepEqual(filter.type, { $ne: 'active' });
    assert.ok(Math.abs(Date.now() - 7 * 864e5 - filter.createdAt.$gte) < 5000);
    assert.equal(filter.platform, undefined);
    assert.equal(filter.userId, undefined);
    await call('GET', '/api/admin/app-activity?group=feature');
    assert.deepEqual(filter.type.$in, ['pdf_download', 'share_image', 'share_pdf', 'share_text', 'ikea_tap', 'paywall_open', 'design_saved',
      'shopping_list_open', 'explore_style_open', 'notifications_open']);
  } finally {
    [AppEvent.find, AppEvent.countDocuments] = orig;
  }
});

test('user detail adds recent activity without active, and wrong passwords in 30 days', async () => {
  users[OTHER_ID] = { _id: OTHER_ID, role: 'admin', status: 'active' };
  const rows = [{ type: 'ikea_tap', label: 'Sofa' }];
  const empty = { sort: () => empty, limit: () => empty, lean: async () => [] };
  let findFilter, limitArg, countFilter;
  const evChain = { sort: () => evChain, limit: (n) => ((limitArg = n), evChain), lean: async () => rows };
  const orig = [User.findById, Design.find, Feedback.find, Payment.find, Payment.findOne, AppEvent.find, AppEvent.countDocuments];
  const target = users[OTHER_ID];
  User.findById = (id) => {
    const p = Promise.resolve(String(id) === OTHER_ID ? target : me);
    p.select = () => ({ lean: async () => target });
    return p;
  };
  Design.find = () => empty;
  Feedback.find = () => empty;
  Payment.find = () => empty;
  Payment.findOne = async () => null;
  AppEvent.find = (f) => ((findFilter = f), evChain);
  AppEvent.countDocuments = async (f) => ((countFilter = f), 2);
  try {
    const body = await (await call('GET', `/api/admin/users/${OTHER_ID}`)).json();
    assert.deepEqual(body.recentActivity, rows);
    assert.equal(body.failedLogins30d, 2);
    assert.deepEqual(findFilter, { userId: OTHER_ID, type: { $ne: 'active' } });
    assert.equal(limitArg, 10);
    assert.equal(countFilter.type, 'login_failed');
    assert.ok(Math.abs(Date.now() - 30 * 864e5 - countFilter.createdAt.$gte) < 5000);
  } finally {
    [User.findById, Design.find, Feedback.find, Payment.find, Payment.findOne, AppEvent.find, AppEvent.countDocuments] = orig;
    delete users[OTHER_ID];
  }
});

test('app-events export: columns, kind labels, deleted user, formula labels defused', async () => {
  const d = new Date('2026-12-01T08:00:00Z');
  const rows = [
    { type: 'ikea_tap', label: '=HYPERLINK("x")', userId: { name: 'Aina', email: 'a@x.co' }, platform: 'web', appVersion: '1.0.0+1', createdAt: d },
    { type: 'account_deleted', label: '', userId: null, platform: 'unknown', appVersion: '', createdAt: d },
  ];
  let filter;
  const find = AppEvent.find;
  AppEvent.find = (f) => ((filter = f), { populate: () => ({ sort: () => ({ lean: async () => rows }) }) });
  try {
    const lines = await csvLines('app-events');
    assert.equal(lines[0], 'when,kind,type,user,email,platform,appVersion,label');
    assert.match(lines[1], /,Feature,ikea_tap,Aina,a@x\.co,web,1\.0\.0\+1,"'=HYPERLINK\(""x""\)"$/);
    assert.match(lines[2], /,Account,account_deleted,,,unknown,,$/);
    assert.deepEqual(filter.type, { $ne: 'active' });
    assert.ok(Math.abs(Date.now() - 7 * 864e5 - filter.createdAt.$gte) < 5000); // the page's default 7 days
    // The export follows the page's filters.
    await csvLines(`app-events?group=error&days=30&platform=web&userId=${OTHER_ID}`);
    assert.deepEqual(filter.type, { $in: ['app_error'] });
    assert.ok(Math.abs(Date.now() - 30 * 864e5 - filter.createdAt.$gte) < 5000);
    assert.equal(filter.platform, 'web');
    assert.equal(String(filter.userId), OTHER_ID);
  } finally {
    AppEvent.find = find;
  }
});

test('users list sorts by last active on the server; unknown sort keys keep newest sign-ups first', async () => {
  const sorts = [];
  const chain = { select: () => chain, sort: (x) => (sorts.push(x), chain), skip: () => chain, limit: () => chain, lean: async () => [] };
  const [find, count] = [User.find, User.countDocuments];
  User.find = () => chain;
  User.countDocuments = async () => 0;
  try {
    for (const sort of ['lastActive', '-lastActive', '__proto__', '']) await call('GET', `/api/admin/users?sort=${sort}`);
    assert.deepEqual(sorts, [
      { lastActiveAt: 1, _id: 1 }, { lastActiveAt: -1, _id: -1 }, { createdAt: -1 }, { createdAt: -1 },
    ]);
  } finally {
    [User.find, User.countDocuments] = [find, count];
  }
});

test('users list rows carry last active fields', async () => {
  const at = new Date('2026-12-01T08:00:00Z');
  const row = { _id: TARGET_ID, lastActiveAt: at, lastPlatform: 'android', lastAppVersion: '1.0.0+1' };
  const chain = { select: () => chain, sort: () => chain, skip: () => chain, limit: () => chain, lean: async () => [row] };
  const [find, count, agg] = [User.find, User.countDocuments, Design.aggregate];
  User.find = () => chain;
  User.countDocuments = async () => 1;
  Design.aggregate = async () => [];
  try {
    const item = (await (await call('GET', '/api/admin/users')).json()).items[0];
    assert.equal(item.lastActiveAt, at.toISOString());
    assert.equal(item.lastPlatform, 'android');
    assert.equal(item.lastAppVersion, '1.0.0+1');
  } finally {
    [User.find, User.countDocuments, Design.aggregate] = [find, count, agg];
  }
});

test('settings: read with defaults, validated partial update, audited', async () => {
  const AppSettings = require('../models/AppSettings');
  const ApiUsage = require('../models/ApiUsage');
  const orig = [AppSettings.current, AppSettings.findByIdAndUpdate, User.find, ApiUsage.aggregate];
  ApiUsage.aggregate = async () => [];
  let update = null;
  AppSettings.current = async () => ({ ...AppSettings.DEFAULTS });
  User.find = () => chainOf([{ email: 'admin@example.com' }]);
  AppSettings.findByIdAndUpdate = (_id, u) => ((update = u), { lean: async () => ({ _id, ...u }) });
  audits.length = 0;
  try {
    const got = await (await call('GET', '/api/admin/settings')).json();
    assert.deepEqual(got.settings, {
      aiPaused: false, pauseMessage: '', imageQuality: 'low', alertsOn: true, aiBudget: null, lastAlert: null, updatedAt: null,
    });
    assert.equal(got.aiCost, 0);
    assert.deepEqual(got.alertRecipients, ['admin@example.com']);
    assert.deepEqual(got.plan, { freeQuota: 2, proQuota: 25, price: '9.90', passDays: 30 });

    assert.equal((await call('PATCH', '/api/admin/settings', {})).status, 400);
    assert.equal((await call('PATCH', '/api/admin/settings', { aiPaused: 'yes' })).status, 400);
    assert.equal((await call('PATCH', '/api/admin/settings', { imageQuality: 'high' })).status, 400);
    assert.equal((await call('PATCH', '/api/admin/settings', { alertsOn: 'off' })).status, 400);
    assert.equal((await call('PATCH', '/api/admin/settings', { pauseMessage: 'x'.repeat(201) })).status, 400);
    assert.equal(update, null);

    const res = await call('PATCH', '/api/admin/settings', { aiPaused: true, pauseMessage: ' Back soon ' });
    assert.equal(res.status, 200);
    assert.deepEqual(update, { aiPaused: true, pauseMessage: 'Back soon' });
    assert.equal((await res.json()).settings.imageQuality, 'low');
    assert.equal(audits.at(-1).action, 'settings.update');
    assert.equal(audits.at(-1).summary, 'AI designs paused, pause message edited');

    await call('PATCH', '/api/admin/settings', { alertsOn: false });
    assert.deepEqual(update, { alertsOn: false });
    assert.equal(audits.at(-1).summary, 'alert emails off');
  } finally {
    [AppSettings.current, AppSettings.findByIdAndUpdate, User.find, ApiUsage.aggregate] = orig;
  }
});

test('GET /settings still works with aiCost null when the usage read fails', async () => {
  const ApiUsage = require('../models/ApiUsage');
  const AppSettings = require('../models/AppSettings');
  const orig = [AppSettings.current, User.find, ApiUsage.aggregate, console.error];
  AppSettings.current = async () => ({ ...AppSettings.DEFAULTS });
  User.find = () => chainOf([]);
  ApiUsage.aggregate = async () => { throw new Error('db down'); };
  console.error = () => {};
  try {
    const res = await call('GET', '/api/admin/settings');
    assert.equal(res.status, 200);
    assert.equal((await res.json()).aiCost, null);
  } finally {
    [AppSettings.current, User.find, ApiUsage.aggregate, console.error] = orig;
  }
});

test('PATCH /settings validates aiBudget and audits it', async () => {
  const ApiUsage = require('../models/ApiUsage');
  const AppSettings = require('../models/AppSettings');
  const orig = [AppSettings.current, AppSettings.findByIdAndUpdate, User.find, ApiUsage.aggregate];
  let update = null;
  AppSettings.current = async () => ({ ...AppSettings.DEFAULTS, aiBudget: 10 });
  User.find = () => chainOf([]);
  ApiUsage.aggregate = async () => [{ _id: 'image', n: 100 }];
  AppSettings.findByIdAndUpdate = (_id, u) => ((update = u), { lean: async () => ({ _id, ...u }) });
  audits.length = 0;
  try {
    for (const bad of ['10', 0, -1, 10.005, 1000.01]) {
      assert.equal((await call('PATCH', '/api/admin/settings', { aiBudget: bad })).status, 400, String(bad));
    }
    assert.equal(update, null);
    const res = await call('PATCH', '/api/admin/settings', { aiBudget: 10 });
    assert.equal(res.status, 200);
    assert.deepEqual(update, { aiBudget: 10 });
    assert.equal(audits.at(-1).summary, 'AI budget set to $10.00');
    assert.equal((await res.json()).settings.aiBudget, 10);
    await call('PATCH', '/api/admin/settings', { aiBudget: null });
    assert.deepEqual(update, { aiBudget: null });
    assert.equal(audits.at(-1).summary, 'AI budget off');
    const got = await (await call('GET', '/api/admin/settings')).json();
    assert.equal(got.settings.aiBudget, 10);
    assert.equal(got.aiCost, 4.5);
  } finally {
    [AppSettings.current, AppSettings.findByIdAndUpdate, User.find, ApiUsage.aggregate] = orig;
  }
});

test('settings: test alert emails every active admin, 502 when Resend fails', async () => {
  const find = User.find;
  const realFetch = global.fetch;
  const filters = [];
  let mail = null;
  User.find = (f) => (filters.push(f), chainOf([{ email: 'a@example.com' }, { email: 'b@example.com' }]));
  process.env.RESEND_API_KEY = 're_test';
  process.env.MAIL_FROM = 'ForgeRoom <alerts@example.com>';
  // Only Resend is stubbed; the test's own calls to the app go through.
  global.fetch = async (url, init) => (String(url).startsWith('https://api.resend.com')
    ? ((mail = JSON.parse(init.body)), new Response('{}', { status: mail.subject.includes('Test') && process.env.FAIL_MAIL ? 500 : 200 }))
    : realFetch(url, init));
  audits.length = 0;
  try {
    const res = await call('POST', '/api/admin/settings/test-alert');
    assert.equal(res.status, 200);
    assert.deepEqual((await res.json()).sentTo, ['a@example.com', 'b@example.com']);
    assert.deepEqual(filters[0], { role: 'admin', status: 'active' });
    assert.deepEqual(mail.to, ['a@example.com', 'b@example.com']);
    assert.equal(mail.subject, '[ForgeRoom] Warning: Test alert');
    assert.equal(audits.at(-1).action, 'settings.test_alert');

    process.env.FAIL_MAIL = '1';
    audits.length = 0;
    assert.equal((await call('POST', '/api/admin/settings/test-alert')).status, 502);
    assert.equal(audits.length, 0);
  } finally {
    delete process.env.FAIL_MAIL;
    User.find = find;
    global.fetch = realFetch;
  }
});

test('ikea cache lists rows with product count and expiry', async () => {
  const IkeaCache = require('../models/IkeaCache');
  const find = IkeaCache.find;
  let sorted;
  IkeaCache.find = () => ({
    sort: (s) => ((sorted = s), {
      lean: async () => [{ keyword: 'sofa', products: [{ name: 'A' }, { name: 'B' }], cachedAt: new Date('2026-12-08T06:00:00Z') }],
    }),
  });
  try {
    const res = await call('GET', '/api/admin/ikea-cache');
    assert.equal(res.status, 200);
    const { items } = await res.json();
    assert.equal(items[0].keyword, 'sofa');
    assert.equal(items[0].productCount, 2);
    assert.equal(items[0].expiresAt, '2026-12-09T06:00:00.000Z');
    assert.deepEqual(sorted, { cachedAt: -1 });
  } finally {
    IkeaCache.find = find;
  }
});

test('ikea cache clears one word by its encoded path and audits it', async () => {
  const IkeaCache = require('../models/IkeaCache');
  const deleteOne = IkeaCache.deleteOne;
  const filters = [];
  let deletedCount = 1;
  IkeaCache.deleteOne = async (f) => (filters.push(f), { deletedCount });
  audits.length = 0;
  try {
    const res = await call('DELETE', '/api/admin/ikea-cache/coffee%20table');
    assert.equal(res.status, 200);
    assert.deepEqual(await res.json(), { ok: true });
    assert.deepEqual(filters[0], { keyword: 'coffee table' });
    assert.equal(audits.at(-1).action, 'ikea.clear');
    assert.match(audits.at(-1).summary, /coffee table/);

    deletedCount = 0;
    audits.length = 0;
    const missing = await call('DELETE', '/api/admin/ikea-cache/nope');
    assert.equal(missing.status, 404);
    assert.deepEqual(await missing.json(), { error: 'Saved search not found' });
    assert.equal(audits.length, 0);
  } finally {
    IkeaCache.deleteOne = deleteOne;
  }
});

test('ikea cache clear all audits the count', async () => {
  const IkeaCache = require('../models/IkeaCache');
  const deleteMany = IkeaCache.deleteMany;
  IkeaCache.deleteMany = async () => ({ deletedCount: 3 });
  audits.length = 0;
  try {
    const res = await call('DELETE', '/api/admin/ikea-cache');
    assert.deepEqual(await res.json(), { ok: true, cleared: 3 });
    assert.equal(audits.at(-1).action, 'ikea.clear_all');
    assert.match(audits.at(-1).summary, /3/);
  } finally {
    IkeaCache.deleteMany = deleteMany;
  }
});

test('funnel route: 400 on a bad month; leaves out admins and reads paid payments only', async () => {
  const Generation = require('../models/Generation');
  const Payment = require('../models/Payment');
  const { monthRange } = require('../utils/admin');
  const origUser = User.find, origDesign = Design.aggregate, origGen = Generation.aggregate, origPay = Payment.find;
  let userFilter, payFilter;
  User.find = (f) => ((userFilter = f), { select: () => ({ lean: async () => [] }) });
  Design.aggregate = async () => [];
  Generation.aggregate = async () => [];
  Payment.find = (f) => ((payFilter = f), { select: () => ({ lean: async () => [] }) });
  try {
    assert.equal((await call('GET', '/api/admin/funnel?month=2026-13')).status, 400);
    const res = await call('GET', '/api/admin/funnel?month=2026-11');
    assert.equal(res.status, 200);
    const body = await res.json();
    assert.deepEqual(userFilter.role, { $ne: 'admin' });
    assert.equal(userFilter.createdAt.$gte.getTime(), monthRange('2026-06').start.getTime());
    assert.equal(payFilter.status, 'paid');
    assert.ok(body.steps && 'gifted' in body);
    assert.equal(body.trend.length, 6);
  } finally {
    User.find = origUser;
    Design.aggregate = origDesign;
    Generation.aggregate = origGen;
    Payment.find = origPay;
  }
});

test('styles: list with counts, hide/show, guards, audited', async () => {
  const AppSettings = require('../models/AppSettings');
  const names = require('../data/styles.json');
  const orig = [AppSettings.current, AppSettings.findByIdAndUpdate, Design.aggregate];
  let hidden = [];
  let update = null;
  AppSettings.current = async () => ({ ...AppSettings.DEFAULTS, hiddenStyles: hidden });
  Design.aggregate = async () => [{ _id: names[0], designs: 3, up: 2, down: 1 }];
  AppSettings.findByIdAndUpdate = (_id, u) => ((update = u), { lean: async () => ({ _id, hiddenStyles: hidden }) });
  const patch = (n, b) => call('PATCH', `/api/admin/styles/${encodeURIComponent(n)}`, b);
  audits.length = 0;
  try {
    const got = await (await call('GET', '/api/admin/styles')).json();
    assert.equal(got.styles.length, 21);
    assert.deepEqual(got.styles[0], { name: names[0], designs: 3, up: 2, down: 1 });
    assert.deepEqual(got.hidden, []);

    const res = await patch('Coastal / Hamptons', { hidden: true });
    assert.equal(res.status, 200);
    assert.deepEqual(update, { $addToSet: { hiddenStyles: 'Coastal / Hamptons' } });
    assert.equal(audits.at(-1).action, 'style.hide');
    assert.equal(audits.at(-1).summary, 'Coastal / Hamptons');
    await patch('Coastal / Hamptons', { hidden: false });
    assert.deepEqual(update, { $pull: { hiddenStyles: 'Coastal / Hamptons' } });
    assert.equal(audits.at(-1).action, 'style.show');

    update = null;
    assert.equal((await patch('Nope', { hidden: true })).status, 404);
    assert.equal((await patch(names[0], { hidden: 'yes' })).status, 400);

    hidden = names.slice(0, 20);
    const last = await patch(names[20], { hidden: true });
    assert.equal(last.status, 409);
    assert.deepEqual(await last.json(), { error: 'At least one style must stay shown' });
    assert.equal(update, null);

    hidden = [names[0]];
    const again = await patch(names[0], { hidden: true });
    assert.equal(again.status, 200);
    assert.deepEqual((await again.json()).hidden, [names[0]]);
  } finally {
    [AppSettings.current, AppSettings.findByIdAndUpdate, Design.aggregate] = orig;
  }
});

test('app activity summary: counts, 30 filled days of distinct users, platforms, android versions, 7-day groups', async () => {
  const OTHER_ID2 = '64b0000000000000000000c3';
  const today = klDates(1)[0];
  let dailyPipeline = null;
  const orig = [User.countDocuments, User.aggregate, AppEvent.aggregate, User.find];
  const midnight = klMidnight(today).getTime();
  const countFilters = [];
  let userMatch = null;
  User.find = (f) => ({ distinct: async () => (f.role === 'admin' ? [ADMIN_ID] : []) });
  User.countDocuments = async (f) => {
    countFilters.push(f);
    if (!f.lastActiveAt) return 20;
    const t = f.lastActiveAt.$gte.getTime();
    return t === midnight ? 3 : t < Date.now() - 20 * 86400000 ? 8 : 5; // today / 30 days / 7 days
  };
  AppEvent.aggregate = async (p) => {
    if (p[0].$match.type === 'active') {
      dailyPipeline = p;
      return [{ _id: today, n: 2 }];
    }
    return [
      { _id: 'ikea_tap', n: 4, users: [] }, { _id: 'share_text', n: 1, users: [] }, { _id: 'share_pdf', n: 2, users: [] },
      { _id: 'app_error', n: 3, users: [OTHER_ID, null, OTHER_ID2] }, { _id: 'login_failed', n: 2, users: [] },
    ];
  };
  User.aggregate = async (p) => (userMatch = p[0].$match) && [
    { _id: { p: 'web', v: '1.0.0+1' }, n: 5 }, { _id: { p: 'android', v: '1.0.0+1' }, n: 2 },
    { _id: { p: 'android', v: '1.0.1+2' }, n: 1 }, { _id: { p: '', v: '' }, n: 1 },
  ];
  try {
    const b = await (await call('GET', '/api/admin/app-activity/summary')).json();
    assert.deepEqual([b.activeToday, b.active7, b.active30, b.totalUsers], [3, 5, 8, 20]);
    assert.equal(b.dailyActive.length, 30);
    assert.deepEqual(b.dailyActive.at(-1), { day: today, n: 2 });
    assert.equal(b.dailyActive[0].n, 0);
    assert.deepEqual(Object.keys(dailyPipeline[1].$group._id).sort(), ['day', 'userId']); // distinct users
    assert.deepEqual(b.platforms, { web: 5, android: 3, ios: 0, unknown: 1 });
    assert.deepEqual(b.versions, [{ version: '1.0.1+2', n: 1 }, { version: '1.0.0+1', n: 2 }]);
    assert.deepEqual(b.features, {
    ikea_tap: 4, pdf_download: 0, share: 3, paywall_open: 0, shopping_list_open: 0, explore_style_open: 0, notifications_open: 0,
  });
    assert.deepEqual(b.errors, { count: 3, users: 2 });
    assert.deepEqual(b.security, { login_failed: 2, password_reset_request: 0, account_deleted: 0 });
    // Admins are left out of every user count, the daily chart and the platform shares.
    assert.equal(countFilters.length, 4);
    for (const f of countFilters) assert.deepEqual(f.role, { $ne: 'admin' });
    assert.deepEqual(userMatch.role, { $ne: 'admin' });
    assert.deepEqual(dailyPipeline[0].$match.userId, { $nin: [ADMIN_ID] });
  } finally {
    [User.countDocuments, User.aggregate, AppEvent.aggregate, User.find] = orig;
  }
});

// ---- GET /report ----
test('report rejects a bad or future month', async () => {
  const { klMonth } = require('../utils/admin');
  const [y, m] = klMonth().split('-').map(Number);
  const d = new Date(Date.UTC(y, m, 1));
  const next = `${d.getUTCFullYear()}-${String(d.getUTCMonth() + 1).padStart(2, '0')}`;
  for (const m of ['abc', '2026-13', next]) {
    assert.equal((await call('GET', `/api/admin/report?month=${m}`)).status, 400, m);
  }
});

// Stubs every model the report reads; returns the captured calls and a restore().
function stubReport({ adminIds = [] } = {}) {
  const SupportMessage = require('../models/SupportMessage');
  const ApiUsage = require('../models/ApiUsage');
  const Generation = require('../models/Generation');
  const AppSettings = require('../models/AppSettings');
  const models = [User, AppEvent, Design, Feedback, SupportMessage, ApiUsage, Generation];
  const keys = ['find', 'countDocuments', 'aggregate', 'distinct'];
  const saved = models.map((m) => keys.map((k) => m[k]));
  const realCurrent = AppSettings.current;
  const cap = { users: [], events: [], other: [] };
  User.find = () => ({ distinct: async () => adminIds });
  User.countDocuments = async (f) => (cap.users.push(f), 0);
  AppEvent.aggregate = async (p) => (cap.events.push(p), []);
  for (const m of [Design, Feedback, SupportMessage, ApiUsage]) {
    m.aggregate = async (p) => (m === ApiUsage || cap.other.push([m.modelName, p[0].$match]), []);
  }
  for (const m of [Design, Feedback, SupportMessage, Generation]) {
    m.countDocuments = async (f) => (cap.other.push([m.modelName, f]), 0);
  }
  AppSettings.current = async () => ({ ...AppSettings.DEFAULTS, aiBudget: null });
  cap.restore = () => {
    models.forEach((m, i) => keys.forEach((k, j) => { m[k] = saved[i][j]; }));
    AppSettings.current = realCurrent;
  };
  return cap;
}

test('report on an empty month has nulls, not NaN', async () => {
  const cap = stubReport();
  try {
    const { klMonth, monthDays } = require('../utils/admin');
    const res = await call('GET', '/api/admin/report');
    assert.equal(res.status, 200);
    const b = await res.json();
    assert.equal(b.month, klMonth());
    assert.equal(b.current.likedPct, null);
    assert.equal(b.ratings.feedbackAvg, null);
    assert.equal(b.ratings.topStyle, null);
    assert.equal(b.ai.okRate, null);
    assert.equal(b.ai.avgMs, null);
    assert.equal(b.budget, null);
    assert.deepEqual(b.daily.map((d) => d.date), monthDays(klMonth(), new Date()));
    assert.ok(b.daily.every((d) => d.n === 0));
    assert.equal(b.current.avgDailyActive, 0);
    assert.deepEqual(b.ai.calls, { vlm: 0, llm: 0, image: 0, ikea: 0 });
    assert.equal(b.previous.designs, 0);
  } finally {
    cap.restore();
  }
});

test('report of January compares with December', async () => {
  const cap = stubReport();
  try {
    const { monthRange } = require('../utils/admin');
    assert.equal((await call('GET', '/api/admin/report?month=2026-01')).status, 200);
    const dec = monthRange('2025-12').start.getTime();
    assert.ok(cap.users.some((f) => f.createdAt.$gte.getTime() === dec));
  } finally {
    cap.restore();
  }
});

test('report leaves admins out', async () => {
  const cap = stubReport({ adminIds: [ADMIN_ID] });
  try {
    assert.equal((await call('GET', '/api/admin/report')).status, 200);
    assert.ok(cap.users.length >= 2);
    for (const f of cap.users) assert.deepEqual(f.role, { $ne: 'admin' });
    assert.ok(cap.events.length >= 1);
    for (const p of cap.events) assert.deepEqual(p[0].$match.userId, { $nin: [ADMIN_ID] });
    const seen = new Set(cap.other.map(([name]) => name));
    assert.deepEqual([...seen].sort(), ['Design', 'Feedback', 'Generation', 'SupportMessage']);
    for (const [name, f] of cap.other) assert.deepEqual(f.userId, { $nin: [ADMIN_ID] }, name);
  } finally {
    cap.restore();
  }
});

test('report of an old month has no activity', async () => {
  const cap = stubReport();
  try {
    const b = await (await call('GET', '/api/admin/report?month=2026-01')).json();
    assert.equal(b.current.activeUsers, null);
    assert.equal(b.current.avgDailyActive, null);
    assert.deepEqual(b.daily, []);
    assert.equal(cap.events.length, 0);
  } finally {
    cap.restore();
  }
});

// ---- Payments: re-check with Bayarcash, mark refunded ----

// One in-memory Payment; findById supports await, .lean() and .populate().lean().
async function withPaymentStore(row, fn) {
  const bayarcash = require('../utils/bayarcash');
  const env = ['BAYARCASH_API_TOKEN', 'BAYARCASH_SECRET_KEY', 'BAYARCASH_PORTAL_KEY'];
  env.forEach((k) => (process.env[k] = 'x'));
  const store = { row, userUpdates: [], txs: [] };
  const q = (v) => { const c = { lean: async () => v, populate: () => c, then: (a, b) => Promise.resolve(v).then(a, b) }; return c; };
  const hit = (f) => row && String(f._id) === String(row._id) &&
    (!f.status || (typeof f.status === 'string' ? row.status === f.status : !f.status.$nin.includes(row.status))) &&
    (!f.source || row.source === f.source);
  const orig = [Payment.findById, Payment.findOneAndUpdate, Payment.updateOne, Payment.findOne, User.updateOne,
    Generation.countDocuments, bayarcash.findTransactions];
  Payment.findById = (id) => q(row && String(id) === String(row._id) ? { ...row } : null);
  Payment.findOneAndUpdate = async (f, u) => (hit(f) ? Object.assign(row, u) : null);
  Payment.updateOne = async (f, u) => (hit(f) && Object.assign(row, u), {});
  Payment.findOne = async () => null; // no other active pass
  User.updateOne = async (_f, u) => (store.userUpdates.push(u), {});
  Generation.countDocuments = async () => 0;
  bayarcash.findTransactions = async () => { if (store.txs === 'down') throw new Error('down'); return store.txs; };
  audits.length = 0;
  try {
    await fn(store);
  } finally {
    [Payment.findById, Payment.findOneAndUpdate, Payment.updateOne, Payment.findOne, User.updateOne,
      Generation.countDocuments, bayarcash.findTransactions] = orig;
    env.forEach((k) => delete process.env[k]);
  }
}
const PAY_ID = '64b0000000000000000000c1';
const fpx = (extra) => ({ _id: PAY_ID, userId: TARGET_ID, orderNumber: 'FR1', amount: '9.90', source: 'fpx', status: 'paid', ...extra });

test('refund marks a paid FPX payment refunded, ends its running pass and audits', async () => {
  await withPaymentStore(fpx({ periodEnd: new Date(Date.now() + 86400000) }), async (s) => {
    const res = await call('POST', `/api/admin/payments/${PAY_ID}/refund`);
    assert.equal(res.status, 200);
    assert.equal((await res.json()).payment.status, 'refunded');
    assert.equal(String(s.row.refundedBy), ADMIN_ID);
    assert.ok(s.row.periodEnd <= new Date());
    assert.ok(s.userUpdates[0].proUntil instanceof Date);
    assert.equal(audits[0].action, 'payment.refund');
    // Twice is refused: it is no longer paid.
    assert.equal((await call('POST', `/api/admin/payments/${PAY_ID}/refund`)).status, 400);
  });
});

test('refund of an ended pass leaves the user alone; admin grants and pending payments are refused', async () => {
  await withPaymentStore(fpx({ periodEnd: new Date(Date.now() - 1000) }), async (s) => {
    assert.equal((await call('POST', `/api/admin/payments/${PAY_ID}/refund`)).status, 200);
    assert.deepEqual(s.userUpdates, []);
  });
  await withPaymentStore(fpx({ source: 'admin' }), async () => {
    assert.equal((await call('POST', `/api/admin/payments/${PAY_ID}/refund`)).status, 400);
  });
  await withPaymentStore(fpx({ status: 'pending' }), async () => {
    assert.equal((await call('POST', `/api/admin/payments/${PAY_ID}/refund`)).status, 400);
  });
  await withPaymentStore(null, async () => {
    assert.equal((await call('POST', `/api/admin/payments/${PAY_ID}/refund`)).status, 404);
  });
});

test('recheck: a missed success makes the pass; a refund there refunds; mismatch and none change nothing', async () => {
  await withPaymentStore(fpx({ status: 'pending' }), async (s) => {
    s.txs = [{ id: 'trx_9', status: 2, amount: 9.9 }, { id: 'trx_9', status: 3, amount: 9.9, payer_bank_name: 'SBI Bank A' }];
    const body = await (await call('POST', `/api/admin/payments/${PAY_ID}/recheck`)).json();
    assert.equal(s.row.status, 'paid');
    assert.equal(s.row.payerBankName, 'SBI Bank A');
    assert.equal(s.row.transactionId, 'trx_9');
    assert.match(body.result, /Successful\. Changed from pending to paid/);
    assert.equal(audits[0].action, 'payment.recheck');

    s.txs = [{ status: 3, amount: 9.9 }, { status: 8, amount: 9.9 }];
    const again = await (await call('POST', `/api/admin/payments/${PAY_ID}/recheck`)).json();
    assert.equal(s.row.status, 'refunded');
    assert.equal(s.row.refundedBy, undefined);
    assert.match(again.result, /Refund\. Changed from paid to refunded/);
  });
  await withPaymentStore(fpx({ status: 'pending' }), async (s) => {
    s.txs = [{ status: 3, amount: 0.1 }];
    const body = await (await call('POST', `/api/admin/payments/${PAY_ID}/recheck`)).json();
    assert.equal(s.row.status, 'pending');
    assert.match(body.result, /RM0\.1, not RM9\.90/);
    s.txs = [];
    assert.match((await (await call('POST', `/api/admin/payments/${PAY_ID}/recheck`)).json()).result, /no transaction/);
    s.txs = 'down';
    assert.equal((await call('POST', `/api/admin/payments/${PAY_ID}/recheck`)).status, 502);
  });
});

test('pay testers: add validates, lowercases and audits; duplicates refused; remove pulls', async () => {
  const AppSettings = require('../models/AppSettings');
  const ApiUsage = require('../models/ApiUsage');
  const orig = [AppSettings.current, AppSettings.findByIdAndUpdate, User.find, ApiUsage.aggregate, process.env.BAYARCASH_TEST_EMAILS];
  let list = ['old@x.co'];
  let update = null;
  process.env.BAYARCASH_TEST_EMAILS = 'Server@x.co';
  ApiUsage.aggregate = async () => [];
  User.find = () => chainOf([]);
  AppSettings.current = async () => ({ ...AppSettings.DEFAULTS, payTesters: list });
  AppSettings.findByIdAndUpdate = (_id, u) => {
    update = u;
    if (u.$addToSet) list = [...list, u.$addToSet.payTesters];
    if (u.$pull) list = list.filter((e) => e !== u.$pull.payTesters);
    return { lean: async () => ({ _id, payTesters: list }) };
  };
  audits.length = 0;
  try {
    const got = await (await call('GET', '/api/admin/settings')).json();
    assert.deepEqual(got.payTesters.server, ['server@x.co']);
    assert.deepEqual(got.payTesters.added, ['old@x.co']);

    for (const email of ['', 'nope', 'a b@x.co', 'OLD@x.co', 'server@X.co']) {
      assert.equal((await call('POST', '/api/admin/settings/pay-testers', { email })).status, 400, email);
    }
    assert.equal(update, null);

    const res = await call('POST', '/api/admin/settings/pay-testers', { email: ' Penilai@UiTM.edu.my ' });
    assert.equal(res.status, 200);
    assert.deepEqual((await res.json()).payTesters.added, ['old@x.co', 'penilai@uitm.edu.my']);
    assert.equal(audits.at(-1).action, 'settings.pay_tester_add');

    const del = await call('DELETE', '/api/admin/settings/pay-testers/OLD%40x.co');
    assert.deepEqual((await del.json()).payTesters.added, ['penilai@uitm.edu.my']);
    assert.equal(audits.at(-1).action, 'settings.pay_tester_remove');
  } finally {
    [AppSettings.current, AppSettings.findByIdAndUpdate, User.find, ApiUsage.aggregate] = orig;
    if (orig[4] === undefined) delete process.env.BAYARCASH_TEST_EMAILS; else process.env.BAYARCASH_TEST_EMAILS = orig[4];
  }
});
