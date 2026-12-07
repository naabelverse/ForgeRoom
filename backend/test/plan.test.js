const { test } = require('node:test');
const assert = require('node:assert/strict');
const Generation = require('../models/Generation');
const Payment = require('../models/Payment');
const User = require('../models/User');
const { getBilling, createPass, endPro } = require('../utils/plan');
const { withUserLock } = require('../utils/userLock');

const UID = '64b0000000000000000000c1';
const NOW = new Date('2026-12-15T04:00:00Z'); // 12:00 KL
const tick = () => new Promise((r) => setTimeout(r, 5));

function stub({ used = 0, pass = null, last = null } = {}) {
  const calls = { count: [] };
  Generation.countDocuments = async (f) => (calls.count.push(f), used);
  Payment.findOne = async (q) => (q.source === 'fpx' ? last : pass);
  return calls;
}

test('free user with one counted design: used 1, remaining 1, resetsAt next KL 1st', async () => {
  const calls = stub({ used: 1 });
  const b = await getBilling({ _id: UID, role: 'user' }, NOW);
  assert.equal(calls.count[0].plan, 'free');
  assert.deepEqual(
    [b.plan, b.quota, b.used, b.remaining, b.proUntil, b.price, b.paymentsEnabled, b.canBuy, b.lastPayment],
    ['free', 2, 1, 1, null, '9.90', false, false, null]
  );
  assert.equal(b.resetsAt, '2026-12-31T16:00:00.000Z');
});

test('pro rows never count toward free', async () => {
  const calls = stub();
  await getBilling({ _id: UID, role: 'user' }, NOW);
  assert.equal(calls.count.length, 1);
  assert.equal(calls.count[0].plan, 'free');
});

test('pro user: quota 25 + carryOver, resetsAt = periodEnd', async () => {
  const periodEnd = new Date(NOW.getTime() + 86400000);
  const calls = stub({ used: 4, pass: { periodStart: NOW, periodEnd, carryOver: 3 } });
  const b = await getBilling({ _id: UID, role: 'user' }, NOW);
  assert.equal(calls.count[0].plan, 'pro');
  assert.deepEqual([b.plan, b.quota, b.used, b.remaining], ['pro', 28, 4, 24]);
  assert.equal(b.resetsAt, periodEnd.toISOString());
  assert.equal(b.proUntil, periodEnd.toISOString());
});

test('an active admin bonus adds to the quota; an expired one does not', async () => {
  stub({ used: 2 });
  const until = new Date(NOW.getTime() + 86400000);
  let b = await getBilling({ _id: UID, role: 'user', bonusDesigns: 1, bonusUntil: until }, NOW);
  assert.deepEqual([b.quota, b.bonus, b.remaining], [3, 1, 1]);
  b = await getBilling({ _id: UID, role: 'user', bonusDesigns: 1, bonusUntil: new Date(NOW.getTime() - 1) }, NOW);
  assert.deepEqual([b.quota, b.bonus, b.remaining], [2, 0, 0]);
});

test('lastPayment is the latest fpx payment', async () => {
  const createdAt = new Date('2026-12-01T00:00:00Z');
  stub({ last: { orderNumber: 'X1', status: 'pending', createdAt } });
  const b = await getBilling({ _id: UID, role: 'user' }, NOW);
  assert.deepEqual(b.lastPayment, { orderNumber: 'X1', status: 'pending', createdAt: createdAt.toISOString() });
});

test('admin: plan admin, remaining null, never queries Generation', async () => {
  const calls = stub();
  const b = await getBilling({ _id: UID, role: 'admin' }, NOW);
  assert.deepEqual([b.plan, b.quota, b.used, b.remaining, b.resetsAt, b.proUntil], ['admin', null, null, null, null, null]);
  assert.equal(calls.count.length, 0);
});

// In-memory Payment/User stubs for createPass.
function store(used = () => 0) {
  const passes = [];
  const user = {};
  Generation.countDocuments = async () => (await tick(), used());
  Payment.findOne = async (q) => {
    await tick();
    return passes.filter((p) => p.status === 'paid' && p.periodStart <= q.periodStart.$lte && p.periodEnd > q.periodEnd.$gt)
      .sort((a, b) => b.periodStart - a.periodStart)[0] || null;
  };
  Payment.updateOne = async (q, u) => { await tick(); Object.assign(passes.find((p) => p._id === q._id), u); };
  Payment.create = async (d) => { await tick(); passes.push(d); return d; };
  User.updateOne = async (q, u) => { await tick(); Object.assign(user, u); };
  return { passes, user };
}

test('createPass with no active pass: carryOver 0, 30-day period, proUntil set', async () => {
  const { user } = store();
  const p = await createPass(UID, { source: 'admin', amount: '0.00', grantedBy: UID }, NOW);
  assert.equal(p.carryOver, 0);
  assert.equal(p.periodEnd.getTime() - p.periodStart.getTime(), 30 * 86400000);
  assert.equal(p.orderNumber, 'AD' + p._id);
  assert.equal(p.status, 'paid');
  assert.equal(user.proUntil, p.periodEnd);
});

test('createPass with an active pass and 3 left: carryOver 3, old pass periodEnd = now', async () => {
  const { passes } = store(() => 22);
  const old = { _id: 'old', status: 'paid', periodStart: new Date(NOW.getTime() - 86400000), periodEnd: new Date(NOW.getTime() + 86400000), carryOver: 0 };
  passes.push(old);
  const p = await createPass(UID, { source: 'admin', amount: '0.00' }, NOW);
  assert.equal(p.carryOver, 3);
  assert.equal(old.periodEnd.getTime(), NOW.getTime());
});

test('createPass: a failed create leaves the old pass and the user untouched', async () => {
  const { passes, user } = store(() => 22);
  const end = new Date(NOW.getTime() + 86400000);
  const old = { _id: 'old', status: 'paid', periodStart: new Date(NOW.getTime() - 86400000), periodEnd: end, carryOver: 0 };
  passes.push(old);
  Payment.create = async () => { throw new Error('db down'); };
  await assert.rejects(createPass(UID, { source: 'admin', amount: '0.00' }, NOW), /db down/);
  assert.equal(old.periodEnd, end);
  assert.equal(user.proUntil, undefined);
});

test('two createPass calls at once carry over once', async () => {
  store();
  const [a, b] = await Promise.all([
    createPass(UID, { source: 'admin', amount: '0.00' }, NOW),
    createPass(UID, { source: 'admin', amount: '0.00' }, NOW),
  ]);
  assert.equal(a.carryOver, 0);
  assert.equal(b.carryOver, 25);
});

test('endPro expires passes and proUntil', async () => {
  const seen = [];
  Payment.updateMany = async (q, u) => seen.push(['p', q, u]);
  User.updateOne = async (q, u) => seen.push(['u', q, u]);
  await endPro(UID, NOW);
  assert.deepEqual(seen[0][2], { periodEnd: NOW });
  assert.deepEqual(seen[1][2], { proUntil: NOW });
});

test('withUserLock serialises calls for one user and not across users', async () => {
  const log = [];
  const job = (name) => async () => { log.push(name + '+'); await tick(); log.push(name + '-'); };
  await Promise.all([withUserLock('a', job('a1')), withUserLock('a', job('a2')), withUserLock('b', job('b1'))]);
  assert.ok(log.indexOf('a1-') < log.indexOf('a2+'));
  assert.ok(log.indexOf('b1+') < log.indexOf('a1-'));
});
