// Pure billing helpers (no Mongo), so they are unit-testable.
const { monthRange, klMonth } = require('./admin');

const FREE_QUOTA = 2;
const PRO_QUOTA = 25;
const PRICE = '9.90';
const PASS_MS = 30 * 86400000;
const TICKET_MS = 15 * 60000;
const STEP_LIMITS = { vlm: 1, llm: 1, ikea: 4, image: 1 };

// The KL calendar month containing `now`: the free quota window.
const freeWindow = (now) => monthRange(klMonth(now));

// Generations that count against a quota: finished ones, ones still within the
// ticket lifetime, and ones whose (paid) VLM step already succeeded.
function usageFilter(userId, plan, { start, end }, now) {
  return {
    userId,
    plan,
    createdAt: { $gte: start, $lt: end },
    $or: [
      { status: 'counted' },
      { status: 'reserved', createdAt: { $gte: new Date(now.getTime() - TICKET_MS) } },
      { status: 'reserved', vlmOk: true },
    ],
  };
}

// "9.90" / "9.9" / 9.9 -> 990; anything else -> null.
function toCents(amount) {
  const s = String(amount).trim();
  return /^\d+(\.\d{1,2})?$/.test(s) ? Math.round(Number(s) * 100) : null;
}

module.exports = { FREE_QUOTA, PRO_QUOTA, PRICE, PASS_MS, TICKET_MS, STEP_LIMITS, freeWindow, usageFilter, toCents };
