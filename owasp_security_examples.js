/*
  OWASP Top 10 security implementation examples for a Node.js/Express banking backend.
  This file is intentionally self-contained as a reference template.
*/

const express = require('express');
const helmet = require('helmet');
const rateLimit = require('express-rate-limit');
const cookieParser = require('cookie-parser');
const csrf = require('csurf');
const bcrypt = require('bcrypt');
const { z } = require('zod');
const xss = require('xss');
const { Pool } = require('pg');
const crypto = require('crypto');
const pino = require('pino');
const pinoHttp = require('pino-http');
const { randomUUID } = require('crypto');

const app = express();
const logger = pino({ level: process.env.LOG_LEVEL || 'info' });

const pool = new Pool({
  connectionString: process.env.DATABASE_URL,
  ssl: process.env.NODE_ENV === 'production' ? { rejectUnauthorized: true } : false
});

/*
  1) SQL Injection prevention
  - Always use parameterized queries with placeholders ($1, $2, ...)
  - Never build SQL with string concatenation from request input
*/
async function findUserByUsername(username) {
  const sql = 'SELECT user_id, username, password_hash, role_id FROM users WHERE username = $1';
  const { rows } = await pool.query(sql, [username]);
  return rows[0] || null;
}

/*
  10) Data encryption (application-level encryption for sensitive fields at rest)
  - Use AES-256-GCM with per-record random IV
  - Keep keys in secure key management, not in source code
*/
const ENC_ALGO = 'aes-256-gcm';
const ENC_KEY = Buffer.from(process.env.FIELD_ENCRYPTION_KEY || '', 'base64');

function encryptField(plaintext) {
  if (!ENC_KEY || ENC_KEY.length !== 32) {
    throw new Error('Invalid FIELD_ENCRYPTION_KEY. Must be 32 bytes base64.');
  }
  const iv = crypto.randomBytes(12);
  const cipher = crypto.createCipheriv(ENC_ALGO, ENC_KEY, iv);
  const encrypted = Buffer.concat([cipher.update(String(plaintext), 'utf8'), cipher.final()]);
  const tag = cipher.getAuthTag();
  return Buffer.concat([iv, tag, encrypted]).toString('base64');
}

function decryptField(payloadB64) {
  if (!ENC_KEY || ENC_KEY.length !== 32) {
    throw new Error('Invalid FIELD_ENCRYPTION_KEY. Must be 32 bytes base64.');
  }
  const payload = Buffer.from(payloadB64, 'base64');
  const iv = payload.subarray(0, 12);
  const tag = payload.subarray(12, 28);
  const encrypted = payload.subarray(28);
  const decipher = crypto.createDecipheriv(ENC_ALGO, ENC_KEY, iv);
  decipher.setAuthTag(tag);
  const plaintext = Buffer.concat([decipher.update(encrypted), decipher.final()]);
  return plaintext.toString('utf8');
}

/*
  8) Secure headers
  - Helmet enables many browser security protections
*/
app.use(
  helmet({
    contentSecurityPolicy: {
      useDefaults: true,
      directives: {
        defaultSrc: ["'self'"],
        scriptSrc: ["'self'"],
        styleSrc: ["'self'"],
        imgSrc: ["'self'", 'data:'],
        objectSrc: ["'none'"],
        frameAncestors: ["'none'"]
      }
    },
    referrerPolicy: { policy: 'no-referrer' },
    hsts: { maxAge: 31536000, includeSubDomains: true, preload: true }
  })
);

app.use(express.json({ limit: '100kb' }));
app.use(cookieParser());

/*
  9) Logging and monitoring
  - Add request IDs and structured logs
  - Never log secrets or full card/account data
*/
app.use(
  pinoHttp({
    logger,
    genReqId: (req) => req.headers['x-request-id'] || randomUUID(),
    customProps: (req) => ({
      userAgent: req.headers['user-agent']
    })
  })
);

app.use((req, res, next) => {
  res.setHeader('x-request-id', req.id);
  next();
});

/*
  6) Rate limiting
  - Global baseline and strict auth limiter
*/
const globalLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 1000,
  standardHeaders: true,
  legacyHeaders: false,
  message: { error: 'Too many requests. Try again later.' }
});

const authLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 10,
  standardHeaders: true,
  legacyHeaders: false,
  message: { error: 'Too many login attempts. Try again later.' }
});

app.use(globalLimiter);

