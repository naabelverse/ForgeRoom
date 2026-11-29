const jwt = require('jsonwebtoken');
const User = require('../models/User');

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
    if (!user) return res.status(401).json({ error: 'Invalid or expired token' });
    if (user.status === 'suspended') return res.status(403).json({ error: 'Account suspended' });
    req.userId = payload.sub;
    req.user = user;
    next();
  } catch (err) {
    next(err);
  }
}

function signToken(userId) {
  return jwt.sign({ sub: userId.toString() }, process.env.JWT_SECRET, { expiresIn: '14d' });
}

module.exports = { authRequired, signToken };
