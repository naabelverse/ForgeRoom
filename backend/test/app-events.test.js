const { test } = require('node:test');
const assert = require('node:assert/strict');
const AppEvent = require('../models/AppEvent');
const User = require('../models/User');
const { clientInfo, maskEmail, myDay, logEvent, touchActive } = require('../utils/appEvents');

test('clientInfo allow-lists platform and caps version', () => {
  const r = (h) => ({ headers: h });
  assert.deepEqual(clientInfo(r({ 'x-app-platform': 'android', 'x-app-version': '1.0.0+1' })), { platform: 'android', appVersion: '1.0.0+1' });
  assert.deepEqual(clientInfo(r({ 'x-app-platform': 'windows', 'x-app-version': 'x'.repeat(500) })), { platform: 'unknown', appVersion: '' });
  assert.deepEqual(clientInfo(r({ 'x-app-version': '<script>' })), { platform: 'unknown', appVersion: '' });
  assert.deepEqual(clientInfo(r({})), { platform: 'unknown', appVersion: '' });
});

test('maskEmail never returns the full address', () => {
  assert.equal(maskEmail('Aisyah@Gmail.com'), 'a***@gmail.com');
  for (const bad of ['', 'no-at-sign', '@x.com', 'a@', null, {}, 42]) assert.equal(maskEmail(bad), '***');
});

test('myDay uses Malaysian time', () => {
  assert.equal(myDay(new Date('2026-12-08T15:59:00Z')), '2026-12-08');
  assert.equal(myDay(new Date('2026-12-08T16:00:00Z')), '2026-12-09');
});

test('logEvent truncates the label, adds client info, and never throws', async () => {
  const docs = [];
  AppEvent.create = async (d) => docs.push(d);
  logEvent({ headers: { 'x-app-platform': 'web' } }, { type: 'design_saved', label: 'x'.repeat(300) });
  assert.equal(docs[0].label.length, 200);
  assert.equal(docs[0].platform, 'web');
  const err = console.error;
  console.error = () => {}; // expected failure logs
  AppEvent.create = () => { throw new Error('sync'); };
  assert.doesNotThrow(() => logEvent(null, { type: 'account_deleted' }));
  AppEvent.create = async () => { throw new Error('async'); };
  assert.doesNotThrow(() => logEvent(null, { type: 'account_deleted' }));
  await new Promise((r) => setImmediate(r)); // let the async rejection log
  console.error = err;
});

test('logEvent omits undefined keys but keeps an explicit null userId', () => {
  const docs = [];
  AppEvent.create = async (d) => docs.push(d);
  logEvent(null, { type: 'account_deleted', meta: { a: 1 } });
  assert.deepEqual(docs[0], { type: 'account_deleted', meta: { a: 1 }, platform: 'unknown', appVersion: '' });
  logEvent(null, { type: 'login_failed', userId: null });
  assert.equal(docs[1].userId, null);
});

test('AppEvent has the TTL, the three indexes and the enums', () => {
  const idx = AppEvent.schema.indexes();
  assert.ok(idx.some(([k, o]) => k.createdAt === -1 && o.expireAfterSeconds === 90 * 24 * 3600));
  assert.ok(idx.some(([k]) => k.userId === 1 && k.createdAt === -1));
  assert.ok(idx.some(([k]) => k.type === 1 && k.createdAt === -1));
  assert.ok(new AppEvent({ type: 'active', platform: 'mac' }).validateSync());
  assert.ok(new AppEvent({ type: 'page_view' }).validateSync());
});

test('touchActive: needs the app header, throttles 5 min, one active event per Malaysian day', async () => {
  const updates = []; const events = [];
  User.updateOne = async (_q, u) => updates.push(u.$set);
  AppEvent.create = async (d) => events.push(d);
  const user = { _id: 'u1', lastActiveAt: null };
  const req = (h = { 'x-app-platform': 'web', 'x-app-version': '1.0.0+1' }) => ({ headers: h, user });
  const t0 = new Date('2026-12-08T02:00:00Z'); // 10:00 MYT

  await touchActive(req({}), t0);                                  // admin console: no header
  assert.equal(updates.length, 0);

  await touchActive(req(), t0);                                    // first ever
  assert.equal(updates.length, 1); assert.equal(events.length, 1);
  assert.deepEqual(updates[0], { lastActiveAt: t0, lastPlatform: 'web', lastAppVersion: '1.0.0+1' });
  user.lastActiveAt = t0;

  await touchActive(req(), new Date(t0.getTime() + 4 * 60e3));    // inside 5 min
  assert.equal(updates.length, 1);

  const t1 = new Date(t0.getTime() + 6 * 60e3);                    // same day, after 5 min
  await touchActive(req(), t1);
  assert.equal(updates.length, 2); assert.equal(events.length, 1);
  user.lastActiveAt = t1;

  await touchActive(req(), new Date('2026-12-08T16:30:00Z'));      // 00:30 MYT next day
  assert.equal(events.length, 2); assert.equal(events[1].type, 'active');

  User.updateOne = async () => { throw new Error('db down'); };
  user.lastActiveAt = null;
  const orig = console.error;
  console.error = () => {};
  try {
    await assert.doesNotReject(touchActive(req(), t0));
  } finally {
    console.error = orig;
  }
});
