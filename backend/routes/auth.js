const express = require('express');
const rateLimit = require('express-rate-limit');
const { OAuth2Client } = require('google-auth-library');
const User = require('../models/User');
const Otp = require('../models/Otp');
const { authRequired, signToken } = require('../middleware/auth');
const { sendOtpEmail } = require('../utils/mailer');
const { logEvent, maskEmail } = require('../utils/appEvents');
const { deleteAccount } = require('../utils/deleteAccount');

const router = express.Router();

const googleClient = process.env.GOOGLE_CLIENT_ID
  ? new OAuth2Client(process.env.GOOGLE_CLIENT_ID)
  : null;

const OTP_TTL_MS = 5 * 60 * 1000;
const MAX_OTP_ATTEMPTS = 5;

function generateOtpCode() {
  return String(Math.floor(100000 + Math.random() * 900000));
}

// Routes that check a password: 10 failed tries per IP per 15 minutes each.
// Successful requests don't count, so normal use never hits it.
function passwordLimiter() {
  return rateLimit({
    windowMs: 15 * 60 * 1000,
    max: 10,
    skipSuccessfulRequests: true,
    standardHeaders: true,
    legacyHeaders: false,
    message: { error: 'Too many attempts. Try again in 15 minutes.' },
  });
}

router.post('/register', async (req, res, next) => {
  try {
    const { name, email, password } = req.body || {};
    if (!name || !email || !password) {
      return res.status(400).json({ error: 'name, email, password are required' });
    }
    if (password.length < 8) {
      return res.status(400).json({ error: 'Password must be at least 8 characters' });
    }

    const existing = await User.findOne({ email: email.toLowerCase().trim() });
    if (existing) return res.status(409).json({ error: 'Email already registered' });

    const passwordHash = await User.hashPassword(password);
    const user = await User.create({ name: name.trim(), email, passwordHash });
    const token = signToken(user._id, user.tokenVersion);
    res.status(201).json({ token, user });
  } catch (err) {
    next(err);
  }
});

router.post('/login', passwordLimiter(), async (req, res, next) => {
  try {
    const { email, password } = req.body || {};
    if (!email || !password) {
      return res.status(400).json({ error: 'email and password are required' });
    }
    const normalized = email.toLowerCase().trim();
    const user = await User.findOne({ email: normalized });
    const ok = user && await user.verifyPassword(password);
    if (!ok) {
      logEvent(req, { userId: user?._id ?? null, type: 'login_failed', label: maskEmail(normalized) });
      return res.status(401).json({ error: 'Invalid credentials' });
    }
    if (user.status === 'suspended') return res.status(403).json({ error: 'Account suspended' });

    const token = signToken(user._id, user.tokenVersion);
    res.json({ token, user });
  } catch (err) {
    next(err);
  }
});

router.post('/forgot-password/request-otp', async (req, res, next) => {
  try {
    const { email } = req.body || {};
    if (!email) return res.status(400).json({ error: 'email is required' });
    const normalized = email.toLowerCase().trim();

    const user = await User.findOne({ email: normalized });
    if (!user) {
      return res.status(404).json({ error: 'No account found for that email' });
    }

    await Otp.deleteMany({ email: normalized });

    const code = generateOtpCode();
    const codeHash = await Otp.hashCode(code);
    await Otp.create({
      email: normalized,
      codeHash,
      expiresAt: new Date(Date.now() + OTP_TTL_MS),
    });

    try {
      await sendOtpEmail(normalized, code);
    } catch (mailErr) {
      console.error('[mailer] failed to send OTP:', mailErr.message);
      await Otp.deleteMany({ email: normalized });
      return res.status(500).json({
        error:
          'Could not send the verification email. Please make sure email is configured and try again.',
      });
    }

    logEvent(req, { userId: user._id, type: 'password_reset_request', label: maskEmail(normalized) });
    res.json({ ok: true, expiresInSeconds: OTP_TTL_MS / 1000 });
  } catch (err) {
    next(err);
  }
});

