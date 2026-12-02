// Pure billing helpers (no server, no Mongo). Run: npm test
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { freeWindow, usageFilter, toCents, TICKET_MS } = require('../utils/billing');

test('freeWindow rolls over at KL midnight on the 1st', () => {
  const dec = freeWindow(new Date('2026-12-31T15:59:59Z'));
  assert.equal(dec.start.getTime(), new Date('2026-12-01T00:00:00+08:00').getTime());
  assert.equal(dec.end.getTime(), new Date('2027-01-01T00:00:00+08:00').getTime());
  const jan = freeWindow(new Date('2026-12-31T16:00:00Z'));
  assert.equal(jan.start.getTime(), new Date('2027-01-01T00:00:00+08:00').getTime());
});

test('usageFilter counts counted, fresh reserved and vlmOk reserved only', () => {
  const now = new Date('2026-12-02T10:00:00Z');
  const window = freeWindow(now);
  const f = usageFilter('u1', 'free', window, now);
  assert.equal(f.userId, 'u1');
  assert.equal(f.plan, 'free');
  assert.deepEqual(f.createdAt, { $gte: window.start, $lt: window.end });
  assert.deepEqual(f.$or, [
    { status: 'counted' },
    { status: 'reserved', createdAt: { $gte: new Date('2026-12-02T09:45:00Z') } },
    { status: 'reserved', vlmOk: true },
  ]);
  assert.equal(TICKET_MS, 15 * 60000);
});

test('toCents parses money strings and numbers', () => {
  assert.equal(toCents('9.9'), 990);
  assert.equal(toCents('9.90'), 990);
  assert.equal(toCents(9.9), 990);
  assert.equal(toCents('abc'), null);
});
