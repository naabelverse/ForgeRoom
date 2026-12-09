const mongoose = require('mongoose');
const Generation = require('../models/Generation');
const Payment = require('../models/Payment');
const User = require('../models/User');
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
  const paymentsEnabled = canPay(user);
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
        { _id: paymentId, status: { $ne: 'paid' } }, { ...extra, ...period }, { new: true }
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

async function endPro(userId, now = new Date()) {
  await Payment.updateMany({ userId, status: 'paid', periodEnd: { $gt: now } }, { periodEnd: now });
  await User.updateOne({ _id: userId }, { proUntil: now });
}

module.exports = { getBilling, createPass, endPro, activePass };
