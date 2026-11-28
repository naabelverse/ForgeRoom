const { test } = require('node:test');
const assert = require('node:assert/strict');
const { sendOtpEmail } = require('../utils/mailer');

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
