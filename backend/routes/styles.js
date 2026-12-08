const express = require('express');
const AppSettings = require('../models/AppSettings');
const STYLE_NAMES = require('../data/styles.json');

const router = express.Router();

// Public: the styles the admin hid, so the app can leave them out of its
// pickers. Catalogue order; unknown names in settings are dropped.
router.get('/', async (req, res, next) => {
  try {
    const { hiddenStyles } = await AppSettings.current();
    const hidden = STYLE_NAMES.filter((n) => (hiddenStyles || []).includes(n));
    res.set('Cache-Control', 'no-cache');
    res.json({ hidden });
  } catch (err) {
    next(err);
  }
});

module.exports = router;
