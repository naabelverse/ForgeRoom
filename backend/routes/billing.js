const express = require('express');
const mongoose = require('mongoose');
const rateLimit = require('express-rate-limit');
const Payment = require('../models/Payment');
const { getBilling, createPass } = require('../utils/plan');
const { PRICE, toCents } = require('../utils/billing');
const bayarcash = require('../utils/bayarcash');

const router = express.Router();
// Express 4 drops rejected async handlers; a 500 makes Bayarcash retry the callback.
const wrap = (fn) => (req, res, next) => fn(req, res, next).catch(next);

router.get('/me', async (req, res) => {
  try {
    const [billing, payments] = await Promise.all([
      getBilling(req.user),
      Payment.find({ userId: req.userId }, 'orderNumber amount status source createdAt periodEnd', {
        sort: { createdAt: -1 },
        limit: 5,
      }),
    ]);
    res.json({ ...billing, payments });
  } catch (e) {
    console.error('[billing] me failed:', e.message);
    res.status(500).json({ error: 'Could not load billing' });
  }
});

// Each checkout is a Bayarcash payment intent, so repeated taps can't flood it.
const checkoutLimiter = rateLimit({
  windowMs: 60 * 60 * 1000,
  max: 5,
  keyGenerator: (req) => req.userId,
  standardHeaders: true,
  legacyHeaders: false,
  message: { error: 'Too many payment attempts. Please try again in an hour.' },
});

// POST /api/billing/checkout -> { url, orderNumber }. The amount is the server's.
router.post('/checkout', checkoutLimiter, wrap(async (req, res) => {
  if (!bayarcash.config()) return res.status(503).json({ error: 'Payments are not available right now.' });
  if (!bayarcash.canPay(req.user)) return res.status(403).json({ error: 'Payments are not open for this account yet.' });
  const _id = new mongoose.Types.ObjectId();
  const orderNumber = 'FR' + _id;
  await Payment.create({ _id, userId: req.userId, orderNumber, amount: PRICE, source: 'fpx', status: 'pending' });
  try {
    const { id, url } = await bayarcash.createIntent({
      orderNumber,
      amount: PRICE,
      payerName: String(req.user.name || '').trim().slice(0, 150) || req.user.email,
      payerEmail: req.user.email,
    });
    await Payment.updateOne({ _id }, { intentId: id });
    res.json({ url, orderNumber });
  } catch (e) {
    console.error('[billing] checkout failed:', orderNumber, e.message);
    // failed, not deleted: a late success callback for it still activates Pro.
    await Payment.updateOne({ _id }, { status: 'failed' }).catch(() => {});
    res.status(502).json({ error: 'Could not start the payment. Please try again.' });
  }
}));

// ---- public: Bayarcash's server callback and the browser return ----
const pub = express.Router();
pub.use(express.urlencoded({ extended: false, limit: '20kb' }));

// Always 200 once verified (duplicates too), so Bayarcash stops retrying.
pub.post('/callback', wrap(async (req, res) => {
  const b = req.body || {};
  if (b.record_type !== 'transaction') return res.sendStatus(200); // pre_transaction: nothing to store
  if (!bayarcash.verifyCallback(b)) {
    console.warn('[billing] callback with a bad checksum, order', String(b.order_number).slice(0, 40));
    return res.status(400).json({ error: 'Bad checksum' });
  }
  const pay = await Payment.findOne({ orderNumber: String(b.order_number), source: 'fpx' });
  if (!pay) return res.status(404).json({ error: 'Unknown order' });
  if (toCents(b.amount) !== toCents(pay.amount)) {
    console.warn('[billing] callback amount mismatch', pay.orderNumber, b.amount);
    await Payment.updateOne({ _id: pay._id, status: { $ne: 'paid' } }, { status: 'failed' });
    return res.status(400).json({ error: 'Amount mismatch' });
  }
  const status = Number(b.status);
  if (status === 3) {
    const extra = {
      transactionId: b.transaction_id,
      exchangeReference: b.exchange_reference_number,
      payerBankName: b.payer_bank_name,
    };
    if (pay.userId) {
      await createPass(pay.userId, { source: 'fpx', paymentId: pay._id, extra });
    } else {
      console.warn('[billing] paid after the account was deleted', pay.orderNumber);
      await Payment.updateOne({ _id: pay._id, status: { $ne: 'paid' } }, { ...extra, status: 'paid' });
    }
  } else if ([2, 4, 5].includes(status)) {
    await Payment.updateOne({ _id: pay._id, status: { $ne: 'paid' } }, { status: status === 2 ? 'failed' : 'cancelled' });
  }
  res.sendStatus(200);
}));

const PAGES = {
  success: ['Payment successful', 'Your Pro pass is ready.'],
  failed: ['Payment failed or cancelled', 'You can try again from the app.'],
  processing: ['Payment is processing', 'The app updates as soon as your bank confirms.'],
};
const fromCode = (s) => (s === 3 ? 'success' : [2, 4, 5].includes(s) ? 'failed' : 'processing');
const fromDb = (s) => (s === 'paid' ? 'success' : s === 'failed' || s === 'cancelled' ? 'failed' : 'processing');

const page = (state) => {
  const [title, line] = PAGES[state];
  const link = `${bayarcash.APP_URL()}/?payment=${state}`;
  return `<!DOCTYPE html><html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1"><title>${title} · ForgeRoom</title>
<style>body{margin:0;min-height:100vh;display:flex;align-items:center;justify-content:center;background:#EFE6D8;color:#2B211A;font-family:system-ui,sans-serif}
main{max-width:360px;margin:24px;padding:28px;background:#F8F3EA;border:1px solid #E0D4C2;border-radius:18px;text-align:center}
h1{font-family:Georgia,'Times New Roman',serif;font-weight:400;font-size:26px;margin:0 0 10px}
p{color:#6E5F52;line-height:1.5;margin:0 0 20px}a{display:inline-block;background:#A84E2A;color:#FFF8F0;text-decoration:none;padding:12px 22px;border-radius:999px;font-weight:600}
small{display:block;margin-top:16px;color:#6E5F52}</style></head>
<body><main><h1>${title}</h1><p>${line}</p><a href="${link}">Open ForgeRoom</a>
<small>You can close this page and go back to the app.</small></main></body></html>`;
};

// Never grants Pro: it only picks the message. An unsigned return falls back
// to the stored status, which only the callback changes.
async function returnPage(req, res) {
  const f = { ...req.query, ...(req.body || {}) };
  let state = 'processing';
  if (bayarcash.verifyReturn(f)) state = fromCode(Number(f.status));
  else if (typeof f.order_number === 'string') {
    const pay = await Payment.findOne({ orderNumber: f.order_number }, 'status').catch(() => null);
    if (pay) state = fromDb(pay.status);
  }
  res.type('html').send(page(state));
}
pub.get('/return', wrap(returnPage));
pub.post('/return', wrap(returnPage));

module.exports = router;
module.exports.public = pub;
