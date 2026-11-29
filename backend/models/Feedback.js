const mongoose = require('mongoose');

// In-app "Rate ForgeRoom" submissions (the app is a PWA, so there is no store
// rating). One row per submission; a user may rate again later.
const feedbackSchema = new mongoose.Schema(
  {
    userId: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true },
    rating: { type: Number, required: true, min: 1, max: 5 },
    comment: { type: String, default: '', maxlength: 1000 },
    // Set from the admin console ("Dismiss" / reviewed toggle).
    reviewedAt: { type: Date, default: null },
  },
  { timestamps: true }
);

module.exports = mongoose.model('Feedback', feedbackSchema);
