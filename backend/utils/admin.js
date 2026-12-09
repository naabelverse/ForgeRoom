// Pure helpers for the admin console (no Mongo), so they are unit-testable.

// Stored images are served at <api>/api/images/<id> (routes/images.js).
const IMAGE_URL = /\/api\/images\/([0-9a-f]{24})$/i;

// The Image id a design URL points at, or null for any other URL.
function parseImageId(url) {
  const m = typeof url === 'string' ? url.match(IMAGE_URL) : null;
  return m ? m[1] : null;
}

// ?page=&limit= -> { page, limit, skip }; page >= 1, limit 1–100 (default 20).
function pageParams(query) {
  const page = Math.max(1, parseInt(query.page, 10) || 1);
  const limit = Math.min(100, Math.max(1, parseInt(query.limit, 10) || 20));
  return { page, limit, skip: (page - 1) * limit };
}

const isObjectId = (id) => /^[0-9a-f]{24}$/i.test(String(id));

// A user-typed search term as a safe, case-insensitive regex.
const searchRegex = (q) => new RegExp(String(q).trim().replace(/[.*+?^${}()|[\]\\]/g, '\\$&'), 'i');

// ---- Cost, quota, key expiry ----

// Flat USD per call, measured in production (~$0.035 per design analysis +
// plan, ~$0.045 per render). Shown as "estimated" in the console.
const COST = { vlm: 0.0175, llm: 0.0175, image: 0.045, ikea: 0 };
const IKEA_MONTHLY_QUOTA = 250;
const ANTHROPIC_KEY_EXPIRES = '2027-01-31';

function estimateCost(counts) {
  const usd = Object.entries(COST).reduce((sum, [kind, each]) => sum + (counts[kind] || 0) * each, 0);
  return Math.round(usd * 100) / 100;
}

// ---- Dates (grouped in Kuala Lumpur, UTC+8, no DST) ----

const TZ = 'Asia/Kuala_Lumpur';
const DAY_MS = 86400000;
const klDate = (d) => d.toLocaleDateString('en-CA', { timeZone: TZ }); // YYYY-MM-DD

// The last n KL dates, oldest first, ending with today's.
function klDates(n, now = new Date()) {
  return Array.from({ length: n }, (_, i) => klDate(new Date(now.getTime() - (n - 1 - i) * DAY_MS)));
}

const klMidnight = (date) => new Date(`${date}T00:00:00+08:00`);

// 'YYYY-MM' -> { start, end } of that KL month, or null when malformed.
function monthRange(month) {
  if (!/^\d{4}-(0[1-9]|1[0-2])$/.test(String(month))) return null;
  const [y, m] = month.split('-').map(Number);
  const next = m === 12 ? `${y + 1}-01` : `${y}-${String(m + 1).padStart(2, '0')}`;
  return { start: klMidnight(`${month}-01`), end: klMidnight(`${next}-01`) };
}

const klMonth = (now = new Date()) => klDate(now).slice(0, 7);

const DAY = /^\d{4}-\d{2}-\d{2}$/;

// ?from=&to= as KL dates (YYYY-MM-DD, both inclusive) -> { gte?, lt? }.
function klDayRange(from, to) {
  const range = {};
  if (DAY.test(String(from)) && !Number.isNaN(klMidnight(from).getTime())) range.gte = klMidnight(from);
  if (DAY.test(String(to)) && !Number.isNaN(klMidnight(to).getTime())) {
    range.lt = new Date(klMidnight(to).getTime() + DAY_MS);
  }
  return range;
}

// ---- Monthly report ----

// AppEvent rows expire after 90 days, so older months have no activity numbers.
const ACTIVITY_DAYS = 90;
const activityKept = (month, now = new Date()) => monthRange(month).start >= now - ACTIVITY_DAYS * DAY_MS;

// The KL dates of `month`, stopping at today for the current month.
function monthDays(month, now = new Date()) {
  const { start, end } = monthRange(month);
  const last = new Date(Math.min(end.getTime() - 1, now.getTime()));
  return klDates(Math.floor((last - start) / DAY_MS) + 1, last);
}