router.post('/forgot-password/verify-otp', async (req, res, next) => {
  try {
    const { email, code } = req.body || {};
    if (!email || !code) {
      return res.status(400).json({ error: 'email and code are required' });
    }
    const normalized = email.toLowerCase().trim();

    const otp = await Otp.findOne({ email: normalized }).sort({ createdAt: -1 });
    if (!otp) {
      return res.status(400).json({ error: 'No active code. Request a new one.' });
    }
    if (otp.expiresAt.getTime() < Date.now()) {
      await Otp.deleteMany({ email: normalized });
      return res.status(400).json({ error: 'Code expired. Request a new one.' });
    }
    if (otp.attempts >= MAX_OTP_ATTEMPTS) {
      await Otp.deleteMany({ email: normalized });
      return res.status(400).json({ error: 'Too many attempts. Request a new code.' });
    }

    const ok = await otp.verifyCode(String(code).trim());
    if (!ok) {
      otp.attempts += 1;
      await otp.save();
      return res.status(400).json({ error: 'Incorrect code. Try again.' });
    }

    otp.verified = true;
    await otp.save();
    res.json({ ok: true });
  } catch (err) {
    next(err);
  }
});

router.post('/reset-password', async (req, res, next) => {
  try {
    const { email, code, password } = req.body || {};
    if (!email || !code || !password) {
      return res.status(400).json({ error: 'email, code, and password are required' });
    }
    if (password.length < 8) {
      return res.status(400).json({ error: 'Password must be at least 8 characters' });
    }
    const normalized = email.toLowerCase().trim();

    const otp = await Otp.findOne({ email: normalized }).sort({ createdAt: -1 });
    if (!otp || !otp.verified) {
      return res.status(400).json({ error: 'Please verify the code first.' });
    }
    if (otp.expiresAt.getTime() < Date.now()) {
      await Otp.deleteMany({ email: normalized });
      return res.status(400).json({ error: 'Code expired. Request a new one.' });
    }
    const matches = await otp.verifyCode(String(code).trim());
    if (!matches) {
      return res.status(400).json({ error: 'Code does not match. Verify again.' });
    }

    const user = await User.findOne({ email: normalized });
    if (!user) return res.status(404).json({ error: 'No account found for that email' });

    user.passwordHash = await User.hashPassword(password);
    user.tokenVersion = (user.tokenVersion || 0) + 1; // sign out every device
    await user.save();
    await Otp.deleteMany({ email: normalized });
    res.json({ ok: true });
  } catch (err) {
    next(err);
  }
});

router.post('/google', async (req, res, next) => {
  try {
    if (!googleClient) {
      return res.status(500).json({ error: 'Google sign-in not configured on server' });
    }
    const { idToken, accessToken } = req.body || {};
    if (!idToken && !accessToken) {
      return res.status(400).json({ error: 'idToken or accessToken is required' });
    }

    let payload = null;

    if (idToken) {
      try {
        const ticket = await googleClient.verifyIdToken({
          idToken,
          audience: process.env.GOOGLE_CLIENT_ID,
        });
        payload = ticket.getPayload();
      } catch (_) {
        return res.status(401).json({ error: 'Invalid Google ID token' });
      }
    } else {
      // Access-token path (Flutter web returns only access_token from the implicit flow).
      // Verify by fetching userinfo from Google with the bearer token.
      let resp;
      try {
        resp = await fetch('https://www.googleapis.com/oauth2/v3/userinfo', {
          headers: { Authorization: `Bearer ${accessToken}` },
        });
      } catch (_) {
        return res.status(401).json({ error: 'Could not verify Google access token' });
      }
      if (!resp.ok) {
        return res.status(401).json({ error: 'Invalid Google access token' });
      }
      payload = await resp.json();
    }

    if (!payload || !payload.email) {
      return res.status(401).json({ error: 'Google account email missing' });
    }
    // The userinfo endpoint returns `email_verified` as boolean or "true" string; treat truthy as verified.
    const emailVerified =
      payload.email_verified === true || payload.email_verified === 'true';
    if (!emailVerified) {
      return res.status(401).json({ error: 'Google account email not verified' });
    }

    const email = String(payload.email).toLowerCase().trim();
    const googleId = payload.sub;
    const name = payload.name || email.split('@')[0];
    const avatarUrl = payload.picture || null;

    let user = await User.findOne({ $or: [{ googleId }, { email }] });
    if (!user) {
      user = await User.create({ name, email, googleId, avatarUrl });
    } else if (!user.googleId) {
      user.googleId = googleId;
      if (!user.avatarUrl && avatarUrl) user.avatarUrl = avatarUrl;
      await user.save();
    }
    if (user.status === 'suspended') return res.status(403).json({ error: 'Account suspended' });

    const token = signToken(user._id, user.tokenVersion);
    res.json({ token, user });
  } catch (err) {
    next(err);
  }
});

