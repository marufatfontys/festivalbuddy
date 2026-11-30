const { createClient } = require('@libsql/client');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { pathToFileURL } = require('node:url');

const testFolder = path.join(os.homedir(), 'FestivalBuddySecurityTest');
fs.mkdirSync(testFolder, { recursive: true });

const databasePath = path.join(testFolder, 'auth-test.db');

const db = createClient({
  url: pathToFileURL(databasePath).href
});

async function setup() {
  try {
    await db.execute(`
      CREATE TABLE IF NOT EXISTS auth_users (
        id TEXT PRIMARY KEY,
        email TEXT NOT NULL COLLATE NOCASE UNIQUE,
        username TEXT NOT NULL COLLATE NOCASE UNIQUE,
        password_hash TEXT NOT NULL,
        role TEXT NOT NULL DEFAULT 'visitor'
          CHECK (role IN ('visitor', 'organizer', 'admin')),
        status TEXT NOT NULL DEFAULT 'active'
          CHECK (status IN ('active', 'disabled')),
        created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
      )
    `);

    console.log('SUCCESS: Local authentication test database is ready.');
    console.log('Database location:', databasePath);
    console.log('The group database was not accessed.');
  } finally {
    db.close();
  }
}

setup().catch((error) => {
  console.error('SETUP FAILED:', error.message);
  process.exitCode = 1;
});