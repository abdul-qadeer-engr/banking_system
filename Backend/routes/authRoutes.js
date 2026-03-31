const express = require('express');
const { z } = require('zod');
const { login, logout } = require('../controllers/authController');
const { validate } = require('../middlewares/validate');
const { asyncHandler } = require('../utils/asyncHandler');
const { authenticate } = require('../middlewares/authenticate');
const { authLimiter } = require('../middlewares/rateLimit');

const router = express.Router();

const loginSchema = z.object({
  username: z.string().trim().min(3).max(60),
  password: z.string().min(8).max(128)
});

router.post('/login', authLimiter, validate(loginSchema), asyncHandler(login));
router.post('/logout', authenticate, asyncHandler(logout));

module.exports = router;
