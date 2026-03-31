const express = require('express');
const authRoutes = require('./authRoutes');
const accountsRoutes = require('./accountsRoutes');
const transactionsRoutes = require('./transactionsRoutes');
const fraudRoutes = require('./fraudRoutes');
const auditRoutes = require('./auditRoutes');

const router = express.Router();

router.use('/auth', authRoutes);
router.use('/accounts', accountsRoutes);
router.use('/transactions', transactionsRoutes);
router.use('/fraud-alerts', fraudRoutes);
router.use('/audit-logs', auditRoutes);

module.exports = router;
