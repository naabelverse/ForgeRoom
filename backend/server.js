require('dotenv').config();
const express = require('express');
const mongoose = require('mongoose');
const cors = require('cors');
const helmet = require('helmet');
const morgan = require('morgan');
const rateLimit = require('express-rate-limit');

const authRoutes = require('./routes/auth');
const designRoutes = require('./routes/designs');
const imageRoutes = require('./routes/images');
const announcementRoutes = require('./routes/announcements');

const app = express();
const PORT = process.env.PORT || 3000;

app.use(helmet());
app.use(cors());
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
app.use('/api/announcements', announcementRoutes);
app.use(
  '/api/images',
  express.raw({ type: ['image/*', 'application/octet-stream'], limit: '12mb' }),
  imageRoutes
);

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
  } catch (err) {
    console.error('[mongo] connection failed:', err.message);
    process.exit(1);
  }
}

start();
