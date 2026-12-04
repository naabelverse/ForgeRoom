// In-memory stand-in for the Generation model (no Mongo). Supports only the
// filter shapes the AI routes use: _id, userId, status, steps.* {$lt},
// createdAt {$gt}, kind {$ne}, $or, plus plain-equality fields. Not a test file (no .test.js).
const get = (row, path) => path.split('.').reduce((o, k) => o?.[k], row);

function matches(row, filter) {
  return Object.entries(filter).every(([k, want]) => {
    if (k === '$or') return want.some((f) => matches(row, f));
    const have = get(row, k);
    if (want && typeof want === 'object' && !(want instanceof Date)) {
      if ('$lt' in want && !(have < want.$lt)) return false;
      if ('$gt' in want && !(have > want.$gt)) return false;
      if ('$ne' in want && String(have) === String(want.$ne)) return false;
      return true;
    }
    return String(have) === String(want);
  });
}

function installGenerationStub(Generation) {
  const rows = new Map();
  let n = 0;
  const find = (filter) => [...rows.values()].find((r) => matches(r, filter)) || null;

  Generation.findOneAndUpdate = async (filter, update) => {
    const row = find(filter);
    if (!row) return null;
    for (const [k, v] of Object.entries(update.$inc || {})) {
      const [, step] = k.split('.');
      row.steps[step] += v;
    }
    return row;
  };
  Generation.updateOne = async (filter, update) => {
    const row = find(filter);
    if (row) Object.assign(row, update.$set || update);
    return { matchedCount: row ? 1 : 0 };
  };

  return {
    rows,
    // Adds a reserved ticket; returns its 24-hex id.
    add(fields = {}) {
      const _id = (++n).toString(16).padStart(24, 'a');
      rows.set(_id, {
        _id, userId: '64b000000000000000000001', status: 'reserved', createdAt: new Date(),
        steps: { vlm: 0, llm: 0, ikea: 0, image: 0 }, vlmOk: false, ...fields,
      });
      return _id;
    },
  };
}

module.exports = { installGenerationStub };
