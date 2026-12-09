const express = require('express');
const AuditLog = require('../models/AuditLog');
const User = require('../models/User');
const Design = require('../models/Design');
const Image = require('../models/Image');
const Feedback = require('../models/Feedback');
const SupportMessage = require('../models/SupportMessage');
const mongoose = require('mongoose');
const Announcement = require('../models/Announcement');
const ApiUsage = require('../models/ApiUsage');
const IkeaCache = require('../models/IkeaCache');
const Payment = require('../models/Payment');
const Generation = require('../models/Generation');
const AppEvent = require('../models/AppEvent');
const AppSettings = require('../models/AppSettings');
const mailer = require('../utils/mailer');
const { TOPICS } = require('./support');
const { getBilling, createPass, endPro, refundPayment, applyTransaction } = require('../utils/plan');
const bayarcash = require('../utils/bayarcash');
const { withUserLock } = require('../utils/userLock');
const { toCents, FREE_QUOTA, PRO_QUOTA, PRICE, PASS_MS, TICKET_MS } = require('../utils/billing');
const { summarizeRatings } = require('../utils/designRating');
const { version } = require('../package.json');
const { deleteAccount } = require('../utils/deleteAccount');
const alerts = require('../utils/alerts');
const STYLE_NAMES = require('../data/styles.json');
const {
  pageParams, isObjectId, searchRegex, parseImageId, describeGeneration, estimateCost, COST, toCsv, buildAttention,
  klDates, klMidnight, fillDays, activityKept, monthDays, dailyActive, compareVersions, klMonth, klDayRange, monthRange, lastMonths, buildFunnel, buildStyleRows, TZ, IKEA_MONTHLY_QUOTA, ANTHROPIC_KEY_EXPIRES, SUPPORT_TOPICS,
} = require('../utils/admin');

// Admin console API. Mounted at /api/admin behind adminRequired (server.js),
// so every route here already has an active admin in req.user.
const router = express.Router();

// Records one admin write. Fire-and-forget: a failed log write never fails
// the action it describes.
function audit(req, action, targetType, targetId, summary) {
  Promise.resolve()
    .then(() => AuditLog.create({
      adminId: req.userId,
      action,
      targetType,
      targetId: String(targetId ?? ''),
      summary: String(summary ?? '').slice(0, 300),
    }))
    .catch((e) => console.error('[audit] write failed:', e.message));
}

// Never send password hashes; .lean() skips User.toJSON, so select them out.
const PUBLIC_USER = '-passwordHash -__v';
const ACTIVE_ADMIN = { role: 'admin', status: 'active' };

// Wraps an async handler so a rejection reaches the error middleware.
const wrap = (fn) => (req, res, next) => fn(req, res, next).catch(next);

// Loads the :id user for the user routes, or answers 404 / 400 itself.
async function targetUser(req, res) {
  if (!isObjectId(req.params.id)) return res.status(404).json({ error: 'User not found' });
  if (req.params.id === String(req.userId)) {
    if (req.method === 'GET') return req.user;
    return res.status(400).json({ error: 'You cannot change your own account' });
  }
  const user = await User.findById(req.params.id);
  if (!user) return res.status(404).json({ error: 'User not found' });
  return user;
}

// True when removing this user's active-admin standing would leave none.
async function isLastActiveAdmin(user) {
  if (user.role !== 'admin' || user.status !== 'active') return false;
  return (await User.countDocuments(ACTIVE_ADMIN)) <= 1;
}

// Server-side sorts for the Users table, across all pages. Missing lastActiveAt sorts as oldest.
const USER_SORTS = { lastActive: { lastActiveAt: 1, _id: 1 }, '-lastActive': { lastActiveAt: -1, _id: -1 } };

// GET /users?q=&provider=email|google&status=&role=&sort=lastActive|-lastActive&page=&limit=
router.get('/users', wrap(async (req, res) => {
  const { page, limit, skip } = pageParams(req.query);
  const filter = {};
  const { q, provider, status, role, plan } = req.query;
  if (q && String(q).trim()) filter.$or = [{ name: searchRegex(q) }, { email: searchRegex(q) }];
  if (provider === 'google') filter.googleId = { $ne: null };
  if (provider === 'email') filter.googleId = null;
  if (['active', 'suspended'].includes(status)) filter.status = status;
  // Same rule as the console's planText: Pro while proUntil is in the future.
  const now = new Date();
  if (plan === 'pro') Object.assign(filter, { role: { $ne: 'admin' }, proUntil: { $gt: now } });
  if (plan === 'free') Object.assign(filter, { role: { $ne: 'admin' }, proUntil: { $not: { $gt: now } } });
  if (plan === 'admin') filter.role = 'admin';
  if (['user', 'admin'].includes(role)) filter.role = role;

  const sort = Object.hasOwn(USER_SORTS, req.query.sort) ? USER_SORTS[req.query.sort] : { createdAt: -1 };
  const [items, total] = await Promise.all([
    User.find(filter).select(PUBLIC_USER).sort(sort).skip(skip).limit(limit).lean(),
    User.countDocuments(filter),
  ]);
  const counts = await Design.aggregate([
    { $match: { userId: { $in: items.map((u) => u._id) } } },
    { $group: { _id: '$userId', n: { $sum: 1 } } },
  ]);
  const byUser = new Map(counts.map((c) => [String(c._id), c.n]));
  res.json({
    items: items.map((u) => ({ ...u, designCount: byUser.get(String(u._id)) || 0 })),
    total,
    page,
    limit,
  });
}));

// GET /users/:id -> { user, designs, feedback }
router.get('/users/:id', wrap(async (req, res) => {
  const found = await targetUser(req, res);
  if (!found || res.headersSent) return;
  const id = found._id;
  const [user, designs, feedback, payments, billing, recentActivity, failedLogins30d] = await Promise.all([
    User.findById(id).select(PUBLIC_USER).lean(),
    Design.find({ userId: id }).sort({ createdAt: -1 }).limit(100).lean(),
    Feedback.find({ userId: id }).sort({ createdAt: -1 }).limit(100).lean(),
    Payment.find({ userId: id }).sort({ createdAt: -1 }).limit(50).lean(),
    getBilling(found),
    AppEvent.find({ userId: id, type: { $ne: 'active' } }).sort({ createdAt: -1 }).limit(10).lean(),
    AppEvent.countDocuments({ userId: id, type: 'login_failed', createdAt: { $gte: new Date(Date.now() - 30 * 86400000) } }),
  ]);
  res.json({ user, designs, feedback, billing, payments, recentActivity, failedLogins30d });
}));

// POST /users/:id/pro — grants a free 30-day pass (replaces any active one)
router.post('/users/:id/pro', wrap(async (req, res) => {
  const target = await targetUser(req, res);
  if (!target || res.headersSent) return;
  if (target.role === 'admin') return res.status(400).json({ error: 'Admins already have unlimited designs' });
  const payment = await createPass(target._id, { source: 'admin', amount: '0.00', grantedBy: req.userId });
  audit(req, 'user.grant_pro', 'user', target._id, `Granted 30 days Pro to ${target.email || ''}`);
  res.status(201).json({ payment, billing: await getBilling(target) });
}));

// DELETE /users/:id/pro — ends any active pass now (fine when there is none)
router.delete('/users/:id/pro', wrap(async (req, res) => {
  const target = await targetUser(req, res);
  if (!target || res.headersSent) return;
  await endPro(target._id);
  audit(req, 'user.end_pro', 'user', target._id, `Ended Pro for ${target.email || ''}`);
  res.json({ billing: await getBilling(target) });
}));

