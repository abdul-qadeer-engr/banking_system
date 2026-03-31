const express = require('express');
const { z } = require('zod');
const { listFraudAlerts } = require('../controllers/fraudAlertsController');
const { authenticate } = require('../middlewares/authenticate');
const { authorize } = require('../middlewares/authorize');
const { validate } = require('../middlewares/validate');
const { asyncHandler } = require('../utils/asyncHandler');
const { cacheGet } = require('../middlewares/cache');

const router = express.Router();

const listQuerySchema = z.object({
  limit: z.coerce.number().int().min(1).max(100).optional(),
  offset: z.coerce.number().int().min(0).optional()
});

router.get(
  '/',
  authenticate,
  authorize(['Owner', 'Manager', 'Finance Director']),
  validate(listQuerySchema, 'query'),
  cacheGet('fraud-alerts:list', 30),
  asyncHandler(listFraudAlerts)
);

module.exports = router;
