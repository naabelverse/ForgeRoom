const express = require('express');
const Design = require('../models/Design');
const { authRequired } = require('../middleware/auth');

const router = express.Router();
router.use(authRequired);

router.get('/', async (req, res, next) => {
  try {
    const designs = await Design.find({ userId: req.userId }).sort({ createdAt: -1 }).lean();
    res.json({ designs });
  } catch (err) {
    next(err);
  }
});

router.get('/favourites', async (req, res, next) => {
  try {
    const designs = await Design.find({ userId: req.userId, isFavourite: true })
      .sort({ createdAt: -1 })
      .lean();
    res.json({ designs });
  } catch (err) {
    next(err);
  }
});

router.get('/:id', async (req, res, next) => {
  try {
    const design = await Design.findOne({ _id: req.params.id, userId: req.userId }).lean();
    if (!design) return res.status(404).json({ error: 'Design not found' });
    res.json({ design });
  } catch (err) {
    next(err);
  }
});

router.post('/', async (req, res, next) => {
  try {
    const payload = { ...req.body, userId: req.userId };
    const design = await Design.create(payload);
    res.status(201).json({ design });
  } catch (err) {
    next(err);
  }
});

router.delete('/:id', async (req, res, next) => {
  try {
    const result = await Design.deleteOne({ _id: req.params.id, userId: req.userId });
    if (result.deletedCount === 0) return res.status(404).json({ error: 'Design not found' });
    res.json({ ok: true });
  } catch (err) {
    next(err);
  }
});

router.patch('/:id/favourite', async (req, res, next) => {
  try {
    const design = await Design.findOne({ _id: req.params.id, userId: req.userId });
    if (!design) return res.status(404).json({ error: 'Design not found' });
    design.isFavourite = !design.isFavourite;
    await design.save();
    res.json({ design: design.toObject() });
  } catch (err) {
    next(err);
  }
});

router.patch('/:id/furniture/:index/bought', async (req, res, next) => {
  try {
    if (typeof req.body.bought !== 'boolean') return res.status(400).json({ error: 'bought must be a boolean' });
    if (!/^\d+$/.test(req.params.index)) return res.status(400).json({ error: 'Invalid furniture index' });
    const design = await Design.findOne({ _id: req.params.id, userId: req.userId });
    if (!design) return res.status(404).json({ error: 'Design not found' });
    const index = Number(req.params.index);
    if (index >= design.furniture.length) return res.status(400).json({ error: 'Invalid furniture index' });
    design.furniture[index].bought = req.body.bought;
    await design.save();
    res.json({ design: design.toObject() });
  } catch (err) {
    next(err);
  }
});

module.exports = router;
