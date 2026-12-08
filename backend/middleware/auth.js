const jwt = require('jsonwebtoken');
const User = require('../models/User');
const { touchActive } = require('../utils/appEvents');

// Loads the user on every request (one indexed lookup) so a suspension or a
// deleted account takes effect immediately, not when the 14-day token expires.
async function authRequired(req, res, next) {
  const header = req.headers.authorization || '';
  const token = header.startsWith('Bearer ') ? header.slice(7) : null;
  if (!token) return res.status(401).json({ error: 'Missing bearer token' });

  let payload;
  try {
    payload = jwt.verify(token, process.env.JWT_SECRET);
  } catch (_e) {
    return res.status(401).json({ error: 'Invalid or expired token' });
  }
  try {
    const user = await User.findById(payload.sub);
    if (!user || (payload.v || 0) !== (user.tokenVersion || 0)) {
      return res.status(401).json({ error: 'Invalid or expired token' });
    }
    if (user.status === 'suspended') return res.status(403).json({ error: 'Account suspended' });
    req.userId = payload.sub;
    req.user = user;
    touchActive(req); // fire-and-forget
    next();
  } catch (err) {
    next(err);
  }
}

// Same checks as authRequired, but returns the user or null and never responds.
async function optionalUser(req) {
  const header = req.headers.authorization || '';
  if (!header.startsWith('Bearer ')) return null;
  try {
    const payload = jwt.verify(header.slice(7), process.env.JWT_SECRET);
    const user = await User.findById(payload.sub);
    if (!user || (payload.v || 0) !== (user.tokenVersion || 0) || user.status === 'suspended') return null;
    return user;
  } catch (_e) {
    return null;
  }
}

// authRequired, then the DB role. Role is never read from the token, so a
// demotion takes effect on the next request.
function adminRequired(req, res, next) {
  authRequired(req, res, (err) => {
    if (err) return next(err);
    if (req.user.role !== 'admin') return res.status(403).json({ error: 'Admin only' });
    next();
  });
}

// [version] is the user's tokenVersion; tokens signed before a password change
// stop working (see authRequired).
function signToken(userId, version = 0) {
  return jwt.sign({ sub: userId.toString(), v: version }, process.env.JWT_SECRET, { expiresIn: '14d' });
}

module.exports = { authRequired, adminRequired, optionalUser, signToken };
