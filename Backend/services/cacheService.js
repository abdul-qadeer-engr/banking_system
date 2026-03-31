const { createClient } = require('redis');
const { env } = require('../config/env');

let redisClient;
let redisReady = false;
let connectAttempted = false;

async function initCache() {
  if (!env.redisUrl || connectAttempted) {
    return;
  }

  connectAttempted = true;

  redisClient = createClient({ url: env.redisUrl });

  redisClient.on('error', (err) => {
    redisReady = false;
    console.error('Redis error:', err.message);
  });

  redisClient.on('ready', () => {
    redisReady = true;
    console.log('Redis cache connected');
  });

  try {
    await redisClient.connect();
  } catch (err) {
    redisReady = false;
    console.warn('Redis cache unavailable, continuing without cache');
  }
}

function isCacheReady() {
  return Boolean(redisReady && redisClient);
}

function buildCacheKey(prefix, req) {
  const role = req.user?.role || 'guest';
  const userId = req.user?.userId || 'anonymous';
  return `${prefix}:${role}:${userId}:${req.originalUrl}`;
}

async function getCache(key) {
  if (!isCacheReady()) {
    return null;
  }

  const payload = await redisClient.get(key);
  return payload ? JSON.parse(payload) : null;
}

async function setCache(key, value, ttlSeconds) {
  if (!isCacheReady()) {
    return;
  }

  await redisClient.set(key, JSON.stringify(value), {
    EX: ttlSeconds
  });
}

async function invalidatePrefix(prefix) {
  if (!isCacheReady()) {
    return;
  }

  let cursor = '0';
  do {
    const scanResult = await redisClient.scan(cursor, {
      MATCH: `${prefix}:*`,
      COUNT: 100
    });

    cursor = scanResult.cursor;
    if (scanResult.keys.length > 0) {
      await redisClient.del(scanResult.keys);
    }
  } while (cursor !== '0');
}

module.exports = {
  initCache,
  isCacheReady,
  buildCacheKey,
  getCache,
  setCache,
  invalidatePrefix
};
