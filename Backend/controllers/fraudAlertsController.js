const { pool } = require('../config/db');

async function listFraudAlerts(req, res) {
  const limit = Number(req.query.limit || 20);
  const offset = Number(req.query.offset || 0);

  const { rows } = await pool.query(
    `
      SELECT *
      FROM fraud_alerts
      ORDER BY created_at DESC
      LIMIT $1 OFFSET $2
    `,
    [limit, offset]
  );

  return res.json({ data: rows, count: rows.length });
}

module.exports = { listFraudAlerts };
