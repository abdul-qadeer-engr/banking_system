const fs = require('fs');
const path = require('path');
const { pool } = require('./config/db');

async function runFile(filePath) {
  const full = path.resolve(process.cwd(), filePath);
  const sql = fs.readFileSync(full, 'utf8');
  try {
    console.log('Applying SQL file:', full);
    await pool.query(sql);
    console.log('SQL applied successfully');
  } catch (err) {
    console.error('Error applying SQL file:', err.message);
    process.exitCode = 1;
  } finally {
    await pool.end();
  }
}

if (require.main === module) {
  const file = process.argv[2];
  if (!file) {
    console.error('Usage: node Backend/runSqlFile.js <sql-file-path>');
    process.exit(2);
  }
  runFile(file);
}
