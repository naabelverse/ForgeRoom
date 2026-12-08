// Alert emails: what gets sent, and the hourly check with every model stubbed.
const { test } = require('node:test');
const assert = require('node:assert/strict');
const ApiUsage = require('../models/ApiUsage');
const User = require('../models/User');
const AppSettings = require('../models/AppSettings');
const { pickAlerts, alertEmail, checkAlerts } = require('../utils/alerts');

const item = (key, level) => ({ key, level, kind: 'system', title: `${key} title`, body: `${key} body`, meta: 'meta' });

test('pickAlerts sends new or worse alerts only, and forgets cleared ones', () => {
  const first = pickAlerts([item('renders', 'critical'), item('anthropic', 'info')], {});
  assert.deepEqual(first.send.map((i) => i.key), ['renders']);
  assert.deepEqual(first.state, { renders: 'critical' });

  // Same level next hour: nothing. A new warning: just that one.
  const second = pickAlerts([item('renders', 'critical'), item('ikea', 'warning')], first.state);
  assert.deepEqual(second.send.map((i) => i.key), ['ikea']);
  assert.deepEqual(second.state, { renders: 'critical', ikea: 'warning' });

  // Warning → critical sends again; critical → warning keeps critical, no email.
  assert.deepEqual(pickAlerts([item('ikea', 'critical')], { ikea: 'warning' }).send.length, 1);
  const down = pickAlerts([item('ikea', 'warning')], { ikea: 'critical' });
  assert.deepEqual([down.send.length, down.state], [0, { ikea: 'critical' }]);

  // Cleared: dropped from the state, so a later return emails again.
  assert.deepEqual(pickAlerts([], second.state), { send: [], state: {} });
});

test('alertEmail subject names the level, or the count for several', () => {
  assert.equal(alertEmail([item('renders', 'critical')]).subject, '[ForgeRoom] Critical: renders title');
  const many = alertEmail([item('openai', 'critical'), item('renders', 'critical')]);
  assert.equal(many.subject, '[ForgeRoom] 2 alerts: openai title');
  assert.match(many.text, /CRITICAL: renders title\nrenders body/);
  assert.match(many.text, /admin\.forgeroom\.naabel\.com/);
});

test('checkAlerts emails admins once, saves state, and saves nothing when the email fails', async () => {
  const saved = [AppSettings.current, AppSettings.updateOne, ApiUsage.countDocuments, ApiUsage.findOne, User.find];
  const realFetch = global.fetch;
  let settings = { ...AppSettings.DEFAULTS };
  const updates = [];
  const mails = [];
  let mailStatus = 200;
  let options;
  AppSettings.current = async () => settings;
  AppSettings.updateOne = async (_q, u, opts) => { updates.push(u); options = opts; settings = { ...settings, ...u }; };
  // 5 failed renders, 0 IKEA calls; the newest render ran out of credits.
  ApiUsage.countDocuments = async (f) => (f.kind === 'image' ? 5 : 0);
  ApiUsage.findOne = () => ({ lean: async () => ({ errorCode: 'openai_credits' }) });
  User.find = () => ({ select: () => ({ lean: async () => [{ email: 'admin@example.com' }] }) });
  process.env.RESEND_API_KEY = 're_test';
  process.env.MAIL_FROM = 'ForgeRoom <alerts@example.com>';
  global.fetch = async (_url, init) => (mails.push(JSON.parse(init.body)), new Response('{}', { status: mailStatus }));
  const now = new Date('2026-06-01'); // far from the Anthropic key date
  try {
    mailStatus = 500;
    await assert.rejects(checkAlerts(now), /Resend 500/);
    assert.equal(updates.length, 0);

    mailStatus = 200;
    const { sent } = await checkAlerts(now);
    assert.deepEqual(sent.map((i) => i.key), ['openai', 'renders']);
    assert.equal(mails.at(-1).subject, '[ForgeRoom] 2 alerts: OpenAI credits ran out');
    assert.deepEqual(mails.at(-1).to, ['admin@example.com']);
    assert.deepEqual(settings.alertState, { openai: 'critical', renders: 'critical' });
    assert.equal(settings.lastAlert.title, 'OpenAI credits ran out');
    assert.deepEqual(options, { upsert: true, timestamps: false }); // keeps Settings' Last changed

    const before = mails.length;
    assert.deepEqual((await checkAlerts(now)).sent, []);
    assert.equal(mails.length, before);

    settings.alertsOn = false;
    settings.alertState = {};
    assert.deepEqual((await checkAlerts(now)).sent, []);
    assert.equal(mails.length, before);
  } finally {
    [AppSettings.current, AppSettings.updateOne, ApiUsage.countDocuments, ApiUsage.findOne, User.find] = saved;
    global.fetch = realFetch;
  }
});

test('checkAlerts ignores the AI pause', async () => {
  const saved = [AppSettings.current, AppSettings.updateOne, ApiUsage.countDocuments, ApiUsage.findOne, User.find];
  const realFetch = global.fetch;
  const mails = [];
  AppSettings.current = async () => ({ ...AppSettings.DEFAULTS, aiPaused: true, pauseMessage: 'Back soon' });
  AppSettings.updateOne = async () => {};
  ApiUsage.countDocuments = async () => 0;
  ApiUsage.findOne = () => ({ lean: async () => null });
  User.find = () => ({ select: () => ({ lean: async () => [{ email: 'admin@example.com' }] }) });
  process.env.RESEND_API_KEY = 're_test';
  process.env.MAIL_FROM = 'ForgeRoom <alerts@example.com>';
  global.fetch = async (_url, init) => (mails.push(JSON.parse(init.body)), new Response('{}', { status: 200 }));
  try {
    assert.deepEqual((await checkAlerts(new Date('2026-06-01'))).sent, []);
    assert.equal(mails.length, 0);
  } finally {
    [AppSettings.current, AppSettings.updateOne, ApiUsage.countDocuments, ApiUsage.findOne, User.find] = saved;
    global.fetch = realFetch;
  }
});

test('systemAlerts includes the budget item', async () => {
  const saved = [AppSettings.current, ApiUsage.countDocuments, ApiUsage.findOne, ApiUsage.aggregate];
  AppSettings.current = async () => ({ ...AppSettings.DEFAULTS, aiBudget: 1 });
  ApiUsage.countDocuments = async () => 0;
  ApiUsage.findOne = () => ({ lean: async () => null });
  ApiUsage.aggregate = async () => [{ _id: 'image', n: 100 }];
  try {
    const items = await require('../utils/alerts').systemAlerts(new Date('2026-12-08T04:00:00Z'));
    const b = items.find((i) => i.key === 'budget');
    assert.equal(b.level, 'critical');
  } finally {
    [AppSettings.current, ApiUsage.countDocuments, ApiUsage.findOne, ApiUsage.aggregate] = saved;
  }
});
