const mongoose = require('mongoose');

// Broadcast announcements that drive the app's "Recommendation Updates" and
// "App Updates" notification categories. The Flutter client polls these on
// launch/resume, dedupes by id, and surfaces new ones as OS + in-app
// notifications when the matching preference toggle is on.
const announcementSchema = new mongoose.Schema(
  {
    type: {
      type: String,
      enum: ['recommendation', 'app_update'],
      required: true,
    },
    title: { type: String, required: true },
    body: { type: String, required: true },
    // Soft on/off switch so an announcement can be retired without deleting it.
    active: { type: Boolean, default: true },
  },
  { timestamps: true }
);

announcementSchema.index({ active: 1, createdAt: -1 });

module.exports = mongoose.model('Announcement', announcementSchema);
