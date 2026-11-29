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

const ADMIN_ID = '64b0000000000000000000a1';
const OTHER_ID = '64b0000000000000000000b2';
const adminAuth = { Authorization: `Bearer ${signToken(ADMIN_ID)}` };

// The signed-in admin; a test can swap it with as().
let me = { _id: ADMIN_ID, role: 'admin', status: 'active' };
const as = (fields) => (me = { _id: ADMIN_ID, role: 'admin', status: 'active', ...fields });
const audits = [];

let base;
let server;

before(async () => {
  User.findById = async (id) => (String(id) === ADMIN_ID ? me : null);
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
