// One-off: estimates ApiUsage history from existing designs, so the admin
// usage page and cost aren't empty for the months before logging existed.
// Each design gets one vlm + one llm row at its createdAt, plus an image row
// when its render is a stored Image. Rows are marked backfilled (no latency
// or tokens). IKEA history can't be estimated.
//
// Idempotent: designs that already have a row keyed by designId are skipped,
// and so are designs made after live logging began.
//
// Usage (from the backend/ directory):
//   node scripts/backfillUsage.js
require('dotenv').config();
const dns = require('dns');
const mongoose = require('mongoose');
const Design = require('../models/Design');
const Image = require('../models/Image');
const ApiUsage = require('../models/ApiUsage');
const { parseImageId, backfillRows } = require('../utils/admin');

dns.setServers(['8.8.8.8']);

async function run() {
  if (!process.env.MONGODB_URI) {
    console.error('MONGODB_URI is not set. Aborting.');
    process.exit(1);
  }
  await mongoose.connect(process.env.MONGODB_URI);

  const done = await ApiUsage.distinct('designId', { designId: { $ne: null } });
  const designs = await Design.find({ _id: { $nin: done } })
    .select('userId createdAt generatedImageUrl')
    .lean();

  const imageIds = designs.map((d) => parseImageId(d.generatedImageUrl)).filter(Boolean);
  const stored = new Set(
    (await Image.find({ _id: { $in: imageIds } }).select('_id').lean()).map((i) => String(i._id))
  );

  // Designs made after live logging began already have live rows (which
  // carry no designId), so only designs older than the first live row count.
  const firstLive = await ApiUsage.findOne({ backfilled: { $ne: true } }).sort({ createdAt: 1 }).select('createdAt').lean();
  const rows = backfillRows(designs, stored, firstLive?.createdAt ?? null);
  const counts = { vlm: 0, llm: 0, image: 0 };
  for (const r of rows) counts[r.kind]++;
  // timestamps: false keeps each row at its design's createdAt.
  if (rows.length) await ApiUsage.insertMany(rows, { timestamps: false });
  await mongoose.disconnect();
  console.log(`[backfill] designs=${designs.length} inserted vlm=${counts.vlm} llm=${counts.llm} image=${counts.image}`);
}

run().catch((err) => {
  console.error(err);
  process.exit(1);
});
