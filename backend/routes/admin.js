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
const { getBilling, createPass, endPro } = require('../utils/plan');
const { toCents } = require('../utils/billing');
const { summarizeRatings } = require('../utils/designRating');
const { version } = require('../package.json');
const { deleteAccount } = require('../utils/deleteAccount');
const {
  pageParams, isObjectId, searchRegex, parseImageId, estimateCost, toCsv, buildAttention,
  klDates, klMidnight, klMonth, klDayRange, monthRange, TZ, IKEA_MONTHLY_QUOTA, ANTHROPIC_KEY_EXPIRES,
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

// GET /users?q=&provider=email|google&status=&role=&page=&limit=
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

  const [items, total] = await Promise.all([
    User.find(filter).select(PUBLIC_USER).sort({ createdAt: -1 }).skip(skip).limit(limit).lean(),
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
  const [user, designs, feedback, payments, billing] = await Promise.all([
    User.findById(id).select(PUBLIC_USER).lean(),
    Design.find({ userId: id }).sort({ createdAt: -1 }).limit(100).lean(),
    Feedback.find({ userId: id }).sort({ createdAt: -1 }).limit(100).lean(),
    Payment.find({ userId: id }).sort({ createdAt: -1 }).limit(50).lean(),
    getBilling(found),
  ]);
  res.json({ user, designs, feedback, billing, payments });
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
  const designCount = await deleteAccount(target);
  audit(req, 'user.delete', 'user', target._id, `${target.name || ''} <${target.email || ''}>, ${designCount} designs`);
  res.json({ ok: true });
}));

const OWNER = ['userId', 'name email'];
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
  if (['design', 'bug', 'idea'].includes(req.query.topic)) filter.topic = req.query.topic;
  if (req.query.resolved === 'true') filter.resolvedAt = { $ne: null };
  if (req.query.resolved === 'false') filter.resolvedAt = null;
  res.json(await list(SupportMessage, filter, req.query, { populate: OWNER }));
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
  if (['pending', 'paid', 'failed', 'cancelled'].includes(req.query.status)) filter.status = req.query.status;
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

// Calls per kind this KL month (ok, non-cached), for the budget card.
async function monthCalls(now) {
  const { start, end } = monthRange(klMonth(now));
  const rows = await ApiUsage.aggregate([
    { $match: { createdAt: { $gte: start, $lt: end }, ok: true, cached: { $ne: true } } },
    { $group: { _id: '$kind', n: { $sum: 1 } } },
  ]);
  const by = { vlm: 0, llm: 0, image: 0, ikea: 0 };
  for (const r of rows) by[r._id] = r.n;
  return by;
}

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
    lowFeedback, openSupport, failedRenders24h, calls, proUsers, ratedDesigns,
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
    monthCalls(now),
    count(User, { proUntil: { $gt: now } }),
    // ponytail: loads every rated design; switch to $group if ratings pass ~10k
    Design.find(RATED).select('style rating').lean(),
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
    attention: buildAttention({ lowFeedback, openSupport, failedRenders24h, ikeaUsed: calls.ikea, now }),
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
};

// GET /export/:kind — users | designs | feedback as CSV.
// ponytail: whole collection in memory; stream with a cursor if it grows past ~50k rows.
router.get('/export/:kind', wrap(async (req, res) => {
  const build = Object.hasOwn(EXPORTS, req.params.kind) ? EXPORTS[req.params.kind] : null;
  if (!build) return res.status(404).json({ error: 'Unknown export kind' });
  const { columns, rows } = await build();
  const date = klDates(1)[0];
  res.set('Content-Type', 'text/csv; charset=utf-8');
  res.set('Content-Disposition', `attachment; filename="${req.params.kind}-${date}.csv"`);
  res.send(`﻿${toCsv(rows, columns)}`); // BOM: Excel then reads the file as UTF-8
}));

module.exports = router;
module.exports.audit = audit;
