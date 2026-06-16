const express = require('express');
const Announcement = require('../models/Announcement');

const router = express.Router();

// Public, intentionally unauthenticated: announcements are broadcast info
// (recommendation + app-update notices) and must reach users even before they
// log in. Still rate-limited via the /api/ limiter mounted in server.js.
//
// GET /api/announcements?since=<ISO8601>
//   - with `since`: only announcements created strictly after that instant
//   - without    : the most recent items (capped)
// Always newest-first, inactive rows excluded, _id surfaced as `id`.
router.get('/', async (req, res, next) => {
  try {
    const query = { active: true };

    const since = req.query.since;
    if (since) {
      const sinceDate = new Date(since);
      if (Number.isNaN(sinceDate.getTime())) {
        return res.status(400).json({ error: 'Invalid `since` timestamp.' });
      }
      query.createdAt = { $gt: sinceDate };
    }

    const docs = await Announcement.find(query)
      .sort({ createdAt: -1 })
      .limit(50)
      .lean();

    const announcements = docs.map((d) => ({
      id: String(d._id),
      type: d.type,
      title: d.title,
      body: d.body,
      createdAt: d.createdAt,
    }));

    res.json({ announcements });
  } catch (err) {
    next(err);
  }
});

module.exports = router;
