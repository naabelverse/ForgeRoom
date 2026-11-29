const express = require('express');
const AuditLog = require('../models/AuditLog');
const User = require('../models/User');
const Design = require('../models/Design');
const Image = require('../models/Image');
const Feedback = require('../models/Feedback');
const Otp = require('../models/Otp');
const { pageParams, isObjectId, searchRegex } = require('../utils/admin');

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

// GET /api/admin/system — filled in with the system status routes.
router.get('/system', (_req, res) => res.json({}));

module.exports = router;
module.exports.audit = audit;
