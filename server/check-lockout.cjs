const { createClient } = require('@libsql/client');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { pathToFileURL } = require('node:url');

const databasePath = path.join(
  os.homedir(),
  'FestivalBuddySecurityTest',
  'auth-test.db'
);

if (!fs.existsSync(databasePath)) {
  console.error('Test database not found.');
  process.exit(1);
}

const db = createClient({
  url: pathToFileURL(databasePath).href
});

async function main() {
  const result = await db.execute({
    sql: `
      SELECT email, failed_login_count, failed_login_window_start,
             locked_until
      FROM auth_users
      WHERE email = ?
    `,
    args: ['learning.visitor@example.com']
  });

  const user = result.rows[0];

  if (!user) {
    console.log('Account not found.');
    return;
  }

  console.log(JSON.stringify(user, null, 2));
}

main()
  .catch((error) => {
    console.error('Check failed:', error.code || 'UNKNOWN');
    process.exitCode = 1;
  })
  .finally(() => {
    db.close();
  });
  