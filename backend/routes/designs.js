const express = require('express');
const Design = require('../models/Design');
const Image = require('../models/Image');
const { authRequired } = require('../middleware/auth');
const { parseImageId } = require('../utils/admin');
const { parseRating } = require('../utils/designRating');
const { logEvent } = require('../utils/appEvents');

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
    delete payload.rating; // set only via PATCH /:id/rating
    const design = await Design.create(payload);
    logEvent(req, { userId: req.userId, type: 'design_saved', label: design.title, designId: design._id });
    res.status(201).json({ design });
  } catch (err) {
    next(err);
  }
});

router.delete('/:id', async (req, res, next) => {
  try {
    const design = await Design.findOneAndDelete({ _id: req.params.id, userId: req.userId });
    if (!design) return res.status(404).json({ error: 'Design not found' });
    const ids = [design.generatedImageUrl, design.roomPhotoUrl].map(parseImageId).filter(Boolean);
    if (ids.length) await Image.deleteMany({ _id: { $in: ids }, userId: req.userId });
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

router.patch('/:id/rating', async (req, res, next) => {
  try {
    const { rating, error } = parseRating(req.body);
    if (error) return res.status(400).json({ error });
    const design = await Design.findOne({ _id: req.params.id, userId: req.userId });
    if (!design) return res.status(404).json({ error: 'Design not found' });
    design.rating = rating;
    // Runs 13, 15 (AP): Love it also fills the History heart; Not quite leaves it.
    if (rating.value === 'up') design.isFavourite = true;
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

const PRODUCT_FIELDS = ['name', 'imageUrl', 'price', 'retailerLink', 'retailer'];
const productOf = (o) => Object.fromEntries(PRODUCT_FIELDS.map((k) => [k, o[k]]));

// Swaps a piece with one of its alternatives; the old piece takes the alternative's slot,
// so swapping the same slot again restores the original.
router.patch('/:id/furniture/:index/swap', async (req, res, next) => {
  try {
    if (!/^\d+$/.test(req.params.index)) return res.status(400).json({ error: 'Invalid furniture index' });
    const a =req.body.alternative;
    if (!Number.isInteger(a) || a < 0) return res.status(400).json({ error: 'Invalid alternative' });
    const design = await Design.findOne({ _id: req.params.id, userId: req.userId });
    if (!design) return res.status(404).json({ error: 'Design not found' });
    const index = Number(req.params.index);
    if (index >= design.furniture.length) return res.status(400).json({ error: 'Invalid furniture index' });
    const piece = design.furniture[index];
    if (a >= piece.alternatives.length) return res.status(400).json({ error: 'Invalid alternative' });
    const alternatives = piece.alternatives.map((alt) => productOf(alt));
    const chosen = alternatives[a];
    alternatives[a] = productOf(piece);
    design.furniture[index] = { ...chosen, bought: false, alternatives };
    await design.save();
    res.json({ design: design.toObject() });
  } catch (err) {
    next(err);
  }
});

// Saves the URL of a re-rendered room image.
router.patch('/:id/render', async (req, res, next) => {
  try {
    const url = req.body.generatedImageUrl;
    if (typeof url !== 'string' || !url.startsWith('https://') || url.length > 500) {
      return res.status(400).json({ error: 'generatedImageUrl must be an https URL of at most 500 characters' });
    }
    const design = await Design.findOne({ _id: req.params.id, userId: req.userId });
    if (!design) return res.status(404).json({ error: 'Design not found' });
    design.generatedImageUrl = url;
    await design.save();
    res.json({ design: design.toObject() });
  } catch (err) {
    next(err);
  }
});

module.exports = router;
