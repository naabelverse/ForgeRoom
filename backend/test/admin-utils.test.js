// Pure admin helpers (no server, no Mongo). Run: npm test
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { estimateCost, toCsv, buildAttention, klDates, monthRange, klDayRange, backfillRows } = require('../utils/admin');

test('estimateCost prices each call kind', () => {
  assert.equal(estimateCost({ vlm: 10, llm: 10, image: 4, ikea: 50 }), 0.53);
  assert.equal(estimateCost({}), 0);
});

test('toCsv quotes commas and defuses formulas', () => {
  assert.equal(
    toCsv([{ name: 'Tan, Daniel' }, { name: '=HYPERLINK(1)' }], ['name']),
    'name\r\n"Tan, Daniel"\r\n\'=HYPERLINK(1)'
  );
  assert.equal(
    toCsv([{ a: 'say "hi"', b: null }, { a: '+1', b: 'x\ny' }], ['a', 'b']),
    'a,b\r\n"say ""hi""",\r\n\'+1,"x\ny"'
  );
});

test('buildAttention flags failing renders, IKEA quota and key expiry', () => {
  const items = buildAttention({
    lowFeedback: [],
    failedRenders24h: 4,
    ikeaUsed: 221,
    now: new Date('2026-11-29'),
  });
  const critical = items.find((i) => i.level === 'critical');
  assert.equal(critical.kind, 'system');
  assert.equal(critical.title, 'Room renders failing');
  const ikea = items.find((i) => i.level === 'warning');
  assert.equal(ikea.title, 'IKEA search quota at 88%');
  // 63 days out is past the 60-day window, so no key item yet.
  assert.deepEqual(items.map((i) => i.level), ['critical', 'warning']);

  const later = buildAttention({ lowFeedback: [], failedRenders24h: 4, ikeaUsed: 221, now: new Date('2026-12-03') });
  const key = later.find((i) => i.level === 'info');
  assert.match(key.body, /59 days/);
  assert.deepEqual(later.map((i) => i.level), ['critical', 'warning', 'info']);
});

test('buildAttention lists open support messages', () => {
  const items = buildAttention({
    openSupport: [{ _id: 'm1', topic: 'bug', message: 'Render failed', userId: { name: 'Aina' }, createdAt: new Date('2026-12-01') }],
    now: new Date('2026-06-01'),
  });
  assert.deepEqual(items.map((i) => [i.kind, i.title, i.action, i.targetId]),
    [['support', 'Bug message from Aina', 'View message', 'm1']]);
});

test('buildAttention lists low feedback and escalates key expiry', () => {
  const quiet = buildAttention({ lowFeedback: [], failedRenders24h: 2, ikeaUsed: 10, now: new Date('2026-06-01') });
  assert.deepEqual(quiet, []);

  const [fb] = buildAttention({
    lowFeedback: [{ _id: 'f1', rating: 2, comment: 'Too slow', userId: { name: 'Aina' }, createdAt: new Date('2026-11-28') }],
    failedRenders24h: 0,
    ikeaUsed: 0,
    now: new Date('2026-06-01'),
  });
  assert.equal(fb.level, 'warning');
  assert.equal(fb.kind, 'feedback');
  assert.equal(fb.targetId, 'f1');
  assert.match(fb.title, /Aina/);

  const soon = buildAttention({ lowFeedback: [], failedRenders24h: 0, ikeaUsed: 0, now: new Date('2027-01-20') });
  assert.equal(soon[0].level, 'warning');
  const past = buildAttention({ lowFeedback: [], failedRenders24h: 0, ikeaUsed: 0, now: new Date('2027-02-02') });
  assert.equal(past[0].level, 'critical');
  assert.match(past[0].title, /expired/);
});

test('klDates and monthRange use Kuala Lumpur days', () => {
  // 2026-11-28T17:00Z is already 29 Nov in KL (UTC+8).
  assert.deepEqual(klDates(3, new Date('2026-11-28T17:00:00Z')), ['2026-11-27', '2026-11-28', '2026-11-29']);
  const { start, end } = monthRange('2026-11');
  assert.equal(start.toISOString(), '2026-10-31T16:00:00.000Z');
  assert.equal(end.toISOString(), '2026-11-30T16:00:00.000Z');
  assert.equal(monthRange('2026-12').end.toISOString(), '2026-12-31T16:00:00.000Z');
  assert.equal(monthRange('nope'), null);
});

test('klDayRange covers whole Kuala Lumpur days', () => {
  const { gte, lt } = klDayRange('2026-11-01', '2026-11-03');
  assert.equal(gte.toISOString(), '2026-10-31T16:00:00.000Z');
  assert.equal(lt.toISOString(), '2026-11-03T16:00:00.000Z');
  assert.deepEqual(klDayRange('', 'nope'), {});
});

test('backfillRows skips designs made after live logging began', () => {
  const liveSince = new Date('2026-11-30T00:00:00Z');
  const old = { _id: 'd1', userId: 'u1', createdAt: new Date('2026-11-01'), generatedImageUrl: 'https://api.x/api/images/64b0000000000000000000aa' };
  const plain = { _id: 'd2', userId: 'u1', createdAt: new Date('2026-11-02'), generatedImageUrl: 'https://example.com/r.png' };
  const fresh = { _id: 'd3', userId: 'u1', createdAt: new Date('2026-12-01') };
  const rows = backfillRows([old, plain, fresh], new Set(['64b0000000000000000000aa']), liveSince);
  assert.deepEqual(rows.map((r) => `${r.designId}:${r.kind}`), ['d1:vlm', 'd1:llm', 'd1:image', 'd2:vlm', 'd2:llm']);
  assert.ok(rows.every((r) => r.backfilled && r.ok && r.createdAt < liveSince));
  assert.equal(backfillRows([fresh], new Set(), null).length, 2); // no live rows yet: everything counts
});
