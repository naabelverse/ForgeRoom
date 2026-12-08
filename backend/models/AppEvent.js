const mongoose = require('mongoose');

// One row per app activity (share, PDF, paywall, error...) for the admin console.
// Deleted automatically after 90 days.
const appEventSchema = new mongoose.Schema(
  {
    userId: { type: mongoose.Schema.Types.ObjectId, ref: 'User', default: null },
    type: {
      type: String,
      required: true,
      enum: [
        // sent by the app
        'pdf_download', 'share_image', 'share_pdf', 'share_text', 'ikea_tap', 'paywall_open', 'app_error',
        'shopping_list_open', 'explore_style_open', 'notifications_open',
        // recorded by the server only
        'active', 'design_saved', 'login_failed', 'password_reset_request', 'account_deleted',
      ],
    },
    label: { type: String, default: '', maxlength: 200 },
    designId: { type: mongoose.Schema.Types.ObjectId, ref: 'Design', default: null },
    meta: { type: mongoose.Schema.Types.Mixed, default: null },
    platform: { type: String, enum: ['web', 'android', 'ios', 'unknown'], default: 'unknown' },
    appVersion: { type: String, default: '', maxlength: 20 },
  },
  { timestamps: { createdAt: true, updatedAt: false } }
);

appEventSchema.index({ createdAt: -1 }, { expireAfterSeconds: 90 * 24 * 3600 });
appEventSchema.index({ userId: 1, createdAt: -1 });
appEventSchema.index({ type: 1, createdAt: -1 });

module.exports = mongoose.model('AppEvent', appEventSchema);