// rows [{ _id: 'YYYY-MM-DD', n }] over `days` -> { daily: [{ date, n }], avg } (avg: 1 decimal, null with no days).
function dailyActive(rows, days) {
  const by = new Map(rows.map((r) => [r._id, r.n]));
  const daily = days.map((date) => ({ date, n: by.get(date) || 0 }));
  const sum = daily.reduce((t, d) => t + d.n, 0);
  return { daily, avg: days.length ? Math.round((sum / days.length) * 10) / 10 : null };
}

// ---- Usage backfill ----

// Estimated ApiUsage rows for designs made before live logging began
// (liveSince: the first live row's createdAt, null when there is none). A
// design made after that already has live rows of its own, so it is skipped.
function backfillRows(designs, storedImageIds, liveSince) {
  const rows = [];
  for (const d of designs) {
    if (liveSince && d.createdAt >= liveSince) continue;
    const row = (kind) => ({
      kind, userId: d.userId, ok: true, backfilled: true, designId: d._id, createdAt: d.createdAt, updatedAt: d.createdAt,
    });
    rows.push(row('vlm'), row('llm'));
    if (storedImageIds.has(parseImageId(d.generatedImageUrl))) rows.push(row('image'));
  }
  return rows;
}

// ---- CSV ----

// RFC 4180 cells, with a ' in front of anything a spreadsheet would run as a
// formula (= + - @, tab, CR).
function csvCell(value) {
  if (value === null || value === undefined) return '';
  let s = value instanceof Date ? value.toISOString() : String(value);
  if (/^[=+\-@\t\r]/.test(s)) s = `'${s}`;
  return /[",\r\n]/.test(s) ? `"${s.replace(/"/g, '""')}"` : s;
}

function toCsv(rows, columns) {
  return [columns, ...rows.map((r) => columns.map((c) => r[c]))]
    .map((cells) => cells.map(csvCell).join(','))
    .join('\r\n');
}

// ---- Needs attention ----

const LEVEL_ORDER = { critical: 0, warning: 1, info: 2 };
const shortDate = (d) => new Date(d).toLocaleDateString('en-GB', { day: 'numeric', month: 'short', timeZone: TZ });

// The Overview's "Needs attention" list, most urgent first. System items carry
// a stable `key`: the alert emails (utils/alerts.js) remember them by it.
const SUPPORT_TOPICS = { design: 'Design', bug: 'Bug', idea: 'Suggestion', payment: 'Payment' };

function buildAttention({
  lowFeedback = [], openSupport = [], failedRenders24h = 0, ikeaUsed = 0, openaiCreditsOut = false, aiPaused = false,
  pauseMessage = '', aiCost = 0, aiBudget = null, now = new Date(),
}) {
  const items = [];
  if (openaiCreditsOut) {
    items.push({
      level: 'critical',
      kind: 'system',
      key: 'openai',
      title: 'OpenAI credits ran out',
      body: 'The last room render failed because the OpenAI account has no credits left. Renders fail until it is topped up.',
      meta: 'OpenAI billing',
      action: 'View API usage',
    });
  }
  if (failedRenders24h >= 3) {
    items.push({
      level: 'critical',
      kind: 'system',
      key: 'renders',
      title: 'Room renders failing',
      body: `${failedRenders24h} room renders failed in the last 24 hours.`,
      meta: 'OpenAI image API',
      action: 'View API usage',
    });
  }
  for (const f of lowFeedback) {
    const name = f.userId?.name || 'a user';
    items.push({
      level: 'warning',
      kind: 'feedback',
      title: `${f.rating}★ feedback from ${name}`,
      body: f.comment || 'No comment left.',
      meta: shortDate(f.createdAt),
      action: 'View feedback',
      targetId: String(f._id),
    });
  }
  for (const m of openSupport) {
    items.push({
      level: 'warning',
      kind: 'support',
      title: `${SUPPORT_TOPICS[m.topic] || 'Support'} message from ${m.userId?.name || 'a user'}`,
      body: m.message,
      meta: shortDate(m.createdAt),
      action: 'View message',
      targetId: String(m._id),
    });
  }
  const pct = Math.floor((ikeaUsed / IKEA_MONTHLY_QUOTA) * 100);
  if (pct >= 80) {
    items.push({
      level: 'warning',
      kind: 'system',
      key: 'ikea',
      title: `IKEA search quota at ${pct}%`,
      body: `${ikeaUsed} of ${IKEA_MONTHLY_QUOTA} searches used this month. Cached searches don't count.`,
      meta: 'RapidAPI · resets on the 1st',
      action: 'View API usage',
    });
  }
  if (aiPaused) {
    items.push({
      level: 'warning',
      kind: 'system',
      key: 'paused',
      title: 'AI designs are paused',
      body: `Users can't start new designs.${pauseMessage ? ` Message shown: "${pauseMessage}"` : ''}`,
      meta: 'Settings',
      action: 'Open Settings',
    });
  }
  if (aiBudget != null && aiCost >= aiBudget * 0.8) {
    const pct = Math.floor((aiCost / aiBudget) * 100);
    const reached = aiCost >= aiBudget;
    items.push({
      level: reached ? 'critical' : 'warning',
      kind: 'system',
      key: 'budget',
      title: reached ? 'AI budget reached' : `AI budget at ${pct}%`,
      body: reached
        ? `New designs are blocked until ${shortDate(monthRange(klMonth(now)).end)} or until the budget is raised.`
        : `$${aiCost.toFixed(2)} of $${aiBudget.toFixed(2)} estimated this month.`,
      meta: 'Settings',
      action: 'Open Settings',
    });
  }
  const days = Math.ceil((klMidnight(ANTHROPIC_KEY_EXPIRES) - now) / DAY_MS);
  if (days <= 60) {
    const expired = days < 0;
    items.push({
      level: expired ? 'critical' : days <= 14 ? 'warning' : 'info',
      kind: 'system',
      key: 'anthropic',
      title: expired ? 'Anthropic API key expired' : 'Anthropic API key expires soon',
      body: expired
        ? `The key expired on ${shortDate(klMidnight(ANTHROPIC_KEY_EXPIRES))}. Design analysis stops working until it is replaced.`
        : `The key expires in ${days} days, on ${shortDate(klMidnight(ANTHROPIC_KEY_EXPIRES))}.`,
      meta: 'Claude API',
      action: 'View system status',
    });
  }
  return items.sort((a, b) => LEVEL_ORDER[a.level] - LEVEL_ORDER[b.level]);
}

