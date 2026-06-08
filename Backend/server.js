const app = require('./app');
const { env } = require('./config/env');

console.log('DEBUG env.port=', env.port);
console.log('DEBUG process.env.APP_PORT=', process.env.APP_PORT);
console.log('DEBUG process.env.PORT=', process.env.PORT);
console.log('DEBUG process.env.DATABASE_URL=', process.env.DATABASE_URL ? '[redacted]' : undefined);

const listenPort = Number(process.env.APP_PORT || env.port || 5000);
app.listen(listenPort, () => {
  console.log(`Banking API listening on port ${listenPort}`);
});
