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
