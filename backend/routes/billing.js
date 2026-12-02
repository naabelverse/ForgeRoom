const express = require('express');
const Payment = require('../models/Payment');
const { getBilling } = require('../utils/plan');

const router = express.Router();

router.get('/me', async (req, res) => {
  try {
    const [billing, payments] = await Promise.all([
      getBilling(req.user),
      Payment.find({ userId: req.userId }, 'orderNumber amount status source createdAt periodEnd', {
        sort: { createdAt: -1 },
        limit: 5,
      }),
    ]);
    res.json({ ...billing, payments });
  } catch (e) {
    console.error('[billing] me failed:', e.message);
    res.status(500).json({ error: 'Could not load billing' });
  }
});

module.exports = router;
