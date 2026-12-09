const express = require('express');
const rateLimit = require('express-rate-limit');
const mailer = require('../utils/mailer');
const SupportMessage = require('../models/SupportMessage');

const router = express.Router();

const TOPICS = { design: 'My design', bug: 'Bug', idea: 'Suggestion', payment: 'Payment' };
const MAX_MESSAGE = 2000;

// Every sent message is a Resend email, so cap each user well below the free
// quota. Rejected or failed sends don't count (the global limiter covers those).
const limiter = rateLimit({
  windowMs: 60 * 60 * 1000,
  max: 5,
  skipFailedRequests: true,
  keyGenerator: (req) => req.userId,
  standardHeaders: true,
  legacyHeaders: false,
  message: { error: 'Too many messages. Please try again in an hour.' },
});

// POST /api/support  { topic: design|bug|idea|payment, message }  (authRequired in server.js)
// Emails support and saves a copy for the admin console. Either one landing
// is enough: the user only sees an error when both fail.
router.post('/', limiter, async (req, res) => {
  const topic = req.body.topic;
  const message = typeof req.body.message === 'string' ? req.body.message.trim() : '';
  if (!Object.hasOwn(TOPICS, topic)) return res.status(400).json({ error: 'Pick what your message is about.' });
  if (!message) return res.status(400).json({ error: 'Write a message first.' });
  if (message.length > MAX_MESSAGE) {
    return res.status(400).json({ error: `Message must be ${MAX_MESSAGE} characters or fewer.` });
  }
  const emailed = await mailer.sendSupportEmail({ user: req.user, topic: TOPICS[topic], message }).then(
    () => true,
    (err) => (console.error('[support] email failed:', err.message), false)
  );
  try {
    await SupportMessage.create({ userId: req.userId, topic, message, emailed });
  } catch (err) {
    console.error('[support] save failed:', err.message);
    if (!emailed) {
      return res.status(502).json({
        error: `Couldn't send your message. Please try again, or email ${mailer.SUPPORT_EMAIL}.`,
      });
    }
  }
  res.status(201).json({ ok: true });
});

module.exports = router;
module.exports.TOPICS = TOPICS;
