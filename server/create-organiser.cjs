const { createClient } = require('@libsql/client');
const argon2 = require('argon2');
const { randomUUID } = require('node:crypto');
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
  console.error('Run setup-auth-test.cjs first.');
  process.exit(1);
}

const db = createClient({
  url: pathToFileURL(databasePath).href
});

async function main() {
  const email = 'learning.organiser@example.com';
  const username = 'learning_organiser';
  const password = 'Festival-Organiser!927';

  const passwordHash = await argon2.hash(password, {
    type: argon2.argon2id,
    memoryCost: 19456,
    timeCost: 2,
    parallelism: 1
  });

  const userId = randomUUID();

  await db.execute({
    sql: `
      INSERT INTO auth_users
        (id, email, username, password_hash, role, status)
      VALUES (?, ?, ?, ?, 'organiser', 'active')
    `,
    args: [
      userId,
      email,
      username,
      passwordHash
    ]
  });

  console.log('Organiser test account created.');
  console.log(`Email: ${email}`);
  console.log(`Password: ${password}`);
}

main()
  .catch((error) => {
    if (
      String(error.message).includes(
        'UNIQUE constraint failed'
      )
    ) {
      console.log(
        'Organiser test account already exists.'
      );
      return;
    }

    console.error(
      'Organiser creation failed:',
      error.code || 'UNKNOWN'
    );
    process.exitCode = 1;
  })
  .finally(() => {
    db.close();
  });