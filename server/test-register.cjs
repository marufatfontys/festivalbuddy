const argon2 = require('argon2');
const assert = require('node:assert/strict');
const { createClient } = require('@libsql/client');
const { randomUUID } = require('node:crypto');
const os = require('node:os');
const path = require('node:path');
const { pathToFileURL } = require('node:url');

const databasePath = path.join(
  os.homedir(),
  'FestivalBuddySecurityTest',
  'auth-test.db'
);

const db = createClient({
  url: pathToFileURL(databasePath).href
});

async function testRegistration() {
  try {
    const email = 'learning.visitor@example.com';
    const username = 'learning_visitor';
    const testPassword = 'Festival-Learning!927';

    const existing = await db.execute({
      sql: 'SELECT id FROM auth_users WHERE email = ?',
      args: [email]
    });

    if (existing.rows.length > 0) {
      console.log('Test account already exists. Nothing was overwritten.');
      return;
    }

    const passwordHash = await argon2.hash(testPassword, {
      type: argon2.argon2id
    });

    await db.execute({
      sql: `
        INSERT INTO auth_users
          (id, email, username, password_hash)
        VALUES (?, ?, ?, ?)
      `,
      args: [randomUUID(), email, username, passwordHash]
    });

    console.log('PASS: Fictional visitor saved to the test database.');

    const result = await db.execute({
      sql: `
        SELECT email, username, password_hash, role
        FROM auth_users
        WHERE email = ?
      `,
      args: [email]
    });

    const savedUser = result.rows[0];

    assert.ok(savedUser.password_hash.startsWith('$argon2id$'));
    assert.notEqual(savedUser.password_hash, testPassword);
    console.log('PASS: The password field contains an Argon2id hash.');

    assert.equal(savedUser.role, 'visitor');
    console.log('PASS: The account received the default visitor role.');

    const correctPasswordWorks = await argon2.verify(
      savedUser.password_hash,
      testPassword
    );

    assert.equal(correctPasswordWorks, true);
    console.log('PASS: The correct password matches the stored hash.');

    const wrongPasswordWorks = await argon2.verify(
      savedUser.password_hash,
      'Wrong-Test-Password!123'
    );

    assert.equal(wrongPasswordWorks, false);
    console.log('PASS: An incorrect password was rejected.');

    console.log('\nAll registration-storage tests passed.');
  } finally {
    db.close();
  }
}

testRegistration().catch((error) => {
  console.error('TEST FAILED:', error.message);
  process.exitCode = 1;
});