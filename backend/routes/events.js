const express = require('express');
const mongoose = require('mongoose');
const AppEvent = require('../models/AppEvent');
const { optionalUser } = require('../middleware/auth');
const { CLIENT_TYPES, clientInfo } = require('../utils/appEvents');

const router = express.Router();

// App-reported activity. Signed-out callers may only report app_error.
router.post('/', async (req, res, next) => {
  try {
    const { events } = req.body || {};
    if (!Array.isArray(events) || events.length < 1 || events.length > 20) {
      return res.status(400).json({ error: 'events must be an array of 1 to 20 items' });
    }
    const user = await optionalUser(req);
    const info = clientInfo(req);
    const docs = [];
    for (const e of events) {
      if (!e || typeof e !== 'object' || !CLIENT_TYPES.includes(e.type)) continue;
      if (!user && e.type !== 'app_error') continue;
      docs.push({
        userId: user?._id ?? null,
        type: e.type,
        label: typeof e.label === 'string' ? e.label.slice(0, 200) : undefined,
        designId: mongoose.isValidObjectId(e.designId) ? e.designId : undefined,
        ...info,
      });
    }
    // Signed-out flood guard: the app sends at most 20 errors a session.
    if (!user) docs.splice(3);
    if (docs.length) await AppEvent.insertMany(docs);
    res.json({ saved: docs.length });
  } catch (err) {
    next(err);
  }
});

module.exports = router;
