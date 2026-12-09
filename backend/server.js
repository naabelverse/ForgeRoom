require('dotenv').config();
const express = require('express');
const mongoose = require('mongoose');
const cors = require('cors');
const helmet = require('helmet');
const morgan = require('morgan');
const rateLimit = require('express-rate-limit');

const authRoutes = require('./routes/auth');
const designRoutes = require('./routes/designs');
const eventRoutes = require('./routes/events');
const imageRoutes = require('./routes/images');
const announcementRoutes = require('./routes/announcements');
const styleRoutes = require('./routes/styles');
const aiRoutes = require('./routes/ai');
const billingRoutes = require('./routes/billing');
const feedbackRoutes = require('./routes/feedback');
const supportRoutes = require('./routes/support');
const adminRoutes = require('./routes/admin');
const { authRequired, adminRequired } = require('./middleware/auth');

const app = express();
const PORT = process.env.PORT || 3000;

// Behind Railway's (or any host's) reverse proxy: take the client IP from the
// first X-Forwarded-For hop, otherwise the rate limiter sees one shared IP.
app.set('trust proxy', 1);
app.use(helmet());
app.use(cors());
// Room photos travel base64 in the VLM body, so /api/ai gets a bigger limit —
// but only after auth. The 2mb parser below skips bodies already parsed here.
app.use('/api/ai', authRequired, express.json({ limit: '8mb' }));
app.use(express.json({ limit: '2mb' }));
app.use(morgan(process.env.NODE_ENV === 'production' ? 'combined' : 'dev'));

const apiLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 200,
  standardHeaders: true,
  legacyHeaders: false,
});
app.use('/api/', apiLimiter);

app.get('/health', (_req, res) => {
  res.json({ status: 'ok', service: 'forgeroom-backend', time: new Date().toISOString() });
});

app.use('/api/auth', authRoutes);
app.use('/api/designs', designRoutes);
app.use('/api/events', eventRoutes);
app.use('/api/announcements', announcementRoutes);
app.use('/api/styles', styleRoutes);
app.use('/api/feedback', authRequired, feedbackRoutes);
app.use('/api/support', authRequired, supportRoutes);
app.use('/api/ai', aiRoutes);
// Bayarcash's callback and the browser return carry no login token.
app.use('/api/billing', billingRoutes.public);
app.use('/api/billing', authRequired, billingRoutes);
app.use(
  '/api/images',
  express.raw({ type: ['image/*', 'application/octet-stream'], limit: '12mb' }),
  imageRoutes
);
app.use('/api/admin', adminRequired, adminRoutes);

app.use((_req, res) => res.status(404).json({ error: 'Not found' }));

app.use((err, _req, res, _next) => {
  // Malformed ObjectId in a route param: the resource can't exist.
  if (err.name === 'CastError') return res.status(404).json({ error: 'Not found' });
  console.error('[error]', err);
  const status = err.status || 500;
  res.status(status).json({ error: err.message || 'Internal server error' });
});

async function start() {
  const uri = process.env.MONGODB_URI;
  if (!uri) {
    console.error('MONGODB_URI is not set. Aborting.');
    process.exit(1);
  }
  try {
    await mongoose.connect(uri);
    console.log('[mongo] connected');
    app.listen(PORT, () => console.log(`[server] listening on :${PORT}`));
    require('./utils/alerts').startAlerts();
  } catch (err) {
    console.error('[mongo] connection failed:', err.message);
    process.exit(1);
  }
}

// Tests require the app without connecting to Mongo or opening a port.
if (require.main === module) start();

module.exports = app;
