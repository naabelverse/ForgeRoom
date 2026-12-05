const express = require('express');
const Image = require('../models/Image');
const { authRequired } = require('../middleware/auth');

const router = express.Router();

// SVG is excluded on purpose: it can carry script.
const RASTER_TYPES = ['image/png', 'image/jpeg', 'image/webp', 'image/gif'];

// Send a stored image with the headers shared by the public and owner routes.
function sendImage(res, img, cacheControl) {
  res.set('Content-Type', img.contentType || 'image/png');
  // Images are served from the API origin, so never let one run script
  // (covers any SVG/HTML stored before uploads were restricted).
  res.set('X-Content-Type-Options', 'nosniff');
  res.set('Content-Security-Policy', "default-src 'none'; sandbox");
  res.set('Cache-Control', cacheControl);
  res.send(img.data.buffer ? Buffer.from(img.data.buffer) : img.data);
}

// Public read — generated room renders are served by id so the URL works on
// web and after relaunch. Cached aggressively since stored images are immutable.
// Private images (room photos) are never served here.
router.get('/:id', async (req, res, next) => {
  try {
    const img = await Image.findById(req.params.id).lean();
    if (!img || !img.data || img.private) return res.status(404).json({ error: 'Image not found' });
    sendImage(res, img, 'public, max-age=31536000, immutable');
  } catch (err) {
    next(err);
  }
});

// Owner-only read, for private images (and the owner's public ones).
router.get('/:id/own', authRequired, async (req, res, next) => {
  try {
    const img = await Image.findById(req.params.id).lean();
    if (!img || !img.data || String(img.userId) !== String(req.userId)) {
      return res.status(404).json({ error: 'Image not found' });
    }
    sendImage(res, img, 'private, max-age=86400');
  } catch (err) {
    next(err);
  }
});

// Owner-only delete, so the app can drop a room photo whose design never saved.
router.delete('/:id', authRequired, async (req, res, next) => {
  try {
    const { deletedCount } = await Image.deleteOne({ _id: req.params.id, userId: req.userId });
    if (!deletedCount) return res.status(404).json({ error: 'Image not found' });
    res.json({ ok: true });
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
      private: req.query.private === '1',
    });
    const base = `${req.protocol}://${req.get('host')}`;
    res.status(201).json({ id: img._id, url: `${base}/api/images/${img._id}` });
  } catch (err) {
    next(err);
  }
});

module.exports = router;
