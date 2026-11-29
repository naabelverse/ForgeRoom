// Pure admin helpers (no server, no Mongo). Run: npm test
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { estimateCost, toCsv, buildAttention, klDates, monthRange } = require('../utils/admin');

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
