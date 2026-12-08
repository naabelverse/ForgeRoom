const ApiUsage = require('../models/ApiUsage');
const User = require('../models/User');
const AppSettings = require('../models/AppSettings');
const { buildAttention, estimateCost, klMonth, monthRange } = require('./admin');
const { sendEmail } = require('./mailer');

// Alert emails: every hour the server checks the Overview's system alerts and
// emails every active admin about ones that are new or got worse.
const HOUR_MS = 60 * 60 * 1000;
const DAY_MS = 24 * HOUR_MS;
const RANK = { info: 0, warning: 1, critical: 2 };
const CONSOLE_URL = 'https://admin.forgeroom.naabel.com';

// True when the newest image call of the last 24 h failed for lack of OpenAI credits.
async function openaiCreditsOut(now) {
  const last = await ApiUsage.findOne(
    { kind: 'image', backfilled: { $ne: true }, createdAt: { $gte: new Date(now - DAY_MS) } },
    'errorCode',
    { sort: { createdAt: -1 } },
  ).lean();
  return last?.errorCode === 'openai_credits';
}

// The Overview's system items (renders, OpenAI, IKEA, Anthropic key) for now.
async function systemAlerts(now) {
  const { start, end } = monthRange(klMonth(now));
  const settings = await AppSettings.current();
  const [failedRenders24h, ikeaUsed, creditsOut, calls] = await Promise.all([
    ApiUsage.countDocuments({ kind: 'image', ok: false, backfilled: { $ne: true }, createdAt: { $gte: new Date(now - DAY_MS) } }),
    ApiUsage.countDocuments({ kind: 'ikea', ok: true, cached: { $ne: true }, createdAt: { $gte: start, $lt: end } }),
    openaiCreditsOut(now),
    settings.aiBudget != null ? ApiUsage.monthCalls(klMonth(now)) : null, // only needed with a budget
  ]);
  const aiCost = calls ? estimateCost(calls) : 0;
  return buildAttention({ failedRenders24h, ikeaUsed, openaiCreditsOut: creditsOut, aiCost, aiBudget: settings.aiBudget, now })
    .filter((i) => i.kind === 'system');
}

// Which alerts to email, given the level each was last emailed at (sent).
// Warning and critical only. An alert is sent when new or worse; the stored
// level never drops while it lasts, so warning ↔ critical flapping emails once.
// An alert that clears leaves the state, so its next return emails again.
function pickAlerts(items, sent = {}) {
  const send = [];
  const state = {};
  for (const it of items) {
    if (RANK[it.level] < RANK.warning) continue;
    const before = sent[it.key];
    if (before && RANK[before] >= RANK[it.level]) {
      state[it.key] = before;
    } else {
      send.push(it);
      state[it.key] = it.level;
    }
  }
  return { send, state };
}

function alertEmail(items) {
  const [first] = items;
  const level = first.level === 'critical' ? 'Critical' : 'Warning';
  const subject = items.length === 1
    ? `[ForgeRoom] ${level}: ${first.title}`
    : `[ForgeRoom] ${items.length} alerts: ${first.title}`;
  const text = [
    ...items.map((i) => `${i.level.toUpperCase()}: ${i.title}\n${i.body}\n(${i.meta})`),
    `Open the admin console: ${CONSOLE_URL}`,
    'You get this because alert emails are on in the console (Settings).',
  ].join('\n\n');
  return { subject, text };
}

async function adminEmails() {
  const admins = await User.find({ role: 'admin', status: 'active' }).select('email').lean();
  return admins.map((a) => a.email).filter(Boolean);
}

async function sendAlert(items) {
  const to = await adminEmails();
  if (!to.length) throw new Error('No active admin to email');
  await sendEmail({ to, ...alertEmail(items) });
  return to;
}

// One check. A failed email saves nothing, so the next hour tries again.
async function checkAlerts(now = new Date()) {
  const settings = await AppSettings.current();
  if (!settings.alertsOn) return { sent: [] };
  const { send, state } = pickAlerts(await systemAlerts(now), settings.alertState || {});
  const update = { alertState: state };
  if (send.length) {
    await sendAlert(send);
    update.lastAlert = { title: send[0].title, at: now };
  }
  // timestamps off: Settings' "Last changed" is for admin edits, not this check.
  await AppSettings.updateOne({ _id: 'app' }, update, { upsert: true, timestamps: false });
  return { sent: send };
}

// ponytail: in-process timer, fine for one Railway instance; with replicas,
// move it to a Railway cron service or add a lock, or each one emails.
function startAlerts() {
  const run = () => checkAlerts().catch((e) => console.error('[alerts]', e.message));
  setTimeout(run, 60 * 1000).unref(); // after a deploy, once the app is up
  setInterval(run, HOUR_MS).unref();
}

module.exports = { checkAlerts, pickAlerts, alertEmail, sendAlert, adminEmails, openaiCreditsOut, systemAlerts, startAlerts };