// POST /users/:id/bonus { reason } — one extra design until the user's current
// window (free month or Pro pass) ends; another while one is active adds to it.
router.post('/users/:id/bonus', wrap(async (req, res) => {
  const reason = typeof req.body?.reason === 'string' ? req.body.reason.trim() : '';
  if (!reason || reason.length > 100) return res.status(400).json({ error: 'Pick a reason (100 characters at most)' });
  const target = await targetUser(req, res);
  if (!target || res.headersSent) return;
  if (target.role === 'admin') return res.status(400).json({ error: 'Admins already have unlimited designs' });
  const billing = await withUserLock(target._id, async () => {
    const now = new Date();
    const user = await User.findById(target._id);
    const active = user.bonusUntil && new Date(user.bonusUntil) > now;
    const { resetsAt } = await getBilling(user, now);
    user.bonusDesigns = (active ? user.bonusDesigns || 0 : 0) + 1;
    user.bonusUntil = new Date(resetsAt);
    await User.updateOne({ _id: target._id }, { bonusDesigns: user.bonusDesigns, bonusUntil: user.bonusUntil });
    return getBilling(user, now);
  });
  audit(req, 'user.bonus', 'user', target._id, `Gave 1 extra design to ${target.email || ''} (${reason})`);
  res.status(201).json({ billing });
}));

// PATCH /users/:id { status?, role? }
router.patch('/users/:id', wrap(async (req, res) => {
  const { status, role } = req.body || {};
  if (status === undefined && role === undefined) {
    return res.status(400).json({ error: 'status or role is required' });
  }
  if (status !== undefined && !['active', 'suspended'].includes(status)) {
    return res.status(400).json({ error: 'status must be active or suspended' });
  }
  if (role !== undefined && !['user', 'admin'].includes(role)) {
    return res.status(400).json({ error: 'role must be user or admin' });
  }
  const target = await targetUser(req, res);
  if (!target || res.headersSent) return;
  if ((role === 'user' || status === 'suspended') && (await isLastActiveAdmin(target))) {
    return res.status(400).json({ error: 'At least one active admin is required' });
  }
  // The console signs in with email + password only, so a Google-only account
  // (no password) could never use admin access.
  if (role === 'admin' && target.role !== 'admin' && !target.passwordHash) {
    return res.status(400).json({
      error: "This account uses Google sign-in and has no password, so it can't sign in to the admin console. Ask them to register with email and password.",
    });
  }

  const update = {};
  if (status !== undefined) update.status = status;
  if (role !== undefined) update.role = role;
  const user = await User.findByIdAndUpdate(target._id, update, { new: true }).select(PUBLIC_USER);
  const who = `${target.name || ''} <${target.email || ''}>`;
  if (status !== undefined) audit(req, status === 'suspended' ? 'user.suspend' : 'user.reactivate', 'user', target._id, who);
  if (role !== undefined) audit(req, role === 'admin' ? 'user.promote' : 'user.demote', 'user', target._id, who);
  res.json({ user });
}));

// DELETE /users/:id — the user and all their data (see utils/deleteAccount).
router.delete('/users/:id', wrap(async (req, res) => {
  const target = await targetUser(req, res);
  if (!target || res.headersSent) return;
  if (await isLastActiveAdmin(target)) {
    return res.status(400).json({ error: 'At least one active admin is required' });
  }
  const designCount = await deleteAccount(target, 'admin');
  audit(req, 'user.delete', 'user', target._id, `${target.name || ''} <${target.email || ''}>, ${designCount} designs`);
  res.json({ ok: true });
}));

const OWNER = ['userId', 'name email'];
// One populate() argument: the sender, and who wrote each reply.
const SUPPORT_POPULATE = [[{ path: 'userId', select: 'name email' }, { path: 'replies.adminId', select: 'name' }]];
const notFound = (res, what) => res.status(404).json({ error: `${what} not found` });

// A list response: { items, total, page, limit }.
async function list(model, filter, query, { select, populate, sort = { createdAt: -1 } } = {}) {
  const { page, limit, skip } = pageParams(query);
  let find = model.find(filter).sort(sort).skip(skip).limit(limit);
  if (select) find = find.select(select);
  if (populate) find = find.populate(...populate);
  const [items, total] = await Promise.all([find.lean(), model.countDocuments(filter)]);
  return { items, total, page, limit };
}

// ---- Designs ----

// GET /designs?style=&roomType=&from=&to=&page=&limit= (from/to: KL dates, inclusive)
router.get('/designs', wrap(async (req, res) => {
  const { style, roomType, from, to } = req.query;
  const filter = {};
  if (style) filter.style = String(style);
  if (roomType) filter.roomType = String(roomType);
  const { gte, lt } = klDayRange(from, to);
  if (gte || lt) filter.createdAt = { ...(gte && { $gte: gte }), ...(lt && { $lt: lt }) };
  res.json(await list(Design, filter, req.query, {
    select: 'title roomType style colorPalette generatedImageUrl roomPhotoUrl userId createdAt',
    populate: OWNER,
  }));
}));

// GET /designs/:id -> { design } with its owner
router.get('/designs/:id', wrap(async (req, res) => {
  if (!isObjectId(req.params.id)) return notFound(res, 'Design');
  const design = await Design.findById(req.params.id).populate(...OWNER).lean();
  if (!design) return notFound(res, 'Design');
  res.json({ design });
}));

// DELETE /designs/:id — also the stored Image rows its render / photo URLs
// point at (other URLs are ignored).
router.delete('/designs/:id', wrap(async (req, res) => {
  if (!isObjectId(req.params.id)) return notFound(res, 'Design');
  const design = await Design.findById(req.params.id).lean();
  if (!design) return notFound(res, 'Design');
  const imageIds = [design.generatedImageUrl, design.roomPhotoUrl].map(parseImageId).filter(Boolean);
  if (imageIds.length) await Image.deleteMany({ _id: { $in: imageIds }, userId: design.userId });
  await Design.deleteOne({ _id: design._id });
  audit(req, 'design.delete', 'design', design._id, design.title || '');
  res.json({ ok: true });
}));

// ---- Announcements ----

const ANNOUNCEMENT_TYPES = ['recommendation', 'app_update'];

// Validates the announcement fields in body; partial allows missing ones.
// Returns { error } or { fields }.
function announcementFields(body, partial) {
  const fields = {};
  const { type, title, body: text, active } = body || {};
  if (type !== undefined || !partial) {
    if (!ANNOUNCEMENT_TYPES.includes(type)) return { error: 'type must be recommendation or app_update' };
    fields.type = type;
  }
  if (title !== undefined || !partial) {
    const t = typeof title === 'string' ? title.trim() : '';
    if (t.length < 1 || t.length > 120) return { error: 'title must be 1–120 characters' };
    fields.title = t;
  }
  if (text !== undefined || !partial) {
    const b = typeof text === 'string' ? text.trim() : '';
    if (b.length < 1 || b.length > 1000) return { error: 'body must be 1–1000 characters' };
    fields.body = b;
  }
  if (active !== undefined) {
    if (typeof active !== 'boolean') return { error: 'active must be true or false' };
    fields.active = active;
  }
  if (partial && !Object.keys(fields).length) return { error: 'Nothing to update' };
  return { fields };
}

// GET /announcements — all, including inactive
router.get('/announcements', wrap(async (req, res) => {
  res.json(await list(Announcement, {}, req.query));
}));

router.post('/announcements', wrap(async (req, res) => {
  const { error, fields } = announcementFields(req.body, false);
  if (error) return res.status(400).json({ error });
  const announcement = await Announcement.create(fields);
  audit(req, 'announcement.create', 'announcement', announcement._id, fields.title);
  res.status(201).json({ announcement });
}));