// ---- Generations ----

// One Generation row for the console: how it ended, and each step as
// { n: calls, state: ok | fail | wait | none }. A ticket only stores call
// counts, so a step's outcome is read from what happened after it:
// - result: counted | given_back (released) | running (reserved, ticket still
//   live) | stopped_counted (abandoned after a paid photo check, which still
//   counts) | stopped (abandoned before anything counted).
// - photo is ok once vlmOk; plan once the ticket was counted or later steps ran;
//   furniture failures never fail a design (the app falls back to search links);
//   render is ok only on a counted ticket. ponytail: a first render still in
//   flight also shows ok (its ticket is already counted); fine for ~35 s.
function describeGeneration(g, now, ticketMs) {
  const steps = g.steps || {};
  const live = now - new Date(g.createdAt) < ticketMs;
  const result = g.status === 'counted' ? 'counted'
    : g.status === 'released' ? 'given_back'
      : live ? 'running' : g.vlmOk ? 'stopped_counted' : 'stopped';
  const step = (n, ok) => ({
    n: n || 0,
    state: !n ? 'none' : ok ? 'ok' : result === 'running' ? 'wait' : 'fail',
  });
  return {
    result,
    steps: {
      photo: step(steps.vlm, g.vlmOk),
      plan: step(steps.llm, g.status === 'counted' || steps.ikea > 0 || steps.image > 0),
      furniture: step(steps.ikea, true),
      render: step(steps.image, g.status === 'counted'),
    },
  };
}

