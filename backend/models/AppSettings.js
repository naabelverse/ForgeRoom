const mongoose = require('mongoose');

// One document (_id 'app'): switches the admin console's Settings page edits.
// Quotas and price stay in utils/billing.js because the Terms promise them.
const DEFAULTS = { aiPaused: false, pauseMessage: '', imageQuality: 'low', alertsOn: true, alertState: {}, lastAlert: null, hiddenStyles: [] };
const IMAGE_QUALITIES = ['low', 'medium'];

const appSettingsSchema = new mongoose.Schema(
  {
    _id: { type: String, default: 'app' },
    aiPaused: { type: Boolean, default: false },
    pauseMessage: { type: String, default: '', maxlength: 200 },
    imageQuality: { type: String, enum: IMAGE_QUALITIES, default: 'low' },
    // Alert emails (utils/alerts.js): on/off, the level last emailed per alert
    // key ({ renders: 'critical' }), and the newest email sent.
    alertsOn: { type: Boolean, default: true },
    alertState: { type: Object, default: {} },
    lastAlert: { title: String, at: Date },
    // Style names hidden from the app's pickers (data/styles.json lists them all).
    hiddenStyles: { type: [String], default: [] },
  },
  { timestamps: true }
);

// The settings, with defaults for a missing document. A failed read gives the
// defaults (AI on, low quality), so a database hiccup never blocks designs.
appSettingsSchema.statics.current = async function () {
  const doc = await this.findById('app').lean().catch(() => null);
  return { ...DEFAULTS, ...doc };
};

const AppSettings = mongoose.model('AppSettings', appSettingsSchema);
module.exports = AppSettings;
module.exports.DEFAULTS = DEFAULTS;
module.exports.IMAGE_QUALITIES = IMAGE_QUALITIES;
