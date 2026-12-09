const mongoose = require('mongoose');
const Generation = require('../models/Generation');
const Payment = require('../models/Payment');
const User = require('../models/User');
const AppSettings = require('../models/AppSettings');
const { FREE_QUOTA, PRO_QUOTA, PRICE, PASS_MS, freeWindow, usageFilter } = require('./billing');
const { withUserLock } = require('./userLock');
const { canPay } = require('./bayarcash');

const iso = (d) => (d ? new Date(d).toISOString() : null);

const activePass = (userId, now) =>
  Payment.findOne(
    { userId, status: 'paid', periodStart: { $lte: now }, periodEnd: { $gt: now } },
    null,
    { sort: { periodStart: -1 } }
  );

async function getBilling(user, now = new Date()) {
  const paymentsEnabled = canPay(user, (await AppSettings.current()).payTesters);
  const base = { price: PRICE, paymentsEnabled, canBuy: paymentsEnabled };
  const last = await Payment.findOne({ userId: user._id, source: 'fpx' }, null, { sort: { createdAt: -1 } });
  const lastPayment = last
    ? { orderNumber: last.orderNumber, status: last.status, createdAt: iso(last.createdAt) }
    : null;
  if (user.role === 'admin') {
    return { plan: 'admin', quota: null, used: null, remaining: null, resetsAt: null, proUntil: null, ...base, lastPayment };
  }
  const pass = await activePass(user._id, now);
  const plan = pass ? 'pro' : 'free';
  const bonus = user.bonusUntil && new Date(user.bonusUntil) > now ? user.bonusDesigns || 0 : 0;
  const quota = (pass ? PRO_QUOTA + (pass.carryOver || 0) : FREE_QUOTA) + bonus;
  const win = pass ? { start: pass.periodStart, end: pass.periodEnd } : freeWindow(now);
  const used = await Generation.countDocuments(usageFilter(user._id, plan, win, now));
  return {
    plan, quota, bonus, used, remaining: Math.max(0, quota - used),
    resetsAt: iso(win.end), proUntil: pass ? iso(pass.periodEnd) : null,
    ...base, lastPayment,
  };
}

// A new pass replaces any active one, carrying its unused designs over.
// With paymentId (an FPX checkout) that Payment becomes the pass, once: if it
// is already paid (a retried callback), nothing changes and it returns null.
const createPass = (userId, { source, amount, grantedBy, paymentId, extra }, now = new Date()) =>
  withUserLock(userId, async () => {
    const old = await activePass(userId, now);
    let carryOver = 0;
    if (old) {
      const used = await Generation.countDocuments(
        usageFilter(userId, 'pro', { start: old.periodStart, end: old.periodEnd }, now)
      );
      carryOver = Math.max(0, PRO_QUOTA + (old.carryOver || 0) - used);
    }
    const periodEnd = new Date(now.getTime() + PASS_MS);
    const period = { status: 'paid', periodStart: now, periodEnd, carryOver };
    // Write the new pass first: if it fails, the user keeps the old one.
    let pay;
    if (paymentId) {
      pay = await Payment.findOneAndUpdate(
        { _id: paymentId, status: { $nin: DONE } }, { ...extra, ...period }, { new: true }
      );
      if (!pay) return null;
    } else {
      const _id = new mongoose.Types.ObjectId();
      pay = await Payment.create({ _id, userId, orderNumber: 'AD' + _id, amount, source, grantedBy, ...period });
    }
    if (old) await Payment.updateOne({ _id: old._id }, { periodEnd: now });
    await User.updateOne({ _id: userId }, { proUntil: periodEnd });
    return pay;
  });

// Paid or refunded is final: a retried callback never moves it back.
const DONE = ['paid', 'refunded'];

// Marks a paid FPX payment refunded, once, and ends its pass if it is the
// active one. by is the admin, or null when Bayarcash reported the refund.
// ponytail: designs already carried into a newer pass stay there.
async function refundPayment(paymentId, by, now = new Date()) {
  const pay = await Payment.findOneAndUpdate(
    { _id: paymentId, status: 'paid', source: 'fpx' },
    { status: 'refunded', refundedAt: now, ...(by ? { refundedBy: by } : {}) },
    { new: true }
  );
  if (pay?.userId && pay.periodEnd > now) {
    await Payment.updateOne({ _id: pay._id }, { periodEnd: now });
    await User.updateOne({ _id: pay.userId }, { proUntil: now });
    pay.periodEnd = now;
  }
  return pay;
}

// Applies one Bayarcash transaction (callback body or GET /transactions row)
// to its FPX payment: 3 makes the pass once, 8 refunds, 2/4/5 fail or cancel
// an unfinished one, anything else changes nothing.
async function applyTransaction(pay, t) {
  const status = Number(t.status);
  if (status === 3) {
    const extra = {
      transactionId: t.transaction_id || t.id,
      exchangeReference: t.exchange_reference_number,
      payerBankName: t.payer_bank_name,
    };
    if (pay.userId) return createPass(pay.userId, { source: 'fpx', paymentId: pay._id, extra });
    console.warn('[billing] paid after the account was deleted', pay.orderNumber);
    return Payment.updateOne({ _id: pay._id, status: { $nin: DONE } }, { ...extra, status: 'paid' });
  }
  if (status === 8) return refundPayment(pay._id, null);
  if ([2, 4, 5].includes(status)) {
    return Payment.updateOne({ _id: pay._id, status: { $nin: DONE } }, { status: status === 2 ? 'failed' : 'cancelled' });
  }
  return null;
}

async function endPro(userId, now = new Date()) {
  await Payment.updateMany({ userId, status: 'paid', periodEnd: { $gt: now } }, { periodEnd: now });
  await User.updateOne({ _id: userId }, { proUntil: now });
}

module.exports = { getBilling, createPass, endPro, activePass, refundPayment, applyTransaction };