router.patch('/announcements/:id', wrap(async (req, res) => {
  if (!isObjectId(req.params.id)) return notFound(res, 'Announcement');
  const { error, fields } = announcementFields(req.body, true);
  if (error) return res.status(400).json({ error });
  const announcement = await Announcement.findByIdAndUpdate(req.params.id, fields, { new: true }).lean();
  if (!announcement) return notFound(res, 'Announcement');
  audit(req, 'announcement.update', 'announcement', announcement._id,
    `${announcement.title} (${Object.keys(fields).join(', ')})`);
  res.json({ announcement });
}));

router.delete('/announcements/:id', wrap(async (req, res) => {
  if (!isObjectId(req.params.id)) return notFound(res, 'Announcement');
  const announcement = await Announcement.findByIdAndDelete(req.params.id).lean();
  if (!announcement) return notFound(res, 'Announcement');
  audit(req, 'announcement.delete', 'announcement', announcement._id, announcement.title);
  res.json({ ok: true });
}));

// ---- Design ratings ----

const RATED = { 'rating.value': { $exists: true } };

// GET /design-ratings?value=up|down&page=&limit= — rated designs, newest rating first.
// Also { stats } (summarizeRatings over all rated designs, ignoring value).
router.get('/design-ratings', wrap(async (req, res) => {
  const filter = ['up', 'down'].includes(req.query.value) ? { 'rating.value': req.query.value } : RATED;
  const [page, rated] = await Promise.all([
    list(Design, filter, req.query, {
      select: 'title style roomType rating userId createdAt',
      populate: OWNER,
      sort: { 'rating.ratedAt': -1 },
    }),
    Design.find(RATED).select('style rating').lean(),
  ]);
  res.json({ ...page, stats: summarizeRatings(rated) });
}));

// ---- Feedback ----

// GET /feedback?rating=&reviewed=true|false&page=&limit=
// Also { stats: { average, count, distribution: [n1..n5] } } over all feedback.
router.get('/feedback', wrap(async (req, res) => {
  const filter = {};
  const rating = Number(req.query.rating);
  if (Number.isInteger(rating) && rating >= 1 && rating <= 5) filter.rating = rating;
  if (req.query.reviewed === 'true') filter.reviewedAt = { $ne: null };
  if (req.query.reviewed === 'false') filter.reviewedAt = null;
  const [page, groups] = await Promise.all([
    list(Feedback, filter, req.query, { populate: OWNER }),
    Feedback.aggregate([{ $group: { _id: '$rating', n: { $sum: 1 } } }]),
  ]);
  const distribution = [1, 2, 3, 4, 5].map((r) => groups.find((g) => g._id === r)?.n || 0);
  const count = distribution.reduce((a, b) => a + b, 0);
  const sum = distribution.reduce((a, n, i) => a + n * (i + 1), 0);
  const average = count ? Math.round((sum / count) * 10) / 10 : 0;
  res.json({ ...page, stats: { average, count, distribution } });
}));

// PATCH /feedback/:id { reviewed: bool } — sets or clears reviewedAt
router.patch('/feedback/:id', wrap(async (req, res) => {
  if (!isObjectId(req.params.id)) return notFound(res, 'Feedback');
  const { reviewed } = req.body || {};
  if (typeof reviewed !== 'boolean') return res.status(400).json({ error: 'reviewed must be true or false' });
  const update = { reviewedAt: reviewed ? new Date() : null };
  const feedback = await Feedback.findByIdAndUpdate(req.params.id, update, { new: true }).lean();
  if (!feedback) return notFound(res, 'Feedback');
  audit(req, 'feedback.review', 'feedback', feedback._id,
    `${feedback.rating}★ marked ${reviewed ? 'reviewed' : 'unreviewed'}`);
  res.json({ feedback });
}));

// ---- Support messages ----

// GET /support?topic=design|bug|idea&resolved=true|false&page=&limit=
router.get('/support', wrap(async (req, res) => {
  const filter = {};
  if (['design', 'bug', 'idea', 'payment'].includes(req.query.topic)) filter.topic = req.query.topic;
  if (req.query.resolved === 'true') filter.resolvedAt = { $ne: null };
  if (req.query.resolved === 'false') filter.resolvedAt = null;
  res.json(await list(SupportMessage, filter, req.query, { populate: SUPPORT_POPULATE }));
}));

// POST /support/:id/reply { text, resolve?: bool } — emails the user, then
// saves the reply (and resolves when asked). A failed email saves nothing.
router.post('/support/:id/reply', wrap(async (req, res) => {
  if (!isObjectId(req.params.id)) return notFound(res, 'Message');
  const text = typeof req.body?.text === 'string' ? req.body.text.trim() : '';
  if (!text) return res.status(400).json({ error: 'Write a reply first' });
  if (text.length > 4000) return res.status(400).json({ error: 'Reply must be 4000 characters or fewer' });
  const message = await SupportMessage.findById(req.params.id).populate(...OWNER).lean();
  if (!message) return notFound(res, 'Message');
  const to = message.userId?.email;
  if (!to) return res.status(400).json({ error: 'This user was deleted, so there is no one to reply to' });
  try {
    await mailer.sendSupportReply({ to, topic: TOPICS[message.topic] || message.topic, original: message.message, text });
  } catch (e) {
    console.error('[support] reply email failed:', e.message);
    return res.status(502).json({ error: "Couldn't send the email. Nothing was saved; please try again." });
  }
  const update = { $push: { replies: { text, adminId: req.userId, sentAt: new Date() } } };
  if (req.body.resolve === true) update.$set = { resolvedAt: new Date() };
  const saved = await SupportMessage.findByIdAndUpdate(req.params.id, update, { new: true })
    .populate(...SUPPORT_POPULATE).lean();
  audit(req, 'support.reply', 'support', message._id, `Replied to ${to} (${message.topic})${update.$set ? ', resolved' : ''}`);
  res.status(201).json({ message: saved });
}));

// PATCH /support/:id { resolved: bool } — sets or clears resolvedAt
router.patch('/support/:id', wrap(async (req, res) => {
  if (!isObjectId(req.params.id)) return notFound(res, 'Message');
  const { resolved } = req.body || {};
  if (typeof resolved !== 'boolean') return res.status(400).json({ error: 'resolved must be true or false' });
  const update = { resolvedAt: resolved ? new Date() : null };
  const message = await SupportMessage.findByIdAndUpdate(req.params.id, update, { new: true }).lean();
  if (!message) return notFound(res, 'Message');
  audit(req, 'support.resolve', 'support', message._id,
    `${message.topic} message marked ${resolved ? 'resolved' : 'open'}`);
  res.json({ message });
}));

// ---- Payments ----

// GET /payments?status=&page=&limit= — with this KL month's paid FPX revenue.
// A pending payment older than an hour is flagged abandoned.
router.get('/payments', wrap(async (req, res) => {
  const filter = {};
  if (['pending', 'paid', 'failed', 'cancelled', 'refunded'].includes(req.query.status)) filter.status = req.query.status;
  const { start, end } = monthRange(klMonth());
  const [page, paid] = await Promise.all([
    list(Payment, filter, req.query, { populate: OWNER }),
    Payment.find({ status: 'paid', source: 'fpx', createdAt: { $gte: start, $lt: end } }, 'amount'),
  ]);
  const cents = paid.reduce((sum, p) => sum + (toCents(p.amount) || 0), 0);
  const cutoff = Date.now() - 3600000;
  res.json({
    ...page,
    items: page.items.map((p) => ({ ...p, abandoned: p.status === 'pending' && new Date(p.createdAt).getTime() < cutoff })),
    revenueThisMonth: (cents / 100).toFixed(2),
  });
}));

