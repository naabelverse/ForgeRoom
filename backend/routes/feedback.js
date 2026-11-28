const express = require('express');
const Feedback = require('../models/Feedback');

const router = express.Router();

// POST /api/feedback  { rating: 1-5, comment?: string }  (authRequired in server.js)
router.post('/', async (req, res, next) => {
  try {
    const { rating } = req.body;
    const comment = typeof req.body.comment === 'string' ? req.body.comment.trim() : '';
    if (!Number.isInteger(rating) || rating < 1 || rating > 5) {
      return res.status(400).json({ error: 'Rating must be a whole number from 1 to 5.' });
    }
    if (comment.length > 1000) {
      return res.status(400).json({ error: 'Comment must be 1000 characters or fewer.' });
    }
    await Feedback.create({ userId: req.userId, rating, comment });
    res.status(201).json({ ok: true });
  } catch (err) {
    next(err);
  }
});

module.exports = router;
