const mongoose = require('mongoose');

// One design generation (analysis + plan + furniture + render). Reserved when
// a ticket is issued, counted once the render succeeds, released on failure.
const generationSchema = new mongoose.Schema(
  {
    userId: { type: mongoose.Schema.Types.ObjectId, ref: 'User', index: true },
    status: { type: String, enum: ['reserved', 'counted', 'released'], default: 'reserved' },
    steps: {
      vlm: { type: Number, default: 0 },
      llm: { type: Number, default: 0 },
      ikea: { type: Number, default: 0 },
      image: { type: Number, default: 0 },
    },
    kind: { type: String, enum: ['design', 'rerender'], default: 'design' }, // rerender: unlocks one image call only
    vlmOk: { type: Boolean, default: false }, // the paid VLM step succeeded
    plan: { type: String, enum: ['free', 'pro', 'admin'], required: true },
  },
  { timestamps: true }
);

generationSchema.index({ userId: 1, createdAt: -1 });

module.exports = mongoose.model('Generation', generationSchema);