const BC_STATUS = ['New', 'Pending', 'Unsuccessful', 'Successful', 'Cancelled', 'Abandoned', 'Authorized', 'Void', 'Refund'];
const fpxPayment = async (req, res) => {
  const pay = await Payment.findById(req.params.id);
  if (!pay) return notFound(res, 'Payment'), null;
  if (pay.source !== 'fpx') return res.status(400).json({ error: 'Only FPX payments go through Bayarcash' }), null;
  return pay;
};
const withOwner = (id) => Payment.findById(id).populate(...OWNER).lean();

// POST /payments/:id/recheck — asks Bayarcash for the order's status and
// applies it the way the callback does (a missed callback, a refund made there).
router.post('/payments/:id/recheck', wrap(async (req, res) => {
  const pay = await fpxPayment(req, res);
  if (!pay) return;
  if (!bayarcash.config()) return res.status(503).json({ error: 'Bayarcash is not configured' });
  let found;
  try {
    found = await bayarcash.findTransactions(pay.orderNumber);
  } catch (e) {
    console.error('[admin] recheck failed:', pay.orderNumber, e.message);
    return res.status(502).json({ error: 'Could not reach Bayarcash. Try again.' });
  }
  // A refund or a success outranks a failed earlier attempt on the same order.
  const t = found.find((x) => Number(x.status) === 8) || found.find((x) => Number(x.status) === 3) || found[0];
  let result = 'Bayarcash has no transaction for this order yet.';
  if (t && toCents(t.amount) !== toCents(pay.amount)) {
    result = `Bayarcash shows RM${t.amount}, not RM${pay.amount}. Nothing changed.`;
  } else if (t) {
    const before = pay.status;
    await applyTransaction(pay, t);
    const after = (await Payment.findById(pay._id, 'status').lean())?.status;
    result = `Bayarcash says ${BC_STATUS[Number(t.status)] || `status ${t.status}`}.` +
      (after !== before ? ` Changed from ${before} to ${after}.` : ' Nothing changed.');
  }
  audit(req, 'payment.recheck', 'payment', pay._id, `${pay.orderNumber}: ${result}`);
  res.json({ payment: await withOwner(pay._id), result });
}));

// POST /payments/:id/refund — records a refund sent outside the app (Bayarcash
// has no refund API) and ends the pass if it is still running.
router.post('/payments/:id/refund', wrap(async (req, res) => {
  const pay = await fpxPayment(req, res);
  if (!pay) return;
  if (pay.status !== 'paid') return res.status(400).json({ error: 'Only a paid payment can be refunded' });
  const done = await refundPayment(pay._id, req.userId);
  if (!done) return res.status(409).json({ error: 'This payment changed. Reload and try again.' });
  audit(req, 'payment.refund', 'payment', pay._id, `Refunded RM${pay.amount}, order ${pay.orderNumber}`);
  res.json({ payment: await withOwner(pay._id) });
}));

// ---- Stats (Overview) ----

const count = (model, filter) => model.countDocuments(filter);
const top5 = (field) => Design.aggregate([
  { $match: { [field]: { $nin: [null, ''] } } },
  { $group: { _id: `$${field}`, count: { $sum: 1 } } },
  { $sort: { count: -1 } },
  { $limit: 5 },
  { $project: { _id: 0, name: '$_id', count: 1 } },
]);
const klDay = { $dateToString: { format: '%Y-%m-%d', date: '$createdAt', timezone: TZ } };
const hasRender = { $gt: [{ $strLenCP: { $ifNull: ['$generatedImageUrl', ''] } }, 0] };

// GET /stats?days=7|30|90 (default 30)
router.get('/stats', wrap(async (req, res) => {
  const days = [7, 30, 90].includes(Number(req.query.days)) ? Number(req.query.days) : 30;
  const now = new Date();
  const dates = klDates(days, now);
  const since = klMidnight(dates[0]);
  const weekAgo = new Date(now.getTime() - 7 * 86400000);
  const dayAgo = new Date(now.getTime() - 86400000);

  const [
    users, newUsers, designs, newDesigns, activeAnnouncements, ratingGroups,
    designDays, userDays, topStyles, topRoomTypes, latestDesigns, comments,
    lowFeedback, openSupport, failedRenders24h, calls, proUsers, ratedDesigns, openaiCreditsOut, settings,
  ] = await Promise.all([
    count(User, {}),
    count(User, { createdAt: { $gte: weekAgo } }),
    count(Design, {}),
    count(Design, { createdAt: { $gte: weekAgo } }),
    count(Announcement, { active: true }),
    Feedback.aggregate([{ $group: { _id: '$rating', n: { $sum: 1 } } }]),
    Design.aggregate([
      { $match: { createdAt: { $gte: since } } },
      { $group: { _id: klDay, total: { $sum: 1 }, rendered: { $sum: { $cond: [hasRender, 1, 0] } } } },
    ]),
    User.aggregate([
      { $match: { createdAt: { $gte: since } } },
      { $group: { _id: klDay, count: { $sum: 1 } } },
    ]),
    top5('style'),
    top5('roomType'),
    Design.find({})
      .select('title roomType style colorPalette generatedImageUrl userId createdAt')
      .populate(...OWNER).sort({ createdAt: -1 }).limit(8).lean(),
    Feedback.find({ comment: { $nin: [null, ''] } })
      .populate(...OWNER).sort({ createdAt: -1 }).limit(2).lean(),
    Feedback.find({ rating: { $lte: 2 }, reviewedAt: null })
      .populate(...OWNER).sort({ createdAt: -1 }).limit(20).lean(),
    // ponytail: newest 20 open only, so the sidebar badge tops out at 20.
    SupportMessage.find({ resolvedAt: null }).populate(...OWNER).sort({ createdAt: -1 }).limit(20).lean(),
    count(ApiUsage, { kind: 'image', ok: false, backfilled: { $ne: true }, createdAt: { $gte: dayAgo } }),
    ApiUsage.monthCalls(klMonth(now)),
    count(User, { proUntil: { $gt: now } }),
    // ponytail: loads every rated design; switch to $group if ratings pass ~10k
    Design.find(RATED).select('style rating').lean(),
    alerts.openaiCreditsOut(now),
    AppSettings.current(),
  ]);

  const ratings = [1, 2, 3, 4, 5].map((r) => ratingGroups.find((g) => g._id === r)?.n || 0);
  const ratingCount = ratings.reduce((a, b) => a + b, 0);
  const ratingSum = ratings.reduce((a, n, i) => a + n * (i + 1), 0);
  const dDay = new Map(designDays.map((d) => [d._id, d]));
  const uDay = new Map(userDays.map((d) => [d._id, d.count]));

  res.json({
    kpis: {
      users,
      newUsers,
      proUsers,
      designs,
      newDesigns,
      avgRating: ratingCount ? Math.round((ratingSum / ratingCount) * 10) / 10 : 0,
      ratingCount,
      activeAnnouncements,
    },
    series: {
      designs: dates.map((date) => {
        const d = dDay.get(date);
        return { date, rendered: d?.rendered || 0, textOnly: d ? d.total - d.rendered : 0 };
      }),
      users: dates.map((date) => ({ date, count: uDay.get(date) || 0 })),
    },
    ratings,
    designRatings: summarizeRatings(ratedDesigns),
    topStyles,
    topRoomTypes,
    latestDesigns,
    comments,
    attention: buildAttention({ lowFeedback, openSupport, failedRenders24h, ikeaUsed: calls.ikea, openaiCreditsOut,
      aiPaused: settings.aiPaused, pauseMessage: settings.pauseMessage,
      aiCost: estimateCost(calls), aiBudget: settings.aiBudget, now }),
    budget: {
      month: klMonth(now),
      claudeCalls: calls.vlm + calls.llm,
      renders: calls.image,
      ikeaUsed: calls.ikea,
      ikeaQuota: IKEA_MONTHLY_QUOTA,
      cost: estimateCost(calls),
      keyExpires: ANTHROPIC_KEY_EXPIRES,
    },
  });
}));

