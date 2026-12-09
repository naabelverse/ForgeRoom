// Bayarcash checkout, callback and return, with models stubbed (no Mongo, no network).
const { test, before, after, beforeEach } = require('node:test');
const assert = require('node:assert/strict');
const crypto = require('crypto');

process.env.ANTHROPIC_API_KEY = '';
process.env.JWT_SECRET = 'test-secret';
process.env.BAYARCASH_ENV = 'sandbox';
process.env.BAYARCASH_API_TOKEN = 'tok';
process.env.BAYARCASH_SECRET_KEY = 'sek';
process.env.BAYARCASH_PORTAL_KEY = 'portal';
process.env.BAYARCASH_TEST_EMAILS = 'Tester@Example.com, other@x.com';

const app = require('../server');
const { signToken } = require('../middleware/auth');
const bayarcash = require('../utils/bayarcash');
const User = require('../models/User');
const Payment = require('../models/Payment');
const Generation = require('../models/Generation');
const AppSettings = require('../models/AppSettings');

const USER_ID = '64b0000000000000000000b1';
const auth = { Authorization: `Bearer ${signToken(USER_ID)}` };
let base, server, email, rows, passes, testers;

// In-memory Payment collection with just the queries the routes use.
const match = (r, q) => Object.entries(q).every(([k, v]) =>
  v && typeof v === 'object' && '$ne' in v ? r[k] !== v.$ne
    : v && typeof v === 'object' && '$nin' in v ? !v.$nin.includes(r[k])
    : v && typeof v === 'object' && '$lte' in v ? r[k] <= v.$lte
      : v && typeof v === 'object' && '$gt' in v ? r[k] > v.$gt
        : String(r[k]) === String(v));

before(async () => {
  User.findById = async (id) => (id === USER_ID ? { _id: id, role: 'user', status: 'active', email, name: '  Ali  ' } : null);
  User.updateOne = async () => {};
  Generation.countDocuments = async () => 0;
  AppSettings.current = async () => ({ payTesters: testers });
  Payment.find = async () => [];
  Payment.create = async (d) => (rows.push({ ...d }), d);
  Payment.findOne = async (q) => rows.find((r) => match(r, q)) || null;
  Payment.updateOne = async (q, u) => { const r = rows.find((x) => match(x, q)); if (r) Object.assign(r, u); };
  Payment.findOneAndUpdate = async (q, u) => {
    const r = rows.find((x) => match(x, q));
    if (!r) return null;
    Object.assign(r, u);
    passes.push(r.orderNumber);
    return r;
  };
  server = app.listen(0);
  await new Promise((r) => server.once('listening', r));
  base = `http://localhost:${server.address().port}`;
});
after(() => server.close());
beforeEach(() => {
  email = 'tester@example.com';
  testers = [];
  rows = [];
  passes = [];
});

const pending = (extra = {}) => {
  const r = { _id: 'p1', userId: USER_ID, orderNumber: 'FR1', amount: '9.90', source: 'fpx', status: 'pending', ...extra };
  rows.push(r);
  return r;
};
const signed = (f) => ({ ...f, checksum: bayarcash.sign(f, bayarcash.CALLBACK_KEYS) });
const cb = (over = {}) => signed({
  record_type: 'transaction', transaction_id: 'trx_1', exchange_reference_number: 'ex1', exchange_transaction_id: 'et1',
  order_number: 'FR1', currency: 'MYR', amount: '9.90', payer_name: 'Ali', payer_email: 'tester@example.com',
  payer_bank_name: 'Test Bank', status: '3', status_description: 'Approved', datetime: '2026-12-09 12:00:00', ...over,
});
const post = (path, body, json = true) => fetch(base + path, {
  method: 'POST',
  headers: { 'Content-Type': json ? 'application/json' : 'application/x-www-form-urlencoded' },
  body: json ? JSON.stringify(body) : new URLSearchParams(body).toString(),
});

test('sign is HMAC-SHA256 over values sorted by key, joined with |', () => {
  const f = { payment_channel: 1, order_number: 'FR1', amount: '9.90', payer_name: 'Ali', payer_email: 'a@b.c' };
  const want = crypto.createHmac('sha256', 'sek').update('9.90|FR1|a@b.c|Ali|1').digest('hex');
  assert.equal(bayarcash.sign(f, Object.keys(f)), want);
});

test('verifyCallback: valid passes, a tampered field fails, JSON 9.9 matches a "9.90" signature', () => {
  assert.ok(bayarcash.verifyCallback(cb()));
  assert.ok(!bayarcash.verifyCallback({ ...cb(), status: '2' }));
  assert.ok(bayarcash.verifyCallback({ ...cb(), amount: 9.9 }));
  assert.ok(!bayarcash.verifyCallback({ ...cb(), checksum: undefined }));
});

