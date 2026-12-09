// Bayarcash API v3 (FPX one-off payments). Secrets never leave the backend.
const crypto = require('crypto');

const APP_URL = () => process.env.APP_URL || 'https://forgeroom.naabel.com';
const API_URL = () => process.env.API_URL || 'https://api.forgeroom.naabel.com';

// null when a key is missing: payments are off, the quota still applies.
// No BAYARCASH_ENV means sandbox, as the admin System page shows it.
function config() {
  const e = process.env;
  if (!e.BAYARCASH_API_TOKEN || !e.BAYARCASH_SECRET_KEY || !e.BAYARCASH_PORTAL_KEY) return null;
  const live = e.BAYARCASH_ENV === 'production';
  return {
    env: live ? 'production' : 'sandbox',
    base: live ? 'https://api.console.bayar.cash/v3/' : 'https://api.console.bayarcash-sandbox.com/v3/',
    token: e.BAYARCASH_API_TOKEN,
    secret: e.BAYARCASH_SECRET_KEY,
    portalKey: e.BAYARCASH_PORTAL_KEY,
  };
}

const serverTesters = () => (process.env.BAYARCASH_TEST_EMAILS || '')
  .split(',').map((s) => s.trim().toLowerCase()).filter(Boolean);

// In sandbox only BAYARCASH_TEST_EMAILS plus the admin's Settings list
// (testers) may check out: a sandbox pass is free, and each one can burn
// ~$2 of prepaid AI credit.
function canPay(user, testers = []) {
  const c = config();
  if (!c) return false;
  if (c.env === 'production') return true;
  const email = String(user?.email || '').toLowerCase();
  return !!email && (serverTesters().includes(email) || testers.includes(email));
}

// HMAC-SHA256 over the values sorted by key, joined with '|' (missing = '').
function sign(fields, keys, secret = config()?.secret) {
  const s = [...keys].sort().map((k) => (fields[k] ?? '') + '').join('|');
  return crypto.createHmac('sha256', secret).update(s).digest('hex');
}

const safeEqual = (a, b) => {
  const x = Buffer.from(String(a || ''));
  const y = Buffer.from(String(b || ''));
  return x.length === y.length && crypto.timingSafeEqual(x, y);
};

const CALLBACK_KEYS = [
  'amount', 'currency', 'datetime', 'exchange_reference_number', 'exchange_transaction_id', 'order_number',
  'payer_bank_name', 'payer_email', 'payer_name', 'record_type', 'status', 'status_description', 'transaction_id',
];
const RETURN_KEYS = [
  'amount', 'currency', 'exchange_reference_number', 'exchange_transaction_id', 'order_number',
  'payer_bank_name', 'status', 'status_description', 'transaction_id',
];

// A JSON body turns "9.90" into 9.9, so also try the two-decimal spelling.
function verify(fields, keys) {
  if (!config() || !fields?.checksum) return false;
  const amounts = [fields.amount];
  if (fields.amount != null && !Number.isNaN(Number(fields.amount))) amounts.push(Number(fields.amount).toFixed(2));
  return amounts.some((amount) => safeEqual(sign({ ...fields, amount }, keys), fields.checksum));
}

const verifyCallback = (body) => verify(body, CALLBACK_KEYS);
const verifyReturn = (q) => verify(q, RETURN_KEYS);

// Creates the payment intent; resolves to { id, url }. JSON body confirmed
// against the sandbox on 2026-12-09 (201 with id + url).
async function createIntent({ orderNumber, amount, payerName, payerEmail }, fetchImpl = fetch) {
  const c = config();
  const fields = { amount, order_number: orderNumber, payer_email: payerEmail, payer_name: payerName, payment_channel: 1 };
  const res = await fetchImpl(c.base + 'payment-intents', {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${c.token}`,
      'Content-Type': 'application/json',
      Accept: 'application/json',
      'Idempotency-Key': orderNumber,
    },
    body: JSON.stringify({
      ...fields,
      portal_key: c.portalKey,
      callback_url: `${API_URL()}/api/billing/callback`,
      return_url: `${API_URL()}/api/billing/return`,
      checksum: sign(fields, Object.keys(fields), c.secret),
    }),
    signal: AbortSignal.timeout(20000),
  });
  const text = await res.text();
  let body = {};
  try { body = JSON.parse(text); } catch {}
  if (res.status !== 201 && res.status !== 200) throw new Error(`Bayarcash ${res.status}: ${text.slice(0, 200)}`);
  if (!body.url) throw new Error('Bayarcash reply has no url');
  return { id: body.id, url: body.url };
}

// Every Bayarcash transaction for one order (usually 0 or 1), for the admin re-check.
async function findTransactions(orderNumber, fetchImpl = fetch) {
  const c = config();
  const res = await fetchImpl(c.base + 'transactions?order_number=' + encodeURIComponent(orderNumber), {
    headers: { Authorization: `Bearer ${c.token}`, Accept: 'application/json' },
    signal: AbortSignal.timeout(20000),
  });
  const text = await res.text();
  if (res.status !== 200) throw new Error(`Bayarcash ${res.status}: ${text.slice(0, 200)}`);
  let body = {};
  try { body = JSON.parse(text); } catch {}
  return Array.isArray(body.data) ? body.data : Array.isArray(body) ? body : [];
}

module.exports = { config, canPay, serverTesters, sign, verifyCallback, verifyReturn, createIntent, findTransactions, CALLBACK_KEYS, RETURN_KEYS, APP_URL };
