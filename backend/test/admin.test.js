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
const { pageParams } = require('../utils/admin');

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
      generatedImageUrl: `https://api.forgeroom.naabel.com/api/images/${render}`,
      roomPhotoUrl: `https://api.forgeroom.naabel.com/api/images/${photo}`,
    }),
  });
  Design.deleteOne = async (q) => (deleted = q);
  Image.deleteMany = async (q) => (imageFilter = q);
  const res = await call('DELETE', `/api/admin/designs/${id}`);
  assert.equal(res.status, 200);
  assert.deepEqual(imageFilter, { _id: { $in: [render, photo] } });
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