test('canPay: sandbox allowlist is case-insensitive; production lets anyone; no keys = nobody', () => {
  assert.ok(bayarcash.canPay({ email: 'TESTER@example.com' }));
  assert.ok(!bayarcash.canPay({ email: 'stranger@x.com' }));
  assert.ok(bayarcash.canPay({ email: 'Stranger@x.com' }, ['stranger@x.com'])); // the admin's Settings list
  process.env.BAYARCASH_ENV = 'production';
  assert.ok(bayarcash.canPay({ email: 'stranger@x.com' }));
  process.env.BAYARCASH_ENV = 'sandbox';
  const t = process.env.BAYARCASH_API_TOKEN;
  delete process.env.BAYARCASH_API_TOKEN;
  assert.ok(!bayarcash.canPay({ email: 'tester@example.com' }));
  process.env.BAYARCASH_API_TOKEN = t;
});

test('billing/me: canBuy follows the allowlist', async () => {
  let b = await (await fetch(base + '/api/billing/me', { headers: auth })).json();
  assert.deepEqual([b.paymentsEnabled, b.canBuy], [true, true]);
  email = 'stranger@x.com';
  b = await (await fetch(base + '/api/billing/me', { headers: auth })).json();
  assert.deepEqual([b.paymentsEnabled, b.canBuy], [false, false]);
  testers = ['stranger@x.com']; // added in admin Settings
  b = await (await fetch(base + '/api/billing/me', { headers: auth })).json();
  assert.deepEqual([b.paymentsEnabled, b.canBuy], [true, true]);
});

test('checkout: 403 off the sandbox list, nothing created', async () => {
  email = 'stranger@x.com';
  const res = await fetch(base + '/api/billing/checkout', { method: 'POST', headers: auth });
  assert.equal(res.status, 403);
  assert.equal(rows.length, 0);
});

test('checkout: pending FR payment at the server price, intent id stored, url returned', async () => {
  let sent;
  const orig = bayarcash.createIntent;
  bayarcash.createIntent = async (a) => ((sent = a), { id: 'pi_1', url: 'https://pay.test/pi_1' });
  try {
    const res = await fetch(base + '/api/billing/checkout', { method: 'POST', headers: { ...auth, 'Content-Type': 'application/json' }, body: '{"amount":"0.01"}' });
    const body = await res.json();
    assert.equal(res.status, 200);
    assert.equal(body.url, 'https://pay.test/pi_1');
    assert.match(body.orderNumber, /^FR[0-9a-f]{24}$/);
    assert.deepEqual([rows[0].amount, rows[0].status, rows[0].source, rows[0].intentId], ['9.90', 'pending', 'fpx', 'pi_1']);
    assert.deepEqual([sent.amount, sent.payerName, sent.payerEmail], ['9.90', 'Ali', 'tester@example.com']);
  } finally { bayarcash.createIntent = orig; }
});

test('checkout: a Bayarcash error gives 502 and marks the payment failed', async () => {
  const orig = bayarcash.createIntent;
  bayarcash.createIntent = async () => { throw new Error('down'); };
  try {
    const res = await fetch(base + '/api/billing/checkout', { method: 'POST', headers: auth });
    assert.equal(res.status, 502);
    assert.equal(rows[0].status, 'failed');
  } finally { bayarcash.createIntent = orig; }
});

test('createIntent posts JSON with portal key, URLs, idempotency key and checksum', async () => {
  let req;
  const fake = async (url, init) => ((req = { url, init }), { status: 201, text: async () => '{"id":"pi_9","url":"https://u"}' });
  const out = await bayarcash.createIntent({ orderNumber: 'FR1', amount: '9.90', payerName: 'Ali', payerEmail: 'a@b.c' }, fake);
  const body = JSON.parse(req.init.body);
  assert.deepEqual(out, { id: 'pi_9', url: 'https://u' });
  assert.equal(req.url, 'https://api.console.bayarcash-sandbox.com/v3/payment-intents');
  assert.equal(req.init.headers['Idempotency-Key'], 'FR1');
  assert.equal(body.portal_key, 'portal');
  assert.equal(body.payment_channel, 1);
  assert.match(body.callback_url, /\/api\/billing\/callback$/);
  assert.equal(body.checksum, bayarcash.sign(body, ['amount', 'order_number', 'payer_email', 'payer_name', 'payment_channel']));
});

