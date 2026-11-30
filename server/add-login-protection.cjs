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
  console.error('Test database not found. No changes were made.');
  process.exit(1);
}

const db = createClient({
  url: pathToFileURL(databasePath).href
});

async function migrate() {
  try {
    const result = await db.execute('PRAGMA table_info(auth_users)');
    const existingColumns = new Set(
      result.rows.map((row) => row.name)
    );

    if (existingColumns.size === 0) {
      throw new Error('auth_users table not found.');
    }

    const additions = [
      {
        name: 'failed_login_count',
        sql: `
          ALTER TABLE auth_users
          ADD COLUMN failed_login_count INTEGER NOT NULL DEFAULT 0
        `
      },
      {
        name: 'failed_login_window_start',
        sql: `
          ALTER TABLE auth_users
          ADD COLUMN failed_login_window_start INTEGER
        `
      },
      {
        name: 'locked_until',
        sql: `
          ALTER TABLE auth_users
          ADD COLUMN locked_until INTEGER
        `
      }
    ];

    for (const column of additions) {
      if (existingColumns.has(column.name)) {
        console.log(`Already exists: ${column.name}`);
        continue;
      }

      await db.execute(column.sql);
      console.log(`Added: ${column.name}`);
    }

    console.log('SUCCESS: Login-protection fields are ready.');
    console.log('Only the local authentication test database was accessed.');
  } finally {
    db.close();
  }
}

migrate().catch((error) => {
  console.error('MIGRATION FAILED:', error.message);
  process.exitCode = 1;
});