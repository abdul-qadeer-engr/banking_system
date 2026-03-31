const { buildCacheKey, getCache, setCache, isCacheReady } = require('../services/cacheService');

function cacheGet(prefix, ttlSeconds = 30) {
  return async (req, res, next) => {
    if (req.method !== 'GET' || !isCacheReady()) {
      return next();
    }

    try {
      const key = buildCacheKey(prefix, req);
      const cachedResponse = await getCache(key);

      if (cachedResponse) {
        return res.json(cachedResponse);
      }

      const originalJson = res.json.bind(res);
      res.json = (body) => {
        if (res.statusCode >= 200 && res.statusCode < 300) {
          setCache(key, body, ttlSeconds).catch(() => {
            // Ignore cache write errors to keep API responsive.
          });
        }
        return originalJson(body);
      };

      return next();
    } catch (_) {
      return next();
    }
  };
}

module.exports = { cacheGet };
