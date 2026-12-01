const express = require('express');
const Image = require('../models/Image');
const { authRequired } = require('../middleware/auth');

const router = express.Router();

// SVG is excluded on purpose: it can carry script.
const RASTER_TYPES = ['image/png', 'image/jpeg', 'image/webp', 'image/gif'];

// Public read — generated room renders are served by id so the URL works on
// web and after relaunch. Cached aggressively since stored images are immutable.
router.get('/:id', async (req, res, next) => {
  try {
    const img = await Image.findById(req.params.id).lean();
    if (!img || !img.data) return res.status(404).json({ error: 'Image not found' });
    res.set('Content-Type', img.contentType || 'image/png');
    // Images are served from the API origin, so never let one run script
    // (covers any SVG/HTML stored before uploads were restricted).
    res.set('X-Content-Type-Options', 'nosniff');
    res.set('Content-Security-Policy', "default-src 'none'; sandbox");
    res.set('Cache-Control', 'public, max-age=31536000, immutable');
    res.send(img.data.buffer ? Buffer.from(img.data.buffer) : img.data);
  } catch (err) {
    next(err);
  }
});

// Authenticated upload of raw image bytes. Body is the binary image (see the
// express.raw mount in server.js). Returns the public URL for the stored image.
router.post('/', authRequired, async (req, res, next) => {
  try {
    if (!req.body || !req.body.length) {
      return res.status(400).json({ error: 'Empty image body' });
    }
    const contentType = (req.headers['content-type'] || 'image/png').split(';')[0].trim().toLowerCase();
    if (!RASTER_TYPES.includes(contentType)) {
      return res.status(415).json({ error: 'Only PNG, JPEG, WebP or GIF images are allowed' });
    }
    const img = await Image.create({
      userId: req.userId,
      data: req.body,
      contentType,
    });
    const base = `${req.protocol}://${req.get('host')}`;
    res.status(201).json({ id: img._id, url: `${base}/api/images/${img._id}` });
  } catch (err) {
    next(err);
  }
});

module.exports = router;