test('callback success creates exactly one pass, even when posted twice', async () => {
  pending();
  assert.equal((await post('/api/billing/callback', cb())).status, 200);
  assert.equal((await post('/api/billing/callback', cb())).status, 200);
  assert.deepEqual(passes, ['FR1']);
  assert.deepEqual([rows[0].status, rows[0].transactionId, rows[0].payerBankName], ['paid', 'trx_1', 'Test Bank']);
  assert.ok(rows[0].periodEnd > rows[0].periodStart);
});

test('callback works as a form post too', async () => {
  pending();
  assert.equal((await post('/api/billing/callback', cb(), false)).status, 200);
  assert.equal(rows[0].status, 'paid');
});

test('callback with a bad checksum is 400 and changes nothing', async () => {
  pending();
  assert.equal((await post('/api/billing/callback', { ...cb(), checksum: 'f'.repeat(64) })).status, 400);
  assert.equal(rows[0].status, 'pending');
});

test('callback for an unknown order is 404', async () => {
  assert.equal((await post('/api/billing/callback', cb())).status, 404);
});

test('callback amount mismatch is 400 and marks the payment failed; "9.9" equals "9.90"', async () => {
  pending();
  assert.equal((await post('/api/billing/callback', cb({ amount: '0.10' }))).status, 400);
  assert.equal(rows[0].status, 'failed');
  rows = [];
  pending();
  assert.equal((await post('/api/billing/callback', cb({ amount: '9.9' }))).status, 200);
  assert.equal(rows[0].status, 'paid');
});

test('a success callback after a failure callback still activates Pro, once', async () => {
  pending();
  await post('/api/billing/callback', cb({ status: '2' }));
  assert.equal(rows[0].status, 'failed');
  await post('/api/billing/callback', cb());
  await post('/api/billing/callback', cb());
  assert.equal(rows[0].status, 'paid');
  assert.deepEqual(passes, ['FR1']);
});

test('cancelled / abandoned map to cancelled; pending leaves it; none can undo paid', async () => {
  pending();
  await post('/api/billing/callback', cb({ status: '1' }));
  assert.equal(rows[0].status, 'pending');
  await post('/api/billing/callback', cb({ status: '5' }));
  assert.equal(rows[0].status, 'cancelled');
  rows[0].status = 'paid';
  await post('/api/billing/callback', cb({ status: '2' }));
  assert.equal(rows[0].status, 'paid');
});

test('a refund callback refunds a paid payment, ends its pass, and no retried callback undoes it', async () => {
  pending();
  await post('/api/billing/callback', cb());
  rows[0].periodEnd = new Date(Date.now() + 86400000);
  assert.equal((await post('/api/billing/callback', cb({ status: '8' }))).status, 200);
  assert.equal(rows[0].status, 'refunded');
  assert.ok(rows[0].periodEnd <= new Date());
  await post('/api/billing/callback', cb());
  await post('/api/billing/callback', cb({ status: '2' }));
  await post('/api/billing/callback', cb({ amount: '0.10' }));
  assert.equal(rows[0].status, 'refunded');
  assert.deepEqual(passes, ['FR1', 'FR1']); // the pass, then the refund; never a second pass
});

test('success for a deleted account marks it paid without a pass', async () => {
  pending({ userId: undefined });
  assert.equal((await post('/api/billing/callback', cb())).status, 200);
  assert.equal(rows[0].status, 'paid');
  assert.deepEqual(passes, []);
});

test('a pre-transaction callback is acknowledged and ignored', async () => {
  pending();
  assert.equal((await post('/api/billing/callback', { record_type: 'pre_transaction', order_number: 'FR1' })).status, 200);
  assert.equal(rows[0].status, 'pending');
});

test('return never grants Pro; a signed status picks the page, an unsigned one uses the stored status', async () => {
  pending();
  const f = { order_number: 'FR1', amount: '9.90', status: '3', transaction_id: 'trx_1' };
  const q = new URLSearchParams({ ...f, checksum: bayarcash.sign(f, bayarcash.RETURN_KEYS) });
  let res = await fetch(`${base}/api/billing/return?${q}`);
  let html = await res.text();
  assert.equal(res.status, 200);
  assert.match(html, /Payment successful/);
  assert.match(html, /\?payment=success/);
  assert.equal(rows[0].status, 'pending');
  assert.deepEqual(passes, []);

  html = await (await fetch(`${base}/api/billing/return?order_number=FR1&status=3&checksum=bad`)).text();
  assert.match(html, /Payment is processing/);
  rows[0].status = 'cancelled';
  html = await (await post('/api/billing/return', { order_number: 'FR1' }, false)).text();
  assert.match(html, /Payment failed or cancelled/);
});