// The n KL months ending at 'YYYY-MM', oldest first.
function lastMonths(month, n) {
  const [y, m] = month.split('-').map(Number);
  return Array.from({ length: n }, (_, i) => {
    const d = new Date(Date.UTC(y, m - 1 - (n - 1 - i), 1));
    return `${d.getUTCFullYear()}-${String(d.getUTCMonth() + 1).padStart(2, '0')}`;
  });
}

// Sign-up -> Pro funnel for users created in `month`, plus a 6-month trend.
// A design counts from whichever is larger: saved Designs or counted Generations.
// Pro = paid at least once; gifted = admin-granted only.
function buildFunnel({ month, users, designCounts, genCounts, payments }) {
  const byUser = (rows, key) => new Map(rows.map((r) => [String(r[key]), r.n]));
  const designs = byUser(designCounts, '_id');
  const gens = byUser(genCounts, '_id');
  const paid = new Set(), gift = new Set();
  for (const p of payments) {
    if (p.source === 'admin') gift.add(String(p.userId));
    else if (p.source === 'fpx' || p.source === 'direct_debit') paid.add(String(p.userId));
  }
  const steps = { signedUp: 0, firstDesign: 0, secondDesign: 0, pro: 0 };
  let gifted = 0;
  const trend = lastMonths(month, 6).map((m) => ({ month: m, signedUp: 0, pro: 0 }));
  for (const u of users) {
    const id = String(u._id);
    const t = trend.find((x) => x.month === klMonth(new Date(u.createdAt)));
    const isPro = paid.has(id);
    if (t) {
      t.signedUp++;
      if (isPro) t.pro++;
    }
    if (klMonth(new Date(u.createdAt)) !== month) continue;
    const n = Math.max(designs.get(id) || 0, gens.get(id) || 0);
    steps.signedUp++;
    if (n >= 1) steps.firstDesign++;
    if (n >= 2) steps.secondDesign++;
    if (isPro) steps.pro++;
    else if (gift.has(id)) gifted++;
  }
  return { month, steps, gifted, trend };
}

// Every style name in order, with its design and rating counts (zeros when none).
function buildStyleRows(names, groups) {
  const by = new Map(groups.map((g) => [g._id, g]));
  return names.map((name) => {
    const g = by.get(name) || {};
    return { name, designs: g.designs || 0, up: g.up || 0, down: g.down || 0 };
  });
}

// One {day, n} per date, in date order; 0 where rows has no entry.
function fillDays(dates, rows) {
  const by = new Map(rows.map((r) => [r._id, r.n]));
  return dates.map((day) => ({ day, n: by.get(day) || 0 }));
}

// Numeric compare of '1.0.10+2'-style versions (split on . and +); missing part = 0.
function compareVersions(a, b) {
  const pa = String(a).split(/[.+]/).map(Number);
  const pb = String(b).split(/[.+]/).map(Number);
  for (let i = 0; i < Math.max(pa.length, pb.length); i++) {
    const d = (pa[i] || 0) - (pb[i] || 0);
    if (d) return d;
  }
  return 0;
}

module.exports = {
  activityKept,
  monthDays,
  dailyActive,
  fillDays,
  compareVersions,
  buildStyleRows,
  SUPPORT_TOPICS,
  describeGeneration,
  parseImageId,
  pageParams,
  isObjectId,
  searchRegex,
  COST,
  IKEA_MONTHLY_QUOTA,
  ANTHROPIC_KEY_EXPIRES,
  estimateCost,
  TZ,
  klDates,
  klMidnight,
  klMonth,
  klDayRange,
  monthRange,
  lastMonths,
  buildFunnel,
  backfillRows,
  toCsv,
  buildAttention,
};