/*
  3) CSRF protection
  - For cookie-based auth/session flows
  - If using pure Authorization bearer tokens in SPA/mobile, use strict CORS and skip csurf
*/
const csrfProtection = csrf({ cookie: { httpOnly: true, secure: true, sameSite: 'strict' } });

app.get('/csrf-token', csrfProtection, (req, res) => {
  res.json({ csrfToken: req.csrfToken() });
});

/*
  7) Input validation + 2) XSS protection
  - Validate shape with Zod
  - Encode/sanitize user-generated text before persistence/output
*/
const transferSchema = z.object({
  fromAccountId: z.number().int().positive(),
  toAccountId: z.number().int().positive(),
  amount: z.number().positive().max(10000000),
  note: z.string().trim().max(140).optional()
});

function validateBody(schema) {
  return (req, res, next) => {
    const parsed = schema.safeParse(req.body);
    if (!parsed.success) {
      return res.status(400).json({ error: 'Invalid request body', details: parsed.error.issues });
    }
    req.validatedBody = parsed.data;
    return next();
  };
}

app.post('/auth/login', authLimiter, async (req, res) => {
  try {
    const loginSchema = z.object({
      username: z.string().trim().min(3).max(60),
      password: z.string().min(8).max(128)
    });
    const parsed = loginSchema.safeParse(req.body);
    if (!parsed.success) {
      return res.status(400).json({ error: 'Invalid credentials format' });
    }

    const { username, password } = parsed.data;
    const user = await findUserByUsername(username);

    if (!user) {
      return res.status(401).json({ error: 'Invalid username or password' });
    }

    /*
      4) Authentication security and 5) Secure password hashing (bcrypt)
      - Compare with bcrypt, constant-time style path
      - Use strong hashing cost factor (>=12 in production)
      - Add MFA, account lockout, and short session lifetime in production
    */
    const ok = await bcrypt.compare(password, user.password_hash);
    if (!ok) {
      return res.status(401).json({ error: 'Invalid username or password' });
    }

    // Return signed token or create secure session cookie here.
    return res.status(200).json({ message: 'Authenticated', userId: user.user_id, roleId: user.role_id });
  } catch (err) {
    req.log.error({ err }, 'Login failed');
    return res.status(500).json({ error: 'Internal server error' });
  }
});

app.post('/transfers', csrfProtection, validateBody(transferSchema), async (req, res) => {
  const client = await pool.connect();
  try {
    const { fromAccountId, toAccountId, amount, note } = req.validatedBody;
    const safeNote = note ? xss(note, { whiteList: {}, stripIgnoreTag: true }) : null;

    await client.query('BEGIN');

    // Check ownership and balance rules in real implementation.
    const insertSql = `
      INSERT INTO transactions (
        txn_reference,
        account_id,
        counterparty_account_id,
        initiated_by_user_id,
        txn_type,
        amount,
        currency_code,
        status,
        description,
        transaction_date,
        value_date
      ) VALUES (
        $1, $2, $3, $4, 'transfer', $5, 'PKR', 'pending', $6, NOW(), CURRENT_DATE
      ) RETURNING transaction_id
    `;

    const txnReference = `TXN-${Date.now()}-${Math.floor(Math.random() * 10000)}`;
    const actorUserId = 1;

    const result = await client.query(insertSql, [
      txnReference,
      fromAccountId,
      toAccountId,
      actorUserId,
      amount,
      safeNote
    ]);

    await client.query('COMMIT');

    req.log.info(
      {
        actorUserId,
        transactionId: result.rows[0].transaction_id,
        fromAccountId,
        toAccountId,
        amount
      },
      'Transfer created'
    );

    return res.status(201).json({ transactionId: result.rows[0].transaction_id });
  } catch (err) {
    await client.query('ROLLBACK');
    req.log.error({ err }, 'Transfer failed');
    return res.status(500).json({ error: 'Transfer failed' });
  } finally {
    client.release();
  }
});

/*
  Secure coding helper for registration password hashing.
*/
async function hashPassword(plainPassword) {
  const costFactor = Number(process.env.BCRYPT_COST || 12);
  return bcrypt.hash(plainPassword, costFactor);
}

/*
  Centralized error handler to avoid leaking internals
*/
app.use((err, req, res, next) => {
  req.log.error({ err }, 'Unhandled error');
  if (err.code === 'EBADCSRFTOKEN') {
    return res.status(403).json({ error: 'Invalid CSRF token' });
  }
  return res.status(500).json({ error: 'Unexpected server error' });
});

module.exports = {
  app,
  hashPassword,
  encryptField,
  decryptField,
  findUserByUsername
};
