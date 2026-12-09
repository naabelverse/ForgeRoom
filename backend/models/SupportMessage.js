const mongoose = require('mongoose');

// In-app "Send us a message" submissions (routes/support.js). Also emailed to
// support; `emailed` is false when that send failed, so the admin console is
// the only copy.
const supportMessageSchema = new mongoose.Schema(
  {
    userId: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true },
    topic: { type: String, enum: ['design', 'bug', 'idea', 'payment'], required: true },
    message: { type: String, required: true, maxlength: 2000 },
    emailed: { type: Boolean, default: false },
    // Set from the admin console ("Mark resolved").
    resolvedAt: { type: Date, default: null },
    // Replies sent from the admin console, each emailed to the user first.
    replies: [{
      _id: false,
      text: { type: String, required: true, maxlength: 4000 },
      adminId: { type: mongoose.Schema.Types.ObjectId, ref: 'User' },
      sentAt: { type: Date, default: Date.now },
    }],
  },
  { timestamps: true }
);

module.exports = mongoose.model('SupportMessage', supportMessageSchema);
