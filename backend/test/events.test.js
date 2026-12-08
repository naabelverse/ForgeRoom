// POST /api/events against the real app wiring, with no database.
const { test, before, after } = require('node:test');
const assert = require('node:assert/strict');

process.env.ANTHROPIC_API_KEY = '';
process.env.RAPID_API_KEY = '';
process.env.JWT_SECRET = 'test-secret';

const app = require('../server');
const { signToken } = require('../middleware/auth');
const User = require('../models/User');
const AppEvent = require('../models/AppEvent');

let base;
let server;
const inserted = [];
const USER_ID = '64b000000000000000000001';
const auth = { Authorization: `Bearer ${signToken(USER_ID)}` };
const activeUser = async (id) => (id === USER_ID ? { _id: id, role: 'user', status: 'active' } : null);

before(async () => {
  User.findById = activeUser;
  User.updateOne = async () => ({});
  AppEvent.create = async () => ({});
  AppEvent.insertMany = async (docs) => { inserted.push(...docs); return docs; };
  AppEvent.deleteMany = async () => ({});
  server = app.listen(0);
  await new Promise((r) => server.once('listening', r));
  base = `http://localhost:${server.address().port}`;
});

after(() => server.close());

const post = (path, body, headers = auth) =>
  fetch(base + path, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', ...headers },
    body: JSON.stringify(body),
  });

test('signed-in batch keeps client types, drops server-only and junk', async () => {
  inserted.length = 0;
  const res = await post('/api/events', { events: [
    { type: 'share_text', label: 'Warm Japandi' },
    { type: 'ikea_tap', label: 'x'.repeat(300), designId: 'not-an-id' },
    { type: 'active' }, { type: 'login_failed' }, { type: 'nope' }, 'garbage', null,
  ] }, { ...auth, 'X-App-Platform': 'android', 'X-App-Version': '1.0.0+1' });
  assert.equal(res.status, 200);
  assert.deepEqual(await res.json(), { saved: 2 });
  assert.equal(String(inserted[0].userId), USER_ID);
  assert.equal(inserted[0].platform, 'android');
  assert.equal(inserted[1].label.length, 200);
  assert.equal(inserted[1].designId, undefined);
});

test('screen events from the app are kept', async () => {
  inserted.length = 0;
  const res = await post('/api/events', { events: [
    { type: 'shopping_list_open' }, { type: 'explore_style_open', label: 'Japandi' }, { type: 'notifications_open' },
  ] }, auth);
  assert.deepEqual(await res.json(), { saved: 3 });
  assert.deepEqual(inserted.map((e) => e.type), ['shopping_list_open', 'explore_style_open', 'notifications_open']);
  assert.equal(inserted[1].label, 'Japandi');
});

test('batch size must be 1 to 20', async () => {
  for (const events of [undefined, 'x', [], Array(21).fill({ type: 'share_text' })]) {
    assert.equal((await post('/api/events', { events })).status, 400);
  }
  assert.equal((await post('/api/events', { events: Array(20).fill({ type: 'share_text' }) })).status, 200);
});

test('anonymous batches keep at most 3 app_error; signed-in are uncapped', async () => {
  const five = (type) => ({ events: Array(5).fill({ type }) });
  assert.deepEqual(await (await post('/api/events', five('app_error'), {})).json(), { saved: 3 });
  assert.deepEqual(await (await post('/api/events', five('share_text'))).json(), { saved: 5 });
});

test('no token or a bad token: only app_error is kept, with no userId', async () => {
  for (const headers of [{}, { Authorization: 'Bearer not-a-jwt' }]) {
    inserted.length = 0;
    const res = await post('/api/events', { events: [{ type: 'app_error', label: 'boom' }, { type: 'pdf_download' }] }, headers);
    assert.equal(res.status, 200);
    assert.deepEqual(await res.json(), { saved: 1 });
    assert.equal(inserted[0].type, 'app_error');
    assert.equal(inserted[0].userId, null);
  }
});
