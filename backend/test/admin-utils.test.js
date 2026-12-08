// Pure admin helpers (no server, no Mongo). Run: npm test
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { estimateCost, toCsv, buildAttention, klDates, monthRange, klDayRange, backfillRows, describeGeneration, lastMonths, buildFunnel, buildStyleRows, fillDays, compareVersions, monthDays, dailyActive, activityKept } = require('../utils/admin');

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

test('buildAttention keys system items and flags OpenAI credits', () => {
  const items = buildAttention({ failedRenders24h: 3, ikeaUsed: 200, openaiCreditsOut: true, now: new Date('2027-01-20') });
  assert.deepEqual(items.map((i) => [i.key, i.level]),
    [['openai', 'critical'], ['renders', 'critical'], ['ikea', 'warning'], ['anthropic', 'warning']]);
  assert.equal(items[0].title, 'OpenAI credits ran out');
});

test('buildAttention adds a paused item with the message shown', () => {
  const now = new Date('2026-06-01');
  const paused = (o) => buildAttention({ aiPaused: true, now, ...o }).find((i) => i.key === 'paused');
  const item = paused({ pauseMessage: 'Back at 9pm' });
  assert.equal(item.title, 'AI designs are paused');
  assert.equal(item.body, "Users can't start new designs. Message shown: \"Back at 9pm\"");
  assert.equal(paused({}).body, "Users can't start new designs.");
  assert.equal(buildAttention({ aiPaused: false, now }).find((i) => i.key === 'paused'), undefined);
});