// ---- API usage ----

// GET /usage?month=YYYY-MM (default: this KL month)
// okRate and avgMs leave out backfilled rows and IKEA cache hits.
router.get('/usage', wrap(async (req, res) => {
  const month = req.query.month || klMonth();
  const range = monthRange(month);
  if (!range) return res.status(400).json({ error: 'month must be YYYY-MM' });
  const inMonth = { createdAt: { $gte: range.start, $lt: range.end } };

  const [groups, recent] = await Promise.all([
    ApiUsage.aggregate([
      { $match: inMonth },
      {
        $group: {
          _id: { kind: '$kind', backfilled: { $eq: ['$backfilled', true] }, cached: { $eq: ['$cached', true] } },
          n: { $sum: 1 },
          ok: { $sum: { $cond: ['$ok', 1, 0] } },
          ms: { $sum: { $ifNull: ['$ms', 0] } },
          inputTokens: { $sum: { $ifNull: ['$inputTokens', 0] } },
          outputTokens: { $sum: { $ifNull: ['$outputTokens', 0] } },
        },
      },
    ]),
    ApiUsage.find(inMonth).populate(...OWNER).sort({ createdAt: -1 }).limit(25).lean(),
  ]);

  const byKind = { vlm: 0, llm: 0, image: 0, ikea: 0 };
  const okByKind = { vlm: 0, llm: 0, image: 0, ikea: 0 };
  let live = 0, liveOk = 0, liveMs = 0, cached = 0, backfilledCount = 0, inputTokens = 0, outputTokens = 0;
  for (const g of groups) {
    const { kind, backfilled, cached: isCached } = g._id;
    inputTokens += g.inputTokens;
    outputTokens += g.outputTokens;
    if (isCached) {
      cached += g.n;
      continue;
    }
    byKind[kind] += g.n;
    okByKind[kind] += g.ok;
    if (backfilled) {
      backfilledCount += g.n;
    } else {
      live += g.n;
      liveOk += g.ok;
      liveMs += g.ms;
    }
  }

  res.json({
    month,
    byKind,
    okRate: live ? Math.round((liveOk / live) * 1000) / 10 : null, // percent
    avgMs: live ? Math.round(liveMs / live) : null,
    cost: estimateCost(okByKind),
    tokens: { input: inputTokens, output: outputTokens },
    ikea: { used: byKind.ikea, cached, quota: IKEA_MONTHLY_QUOTA },
    recent,
    backfilledCount,
  });
}));

// ---- Report ----

// GET /report?month=YYYY-MM (default: this KL month) - that month's numbers
// and the month before, for the monthly PDF. Real users only (no admins).
router.get('/report', wrap(async (req, res) => {
  const now = new Date();
  const month = req.query.month || klMonth(now);
  if (!monthRange(month) || month > klMonth(now)) {
    return res.status(400).json({ error: 'month must be YYYY-MM, not in the future' });
  }
  const adminIds = await User.find({ role: 'admin' }).distinct('_id');
  const notAdmin = { $nin: adminIds };
  // Admins are left out of every count except the AI numbers (cost, calls, okRate, avgMs, budget):
  // those are real spend and must match the Usage page and the budget cap.

  async function monthSummary(m) {
    const { start, end } = monthRange(m);
    const inMonth = { $gte: start, $lt: end };
    const kept = activityKept(m, now);
    const activeMatch = { $match: { type: 'active', userId: { $nin: adminIds }, createdAt: inMonth } };
    const [newUsers, activeRows, activeCount, designs, calls, liked] = await Promise.all([
      User.countDocuments({ role: { $ne: 'admin' }, createdAt: inMonth }),
      kept ? AppEvent.aggregate([
        activeMatch,
        { $group: { _id: { day: klDay, userId: '$userId' } } },
        { $group: { _id: '$_id.day', n: { $sum: 1 } } },
      ]) : [],
      kept ? AppEvent.aggregate([activeMatch, { $group: { _id: '$userId' } }, { $count: 'n' }]) : [],
      Generation.countDocuments({ kind: 'design', status: 'counted', userId: notAdmin, createdAt: inMonth }),
      ApiUsage.monthCalls(m),
      Design.aggregate([
        { $match: { 'rating.ratedAt': inMonth, userId: notAdmin } },
        { $group: { _id: '$rating.value', n: { $sum: 1 } } },
      ]),
    ]);
    const up = liked.find((r) => r._id === 'up')?.n || 0;
    const rated = liked.reduce((t, r) => t + r.n, 0);
    const { daily, avg } = dailyActive(activeRows, monthDays(m, now));
    return {
      calls,
      up,
      rated,
      daily: kept ? daily : [],
      stats: {
        newUsers,
        activeUsers: kept ? activeCount[0]?.n || 0 : null,
        avgDailyActive: kept ? avg : null,
        designs,
        cost: estimateCost(calls),
        likedPct: rated ? Math.round((up / rated) * 100) : null,
      },
    };
  }

  const current = monthRange(month);
  const inMonth = { $gte: current.start, $lt: current.end };
  const [cur, prev, uptime, fb, support, supportResolved, top, settings] = await Promise.all([
    monthSummary(month),
    monthSummary(lastMonths(month, 2)[0]),
    ApiUsage.aggregate([
      { $match: { createdAt: inMonth, backfilled: { $ne: true }, cached: { $ne: true } } },
      { $group: { _id: null, n: { $sum: 1 }, ok: { $sum: { $cond: ['$ok', 1, 0] } }, ms: { $sum: { $ifNull: ['$ms', 0] } } } },
    ]),
    Feedback.aggregate([
      { $match: { createdAt: inMonth, userId: notAdmin } },
      { $group: { _id: null, n: { $sum: 1 }, avg: { $avg: '$rating' } } },
    ]),
    SupportMessage.countDocuments({ createdAt: inMonth, userId: notAdmin }),
    SupportMessage.countDocuments({ createdAt: inMonth, userId: notAdmin, resolvedAt: { $ne: null } }),
    Design.aggregate([
      { $match: { createdAt: inMonth, userId: notAdmin, style: { $nin: [null, ''] } } },
      { $group: { _id: '$style', n: { $sum: 1 } } },
      { $sort: { n: -1 } },
      { $limit: 1 },
    ]),
    AppSettings.current(),
  ]);

  const live = uptime[0]?.n || 0;
  const cost = {};
  for (const k of Object.keys(COST)) cost[k] = Math.round(COST[k] * cur.calls[k] * 100) / 100;
  const amount = settings.aiBudget ?? null;
  res.json({
    month,
    generatedAt: now.toISOString(),
    current: cur.stats,
    previous: prev.stats,
    daily: cur.daily,
    ai: {
      calls: cur.calls,
      cost,
      total: cur.stats.cost,
      okRate: live ? Math.round((uptime[0].ok / live) * 1000) / 10 : null,
      avgMs: live ? Math.round(uptime[0].ms / live) : null,
    },
    ratings: {
      rated: cur.rated,
      up: cur.up,
      down: cur.rated - cur.up,
      feedbackCount: fb[0]?.n || 0,
      feedbackAvg: fb[0] ? Math.round(fb[0].avg * 10) / 10 : null,
      support,
      supportResolved,
      topStyle: top[0] ? { name: top[0]._id, n: top[0].n } : null,
    },
    budget: amount === null ? null : { amount, pct: Math.floor((cur.stats.cost / amount) * 100) },
  });
}));

// ---- Funnel ----

