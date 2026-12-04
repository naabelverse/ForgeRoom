const mongoose = require('mongoose');

// Lightweight self-hosted image store: generated room renders are persisted as
// binary in Mongo and served back over a public URL. This is the project's
// "cloud storage equivalent" — no external bucket/credentials required.
const imageSchema = new mongoose.Schema(
  {
    userId: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, index: true },
    data: { type: Buffer, required: true },
    contentType: { type: String, default: 'image/png' },
    // Private images (room photos) are served only to their owner via /:id/own.
    private: { type: Boolean, default: false },
  },
  { timestamps: true }
);

module.exports = mongoose.model('Image', imageSchema);
