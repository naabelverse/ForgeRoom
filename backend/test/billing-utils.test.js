// Pure billing helpers (no server, no Mongo). Run: npm test
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { freeWindow, usageFilter, llmPlanOk, toCents, TICKET_MS } = require('../utils/billing');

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

test('llmPlanOk accepts only a finished reply with parseable JSON', () => {
  const msg = (stop_reason, text) => ({ stop_reason, content: text === null ? [] : [{ type: 'text', text }] });
  assert.equal(llmPlanOk(msg('end_turn', 'x {"title":"a"} y')), true);
  assert.equal(llmPlanOk(msg('max_tokens', '{"title":"a"}')), false);
  assert.equal(llmPlanOk(msg('refusal', '{"title":"a"}')), false);
  assert.equal(llmPlanOk(msg('end_turn', '{bad json')), false);
  assert.equal(llmPlanOk(msg('end_turn', null)), false);
  assert.equal(llmPlanOk(null), false);
});

test('toCents parses money strings and numbers', () => {
  assert.equal(toCents('9.9'), 990);
  assert.equal(toCents('9.90'), 990);
  assert.equal(toCents(9.9), 990);
  assert.equal(toCents('abc'), null);
});
