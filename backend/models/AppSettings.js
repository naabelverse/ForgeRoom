const mongoose = require('mongoose');

// One document (_id 'app'): switches the admin console's Settings page edits.
// Quotas and price stay in utils/billing.js because the Terms promise them.
const DEFAULTS = { aiPaused: false, pauseMessage: '', imageQuality: 'low', alertsOn: true, aiBudget: null, alertState: {}, lastAlert: null, hiddenStyles: [], payTesters: [] };
const IMAGE_QUALITIES = ['low', 'medium'];

const appSettingsSchema = new mongoose.Schema(
  {
    _id: { type: String, default: 'app' },
    aiPaused: { type: Boolean, default: false },
    pauseMessage: { type: String, default: '', maxlength: 200 },
    imageQuality: { type: String, enum: IMAGE_QUALITIES, default: 'low' },
    // Monthly AI spend cap in USD (estimated); null = no cap. New designs stop once reached.
    aiBudget: { type: Number, default: null, min: 0.01, max: 1000 },
    // Alert emails (utils/alerts.js): on/off, the level last emailed per alert
    // key ({ renders: 'critical' }), and the newest email sent.
    alertsOn: { type: Boolean, default: true },
    alertState: { type: Object, default: {} },
    lastAlert: { title: String, at: Date },
    // Style names hidden from the app's pickers (data/styles.json lists them all).
    hiddenStyles: { type: [String], default: [] },
    // Lowercased emails that may buy a pass while Bayarcash is in sandbox
    // (added to BAYARCASH_TEST_EMAILS), so PSM assessors can try a payment.
    payTesters: { type: [String], default: [] },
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
