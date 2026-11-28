const mongoose = require('mongoose');

// IKEA search results per keyword, so the 250 req/month RapidAPI quota
// survives redeploys. Mongo's TTL index drops rows 24h after cachedAt.
const ikeaCacheSchema = new mongoose.Schema({
  keyword: { type: String, required: true, unique: true },
  products: [{ _id: false, name: String, image: String, price: String, url: String }],
  cachedAt: { type: Date, default: Date.now, index: { expires: '24h' } },
});

module.exports = mongoose.model('IkeaCache', ikeaCacheSchema);
