const AppEvent = require('../models/AppEvent');
const User = require('../models/User');

const CLIENT_TYPES = ['pdf_download', 'share_image', 'share_pdf', 'share_text', 'ikea_tap', 'paywall_open', 'app_error',
  'shopping_list_open', 'explore_style_open', 'notifications_open'];
const SERVER_TYPES = ['active', 'design_saved', 'login_failed', 'password_reset_request', 'account_deleted'];
const PLATFORMS = ['web', 'android', 'ios'];

function clientInfo(req) {
  const h = (req && req.headers) || {};
  const p = String(h['x-app-platform'] || '');
  const v = String(h['x-app-version'] || '');
  return {
    platform: PLATFORMS.includes(p) ? p : 'unknown',
    appVersion: /^[\w.+-]{1,20}$/.test(v) ? v : '',
  };
}

// 'Aisyah@Gmail.com' -> 'a***@gmail.com'; anything else -> '***'.
function maskEmail(email) {
  if (typeof email !== 'string') return '***';
  const at = email.lastIndexOf('@');
  if (at < 1 || at === email.length - 1) return '***';
  return `${email[0]}***@${email.slice(at + 1)}`.toLowerCase();
}

// Calendar day in Malaysian time (UTC+8), as YYYY-MM-DD.
const myDay = (date) => new Date(date.getTime() + 8 * 3600e3).toISOString().slice(0, 10);

// Fire-and-forget: never throws, never blocks the request.
function logEvent(req, { userId, type, label, designId, meta } = {}) {
  try {
    const doc = { userId, type, label: typeof label === 'string' ? label.slice(0, 200) : label, designId, meta, ...clientInfo(req) };
    for (const k of Object.keys(doc)) if (doc[k] === undefined) delete doc[k];
    Promise.resolve(AppEvent.create(doc)).catch((e) => console.error('[appEvents] create failed:', e.message));
  } catch (e) {
    console.error('[appEvents] create failed:', e.message);
  }
}

// Stamps lastActive (throttled to 5 min) and one 'active' event per Malaysian day.
// Only app requests carry X-App-Platform. Never rejects.
async function touchActive(req, now = new Date()) {
  try {
    if (!req.headers['x-app-platform'] || !req.user) return;
    const last = req.user.lastActiveAt;
    if (last && now - last < 5 * 60 * 1000) return;
    const { platform, appVersion } = clientInfo(req);
    await User.updateOne({ _id: req.user._id }, { $set: { lastActiveAt: now, lastPlatform: platform, lastAppVersion: appVersion } });
    if (!last || myDay(last) !== myDay(now)) {
      await AppEvent.create({ userId: req.user._id, type: 'active', platform, appVersion });
    }
  } catch (err) {
    console.error('[appEvents] touchActive', err.message);
  }
}

module.exports = { CLIENT_TYPES, SERVER_TYPES, clientInfo, maskEmail, myDay, logEvent, touchActive };
