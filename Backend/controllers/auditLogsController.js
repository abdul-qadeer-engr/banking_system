const { pool } = require('../config/db');

async function listAuditLogs(req, res) {
  const limit = Number(req.query.limit || 50);
  const offset = Number(req.query.offset || 0);

  const { rows } = await pool.query(
    `
      SELECT audit_id, actor_user_id, action, entity_name, entity_pk, operation_result, reason, ip_address, created_at
      FROM audit_logs
      ORDER BY created_at DESC
      LIMIT $1 OFFSET $2
    `,
    [limit, offset]
  );

  return res.json({ data: rows, count: rows.length });
}

module.exports = { listAuditLogs };