router.get('/me', authRequired, async (req, res, next) => {
  try {
    const user = await User.findById(req.userId);
    if (!user) return res.status(404).json({ error: 'User not found' });
    res.json({ user });
  } catch (err) {
    next(err);
  }
});

// Photo URLs are rendered by the app, so only plain http(s) links are stored
// (uploads from /api/images and Google profile pictures).
function isHttpUrl(s) {
  if (s.length > 2048) return false;
  try {
    return ['http:', 'https:'].includes(new URL(s).protocol);
  } catch {
    return false;
  }
}

router.patch('/me', authRequired, async (req, res, next) => {
  try {
    const { name } = req.body || {};
    if (typeof name !== 'string' || !name.trim()) {
      return res.status(400).json({ error: 'name is required' });
    }
    const trimmed = name.trim();
    if (trimmed.length > 80) {
      return res.status(400).json({ error: 'Name must be 80 characters or fewer' });
    }

    const user = await User.findById(req.userId);
    if (!user) return res.status(404).json({ error: 'User not found' });

    user.name = trimmed;

    const { avatarUrl } = req.body || {};
    if (avatarUrl !== undefined) {
      if (avatarUrl !== null && typeof avatarUrl !== 'string') {
        return res.status(400).json({ error: 'avatarUrl must be a string' });
      }
      const url = avatarUrl ? avatarUrl.trim() : null;
      if (url && !isHttpUrl(url)) {
        return res.status(400).json({ error: 'avatarUrl must be an http(s) URL' });
      }
      user.avatarUrl = url;
    }

    await user.save();
    res.json({ user });
  } catch (err) {
    next(err);
  }
});

// DELETE /me { password? } — the signed-in user deletes their own account and
// all its data. Password accounts must re-enter the password, so a stolen
// session token alone can't wipe the account. Admins are refused here so the
// admin console can't be locked out by accident.
router.delete('/me', passwordLimiter(), authRequired, async (req, res, next) => {
  try {
    const user = await User.findById(req.userId);
    if (!user) return res.status(404).json({ error: 'User not found' });
    if (user.role === 'admin') {
      return res.status(403).json({ error: 'Admin accounts cannot be deleted from the app.' });
    }
    if (user.passwordHash) {
      const { password } = req.body || {};
      if (typeof password !== 'string' || !password) {
        return res.status(400).json({ error: 'Enter your password to confirm.' });
      }
      if (!(await user.verifyPassword(password))) {
        return res.status(401).json({ error: 'Password is incorrect.' });
      }
    }
    await deleteAccount(user);
    res.json({ ok: true });
  } catch (err) {
    next(err);
  }
});

router.post('/change-password', passwordLimiter(), authRequired, async (req, res, next) => {
  try {
    const { currentPassword, newPassword } = req.body || {};
    if (
      typeof currentPassword !== 'string' ||
      typeof newPassword !== 'string' ||
      !currentPassword ||
      !newPassword
    ) {
      return res
        .status(400)
        .json({ error: 'currentPassword and newPassword are required' });
    }
    if (newPassword.length < 8) {
      return res
        .status(400)
        .json({ error: 'Password must be at least 8 characters' });
    }

    const user = await User.findById(req.userId);
    if (!user) return res.status(404).json({ error: 'User not found' });

    if (!user.passwordHash) {
      return res.status(400).json({
        error: 'This account signs in with Google and has no password to change.',
      });
    }

    const ok = await user.verifyPassword(currentPassword);
    if (!ok) {
      return res.status(401).json({ error: 'Current password is incorrect.' });
    }

    if (newPassword === currentPassword) {
      return res.status(400).json({
        error: 'New password must be different from your current one.',
      });
    }

    user.passwordHash = await User.hashPassword(newPassword);
    user.tokenVersion = (user.tokenVersion || 0) + 1; // sign out other devices
    await user.save();
    // This device stays signed in with a fresh token.
    res.json({ ok: true, token: signToken(user._id, user.tokenVersion) });
  } catch (err) {
    next(err);
  }
});

module.exports = router;
