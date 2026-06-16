// Seeds a few demo announcements so the "Recommendation Updates" and
// "App Updates" notification categories have real data to deliver.
//
// Idempotent: upserts by `title`, so re-running won't create duplicates.
//
// Usage (from the backend/ directory):
//   node scripts/seedAnnouncements.js
//   npm run seed:announcements
require('dotenv').config();
const mongoose = require('mongoose');
const Announcement = require('../models/Announcement');

const SEED = [
  {
    type: 'app_update',
    title: 'ForgeRoom 1.1 is here',
    body: 'Faster room renders and a refreshed report layout. Update to try it.',
  },
  {
    type: 'recommendation',
    title: 'New Scandinavian picks added',
    body: 'Fresh furniture matches for light, minimalist living rooms are now available.',
  },
  {
    type: 'recommendation',
    title: 'Trending: warm Japandi accents',
    body: 'Hand-picked decoration ideas to layer warmth into a Japandi space.',
  },
];

async function run() {
  const uri = process.env.MONGODB_URI;
  if (!uri) {
    console.error('MONGODB_URI is not set. Aborting.');
    process.exit(1);
  }

  await mongoose.connect(uri);
  console.log('[seed] connected');

  for (const a of SEED) {
    await Announcement.updateOne(
      { title: a.title },
      { $set: { type: a.type, body: a.body, active: true } },
      { upsert: true }
    );
    console.log(`[seed] upserted: ${a.title}`);
  }

  await mongoose.disconnect();
  console.log(`[seed] done (${SEED.length} announcements)`);
}

run().catch((err) => {
  console.error('[seed] failed:', err.message);
  process.exit(1);
});