// GET /funnel?month=YYYY-MM (default: this KL month) — sign-up -> Pro for that month's sign-ups.
router.get('/funnel', wrap(async (req, res) => {
  const month = req.query.month || klMonth();
  if (!monthRange(month)) return res.status(400).json({ error: 'month must be YYYY-MM' });
  const from = monthRange(lastMonths(month, 6)[0]).start;
  const users = await User.find({ role: { $ne: 'admin' }, createdAt: { $gte: from, $lt: monthRange(month).end } })
    .select('_id createdAt').lean();
  const ids = users.map((u) => u._id);
  const perUser = [{ $match: { userId: { $in: ids } } }, { $group: { _id: '$userId', n: { $sum: 1 } } }];
  const [designCounts, genCounts, payments] = await Promise.all([
    Design.aggregate(perUser),
    Generation.aggregate([{ $match: { userId: { $in: ids }, status: 'counted', kind: { $ne: 'rerender' } } }, perUser[1]]),
    Payment.find({ userId: { $in: ids }, status: 'paid' }).select('userId source').lean(),
  ]);
  res.json(buildFunnel({ month, users, designCounts, genCounts, payments }));
}));

// ---- IKEA cache ----

const IKEA_CACHE_TTL_MS = 24 * 60 * 60 * 1000; // matches the model's TTL index

// GET /ikea-cache — saved IKEA searches, newest first.
router.get('/ikea-cache', wrap(async (req, res) => {
  const rows = await IkeaCache.find().sort({ cachedAt: -1 }).lean();
  res.json({
    items: rows.map((r) => ({
      keyword: r.keyword,
      products: r.products,
      productCount: r.products.length,
      cachedAt: r.cachedAt,
      expiresAt: new Date(r.cachedAt.getTime() + IKEA_CACHE_TTL_MS).toISOString(),
    })),
  });
}));

// DELETE /ikea-cache/:keyword — clear one saved search.
router.delete('/ikea-cache/:keyword', wrap(async (req, res) => {
  const keyword = req.params.keyword;
  const { deletedCount } = await IkeaCache.deleteOne({ keyword });
  if (!deletedCount) return notFound(res, 'Saved search');
  audit(req, 'ikea.clear', 'ikea', keyword, `Cleared saved IKEA search "${keyword}"`);
  res.json({ ok: true });
}));

// DELETE /ikea-cache — clear every saved search.
router.delete('/ikea-cache', wrap(async (req, res) => {
  const { deletedCount } = await IkeaCache.deleteMany({});
  audit(req, 'ikea.clear_all', 'ikea', 'all', `Cleared ${deletedCount} saved IKEA searches`);
  res.json({ ok: true, cleared: deletedCount });
}));

// ---- Generations ----

const GENERATION_FILTERS = {
  failed: { status: 'released' },
  counted: { status: 'counted' },
  rerender: { kind: 'rerender' },
};

// GET /generations?show=failed|counted|rerender&page=&limit= — design attempts,
// newest first, each with { result, steps } from describeGeneration.
router.get('/generations', wrap(async (req, res) => {
  const filter = Object.hasOwn(GENERATION_FILTERS, req.query.show) ? GENERATION_FILTERS[req.query.show] : {};
  const page = await list(Generation, filter, req.query, { populate: OWNER });
  const now = Date.now();
  res.json({ ...page, items: page.items.map((g) => ({ ...g, ...describeGeneration(g, now, TICKET_MS) })) });
}));

// ---- App activity ----

const SHARE_TYPES = ['share_image', 'share_pdf', 'share_text'];
const SCREEN_TYPES = ['shopping_list_open', 'explore_style_open', 'notifications_open'];
const EVENT_TYPES = ['ikea_tap', 'pdf_download', 'paywall_open', 'app_error', 'login_failed', 'password_reset_request', 'account_deleted', ...SHARE_TYPES, ...SCREEN_TYPES];

const FEED_GROUPS = {
  feature: ['pdf_download', 'share_image', 'share_pdf', 'share_text', 'ikea_tap', 'paywall_open', 'design_saved', ...SCREEN_TYPES],
  error: ['app_error'],
  security: ['login_failed', 'password_reset_request'],
  deleted: ['account_deleted'],
};
const KIND_LABELS = { feature: 'Feature', error: 'Error', security: 'Security', deleted: 'Account' };
const NOT_ACTIVE = { $ne: 'active' };

// The App activity filter (group, platform, days, userId) shared by the feed and its CSV. Never `active`.
function feedFilter(query) {
  const { group, platform, userId } = query;
  const days = [1, 7, 30, 90].includes(Number(query.days)) ? Number(query.days) : 7;
  const filter = {
    type: Object.hasOwn(FEED_GROUPS, group) ? { $in: FEED_GROUPS[group] } : NOT_ACTIVE,
    createdAt: { $gte: new Date(Date.now() - days * 86400000) },
  };
  if (['web', 'android', 'ios', 'unknown'].includes(platform)) filter.platform = platform;
  if (isObjectId(userId)) filter.userId = userId;
  return filter;
}

// GET /app-activity?group=&platform=&days=&userId=&page=&limit= - events, newest first.
router.get('/app-activity', wrap(async (req, res) => {
  res.json(await list(AppEvent, feedFilter(req.query), req.query, { populate: OWNER }));
}));

// GET /app-activity/summary - active users, 30 daily-active days, platforms,
// Android versions, 7-day feature/error/security counts.
router.get('/app-activity/summary', wrap(async (req, res) => {
  const now = Date.now();
  const ago = (days) => new Date(now - days * 86400000);
  const dates = klDates(30);
  // Real users only: admins testing the app would inflate the demo numbers.
  const NOT_ADMIN = { role: { $ne: 'admin' } };
  const adminIds = await User.find({ role: 'admin' }).distinct('_id');
  const [activeToday, active7, active30, totalUsers, daily, events, userRows] = await Promise.all([
    User.countDocuments({ ...NOT_ADMIN, lastActiveAt: { $gte: klMidnight(dates[29]) } }),
    User.countDocuments({ ...NOT_ADMIN, lastActiveAt: { $gte: ago(7) } }),
    User.countDocuments({ ...NOT_ADMIN, lastActiveAt: { $gte: ago(30) } }),
    User.countDocuments(NOT_ADMIN),
    AppEvent.aggregate([
      { $match: { type: 'active', userId: { $nin: adminIds }, createdAt: { $gte: klMidnight(dates[0]) } } },
      { $group: { _id: { day: klDay, userId: '$userId' } } },
      { $group: { _id: '$_id.day', n: { $sum: 1 } } },
    ]),
    AppEvent.aggregate([
      { $match: { createdAt: { $gte: ago(7) }, type: { $in: EVENT_TYPES } } },
      { $group: { _id: '$type', n: { $sum: 1 }, users: { $addToSet: '$userId' } } },
    ]),
    User.aggregate([
      { $match: { ...NOT_ADMIN, lastActiveAt: { $gte: ago(30) } } },
      { $group: { _id: { p: '$lastPlatform', v: '$lastAppVersion' }, n: { $sum: 1 } } },
    ]),
  ]);

  const ev = Object.fromEntries(events.map((e) => [e._id, e]));
  const n = (t) => ev[t]?.n || 0;
  const platforms = { web: 0, android: 0, ios: 0, unknown: 0 };
  const versions = {};
  for (const { _id: { p, v }, n: c } of userRows) {
    platforms[Object.hasOwn(platforms, p) && p ? p : 'unknown'] += c;
    if (p === 'android' && v) versions[v] = (versions[v] || 0) + c;
  }
  res.json({
    activeToday, active7, active30, totalUsers,
    dailyActive: fillDays(dates, daily),
    platforms,
    versions: Object.entries(versions).map(([version, c]) => ({ version, n: c })).sort((a, b) => compareVersions(b.version, a.version)),
    features: {
      ikea_tap: n('ikea_tap'), pdf_download: n('pdf_download'),
      share: SHARE_TYPES.reduce((s, t) => s + n(t), 0), paywall_open: n('paywall_open'),
      ...Object.fromEntries(SCREEN_TYPES.map((t) => [t, n(t)])),
    },
    errors: { count: n('app_error'), users: (ev.app_error?.users || []).filter(Boolean).length },
    security: { login_failed: n('login_failed'), password_reset_request: n('password_reset_request'), account_deleted: n('account_deleted') },
  });
}));

