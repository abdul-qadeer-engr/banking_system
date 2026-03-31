const app = require('./app');
const { env } = require('./config/env');

app.listen(env.port, () => {
  console.log(`Banking API listening on port ${env.port}`);
});
