const express = require('express');
const { z } = require('zod');
const { listAccounts, createAccount } = require('../controllers/accountsController');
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

const createSchema = z.object({
  customerId: z.number().int().positive(),
  accountType: z.enum(['savings', 'current', 'business', 'loan']),
  currencyCode: z.string().length(3).transform((v) => v.toUpperCase()),
  initialBalance: z.number().min(0).optional(),
  accountNumber: z.string().max(34).optional(),
  iban: z.string().max(34).optional()
});

router.get(
  '/',
  authenticate,
  validate(listQuerySchema, 'query'),
  cacheGet('accounts:list', 45),
  asyncHandler(listAccounts)
);
router.post(
  '/',
  authenticate,
  authorize(['Owner', 'Manager', 'Staff']),
  validate(createSchema),
  asyncHandler(createAccount)
);

module.exports = router;
