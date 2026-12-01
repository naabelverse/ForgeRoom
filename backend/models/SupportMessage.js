const mongoose = require('mongoose');

// In-app "Send us a message" submissions (routes/support.js). Also emailed to
// support; `emailed` is false when that send failed, so the admin console is
// the only copy.
const supportMessageSchema = new mongoose.Schema(
  {
    userId: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true },
    topic: { type: String, enum: ['design', 'bug', 'idea'], required: true },
    message: { type: String, required: true, maxlength: 2000 },
    emailed: { type: Boolean, default: false },
    // Set from the admin console ("Mark resolved").
    resolvedAt: { type: Date, default: null },
  },
  { timestamps: true }
);

module.exports = mongoose.model('SupportMessage', supportMessageSchema);
