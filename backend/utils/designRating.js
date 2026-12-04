const RATING_REASONS = ['render_mismatch', 'furniture_fit', 'wrong_style', 'over_budget', 'other'];

// Validates a PATCH body into a rating; reasons are kept only for a thumbs-down.
function parseRating(body) {
  const { value, reasons = [], comment = '' } = body || {};
  if (value !== 'up' && value !== 'down') return { error: 'value must be up or down' };
  if (!Array.isArray(reasons) || !reasons.every((r) => RATING_REASONS.includes(r))) {
    return { error: 'Invalid reasons' };
  }
  if (typeof comment !== 'string' || comment.trim().length > 500) return { error: 'Invalid comment' };
  return {
    rating: {
      value,
      reasons: value === 'down' ? [...new Set(reasons)] : [],
      comment: comment.trim(),
      ratedAt: new Date(),
    },
  };
}

function summarizeRatings(designs) {
  const out = { up: 0, down: 0, reasons: Object.fromEntries(RATING_REASONS.map((r) => [r, 0])) };
  const styles = Object.create(null);
  for (const { style, rating } of designs) {
    const s = (styles[style || 'Other'] ||= { up: 0, total: 0 });
    s.total++;
    if (rating.value === 'up') { out.up++; s.up++; } else out.down++;
    for (const r of rating.reasons || []) if (Object.hasOwn(out.reasons, r)) out.reasons[r]++;
  }
  const byStyle = Object.entries(styles)
    .map(([style, s]) => ({ style, ...s }))
    .sort((a, b) => b.total - a.total || a.style.localeCompare(b.style));
  return { ...out, byStyle };
}

module.exports = { RATING_REASONS, parseRating, summarizeRatings };
