// Pure helpers for the admin console (no Mongo), so they are unit-testable.

// Stored images are served at <api>/api/images/<id> (routes/images.js).
const IMAGE_URL = /\/api\/images\/([0-9a-f]{24})$/i;

// The Image id a design URL points at, or null for any other URL.
function parseImageId(url) {
  const m = typeof url === 'string' ? url.match(IMAGE_URL) : null;
  return m ? m[1] : null;
}

// ?page=&limit= -> { page, limit, skip }; page >= 1, limit 1–100 (default 20).
function pageParams(query) {
  const page = Math.max(1, parseInt(query.page, 10) || 1);
  const limit = Math.min(100, Math.max(1, parseInt(query.limit, 10) || 20));
  return { page, limit, skip: (page - 1) * limit };
}

const isObjectId = (id) => /^[0-9a-f]{24}$/i.test(String(id));

// A user-typed search term as a safe, case-insensitive regex.
const searchRegex = (q) => new RegExp(String(q).trim().replace(/[.*+?^${}()|[\]\\]/g, '\\$&'), 'i');

module.exports = { parseImageId, pageParams, isObjectId, searchRegex };
