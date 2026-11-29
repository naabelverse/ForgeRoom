const express = require('express');
const AuditLog = require('../models/AuditLog');
const User = require('../models/User');
const Design = require('../models/Design');
const Image = require('../models/Image');
const Feedback = require('../models/Feedback');
const Otp = require('../models/Otp');
const Announcement = require('../models/Announcement');
const { pageParams, isObjectId, searchRegex, parseImageId } = require('../utils/admin');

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
  const { q, provider, status, role } = req.query;
  if (q && String(q).trim()) filter.$or = [{ name: searchRegex(q) }, { email: searchRegex(q) }];
  if (provider === 'google') filter.googleId = { $ne: null };
  if (provider === 'email') filter.googleId = null;
  if (['active', 'suspended'].includes(status)) filter.status = status;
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
  const [user, designs, feedback] = await Promise.all([
    User.findById(id).select(PUBLIC_USER).lean(),
    Design.find({ userId: id }).sort({ createdAt: -1 }).limit(100).lean(),
    Feedback.find({ userId: id }).sort({ createdAt: -1 }).limit(100).lean(),
  ]);
  res.json({ user, designs, feedback });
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

  const update = {};
  if (status !== undefined) update.status = status;
  if (role !== undefined) update.role = role;
  const user = await User.findByIdAndUpdate(target._id, update, { new: true }).select(PUBLIC_USER);
  const who = `${target.name || ''} <${target.email || ''}>`;
  if (status !== undefined) audit(req, status === 'suspended' ? 'user.suspend' : 'user.reactivate', 'user', target._id, who);
  if (role !== undefined) audit(req, role === 'admin' ? 'user.promote' : 'user.demote', 'user', target._id, who);
  res.json({ user });
}));

// DELETE /users/:id — the user's designs, images, feedback and OTPs, then the
// user. Best-effort sequential deletes, no transaction; the user goes last so
// a failure part-way leaves an account that can be deleted again.
router.delete('/users/:id', wrap(async (req, res) => {
  const target = await targetUser(req, res);
  if (!target || res.headersSent) return;
  if (await isLastActiveAdmin(target)) {
    return res.status(400).json({ error: 'At least one active admin is required' });
  }
  const id = target._id;
  const designs = await Design.deleteMany({ userId: id });
  await Image.deleteMany({ userId: id });
  await Feedback.deleteMany({ userId: id });
  await Otp.deleteMany({ email: target.email });
  await User.deleteOne({ _id: id });
  audit(req, 'user.delete', 'user', id, `${target.name || ''} <${target.email || ''}>, ${designs.deletedCount || 0} designs`);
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

// ISO date (YYYY-MM-DD or full) -> Date, or undefined when absent / invalid.
// A bare date as the upper bound means the end of that day.
function dateParam(value, endOfDay = false) {
  if (!value) return undefined;
  const v = String(value);
  const d = new Date(v.length === 10 && endOfDay ? `${v}T23:59:59.999Z` : v);
  return Number.isNaN(d.getTime()) ? undefined : d;
}

// ---- Designs ----

// GET /designs?style=&roomType=&from=&to=&page=&limit=
router.get('/designs', wrap(async (req, res) => {
  const { style, roomType, from, to } = req.query;
  const filter = {};
  if (style) filter.style = String(style);
  if (roomType) filter.roomType = String(roomType);
  const gte = dateParam(from);
  const lte = dateParam(to, true);
  if (gte || lte) filter.createdAt = { ...(gte && { $gte: gte }), ...(lte && { $lte: lte }) };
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
  if (imageIds.length) await Image.deleteMany({ _id: { $in: imageIds } });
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

// GET /api/admin/system — filled in with the system status routes.
router.get('/system', (_req, res) => res.json({}));

module.exports = router;
module.exports.audit = audit;