test('paused sorts after a critical item', () => {
  const items = buildAttention({ aiPaused: true, openaiCreditsOut: true, now: new Date('2026-06-01') });
  assert.equal(items[0].key, 'openai');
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

test('describeGeneration reads each step from the ticket', () => {
  const T = 15 * 60000;
  const now = Date.parse('2026-12-07T12:00:00Z');
  const old = new Date(now - T - 1);
  const d = (g) => describeGeneration({ createdAt: old, ...g }, now, T);
  const states = (r) => Object.values(r.steps).map((s) => s.state).join(' ');

  // Full design, render worked after one retry.
  let r = d({ status: 'counted', vlmOk: true, steps: { vlm: 1, llm: 1, ikea: 3, image: 2 } });
  assert.equal(r.result, 'counted');
  assert.equal(states(r), 'ok ok ok ok');
  assert.equal(r.steps.render.n, 2);
  // Render failed: design given back.
  r = d({ status: 'released', vlmOk: true, steps: { vlm: 1, llm: 1, ikea: 1, image: 1 } });
  assert.deepEqual([r.result, states(r)], ['given_back', 'ok ok ok fail']);
  // Plan failed.
  assert.equal(states(d({ status: 'released', vlmOk: true, steps: { vlm: 1, llm: 1 } })), 'ok fail none none');
  // Photo check failed.
  assert.equal(states(d({ status: 'released', vlmOk: false, steps: { vlm: 1 } })), 'fail none none none');
  // No photo, counted, user left before the render.
  assert.equal(states(d({ status: 'counted', steps: { llm: 1, ikea: 2 } })), 'none ok ok none');
  // Rerender that worked.
  assert.equal(states(d({ status: 'counted', kind: 'rerender', steps: { image: 1 } })), 'none none none ok');
  // Abandoned after the paid photo check: still counts.
  assert.equal(d({ status: 'reserved', vlmOk: true, steps: { vlm: 1, llm: 1 } }).result, 'stopped_counted');
  assert.equal(d({ status: 'reserved', steps: { vlm: 1 } }).result, 'stopped');
  // Still running: an unfinished step waits instead of failing.
  r = describeGeneration({ status: 'reserved', vlmOk: true, steps: { vlm: 1, llm: 1 }, createdAt: new Date(now - 1000) }, now, T);
  assert.deepEqual([r.result, states(r)], ['running', 'ok wait none none']);
});

test('lastMonths crosses a year end', () => {
  assert.deepEqual(lastMonths('2026-02', 6), ['2025-09', '2025-10', '2025-11', '2025-12', '2026-01', '2026-02']);
});

test('buildFunnel counts steps, the larger design source, paid vs gift', () => {
  const at = '2026-11-10T04:00:00Z';
  const users = [
    { _id: 'u1', createdAt: at }, { _id: 'u2', createdAt: at }, { _id: 'u3', createdAt: at }, { _id: 'u4', createdAt: at },
    { _id: 'u5', createdAt: '2026-10-31T15:30:00Z' }, // 11:30 PM KL on 31 Oct
  ];
  const f = buildFunnel({
    month: '2026-11',
    users,
    designCounts: [{ _id: 'u1', n: 1 }, { _id: 'u2', n: 1 }],
    genCounts: [{ _id: 'u1', n: 2 }],
    payments: [{ userId: 'u1', source: 'fpx' }, { userId: 'u3', source: 'admin' }, { userId: 'u5', source: 'fpx' }, { userId: 'u4', source: 'test' }],
  });
  assert.deepEqual(f.steps, { signedUp: 4, firstDesign: 2, secondDesign: 1, pro: 1 });
  assert.equal(f.gifted, 1);
  assert.equal(f.trend.length, 6);
  assert.deepEqual(f.trend.find((t) => t.month === '2026-10'), { month: '2026-10', signedUp: 1, pro: 1 });
});

test('buildFunnel does not count a gift for a user who also paid', () => {
  const f = buildFunnel({
    month: '2026-11',
    users: [{ _id: 'u1', createdAt: '2026-11-10T04:00:00Z' }],
    designCounts: [],
    genCounts: [],
    payments: [{ userId: 'u1', source: 'admin' }, { userId: 'u1', source: 'fpx' }],
  });
  assert.equal(f.steps.pro, 1);
  assert.equal(f.gifted, 0);
});

test('buildStyleRows lists every name in order, zeros included, ignores unknown groups', () => {
  const names = require('../data/styles.json');
  const rows = buildStyleRows(names, [
    { _id: null, designs: 9, up: 1, down: 1 },
    { _id: 'Coastal', designs: 4, up: 1, down: 1 },
    { _id: names[2], designs: 5, up: 3, down: 1 },
  ]);
  assert.equal(rows.length, 21);
  assert.deepEqual(rows.map((r) => r.name), names);
  assert.deepEqual(rows[2], { name: names[2], designs: 5, up: 3, down: 1 });
  assert.deepEqual(rows[0], { name: names[0], designs: 0, up: 0, down: 0 });
});

test('fillDays fills missing days with 0, in date order', () => {
  assert.deepEqual(
    fillDays(['2026-12-06', '2026-12-07', '2026-12-08'], [{ _id: '2026-12-08', n: 2 }, { _id: '2026-11-01', n: 9 }]),
    [{ day: '2026-12-06', n: 0 }, { day: '2026-12-07', n: 0 }, { day: '2026-12-08', n: 2 }],
  );
  assert.equal(fillDays(['2026-12-08'], []).length, 1);
});

test('compareVersions orders by numeric parts, build number last', () => {
  const sorted = ['1.0.9+5', '1.0.10+2', '1.0.0+9', '1.1.0', '1.0.10+3'].sort((a, b) => compareVersions(b, a));
  assert.deepEqual(sorted, ['1.1.0', '1.0.10+3', '1.0.10+2', '1.0.9+5', '1.0.0+9']);
  assert.equal(compareVersions('1.0', '1.0.0'), 0);
});

test('budget item: none when off or under 80%', () => {
  const find = (o) => buildAttention({ now: new Date('2026-12-08T04:00:00Z'), ...o }).find((i) => i.key === 'budget');
  assert.equal(find({ aiCost: 50 }), undefined);
  assert.equal(find({ aiCost: 7.9, aiBudget: 10 }), undefined);
});

test('budget item: warning at 80%', () => {
  const it = buildAttention({ aiCost: 8.4, aiBudget: 10, now: new Date('2026-12-08T04:00:00Z') }).find((i) => i.key === 'budget');
  assert.equal(it.level, 'warning');
  assert.equal(it.title, 'AI budget at 84%');
  assert.equal(it.body, '$8.40 of $10.00 estimated this month.');
  assert.equal(it.meta, 'Settings');
});

test('budget item: critical at 100%', () => {
  const it = buildAttention({ aiCost: 10, aiBudget: 10, now: new Date('2026-12-08T04:00:00Z') }).find((i) => i.key === 'budget');
  assert.equal(it.level, 'critical');
  assert.equal(it.title, 'AI budget reached');
  assert.match(it.body, /1 Jan/);
});

test('monthDays stops at today in the current month', () => {
  const d = monthDays('2026-12', new Date('2026-12-08T04:00:00Z'));
  assert.equal(d.length, 8);
  assert.equal(d.at(-1), '2026-12-08');
  assert.equal(d[0], '2026-12-01');
});

test('monthDays covers a whole past month', () => {
  const now = new Date('2026-12-08T04:00:00Z');
  assert.equal(monthDays('2026-11', now).length, 30);
  assert.equal(monthDays('2024-02', now).length, 29);
});

test('dailyActive fills gaps and averages', () => {
  const { daily, avg } = dailyActive([{ _id: '2026-11-02', n: 4 }], ['2026-11-01', '2026-11-02', '2026-11-03']);
  assert.equal(daily[0].n, 0);
  assert.deepEqual(daily[1], { date: '2026-11-02', n: 4 });
  assert.equal(avg, 1.3);
  assert.equal(dailyActive([], []).avg, null);
});

test('activityKept is false for a month that starts more than 90 days back', () => {
  const now = new Date('2026-12-08T04:00:00Z');
  assert.equal(activityKept('2026-12', now), true);
  assert.equal(activityKept('2026-10', now), true);
  assert.equal(activityKept('2026-09', now), false);
});
