const test = require('node:test');
const assert = require('node:assert/strict');
const { RATING_REASONS, parseRating, summarizeRatings } = require('../utils/designRating');

test('parseRating drops reasons for up', () => {
  assert.deepEqual(parseRating({ value: 'up', reasons: ['other'] }).rating.reasons, []);
});

test('parseRating dedupes reasons and trims the comment', () => {
  const { rating } = parseRating({ value: 'down', reasons: ['wrong_style', 'wrong_style', 'other'], comment: '  big sofa  ' });
  assert.deepEqual(rating.reasons, ['wrong_style', 'other']);
  assert.equal(rating.comment, 'big sofa');
  assert.ok(rating.ratedAt instanceof Date);
});

test('parseRating rejects bad input', () => {
  for (const body of [
    {}, { value: 'meh' }, { value: 'down', reasons: ['nope'] }, { value: 'down', reasons: 'other' },
    { value: 'up', comment: 'x'.repeat(501) }, { value: 'up', comment: 5 },
  ]) assert.equal(typeof parseRating(body).error, 'string', JSON.stringify(body));
});

test('summarizeRatings', () => {
  const zero = Object.fromEntries(RATING_REASONS.map((r) => [r, 0]));
  assert.deepEqual(summarizeRatings([]), { up: 0, down: 0, reasons: zero, byStyle: [] });
  const s = summarizeRatings([
    { style: 'Japandi', rating: { value: 'up', reasons: [] } },
    { style: 'Japandi', rating: { value: 'down', reasons: ['wrong_style'] } },
    { style: 'Modern', rating: { value: 'up', reasons: [] } },
    { rating: { value: 'down', reasons: ['other', 'wrong_style'] } },
  ]);
  assert.equal(s.up, 2);
  assert.equal(s.down, 2);
  assert.equal(s.reasons.wrong_style, 2);
  assert.equal(s.reasons.other, 1);
  assert.deepEqual(s.byStyle, [
    { style: 'Japandi', up: 1, total: 2 }, { style: 'Modern', up: 1, total: 1 }, { style: 'Other', up: 0, total: 1 },
  ]);
});

test('summarizeRatings is prototype-safe', () => {
  const s = summarizeRatings([{ style: '__proto__', rating: { value: 'down', reasons: ['constructor', 'other'] } }]);
  assert.deepEqual(s.byStyle, [{ style: '__proto__', up: 0, total: 1 }]);
  assert.equal(s.reasons.other, 1);
  assert.equal(Object.keys(s.reasons).length, RATING_REASONS.length);
  assert.equal(({}).total, undefined);
  assert.equal(({}).up, undefined);
});
