const express = require('express');
const helmet = require('helmet');
const cors = require('cors');
const routes = require('./routes');
const { notFound } = require('./middlewares/notFound');
const { errorHandler } = require('./middlewares/errorHandler');
const { apiLimiter } = require('./middlewares/rateLimit');
const { initCache } = require('./services/cacheService');

const app = express();

initCache().catch(() => {
  // Continue serving requests even if cache is unavailable.
});

app.use(helmet());
app.use(cors());
app.use(express.json({ limit: '100kb' }));
app.use('/api', apiLimiter);

app.get('/health', (req, res) => {
  res.json({ ok: true, message: 'Banking API is running' });
});

app.use('/api', routes);
app.use(notFound);
app.use(errorHandler);

module.exports = app;
