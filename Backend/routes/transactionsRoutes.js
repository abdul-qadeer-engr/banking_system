const express = require('express');
const { z } = require('zod');
const { deposit, withdraw, transfer } = require('../controllers/transactionsController');
const { authenticate } = require('../middlewares/authenticate');
const { authorize } = require('../middlewares/authorize');
const { validate } = require('../middlewares/validate');
const { asyncHandler } = require('../utils/asyncHandler');

const router = express.Router();

const depositSchema = z.object({
  accountId: z.number().int().positive(),
  amount: z.number().positive(),
  description: z.string().max(300).optional()
});

const withdrawSchema = z.object({
  accountId: z.number().int().positive(),
  amount: z.number().positive(),
  description: z.string().max(300).optional()
});

const transferSchema = z.object({
  fromAccountId: z.number().int().positive(),
  toAccountId: z.number().int().positive(),
  amount: z.number().positive(),
  description: z.string().max(300).optional(),
  txnCity: z.string().max(80).optional(),
  txnCountry: z.string().max(80).optional()
});

router.post(
  '/deposit',
  authenticate,
  authorize(['Owner', 'Manager', 'Cashier']),
  validate(depositSchema),
  asyncHandler(deposit)
);

router.post(
  '/withdraw',
  authenticate,
  authorize(['Owner', 'Manager', 'Cashier']),
  validate(withdrawSchema),
  asyncHandler(withdraw)
);

router.post(
  '/transfer',
  authenticate,
  authorize(['Owner', 'Manager', 'Cashier', 'Customer']),
  validate(transferSchema),
  asyncHandler(transfer)
);

module.exports = router;
