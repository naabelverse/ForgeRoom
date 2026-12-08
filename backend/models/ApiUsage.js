const mongoose = require('mongoose');
const { monthRange } = require('../utils/admin'); // pure helpers, no require cycle

// One row per paid upstream call made through /api/ai (or a cached IKEA hit),
// for the admin API usage page and the cost estimate.
const apiUsageSchema = new mongoose.Schema(
  {
    kind: { type: String, enum: ['vlm', 'llm', 'image', 'ikea'], required: true },
    userId: { type: mongoose.Schema.Types.ObjectId, ref: 'User' },
    ok: { type: Boolean, required: true }, // upstream answered 2xx
    status: Number, // HTTP status sent back to the client
    ms: Number, // upstream latency
    cached: { type: Boolean, default: false }, // IKEA cache hit: no quota used
    inputTokens: Number,
    outputTokens: Number,
    errorCode: String, // 'openai_credits' when OpenAI refused for lack of credits
    backfilled: { type: Boolean, default: false }, // estimated from an old Design
    designId: { type: mongoose.Schema.Types.ObjectId, index: { sparse: true } },
  },
  { timestamps: true }
);

apiUsageSchema.index({ createdAt: -1 });

// Calls per kind in a KL month ('YYYY-MM'): ok, non-cached. Drives the cost estimate.
apiUsageSchema.statics.monthCalls = async function (month) {
  const { start, end } = monthRange(month);
  const rows = await this.aggregate([
    { $match: { createdAt: { $gte: start, $lt: end }, ok: true, cached: { $ne: true } } },
    { $group: { _id: '$kind', n: { $sum: 1 } } },
  ]);
  const by = { vlm: 0, llm: 0, image: 0, ikea: 0 };
  for (const r of rows) by[r._id] = r.n;
  return by;
};

module.exports = mongoose.model('ApiUsage', apiUsageSchema);
