const express = require('express');
const AuditLog = require('../models/AuditLog');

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

// GET /api/admin/system — filled in with the system status routes.
router.get('/system', (_req, res) => res.json({}));

module.exports = router;
module.exports.audit = audit;
