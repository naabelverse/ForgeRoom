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

let base;
let server;
let role = 'user';
let count = 0;
let created;
const USER_ID = '64b000000000000000000001';
const auth = { Authorization: `Bearer ${signToken(USER_ID)}` };

before(async () => {
  User.findById = async (id) => (id === USER_ID ? { _id: id, role, status: 'active' } : null);
  Payment.findOne = async () => null;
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