// ---- Settings ----

const settingsBody = async (s) => {
  let aiCost = null; // a failed read hides the cost, it never fails the page
  try { aiCost = estimateCost(await ApiUsage.monthCalls(klMonth())); } catch (e) {
    console.error('[settings] cost unavailable:', e.message);
  }
  return {
  settings: {
    aiPaused: s.aiPaused,
    pauseMessage: s.pauseMessage,
    imageQuality: s.imageQuality,
    alertsOn: s.alertsOn,
    aiBudget: s.aiBudget ?? null,
    lastAlert: s.lastAlert?.at ? s.lastAlert : null,
    updatedAt: s.updatedAt || null,
  },
  aiCost,
  payTesters: {
    env: bayarcash.config()?.env || null, // null: Bayarcash not configured
    server: bayarcash.serverTesters(),
    added: s.payTesters || [],
  },
  alertRecipients: await alerts.adminEmails(),
  plan: { freeQuota: FREE_QUOTA, proQuota: PRO_QUOTA, price: PRICE, passDays: PASS_MS / 86400000 },
  };
};

// POST /settings/pay-testers {email} and DELETE /settings/pay-testers/:email
// edit who may buy a pass in sandbox; both return the settings body.
const MAX_TESTERS = 100;
router.post('/settings/pay-testers', wrap(async (req, res) => {
  const email = String(req.body?.email || '').trim().toLowerCase();
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) || email.length > 254) {
    return res.status(400).json({ error: 'Enter a valid email address' });
  }
  const now = await AppSettings.current();
  if ((now.payTesters || []).includes(email) || bayarcash.serverTesters().includes(email)) {
    return res.status(400).json({ error: 'That email is already on the list' });
  }
  if ((now.payTesters || []).length >= MAX_TESTERS) return res.status(400).json({ error: `The list holds at most ${MAX_TESTERS} emails` });
  const saved = await AppSettings.findByIdAndUpdate('app', { $addToSet: { payTesters: email } },
    { new: true, upsert: true, setDefaultsOnInsert: true }).lean();
  audit(req, 'settings.pay_tester_add', 'settings', 'app', `Can test payments: ${email}`);
  res.json(await settingsBody({ ...AppSettings.DEFAULTS, ...saved }));
}));
router.delete('/settings/pay-testers/:email', wrap(async (req, res) => {
  const email = String(req.params.email).trim().toLowerCase();
  const saved = await AppSettings.findByIdAndUpdate('app', { $pull: { payTesters: email } },
    { new: true, upsert: true, setDefaultsOnInsert: true }).lean();
  audit(req, 'settings.pay_tester_remove', 'settings', 'app', `Can no longer test payments: ${email}`);
  res.json(await settingsBody({ ...AppSettings.DEFAULTS, ...saved }));
}));

// GET /settings -> { settings, alertRecipients, plan } (plan numbers are fixed in code)
router.get('/settings', wrap(async (_req, res) => {
  res.json(await settingsBody(await AppSettings.current()));
}));

// PATCH /settings { aiPaused?, pauseMessage?, imageQuality?, alertsOn? }
router.patch('/settings', wrap(async (req, res) => {
  const { aiPaused, pauseMessage, imageQuality, alertsOn, aiBudget } = req.body || {};
  const update = {};
  if (aiPaused !== undefined) {
    if (typeof aiPaused !== 'boolean') return res.status(400).json({ error: 'aiPaused must be true or false' });
    update.aiPaused = aiPaused;
  }
  if (alertsOn !== undefined) {
    if (typeof alertsOn !== 'boolean') return res.status(400).json({ error: 'alertsOn must be true or false' });
    update.alertsOn = alertsOn;
  }
  if (aiBudget !== undefined) {
    const ok = aiBudget === null || (typeof aiBudget === 'number' && Number.isFinite(aiBudget)
      && aiBudget >= 0.01 && aiBudget <= 1000 && Math.abs(aiBudget * 100 - Math.round(aiBudget * 100)) < 1e-6);
    if (!ok) return res.status(400).json({ error: 'The budget must be empty or an amount from 0.01 to 1000, with at most 2 decimals.' });
    update.aiBudget = aiBudget;
  }
  if (pauseMessage !== undefined) {
    if (typeof pauseMessage !== 'string' || pauseMessage.trim().length > 200) {
      return res.status(400).json({ error: 'The pause message must be 200 characters or fewer' });
    }
    update.pauseMessage = pauseMessage.trim();
  }
  if (imageQuality !== undefined) {
    if (!AppSettings.IMAGE_QUALITIES.includes(imageQuality)) {
      return res.status(400).json({ error: 'imageQuality must be low or medium' });
    }
    update.imageQuality = imageQuality;
  }
  if (!Object.keys(update).length) return res.status(400).json({ error: 'Nothing to change' });
  const saved = await AppSettings.findByIdAndUpdate('app', update, { new: true, upsert: true, setDefaultsOnInsert: true }).lean();
  const parts = [];
  if ('aiPaused' in update) parts.push(update.aiPaused ? 'AI designs paused' : 'AI designs on');
  if ('imageQuality' in update) parts.push(`render quality ${update.imageQuality}`);
  if ('pauseMessage' in update) parts.push('pause message edited');
  if ('aiBudget' in update) parts.push(update.aiBudget === null ? 'AI budget off' : `AI budget set to $${update.aiBudget.toFixed(2)}`);
  if ('alertsOn' in update) parts.push(update.alertsOn ? 'alert emails on' : 'alert emails off');
  audit(req, 'settings.update', 'settings', 'app', parts.join(', '));
  res.json(await settingsBody({ ...AppSettings.DEFAULTS, ...saved }));
}));

// POST /settings/test-alert -> { sentTo } : a sample alert email to every active admin.
router.post('/settings/test-alert', wrap(async (req, res) => {
  let sentTo;
  try {
    sentTo = await alerts.sendAlert([{
      level: 'warning',
      title: 'Test alert',
      body: 'A test from the admin console. Real alerts look like this, one email when a problem first shows or gets worse.',
      meta: 'Sent from Settings',
    }]);
  } catch (e) {
    console.error('[alerts] test email failed:', e.message);
    return res.status(502).json({ error: "Couldn't send the test email. Please try again." });
  }
  audit(req, 'settings.test_alert', 'settings', 'app', `Test alert sent to ${sentTo.length} admin(s)`);
  res.json({ sentTo });
}));

// ---- Styles ----

const countIf = (v) => ({ $sum: { $cond: [{ $eq: ['$rating.value', v] }, 1, 0] } });
const stylesBody = async (hiddenStyles) => ({
  styles: buildStyleRows(STYLE_NAMES, await Design.aggregate([
    { $group: { _id: '$style', designs: { $sum: 1 }, up: countIf('up'), down: countIf('down') } },
  ])),
  hidden: STYLE_NAMES.filter((n) => (hiddenStyles || []).includes(n)),
});

// GET /styles -> { styles: [{ name, designs, up, down }], hidden: [name] }
router.get('/styles', wrap(async (_req, res) => {
  res.json(await stylesBody((await AppSettings.current()).hiddenStyles));
}));

