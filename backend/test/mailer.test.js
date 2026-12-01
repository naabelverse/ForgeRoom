const { test } = require('node:test');
const assert = require('node:assert/strict');
const { sendOtpEmail, sendSupportEmail } = require('../utils/mailer');

test('sendOtpEmail posts the code to Resend and throws on an API error', async () => {
  process.env.RESEND_API_KEY = 're_test';
  process.env.MAIL_FROM = 'ForgeRoom <no-reply@example.com>';
  const realFetch = global.fetch;
  const calls = [];
  try {
    global.fetch = async (url, init) => (calls.push({ url, init }), new Response('{"id":"1"}', { status: 200 }));
    await sendOtpEmail('user@example.com', '123456');
    const body = JSON.parse(calls[0].init.body);
    assert.equal(calls[0].url, 'https://api.resend.com/emails');
    assert.equal(calls[0].init.headers.Authorization, 'Bearer re_test');
    assert.deepEqual(body.to, ['user@example.com']);
    assert.match(body.text, /123456/);

    global.fetch = async () => new Response('{"message":"domain not verified"}', { status: 403 });
    await assert.rejects(sendOtpEmail('user@example.com', '123456'), /Resend 403/);
  } finally {
    global.fetch = realFetch;
  }
});

test('sendSupportEmail goes to support with the user as Reply-To', async () => {
  process.env.RESEND_API_KEY = 're_test';
  process.env.MAIL_FROM = 'ForgeRoom <no-reply@example.com>';
  const realFetch = global.fetch;
  let body;
  try {
    global.fetch = async (_url, init) => ((body = JSON.parse(init.body)), new Response('{}', { status: 200 }));
    await sendSupportEmail({
      user: { _id: 'u1', name: 'Aina', email: 'aina@example.com' },
      topic: 'Bug',
      message: '<b>Render</b> failed',
    });
    assert.deepEqual(body.to, ['support@naabel.com']);
    assert.equal(body.reply_to, 'aina@example.com');
    assert.equal(body.subject, 'ForgeRoom support: Bug');
    assert.match(body.text, /<b>Render<\/b> failed/);
    assert.equal(body.html, undefined); // user text never goes into HTML
  } finally {
    global.fetch = realFetch;
  }
});
