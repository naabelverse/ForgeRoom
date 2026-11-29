// Pure helpers for the admin console (no Mongo), so they are unit-testable.

// Stored images are served at <api>/api/images/<id> (routes/images.js).
const IMAGE_URL = /\/api\/images\/([0-9a-f]{24})$/i;

// The Image id a design URL points at, or null for any other URL.
function parseImageId(url) {
  const m = typeof url === 'string' ? url.match(IMAGE_URL) : null;
  return m ? m[1] : null;
}

module.exports = { parseImageId };