// PATCH /styles/:name { hidden: boolean } -> same body as GET. At least one style stays shown.
router.patch('/styles/:name', wrap(async (req, res) => {
  const { name } = req.params;
  const { hidden } = req.body || {};
  if (!STYLE_NAMES.includes(name)) return res.status(404).json({ error: 'Style not found' });
  if (typeof hidden !== 'boolean') return res.status(400).json({ error: 'hidden must be true or false' });
  if (hidden) {
    const cur = (await AppSettings.current()).hiddenStyles || [];
    const now = new Set(STYLE_NAMES.filter((n) => cur.includes(n)));
    if (!now.has(name) && now.size + 1 >= STYLE_NAMES.length) {
      return res.status(409).json({ error: 'At least one style must stay shown' });
    }
  }
  const saved = await AppSettings.findByIdAndUpdate(
    'app', hidden ? { $addToSet: { hiddenStyles: name } } : { $pull: { hiddenStyles: name } },
    { new: true, upsert: true, setDefaultsOnInsert: true },
  ).lean();
  audit(req, hidden ? 'style.hide' : 'style.show', 'style', name, name);
  res.json(await stylesBody(saved.hiddenStyles));
}));

// ---- System ----

const DB_STATES = ['disconnected', 'connected', 'connecting', 'disconnecting'];

// GET /system — configured yes/no only; key values never leave the server.
router.get('/system', wrap(async (_req, res) => {
  const connected = mongoose.connection.readyState === 1;
  // Counts only when connected, so a database outage doesn't hang this page.
  const counts = connected
    ? Object.fromEntries(await Promise.all(Object.entries({
      users: User, designs: Design, images: Image, feedback: Feedback, support: SupportMessage,
      announcements: Announcement, ikeaCache: IkeaCache,
    }).map(async ([k, m]) => [k, await m.estimatedDocumentCount()])))
    : null;
  const has = (name) => Boolean(process.env[name]);
  res.json({
    db: DB_STATES[mongoose.connection.readyState] || 'unknown',
    uptimeSec: Math.round(process.uptime()),
    version,
    keys: {
      anthropic: has('ANTHROPIC_API_KEY'),
      openai: has('OPENAI_API_KEY'),
      rapid: has('RAPID_API_KEY'),
      resend: has('RESEND_API_KEY'),
      google: has('GOOGLE_CLIENT_ID'),
    },
    bayarcash: ['BAYARCASH_API_TOKEN', 'BAYARCASH_SECRET_KEY', 'BAYARCASH_PORTAL_KEY'].every(has)
      ? (process.env.BAYARCASH_ENV === 'production' ? 'production' : 'sandbox')
      : 'not configured',
    keyExpires: ANTHROPIC_KEY_EXPIRES,
    counts,
  });
}));

// ---- Activity log ----

// GET /audit?adminId=&action=&page=&limit=
router.get('/audit', wrap(async (req, res) => {
  const filter = {};
  if (isObjectId(req.query.adminId)) filter.adminId = req.query.adminId;
  if (req.query.action) filter.action = String(req.query.action);
  res.json(await list(AuditLog, filter, req.query, { populate: ['adminId', 'name email'] }));
}));

// ---- CSV export ----

const who = (u) => (u && typeof u === 'object' ? u : {});
const EXPORTS = {
  users: async () => {
    const now = new Date();
    const plan = (u) => {
      if (u.role === 'admin') return 'Admin';
      const until = u.proUntil && new Date(u.proUntil);
      return until > now ? `Pro until ${until.toISOString().slice(0, 10)}` : 'Free';
    };
    return {
      columns: ['name', 'email', 'signIn', 'role', 'plan', 'status', 'joined'],
      rows: (await User.find({}).select(PUBLIC_USER).sort({ createdAt: -1 }).lean()).map((u) => ({
        name: u.name, email: u.email, signIn: u.googleId ? 'Google' : 'Email',
        role: u.role || 'user', plan: plan(u), status: u.status || 'active', joined: u.createdAt,
      })),
    };
  },
  designs: async () => ({
    columns: ['title', 'roomType', 'style', 'owner', 'ownerEmail', 'rendered', 'created'],
    rows: (await Design.find({}).select('title roomType style generatedImageUrl userId createdAt')
      .populate(...OWNER).sort({ createdAt: -1 }).lean()).map((d) => ({
      title: d.title, roomType: d.roomType, style: d.style, owner: who(d.userId).name,
      ownerEmail: who(d.userId).email, rendered: d.generatedImageUrl ? 'yes' : 'no', created: d.createdAt,
    })),
  }),
  feedback: async () => ({
    columns: ['rating', 'comment', 'user', 'email', 'reviewed', 'created'],
    rows: (await Feedback.find({}).populate(...OWNER).sort({ createdAt: -1 }).lean()).map((f) => ({
      rating: f.rating, comment: f.comment, user: who(f.userId).name, email: who(f.userId).email,
      reviewed: f.reviewedAt ? 'yes' : 'no', created: f.createdAt,
    })),
  }),
  payments: async () => ({
    columns: ['order', 'user', 'email', 'amount', 'status', 'paidVia', 'periodStart', 'periodEnd', 'carryOver', 'created'],
    rows: (await Payment.find({}).populate(...OWNER).sort({ createdAt: -1 }).lean()).map((p) => ({
      order: p.orderNumber, user: who(p.userId).name, email: who(p.userId).email, amount: p.amount, status: p.status,
      paidVia: p.payerBankName || { admin: 'Admin grant', fpx: 'FPX', direct_debit: 'Direct debit' }[p.source] || p.source,
      periodStart: p.periodStart, periodEnd: p.periodEnd, carryOver: p.carryOver, created: p.createdAt,
    })),
  }),
  // Same filters as the App activity page (query: group, platform, days, userId).
  'app-events': async (query) => {
    const kindOf = (type) => KIND_LABELS[Object.keys(FEED_GROUPS).find((g) => FEED_GROUPS[g].includes(type))] || '';
    return {
      columns: ['when', 'kind', 'type', 'user', 'email', 'platform', 'appVersion', 'label'],
      rows: (await AppEvent.find(feedFilter(query)).populate(...OWNER).sort({ createdAt: -1 }).lean()).map((e) => ({
        when: e.createdAt, kind: kindOf(e.type), type: e.type, user: who(e.userId).name, email: who(e.userId).email,
        platform: e.platform, appVersion: e.appVersion, label: e.label,
      })),
    };
  },
  support: async () => ({
    columns: ['topic', 'message', 'user', 'email', 'status', 'replies', 'lastReply', 'emailed', 'created'],
    rows: (await SupportMessage.find({}).select('-replies.text').populate(...OWNER).sort({ createdAt: -1 }).lean()).map((m) => ({
      topic: SUPPORT_TOPICS[m.topic] || m.topic, message: m.message, user: who(m.userId).name, email: who(m.userId).email,
      status: m.resolvedAt ? 'resolved' : 'open', replies: (m.replies || []).length,
      lastReply: (m.replies || []).at(-1)?.sentAt || '', emailed: m.emailed ? 'yes' : 'no', created: m.createdAt,
    })),
  }),
};

// GET /export/:kind — users | designs | feedback | payments | support | app-events as CSV.
// ponytail: whole collection in memory; stream with a cursor if it grows past ~50k rows.
router.get('/export/:kind', wrap(async (req, res) => {
  const build = Object.hasOwn(EXPORTS, req.params.kind) ? EXPORTS[req.params.kind] : null;
  if (!build) return res.status(404).json({ error: 'Unknown export kind' });
  const { columns, rows } = await build(req.query);
  const date = klDates(1)[0];
  res.set('Content-Type', 'text/csv; charset=utf-8');
  res.set('Content-Disposition', `attachment; filename="${req.params.kind}-${date}.csv"`);
  res.send(`﻿${toCsv(rows, columns)}`); // BOM: Excel then reads the file as UTF-8
}));

module.exports = router;
module.exports.audit = audit;
